--!strict
-- Hunters: os aliens a pé na rota, cada um com a sua singularidade.
-- - Mantis: emboscada. Fica camuflada e imóvel na beira da rota, segue o jogador com a cabeça,
--   ergue-se a abrir os braços (aviso) e dá um bote na direção em que o jogador estava.
-- - Grey: lento, mas teletransporta-se para a frente de quem foge (e demora a "materializar").
-- - Reptiliano: persegue a correr; agacha-se (aviso) e faz uma investida curta muito rápida.
-- - Nórdico: aliado. Passeia pela rota com uma aura; dentro dela ninguém é capturado.
--
-- Dificuldade progressiva (Config.Difficulty): a velocidade, os ataques especiais e quantos
-- ETs perseguem o mesmo jogador dependem do nível de perigo dele (criaturas já entregues).
-- Movimento com aceleração, curvas graduais e pausas, como os insetos do roblox-kit-base.
-- Os modelos estão em Models/ e a animação em Rig.luau. A captura é do Aliens.luau.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Aliens = require(script.Parent:WaitForChild("Aliens"))
local Carry = require(script.Parent:WaitForChild("Carry"))
local Rig = require(script.Parent:WaitForChild("Rig"))
local Animals = require(script.Parent:WaitForChild("Animals"))
local ModelsFolder = script.Parent:WaitForChild("Models")
local Mantis = require(ModelsFolder:WaitForChild("Mantis"))
local Grey = require(ModelsFolder:WaitForChild("Grey"))
local Reptiliano = require(ModelsFolder:WaitForChild("Reptiliano"))
local Nordico = require(ModelsFolder:WaitForChild("Nordico"))
local TallWhite = require(ModelsFolder:WaitForChild("TallWhite"))
local Orelhudo = require(ModelsFolder:WaitForChild("Orelhudo"))
local Yeti = require(ModelsFolder:WaitForChild("Yeti"))
local PeGrande = require(ModelsFolder:WaitForChild("PeGrande"))
local DamaGeada = require(ModelsFolder:WaitForChild("DamaGeada"))

type Target = Aliens.Target

-- Personalidade de cada indivíduo: dois ETs da mesma espécie não se comportam igual.
type Traits = {
	speed: number, -- multiplica as velocidades
	turn: number, -- agilidade a virar
	detect: number, -- atenção (distância a que repara nos jogadores)
	patience: number, -- segundos a olhar para quem subiu a uma pedra antes de desistir
	curiosity: number, -- 0 a 1: quanto olha à volta e para quem passa
	pause: number, -- multiplica as pausas do passeio
	seed: number, -- fase própria das animações de espera
	-- Manias de cada indivíduo (usadas pelos ETs da savana):
	flank: number, -- -1 a 1: Tall White que se aproxima por um lado em vez de vir a direito
	reaction: number, -- segundos que um Tall White demora a congelar quando é visto
	pose: number, -- 1 a 3: pose "inocente" de cada Tall White
	hop: number, -- altura dos saltinhos do Orelhudo
	orbit: number, -- velocidade (e sentido) a rodar à volta do jogador no cerco
	nervous: number, -- 0 a 1: quanto o Orelhudo hesita (pára e olha) durante o cerco
	-- Temperamento a perseguir (ver "chase"): Direto, Antecipa, Flanqueia, Corta ou Arisco.
	mood: string,
	lead: number, -- quanto se adianta ao jogador (os que antecipam e os que cortam o caminho)
	burst: number, -- de quantos em quantos segundos dá uma arrancada
}

type Hunter = {
	kind: string,
	behavior: string, -- comportamento (o do ET que este animal copia, ou o próprio)
	rig: Rig.Rig,
	gait: Rig.Gait,
	traits: Traits,
	pos: Vector3, -- ponto no chão entre os pés
	yaw: number,
	yawVel: number, -- velocidade de rotação (para virar com suavidade)
	extraRoll: number, -- inclinação lateral extra (balanço da Mantis)
	phase: number,
	speed: number, -- velocidade atual (com aceleração)
	amount: number, -- 0 parado, 1 a andar, >1 a correr
	state: string,
	stateStart: number,
	stateUntil: number,
	home: Vector3,
	homeYaw: number,
	goal: Vector3?,
	dir: Vector3?, -- direção fixa do bote/investida
	nextSpecial: number,
	noCatchUntil: number,
	targetPlayer: Player?, -- jogador que está a perseguir (conta para o limite de perseguidores)
	tierSpeed: number, -- Speed do nível de perigo do alvo atual
	ignore: { [Player]: number }, -- jogadores a ignorar até este instante (subiram a uma pedra)
	protecting: Player?, -- Nórdico: quem está a proteger
	protectUntil: number,
	protectCooldown: number,
	route: number, -- em que rota vive (Config.World.Routes)
	slot: number, -- número dentro da espécie (lugar na roda dos Orelhudos)
	leader: Hunter?, -- Tall Whites: o primeiro da família, que os outros seguem
	familyOffset: Vector3, -- lugar de cada um em relação ao líder
	swarmTarget: Player?, -- Orelhudos: jogador que estão a cercar
	watchedSince: number?, -- Tall Whites: desde quando estão a ser vistos
	alpha: number, -- transparência atual
	alphaShown: number,
	importJoints: { [string]: { motor: Motor6D, c0: CFrame } }?, -- juntas do modelo importado (R6)
	lastSafe: Vector3, -- último sítio fora das fendas (para quem não salta)
	jump: { from: Vector3, to: Vector3, t0: number, dur: number, height: number, yaw: number }?, -- salto em curso
	-- "Conspiração": dois ETs juntos olham um para o outro, um aponta para o jogador e depois vêm.
	conspireStart: number,
	conspireUntil: number,
	conspireWith: Hunter?,
	conspireRole: string?, -- "aponta" ou "olha"
	conspireTarget: Player?,
	conspireCooldown: number,
	-- Patrulha dos animais caçadores: troço que vigiam (vai e vem) e para onde olham ao vigiar.
	patrolA: Vector3?,
	patrolB: Vector3?,
	patrolToB: boolean,
	scanBase: number,
}

local Hunters = {}

-- Temperamentos a perseguir (sorteado para cada indivíduo ao nascer; ver "chase").
local MOODS = { "Direto", "Antecipa", "Antecipa", "Corta", "Flanqueia", "Flanqueia", "Arisco" }

local H = Config.World.Height
-- Rota do ET a ser atualizado agora (cada ET vive numa rota; as funções abaixo usam esta).
local active = 1
local cfg = Config.Hunters
local rng = Random.new()
local styleOffset = rng:NextInteger(0, 3) -- estilos dos Tall Whites mudam de servidor para servidor
local hunters: { Hunter } = {}
local claims: { [Player]: number } = {}
local lastAuraNotice: { [Player]: number } = {}
local obstacles: { World.Obstacle } = {}
local obstaclesByRoute: { { World.Obstacle } } = {}

-- Escolhe a rota em que as funções de movimento trabalham.
local function useRoute(index: number)
	active = index
	obstacles = obstaclesByRoute[index] or {}
end

local BODY_RADIUS = 1.3 -- "largura" de um ET para não entrar nas pedras
local ELEVATED = 3.5 -- jogador mais alto do que isto acima do chão = em cima de uma pedra

-- Utilidades ----------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Empurra o ponto para fora das pedras.
local function pushOut(p: Vector3): Vector3
	for _, o in obstacles do
		local d = flat(p - o.Position)
		local min = o.Radius + BODY_RADIUS
		if d.Magnitude < min then
			local dir = if d.Magnitude > 0.01 then d.Unit else Vector3.xAxis
			p = Vector3.new(o.Position.X, p.Y, o.Position.Z) + dir * min
		end
	end
	return p
end

local function clampToRoute(p: Vector3): Vector3
	return World.clampRoute(active, pushOut(World.clampRoute(active, p, 2)), 2)
end

local function randomRoutePoint(): Vector3
	return clampToRoute(World.randomRoutePoint(active, rng, 6))
end

-- Ângulo que faz o modelo (virado para -Z) olhar na direção "d".
local function yawOf(d: Vector3): number
	return math.atan2(-d.X, -d.Z)
end

local function forwardOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- Vira com suavidade: a rotação acelera e trava, como uma pessoa a virar-se.
local function turn(h: Hunter, desired: number, dt: number, rate: number?)
	-- TurnScale (Config.Hunters[kind]): os grandes e pesados viram mais devagar (o T-Rex varria a
	-- cauda de um lado para o outro ao corrigir a direção).
	local maxRate = (rate or cfg.TurnSpeed) * h.traits.turn * ((cfg :: any)[h.kind].TurnScale or 1)
	local diff = wrap(desired - h.yaw)
	local targetVel = math.clamp(diff * 3, -maxRate, maxRate)
	h.yawVel += (targetVel - h.yawVel) * math.min(1, dt * 5)
	h.yaw += h.yawVel * dt
end

-- Desvio das pedras: soma à direção desejada um empurrão para o lado de cada pedra à frente.
local function steer(pos: Vector3, dir: Vector3): Vector3
	local push = Vector3.zero
	for _, o in obstacles do
		local away = flat(pos - o.Position)
		local dist = away.Magnitude
		local reach = o.Radius + BODY_RADIUS + 3
		if dist < reach and dist > 0.01 then
			local toObstacle = -away.Unit
			if toObstacle:Dot(dir) > 0 then
				local side = Vector3.new(-toObstacle.Z, 0, toObstacle.X)
				if side:Dot(dir) < 0 then
					side = -side
				end
				local strength = 1 - dist / reach
				push += side * strength * 2 + away.Unit * strength
			end
		end
	end
	local out = dir + push
	return if out.Magnitude > 0.01 then out.Unit else dir
end

local function setAmount(h: Hunter, dt: number)
	local target = math.clamp(h.speed / 10, 0, 1.35)
	h.amount += (target - h.amount) * math.min(1, dt * 6)
end

-- Anda em direção a "goal": acelera e trava, vira com suavidade e anda para onde está virado
-- (por isso faz curvas em vez de deslizar de lado), contornando as pedras.
local function walk(h: Hunter, goal: Vector3, desiredSpeed: number, dt: number): number
	local delta = flat(goal - h.pos)
	local dist = delta.Magnitude
	local wanted = math.min(desiredSpeed * h.traits.speed, dist * 1.5)
	h.speed += math.clamp(wanted - h.speed, -cfg.Acceleration * dt, cfg.Acceleration * dt)
	if dist > 0.3 then
		local want = steer(h.pos, delta.Unit)
		turn(h, yawOf(want), dt)
		local forward = forwardOf(h.yaw)
		-- Abranda nas curvas; muito perto do destino, acerta direto.
		local align = math.max(0, forward:Dot(want))
		local moveDir = if dist < 2.5 then delta.Unit else forward
		local stepLen = math.min(dist, h.speed * (0.25 + 0.75 * align) * dt)
		local before = h.pos
		h.pos = clampToRoute(h.pos + moveDir * stepLen)
		h.phase += flat(h.pos - before).Magnitude * h.gait.StepRate
	end
	setAmount(h, dt)
	return dist
end

-- Perseguição com temperamento: cada indivíduo persegue à sua maneira, por isso dois da mesma
-- espécie não fazem o mesmo e não se foge de todos com o mesmo truque.
--   Direto    vem a direito para o jogador.
--   Antecipa  corre para onde o jogador vai estar (quem foge em linha reta é apanhado).
--   Corta     adianta-se ainda mais, para lhe barrar o caminho.
--   Flanqueia aproxima-se por um dos lados e fecha no fim.
--   Arisco    vem aos ziguezagues, com arrancadas fortes e travagens.
-- Todos dão arrancadas de vez em quando (cada um ao seu ritmo) e, muito perto, vão a direito.
local function chase(h: Hunter, t: Target, desiredSpeed: number, dt: number): number
	local now = os.clock()
	local tr = h.traits
	local pos = t.root.Position
	local to = flat(pos - h.pos)
	local dist = to.Magnitude
	local vel = flat(t.root.AssemblyLinearVelocity)
	local goal = pos
	if dist > 5 then
		local eta = math.min(dist / math.max(desiredSpeed, 6), 1.6)
		local side = Vector3.new(-to.Z, 0, to.X).Unit * (if tr.flank < 0 then -1 else 1)
		if tr.mood == "Antecipa" then
			goal = pos + vel * eta * tr.lead
		elseif tr.mood == "Corta" then
			goal = pos + vel * math.min(eta * 1.8, 2.4) * tr.lead
		elseif tr.mood == "Flanqueia" then
			goal = pos + side * math.min(9, dist * 0.45) + vel * eta * 0.4
		elseif tr.mood == "Arisco" then
			goal = pos + side * math.sin(now * 2.2 + tr.seed) * math.min(5, dist * 0.3)
		end
	end
	-- Arrancada (1,2 s) seguida de um instante a recuperar o fôlego.
	local cycle = (now + tr.seed) % tr.burst
	local strong = tr.mood == "Arisco"
	local pace = 1
	if cycle < 1.2 then
		pace = if strong then 1.45 else 1.28
	elseif cycle < 2.2 then
		pace = if strong then 0.8 else 0.9
	end
	walk(h, clampToRoute(goal), desiredSpeed * pace, dt)
	return dist
end

local function idle(h: Hunter, dt: number)
	h.speed = math.max(0, h.speed - cfg.Acceleration * dt)
	h.yawVel *= math.max(0, 1 - dt * 4)
	setAmount(h, dt)
end

local function setState(h: Hunter, state: string, duration: number?)
	h.state = state
	h.stateStart = os.clock()
	h.stateUntil = os.clock() + (duration or 0)
end

local function elevated(t: Target): boolean
	return t.root.Position.Y > H + ELEVATED
end

-- Limite de perseguidores: cada jogador só pode ter tier.Chasers ETs a pé atrás dele.
local showAlert: (h: Hunter) -> () -- definida mais abaixo

-- Quando um ET repara num jogador e há outro ET parado ali perto, às vezes os dois olham um para o
-- outro, um aponta para o jogador e só depois vêm atrás dele (aviso extra para quem foge).
local CONSPIRE_TIME = 1.8
local CONSPIRE_KINDS = { Nordico = false, Professora = false, Orelhudo = false }
local function tryConspire(h: Hunter, player: Player)
	local now = os.clock()
	if CONSPIRE_KINDS[h.behavior] == false or now < h.conspireCooldown or now < h.conspireUntil then
		return
	end
	if rng:NextNumber() > 0.6 then
		return
	end
	for _, other in hunters do
		if
			other ~= h
			and other.route == h.route
			and CONSPIRE_KINDS[other.behavior] ~= false
			and other.targetPlayer == nil
			and now >= other.conspireUntil
			and flat(other.pos - h.pos).Magnitude < 16
		then
			for _, pair in { { h, "aponta", other }, { other, "olha", h } } do
				local who = pair[1] :: Hunter
				who.conspireStart = now
				who.conspireUntil = now + CONSPIRE_TIME
				who.conspireWith = pair[3] :: Hunter
				who.conspireRole = pair[2] :: string
				who.conspireTarget = player
				who.conspireCooldown = now + 20
			end
			return
		end
	end
end

local function claim(h: Hunter, t: Target?)
	local player = if t then t.player else nil
	if h.targetPlayer == player then
		return
	end
	if h.targetPlayer then
		claims[h.targetPlayer] = math.max(0, (claims[h.targetPlayer] or 1) - 1)
	end
	local wasFree = h.targetPlayer == nil
	h.targetPlayer = player
	if player then
		claims[player] = (claims[player] or 0) + 1
		showAlert(h)
		if wasFree then
			tryConspire(h, player)
		end
	end
end

-- Alvo mais próximo que este ET pode perseguir (no chão). Repara no jogador até tier.Detect
-- (vezes a atenção deste indivíduo); quem está a menos de AlertRange junta-se sempre à caça,
-- os outros respeitam o limite tier.Chasers.
local function nearest(h: Hunter, targets: { Target }, range: number): (Target?, number)
	local best: Target? = nil
	local bestDist = math.huge
	for _, t in targets do
		-- Em cima de uma pedra não o apanham; mas se descer, voltam logo à caça.
		if elevated(t) then
			continue
		end
		local offset = flat(t.root.Position - h.pos)
		local d = offset.Magnitude
		local close = d <= cfg.AlertRange
		-- Cone de visão: à frente dele (ou muito perto, ouve-o), ou já o está a perseguir.
		local facing = forwardOf(h.yaw)
		local cosHalf = math.cos(math.rad((cfg.ViewAngle or 80) / 2))
		local inCone = d < 0.1 or offset.Unit:Dot(facing) >= cosHalf
		-- Ouvido: quem se mexe faz barulho e é ouvido de mais longe; quem fica parado atrás dele
		-- quase não se ouve (dá para esperar que ele passe).
		local moving = flat(t.root.AssemblyLinearVelocity).Magnitude > 2
		local hear = (cfg.HearRange or 6) * (if moving then 1.25 else 0.5) * h.traits.detect
		local sees = t.player == h.targetPlayer or d <= hear or inCone
		local inRange = sees and d <= math.min(range, t.tier.Detect * h.traits.detect)
		local free = t.player == h.targetPlayer or close or (claims[t.player] or 0) < t.tier.Chasers
		if inRange and free and d < bestDist then
			best, bestDist = t, d
		end
	end
	return best, bestDist
end

local lastAlertSound: { [number]: number } = {}

local lastVoice: { [string]: number } = {}

-- Voz do caçador (Config.Sounds[key]) a sair do corpo dele: rugido, rosnado, uivo…
local function voice(h: Hunter, key: string)
	local s = (Config.Sounds :: any)[key]
	if not s then
		return
	end
	-- Gap: depois de tocar, nenhum caçador da mesma rota repete este som durante esses segundos
	-- (ex.: o rosnado dos lobos, para não se ouvir um atrás do outro).
	if s.Gap then
		local slot = `{key}:{h.route}`
		if os.clock() - (lastVoice[slot] or -math.huge) < s.Gap then
			return
		end
		lastVoice[slot] = os.clock()
	end
	local root = h.rig.root
	local sound = root:FindFirstChild("Voz" .. key) :: Sound?
	if not sound then
		local newSound = Instance.new("Sound")
		newSound.Name = "Voz" .. key
		newSound.SoundId = `rbxassetid://{s.Id}`
		newSound.Volume = s.Volume
		newSound.PlaybackSpeed = s.Speed or 1
		newSound.RollOffMinDistance = s.Near or 12
		newSound.RollOffMaxDistance = s.Range or 120
		newSound.Parent = root
		sound = newSound
	end
	local playing = sound :: Sound
	if not playing.IsPlaying then
		playing:Play()
	end
end

-- "!" vermelho por cima da cabeça quando o ET repara num jogador.
showAlert = function(h: Hunter)
	local gui = h.rig.model:FindFirstChild("Alerta", true) :: BillboardGui?
	if not gui then
		local head = h.rig.model:FindFirstChild("Head", true) :: BasePart?
		if not head then
			return
		end
		local newGui = Instance.new("BillboardGui")
		newGui.Name = "Alerta"
		newGui.Enabled = false
		newGui.Size = UDim2.fromOffset(40, 50)
		newGui.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
		newGui.AlwaysOnTop = true
		newGui.MaxDistance = 120
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = "!"
		text.TextScaled = true
		text.Font = Enum.Font.GothamBlack
		text.TextColor3 = Color3.fromRGB(255, 60, 60)
		text.TextStrokeTransparency = 0
		text.Parent = newGui
		newGui.Parent = head
		gui = newGui
	end
	local alertGui = gui :: BillboardGui
	-- Som de alerta a sair do ET (ouve-se mais alto quanto mais perto estiver).
	local head = alertGui.Parent
	-- Com muitas criaturas a reparar ao mesmo tempo tocava sem parar: no máximo um a cada
	-- AlertSoundGap segundos em cada rota (o "!" aparece sempre).
	local gap = cfg.AlertSoundGap or 4
	local quiet = os.clock() - (lastAlertSound[h.route] or 0) < gap
	local own = (cfg :: any)[h.kind].Voice
	if own and not alertGui.Enabled then
		voice(h, own) -- tem voz própria (rugido, rosnado): toca em vez do bipe
		quiet = true
	end
	if head and head:IsA("BasePart") and not alertGui.Enabled and not quiet then
		lastAlertSound[h.route] = os.clock()
		local s = Config.Sounds.Alert
		local sound = head:FindFirstChild("SomAlerta") :: Sound?
		if not sound then
			local newSound = Instance.new("Sound")
			newSound.Name = "SomAlerta"
			newSound.SoundId = `rbxassetid://{s.Id}`
			newSound.Volume = s.Volume
			newSound.RollOffMaxDistance = 120
			newSound.Parent = head
			sound = newSound
		end
		(sound :: Sound):Play()
	end
	alertGui.Enabled = true
	local token = os.clock()
	alertGui:SetAttribute("Token", token)
	task.delay(1.5, function()
		if alertGui:GetAttribute("Token") == token then
			alertGui.Enabled = false
		end
	end)
end

-- Vira a cabeça para um ponto (limitado ao que o pescoço consegue).
local function lookAt(h: Hunter, point: Vector3?)
	if not point then
		Rig.look(h.rig, 0, 0)
		return
	end
	local to = point - (h.pos + Vector3.new(0, 5, 0))
	local yaw = math.clamp(wrap(yawOf(flat(to)) - h.yaw), -1.1, 1.1)
	local pitch = math.clamp(math.atan2(to.Y, flat(to).Magnitude), -0.5, 0.5)
	Rig.look(h.rig, yaw, pitch)
end

local function tryCatch(h: Hunter, targets: { Target }, range: number, who: string): boolean
	if os.clock() < h.noCatchUntil then
		return false
	end
	local center = h.pos + Vector3.new(0, 2.5, 0)
	for _, t in targets do
		if (t.root.Position - center).Magnitude <= range + 1 then
			local c = (cfg :: any)[h.kind]
			-- O golpe: da posição do caçador, na direção em que vai, mais forte quanto mais depressa.
			local attack: Aliens.Attack = {
				from = h.pos,
				forward = forwardOf(h.yaw),
				power = (c.Push or cfg.Push or 9) * (1 + math.min(h.speed, 30) / 30),
				deadly = c.Deadly == true,
				damage = (c.Damage or cfg.PushDamage or 25) * (1 + math.min(h.speed, 30) / 60),
			}
			local ok, result = pcall(Aliens.capture, t.player, c.Label or who, attack)
			if not ok then
				warn(`[Hunters] erro ao capturar {t.player.Name}: {result}`)
			elseif result then
				h.rig.model:SetAttribute("Ataque", workspace:GetServerTimeNow()) -- o cliente anima o bote
				claim(h, nil)
				return true
			end
		end
	end
	return false
end

local function fade(h: Hunter, target: number, dt: number, rate: number)
	h.alpha += math.clamp(target - h.alpha, -rate * dt, rate * dt)
	if
		math.abs(h.alpha - h.alphaShown) > 0.03
		or (h.alpha ~= h.alphaShown and (h.alpha == 0 or h.alpha == 1))
	then
		h.alphaShown = h.alpha
		Rig.setTransparency(h.rig, h.alpha, "Aura")
	end
end

-- Olhar de quem está parado: segue com os olhos um jogador que passa perto (se for curioso)
-- ou olha devagar à volta, cada um ao seu ritmo.
local function idleLook(h: Hunter, now: number)
	local c = h.traits.curiosity
	local closest: Vector3? = nil
	local best = 8 + 14 * c
	for _, player in Players:GetPlayers() do
		local root = Stats.root(player)
		if root then
			local d = flat(root.Position - h.pos).Magnitude
			if d < best then
				closest, best = root.Position, d
			end
		end
	end
	if closest then
		lookAt(h, closest)
	else
		local s = h.traits.seed
		Rig.look(h.rig, math.sin(now * 0.45 + s) * (0.3 + 0.7 * c), math.sin(now * 0.31 + s * 2) * 0.15)
	end
end

-- Patrulha dos animais caçadores: cada um guarda um troço do caminho, vai e vem devagar; em cada
-- ponta pára a vigiar (vira-se de um lado para o outro, o cone varre o caminho) e às vezes fareja
-- o chão (atributo "Farejar": o cliente baixa-lhe a cabeça). A meio, às vezes pára a farejar.
local function patrol(h: Hunter, speed: number, dt: number)
	local now = os.clock()
	local model = h.rig.model
	if not h.patrolA then
		local along = World.routeHomeDir(h.route)
		local a = h.home
		local length = rng:NextNumber(18, 32) * (if rng:NextNumber() < 0.5 then 1 else -1)
		h.patrolA = a
		h.patrolB = clampToRoute(a + along * length)
	end
	if h.state == "pause" or h.state == "sniff" then
		idle(h, dt)
		local t = now - h.stateStart
		if h.state == "pause" then
			-- Vigiar: roda devagar para um lado e para o outro à volta da direção em que chegou.
			turn(h, h.scanBase + math.sin(t * 0.8) * 1.1, dt, 1.5)
			idleLook(h, now)
		end
		if now >= h.stateUntil then
			model:SetAttribute("Farejar", false)
			setState(h, "wander")
		end
		return
	end
	if h.state ~= "wander" then
		setState(h, "wander")
	end
	local goal = (if h.patrolToB then h.patrolB else h.patrolA) :: Vector3
	lookAt(h, nil)
	-- A meio do caminho, de vez em quando, pára a farejar o chão.
	if rng:NextNumber() < dt * 0.08 then
		setState(h, "sniff", rng:NextNumber(1.5, 3))
		model:SetAttribute("Farejar", true)
		return
	end
	if walk(h, goal, speed * 0.7, dt) < 1.5 then
		h.patrolToB = not h.patrolToB
		h.scanBase = h.yaw
		setState(h, "pause", rng:NextNumber(3, 5.5) * h.traits.pause)
		model:SetAttribute("Farejar", rng:NextNumber() < 0.5)
	end
end

-- Passeio com pausas: anda até um ponto, espera um pouco (a olhar à volta) e escolhe outro.
local function wander(h: Hunter, speed: number, dt: number)
	if (cfg :: any)[h.kind].Animal then
		patrol(h, speed, dt)
		return
	end
	if h.state == "pause" then
		idle(h, dt)
		idleLook(h, os.clock())
		if os.clock() >= h.stateUntil then
			h.goal = randomRoutePoint()
			setState(h, "wander")
		end
		return
	end
	if h.state ~= "wander" then
		setState(h, "wander")
	end
	if not h.goal then
		h.goal = randomRoutePoint()
	end
	lookAt(h, nil)
	if walk(h, h.goal :: Vector3, speed, dt) < 1 then
		h.goal = nil
		local pause = rng:NextNumber(cfg.WanderPause[1], cfg.WanderPause[2]) * h.traits.pause
		setState(h, "pause", pause)
	end
end

-- Jogador com carga em cima de uma pedra: os ETs aproximam-se, olham para cima durante um
-- tempo (paciência de cada um) e depois desistem e voltam à rotina. Devolve true se tratou.
local function puzzled(h: Hunter, targets: { Target }, walkSpeed: number, now: number, dt: number): boolean
	local up: Target? = nil
	for _, t in targets do
		local d = flat(t.root.Position - h.pos).Magnitude
		if elevated(t) and now >= (h.ignore[t.player] or 0) and d < t.tier.Detect * h.traits.detect then
			up = t
			break
		end
	end
	if not up then
		if h.state == "puzzled" then
			setState(h, "wander")
		end
		return false
	end
	if h.state ~= "puzzled" then
		setState(h, "puzzled", h.traits.patience)
		showAlert(h)
	end
	local to = flat(up.root.Position - h.pos)
	if to.Magnitude > 7 then
		walk(h, up.root.Position - to.Unit * 6, walkSpeed, dt)
	else
		idle(h, dt)
		turn(h, yawOf(to), dt)
	end
	lookAt(h, up.root.Position)
	if now >= h.stateUntil then
		h.ignore[up.player] = now + 12
		setState(h, "wander")
	end
	return true
end

-- Definida mais abaixo (precisa dos modelos importados).
local animateImported: (h: Hunter, now: number) -> ()

local function place(h: Hunter, bob: number)
	-- Quem não sabe saltar (Config.Hunters[kind].CanJump = false) pára na beira das fendas: se o
	-- movimento deste frame o levava para cima de uma, volta ao último sítio seguro.
	-- Quem salta faz um salto a sério: ao chegar à beira, lança-se num só arco até ao outro lado
	-- (não pára nem muda de direção no ar).
	local canJump = (cfg :: any)[h.kind].CanJump ~= false
	local now = os.clock()
	local arc = 0
	if h.jump then
		local j = h.jump
		local t = (now - j.t0) / j.dur
		if t >= 1 then
			h.pos = j.to
			h.lastSafe = j.to
			h.jump = nil
		else
			h.pos = j.from:Lerp(j.to, t)
			h.yaw = j.yaw
			arc = 4 * j.height * t * (1 - t)
		end
	elseif World.inGap(h.route, h.pos, 1.2) and not World.inGap(h.route, h.lastSafe, 1.2) then
		local landing = if canJump then World.gapLanding(h.route, h.pos, h.lastSafe, 1.2) else nil
		if landing then
			local dist = (landing - h.lastSafe).Magnitude
			local dir = flat(landing - h.lastSafe)
			h.jump = {
				from = h.lastSafe,
				to = landing,
				t0 = now,
				dur = 0.35 + dist / 22,
				height = 1.5 + dist * 0.22,
				yaw = if dir.Magnitude > 0.01 then math.atan2(-dir.X, -dir.Z) else h.yaw,
			}
			h.pos = h.lastSafe
		else
			h.pos = h.lastSafe
			h.speed = 0
			-- A passear: escolhe outro destino (o que tinha ficava do outro lado da fenda).
			if h.state == "wander" then
				h.goal = nil
				setState(h, "pause", 0.5)
			end
		end
	else
		h.lastSafe = h.pos
	end
	local frame = Rig.bodyFrame(h.gait, h.pos, h.yaw, h.phase, if h.jump then 0 else h.amount, bob)
	-- Barreiras baixas: o ET passa-as num pulinho; as fendas já foram tratadas acima.
	local hop = World.routeHop(h.route, h.pos, true) + arc
	Rig.place(h.rig, (frame + Vector3.new(0, hop, 0)) * CFrame.Angles(0, 0, h.extraRoll))
	if h.importJoints then
		animateImported(h, now)
	end
end

-- Comportamentos ------------------------------------------------------------------------------

local function updateMantis(h: Hunter, targets: { Target }, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	local target, dist = nearest(h, targets, 45)
	h.extraRoll *= math.max(0, 1 - dt * 3) -- o balanço só fica na espera

	local patrolling = c.Patrol == true
		and (h.state == "wait" or h.state == "wander" or h.state == "pause" or h.state == "sniff")
	if patrolling then
		-- Patrol (Config): em vez de esperar parada no esconderijo, anda pelo caminho, pára a
		-- vigiar e fareja, como os outros; se o jogador se aproximar, persegue ou prepara o bote.
		patrol(h, c.WalkSpeed, dt)
		fade(h, 0, dt, 3)
		if target and dist <= c.AmbushRange and target.tier.Specials then
			h.rig.model:SetAttribute("Farejar", false)
			claim(h, target)
			h.tierSpeed = target.tier.Speed
			h.dir = flat(target.root.Position - h.pos).Unit
			setState(h, "windup", c.WindUp)
		elseif target and dist <= c.StalkRange then
			h.rig.model:SetAttribute("Farejar", false)
			claim(h, target)
			setState(h, "stalk")
			h.nextSpecial = now + 1.5
		end
	elseif h.state == "wait" then
		idle(h, dt)
		turn(h, h.homeYaw, dt, 2)
		fade(h, c.Camouflage, dt, 1.5)
		if target then
			lookAt(h, target.root.Position)
		else
			idleLook(h, now)
		end
		-- Balança-se para os lados, como os louva-a-deus reais a imitar folhas ao vento.
		h.extraRoll = math.sin(now * 1.3 + h.traits.seed) * 0.06
		if target and dist <= c.AmbushRange and target.tier.Specials then
			-- Aviso: a direção do bote fica fixa agora; quem desviar escapa.
			claim(h, target)
			h.tierSpeed = target.tier.Speed
			h.dir = flat(target.root.Position - h.pos).Unit
			setState(h, "windup", c.WindUp)
		elseif target and dist <= c.StalkRange then
			-- Sai do esconderijo e persegue a andar (em qualquer nível de perigo).
			claim(h, target)
			setState(h, "stalk")
			h.nextSpecial = now + 1.5
		end
	elseif h.state == "stalk" then
		fade(h, 0, dt, 3)
		if not target or dist > c.StalkRange * 1.8 then
			claim(h, nil)
			setState(h, "return")
		else
			claim(h, target)
			chase(h, target, (c.ChaseSpeed + Aliens.rarityBonus(target.rarity)) * target.tier.Speed, dt)
			lookAt(h, target.root.Position)
			if tryCatch(h, targets, c.CatchRange, "A Mantis") then
				setState(h, "rest", c.RestTime)
			elseif target.tier.Specials and dist <= c.AmbushRange and now >= h.nextSpecial then
				h.tierSpeed = target.tier.Speed
				h.dir = flat(target.root.Position - h.pos).Unit
				h.nextSpecial = now + c.WindUp + c.LungeTime + c.RestTime
				setState(h, "windup", c.WindUp)
			end
		end
	elseif h.state == "windup" then
		idle(h, dt)
		fade(h, 0, dt, 4)
		turn(h, yawOf(h.dir :: Vector3), dt, 10)
		if now >= h.stateUntil then
			setState(h, "lunge", c.LungeTime)
		end
	elseif h.state == "lunge" then
		fade(h, 0, dt, 20)
		local dir = h.dir :: Vector3
		local speed = c.LungeSpeed * h.tierSpeed
		turn(h, yawOf(dir), dt, 20)
		h.pos = clampToRoute(h.pos + dir * speed * dt)
		h.phase += speed * dt * h.gait.StepRate * 0.5
		h.speed = speed
		h.amount = 1.2
		if tryCatch(h, targets, c.CatchRange, "A Mantis") or now >= h.stateUntil then
			claim(h, nil)
			setState(h, "rest", c.RestTime)
		end
	elseif h.state == "rest" then
		idle(h, dt)
		fade(h, 0, dt, 2)
		lookAt(h, if target then target.root.Position else nil)
		if now >= h.stateUntil then
			setState(h, "return")
		end
	else -- "return": volta ao esconderijo
		fade(h, 0, dt, 2)
		if walk(h, h.home, c.WalkSpeed, dt) < 0.5 then
			setState(h, "wait")
		end
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 1), now)
	if h.state == "windup" then
		-- Ergue-se para trás e abre os braços raptoriais.
		local t = math.clamp((now - h.stateStart) / c.WindUp, 0, 1)
		Rig.lean(h.rig, -0.25 * t)
		for _, side in { "Left", "Right" } do
			Rig.set(h.rig, side .. "UpperArm", CFrame.Angles(0.7 + 1.5 * t, 0, 0))
			Rig.set(h.rig, side .. "Forearm", CFrame.Angles(2.2 - 1.2 * t, 0, 0))
		end
		Rig.look(h.rig, 0, 0.3 * t)
	elseif h.state == "lunge" then
		-- Bote: tronco para a frente e braços raptoriais esticados.
		Rig.lean(h.rig, 0.45)
		for _, side in { "Left", "Right" } do
			Rig.set(h.rig, side .. "UpperArm", CFrame.Angles(1.6, 0, 0))
			Rig.set(h.rig, side .. "Forearm", CFrame.Angles(0.25, 0, 0))
		end
	elseif h.state == "wait" then
		-- À espreita: corpo ligeiramente inclinado e um tremor nos braços dobrados.
		Rig.lean(h.rig, 0.12)
		local twitch = math.sin(now * 9) * 0.03
		for _, side in { "Left", "Right" } do
			Rig.set(h.rig, side .. "Forearm", CFrame.Angles(h.gait.ElbowRest + twitch, 0, 0))
		end
	end
	for _, side in { "Left", "Right" } do
		Rig.set(
			h.rig,
			side .. "Antenna",
			CFrame.Angles(math.sin(now * 2.2 + #side) * 0.2, 0, math.sin(now * 1.7 + #side) * 0.15)
		)
	end
	place(h, bob)
end

-- Ponto onde o Grey reaparece: à frente do jogador AO LONGO da rota (para onde ele corre), com um
-- pequeno desvio para o lado, e nunca a menos de MinAppear studs dele (para dar tempo de reagir).
local function teleportPoint(t: Target, ahead: number, minDist: number): Vector3
	local pos = t.root.Position
	local axis = World.routeHomeDir(active)
	local velocity = flat(t.root.AssemblyLinearVelocity)
	-- Quem está parado ou corre de lado: aparece do lado da estação.
	local along = velocity:Dot(axis)
	local dir = if along < -2 then -axis else axis
	local side = Vector3.new(axis.Z, 0, -axis.X) * rng:NextNumber(-4, 4)
	for _, sign in { 1, -1 } do
		for extra = 0, 16, 8 do
			local spot = clampToRoute(pos + dir * sign * (ahead + extra) + side)
			if flat(spot - pos).Magnitude >= minDist then
				return spot
			end
		end
	end
	return clampToRoute(pos + dir * (ahead + 16))
end

local function updateGrey(h: Hunter, targets: { Target }, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	local target, dist = nearest(h, targets, c.DetectRange)
	local reaching = false

	if h.state == "teleport" then
		-- Some (0,3 s), reaparece à frente do jogador e "materializa" devagar.
		idle(h, dt)
		h.speed = 0
		local t = now - h.stateStart
		if t < 0.3 then
			fade(h, 1, dt, 4)
		elseif h.goal then
			-- O ponto é recalculado agora (o jogador continuou a correr), sempre longe dele.
			h.pos = if target then teleportPoint(target, c.TeleportAhead, c.MinAppear) else h.goal :: Vector3
			h.goal = nil
			if target then
				h.yaw = yawOf(flat(target.root.Position - h.pos))
			end
			h.alpha = 1
			h.noCatchUntil = now + c.WindUp
		else
			fade(h, 0, dt, 1 / c.WindUp)
			if t > 0.3 + c.WindUp then
				setState(h, "chase")
				h.nextSpecial = now + c.TeleportEvery
			end
		end
	elseif target and not (h.state == "rest" and now < h.stateUntil) then
		if h.state ~= "chase" then
			setState(h, "chase")
			h.nextSpecial = now + 2
		end
		claim(h, target)
		fade(h, 0, dt, 4)
		chase(h, target, (c.ChaseSpeed + Aliens.rarityBonus(target.rarity)) * target.tier.Speed, dt)
		lookAt(h, target.root.Position)
		reaching = dist < 12
		if tryCatch(h, targets, c.CatchRange, "O Grey") then
			setState(h, "rest", 3)
		elseif target.tier.Specials and now >= h.nextSpecial and dist > 8 then
			h.goal = teleportPoint(target, c.TeleportAhead, c.MinAppear)
			setState(h, "teleport")
		end
	elseif h.state == "rest" and now < h.stateUntil then
		idle(h, dt)
	else
		claim(h, nil)
		fade(h, 0, dt, 4)
		if not puzzled(h, targets, c.WalkSpeed, now, dt) then
			wander(h, c.WalkSpeed, dt)
		end
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 1), now)
	if reaching then
		-- Estende a mão (telepatia) para quem está a fugir.
		Rig.set(h.rig, "RightUpperArm", CFrame.Angles(1.35, 0, -0.2))
		Rig.set(h.rig, "RightForearm", CFrame.Angles(0.15, 0, 0))
	end
	place(h, bob)
end

local function updateReptiliano(h: Hunter, targets: { Target }, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	local target, dist = nearest(h, targets, c.DetectRange)

	if h.state == "crouch" then
		-- Aviso: pára e agacha-se; a direção da investida já está decidida.
		idle(h, dt)
		turn(h, yawOf(h.dir :: Vector3), dt, 10)
		if now >= h.stateUntil then
			setState(h, "dash", c.DashTime)
		end
	elseif h.state == "dash" and now < h.stateUntil then
		local dir = h.dir :: Vector3
		local speed = c.DashSpeed * h.tierSpeed
		turn(h, yawOf(dir), dt, 10)
		h.pos = clampToRoute(h.pos + dir * speed * dt)
		h.phase += speed * dt * h.gait.StepRate
		h.speed = speed
		h.amount = 1.35
		if tryCatch(h, targets, c.CatchRange, "O Reptiliano") then
			setState(h, "rest", 3)
		end
	elseif target and not (h.state == "rest" and now < h.stateUntil) then
		if h.state ~= "chase" then
			setState(h, "chase")
			h.nextSpecial = now + 2.5
		end
		claim(h, target)
		chase(h, target, (c.ChaseSpeed + Aliens.rarityBonus(target.rarity)) * target.tier.Speed, dt)
		lookAt(h, target.root.Position)
		if tryCatch(h, targets, c.CatchRange, "O Reptiliano") then
			setState(h, "rest", 3)
		elseif target.tier.Specials and now >= h.nextSpecial and dist < 25 then
			h.dir = flat(target.root.Position - h.pos).Unit
			h.tierSpeed = target.tier.Speed
			h.nextSpecial = now + c.DashEvery
			setState(h, "crouch", c.WindUp)
		end
	elseif h.state == "rest" and now < h.stateUntil then
		idle(h, dt)
		lookAt(h, if target then target.root.Position else nil)
	else
		claim(h, nil)
		if not puzzled(h, targets, c.WalkSpeed, now, dt) then
			wander(h, c.WalkSpeed, dt)
		end
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 1.2), now)
	if h.state == "crouch" then
		local t = math.clamp((now - h.stateStart) / c.WindUp, 0, 1)
		Rig.lean(h.rig, 0.55 * t)
		for _, side in { "Left", "Right" } do
			Rig.set(h.rig, side .. "Thigh", CFrame.Angles(0.5 * t, 0, 0))
			Rig.set(h.rig, side .. "Shin", CFrame.Angles(-0.9 * t, 0, 0))
			Rig.set(h.rig, side .. "UpperArm", CFrame.Angles(0.6 * t, 0, 0))
		end
		bob -= 0.5 * t
	elseif h.state == "dash" and now < h.stateUntil then
		Rig.lean(h.rig, 0.4)
	elseif h.state == "chase" then
		Rig.lean(h.rig, 0.18)
	end
	place(h, bob)
end

-- Onda de choque da pancada do Yeti: anel de neve que se alarga no chão e poeira de neve.
local function slamWave(at: Vector3, radius: number)
	local ring = Instance.new("Part")
	ring.Name = "OndaDoYeti"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Snow
	ring.Color = Color3.fromRGB(235, 245, 255)
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.CFrame = CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	local snow = Instance.new("ParticleEmitter")
	snow.Color = ColorSequence.new(Color3.fromRGB(240, 248, 255))
	snow.Size = NumberSequence.new(0.8, 1.6)
	snow.Transparency = NumberSequence.new(0.2, 1)
	snow.Lifetime = NumberRange.new(0.6, 1.2)
	snow.Speed = NumberRange.new(12, 20)
	snow.SpreadAngle = Vector2.new(80, 80)
	snow.Rate = 0
	snow.Parent = ring
	ring.Parent = workspace
	snow:Emit(35)
	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.4, radius * 2, radius * 2),
		Transparency = 1,
	}):Play()
	task.delay(1.5, function()
		ring:Destroy()
	end)
end

local function updateYeti(h: Hunter, targets: { Target }, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	local target, dist = nearest(h, targets, c.DetectRange)

	if h.state == "windup" then
		-- Aviso: pára, vira-se para o jogador e ergue os dois braços.
		idle(h, dt)
		if target then
			turn(h, yawOf(flat(target.root.Position - h.pos)), dt, 6)
			lookAt(h, target.root.Position)
		end
		if now >= h.stateUntil then
			setState(h, "slam", 0.35)
			slamWave(h.pos, c.SlamRange)
			Carry.sound(h.rig.root, "Knock")
			for _, t in targets do
				if flat(t.root.Position - h.pos).Magnitude <= c.SlamRange and not elevated(t) then
					local ok, result = pcall(Aliens.capture, t.player, "O Yeti")
					if not ok then
						warn(`[Hunters] erro na pancada do Yeti: {result}`)
					end
				end
			end
		end
	elseif h.state == "slam" then
		idle(h, dt)
		if now >= h.stateUntil then
			claim(h, nil)
			setState(h, "rest", 2)
		end
	elseif target and not (h.state == "rest" and now < h.stateUntil) then
		if h.state ~= "chase" then
			setState(h, "chase")
			h.nextSpecial = now + 1.5
		end
		claim(h, target)
		chase(h, target, (c.ChaseSpeed + Aliens.rarityBonus(target.rarity)) * target.tier.Speed, dt)
		lookAt(h, target.root.Position)
		if dist <= c.SlamDistance and now >= h.nextSpecial then
			h.nextSpecial = now + c.SlamEvery
			setState(h, "windup", c.WindUp / math.max(0.6, target.tier.Speed))
		elseif tryCatch(h, targets, c.CatchRange, "O Yeti") then
			setState(h, "rest", 3)
		end
	elseif h.state == "rest" and now < h.stateUntil then
		idle(h, dt)
		lookAt(h, if target then target.root.Position else nil)
	else
		claim(h, nil)
		if not puzzled(h, targets, c.WalkSpeed, now, dt) then
			wander(h, c.WalkSpeed, dt)
		end
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 1.1), now)
	if h.state == "windup" then
		local t = math.clamp((now - h.stateStart) / math.max(h.stateUntil - h.stateStart, 0.1), 0, 1)
		Rig.lean(h.rig, -0.15 * t)
		for _, side in { "Left", "Right" } do
			Rig.set(h.rig, side .. "UpperArm", CFrame.Angles(2.7 * t, 0, 0))
			Rig.set(h.rig, side .. "Forearm", CFrame.Angles(0.4 * t, 0, 0))
		end
		bob += 0.3 * t
	elseif h.state == "slam" then
		Rig.lean(h.rig, 0.45)
		for _, side in { "Left", "Right" } do
			Rig.set(h.rig, side .. "UpperArm", CFrame.Angles(0.9, 0, 0))
			Rig.set(h.rig, side .. "Thigh", CFrame.Angles(0.5, 0, 0))
			Rig.set(h.rig, side .. "Shin", CFrame.Angles(-0.8, 0, 0))
		end
		bob -= 0.7
	elseif h.state == "chase" then
		Rig.lean(h.rig, 0.12)
	end
	place(h, bob)
end

-- Pé-Grande: persegue a passos largos; de vez em quando pára, ruge (aviso) e investe a correr
-- numa direção fixa. Depois da investida fica uns segundos a recuperar o fôlego.
local function updatePeGrande(h: Hunter, targets: { Target }, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	local target, dist = nearest(h, targets, c.DetectRange)

	if h.state == "roar" then
		idle(h, dt)
		turn(h, yawOf(h.dir :: Vector3), dt, 8)
		if now >= h.stateUntil then
			setState(h, "charge", c.ChargeTime)
		end
	elseif h.state == "charge" and now < h.stateUntil then
		local dir = h.dir :: Vector3
		local speed = c.ChargeSpeed * h.tierSpeed
		turn(h, yawOf(dir), dt, 8)
		h.pos = clampToRoute(h.pos + dir * speed * dt)
		h.phase += speed * dt * h.gait.StepRate
		h.speed = speed
		h.amount = 1.3
		if tryCatch(h, targets, c.CatchRange, "O Pé-Grande") then
			setState(h, "rest", 3)
		end
	elseif h.state == "charge" then
		setState(h, "rest", c.RestTime)
	elseif target and not (h.state == "rest" and now < h.stateUntil) then
		if h.state ~= "chase" then
			setState(h, "chase")
			h.nextSpecial = now + 2.5
		end
		claim(h, target)
		chase(h, target, (c.ChaseSpeed + Aliens.rarityBonus(target.rarity)) * target.tier.Speed, dt)
		lookAt(h, target.root.Position)
		if tryCatch(h, targets, c.CatchRange, "O Pé-Grande") then
			setState(h, "rest", 3)
		elseif now >= h.nextSpecial and dist < 28 then
			h.dir = flat(target.root.Position - h.pos).Unit
			h.tierSpeed = target.tier.Speed
			h.nextSpecial = now + c.ChargeEvery
			setState(h, "roar", c.RoarTime)
			Carry.sound(h.rig.root, "Knock")
		end
	elseif h.state == "rest" and now < h.stateUntil then
		idle(h, dt)
		lookAt(h, if target then target.root.Position else nil)
	else
		claim(h, nil)
		if not puzzled(h, targets, c.WalkSpeed, now, dt) then
			wander(h, c.WalkSpeed, dt)
		end
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 1.2), now)
	if h.state == "roar" then
		-- Ergue-se e abre os braços, cabeça para trás.
		local t = math.clamp((now - h.stateStart) / c.RoarTime, 0, 1)
		Rig.lean(h.rig, -0.2 * t)
		Rig.set(h.rig, "LeftUpperArm", CFrame.Angles(1.2 * t, 0, -0.9 * t))
		Rig.set(h.rig, "RightUpperArm", CFrame.Angles(1.2 * t, 0, 0.9 * t))
		Rig.set(h.rig, "Neck", CFrame.Angles(-0.4 * t, 0, 0))
		bob += 0.3 * t
	elseif h.state == "charge" then
		Rig.lean(h.rig, 0.5)
	elseif h.state == "rest" and now < h.stateUntil then
		-- Cansado: curvado, braços pendurados.
		Rig.lean(h.rig, 0.35)
	else
		Rig.lean(h.rig, 0.2) -- anda sempre um pouco curvado
	end
	place(h, bob)
end

-- Dama-da-Geada: desliza devagar a flutuar; quando um jogador está ao alcance, ergue as mãos
-- (aviso) e lança uma rajada de gelo que o congela uns segundos. Depois vem apanhá-lo.
-- Sopro gelado (quem congela, ex.: o Dark Unicorn): da boca do animal sai névoa de gelo e um
-- feixe azul até ao jogador durante a preparação, para se ver de onde vem. Dura "duration" s.
local function iceBreath(h: Hunter, target: Target, duration: number)
	local animal = h.rig.model:FindFirstChild("Animal")
	local source: BasePart = if animal
			and animal:IsA("Model")
			and animal.PrimaryPart
		then animal.PrimaryPart
		else h.rig.root
	local shape: Model = if animal and animal:IsA("Model") then animal else h.rig.model
	local box, size = shape:GetBoundingBox()
	local front = h.rig.root.CFrame.LookVector
	local mouthPos = box.Position + front * size.Z * 0.45 + Vector3.new(0, size.Y * 0.2, 0)
	local mouth = Instance.new("Attachment")
	mouth.Name = "BocaSopro"
	mouth.Parent = source
	mouth.WorldCFrame = CFrame.lookAt(mouthPos, target.root.Position)
	local hit = Instance.new("Attachment")
	hit.Name = "AlvoSopro"
	hit.Parent = target.root

	local ice = ColorSequence.new(Color3.fromRGB(200, 240, 255), Color3.fromRGB(110, 190, 255))
	local beam = Instance.new("Beam")
	beam.Attachment0 = mouth
	beam.Attachment1 = hit
	beam.Color = ice
	beam.LightEmission = 0.8
	beam.FaceCamera = true
	beam.Segments = 12
	beam.Width0 = 0.6
	beam.Width1 = 2.5
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0.85),
	})
	beam.Parent = source
	local mist = Instance.new("ParticleEmitter")
	mist.Color = ice
	mist.LightEmission = 0.6
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.5) })
	mist.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	mist.Lifetime = NumberRange.new(0.5, 0.9)
	mist.Speed = NumberRange.new(18, 26)
	mist.SpreadAngle = Vector2.new(12, 12)
	mist.EmissionDirection = Enum.NormalId.Front
	mist.Rate = 60
	mist.Parent = mouth
	-- O feixe "acende" aos poucos (aviso) e fica forte no fim, quando congela.
	local start = os.clock()
	task.spawn(function()
		while os.clock() - start < duration and beam.Parent and target.root.Parent do
			local k = math.clamp((os.clock() - start) / duration, 0, 1)
			beam.Width1 = 1 + 2.5 * k
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.6 - 0.35 * k),
				NumberSequenceKeypoint.new(1, 0.95 - 0.25 * k),
			})
			mouth.WorldCFrame = CFrame.lookAt(mouth.WorldPosition, target.root.Position)
			task.wait()
		end
		mist.Enabled = false
		beam:Destroy()
		hit:Destroy()
		task.delay(1, function()
			mouth:Destroy()
		end)
	end)
end

local function updateDamaGeada(h: Hunter, targets: { Target }, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	local target, dist = nearest(h, targets, c.DetectRange)

	if h.state == "cast" then
		idle(h, dt)
		if target then
			turn(h, yawOf(flat(target.root.Position - h.pos)), dt, 6)
			lookAt(h, target.root.Position)
		end
		if now >= h.stateUntil then
			setState(h, "chase")
			if target and dist <= c.FreezeRange * 1.2 then
				slamWave(target.root.Position - Vector3.new(0, 2.5, 0), 4)
				pcall(
					Aliens.freeze,
					target.player,
					`{c.Label or "A Dama-da-Geada"} congelou-o! Aguente uns segundos...`,
					c.FreezeTime
				)
			end
		end
	elseif target and not (h.state == "rest" and now < h.stateUntil) then
		if h.state ~= "chase" then
			setState(h, "chase")
			h.nextSpecial = now + 2
		end
		claim(h, target)
		chase(h, target, (c.ChaseSpeed + Aliens.rarityBonus(target.rarity)) * target.tier.Speed, dt)
		lookAt(h, target.root.Position)
		if tryCatch(h, targets, c.CatchRange, c.Label or "A Dama-da-Geada") then
			setState(h, "rest", 3)
		elseif now >= h.nextSpecial and dist <= c.FreezeRange and target.root.Parent then
			h.nextSpecial = now + c.FreezeEvery
			setState(h, "cast", c.WindUp)
			if c.Animal then
				iceBreath(h, target, c.WindUp + 0.4)
			end
		end
	elseif h.state == "rest" and now < h.stateUntil then
		idle(h, dt)
	else
		claim(h, nil)
		if not puzzled(h, targets, c.WalkSpeed, now, dt) then
			wander(h, c.WalkSpeed, dt)
		end
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 0.6), now)
	if h.state == "cast" then
		local t = math.clamp((now - h.stateStart) / c.WindUp, 0, 1)
		Rig.set(h.rig, "LeftUpperArm", CFrame.Angles(1.6 * t, 0, -0.4 * t))
		Rig.set(h.rig, "RightUpperArm", CFrame.Angles(1.6 * t, 0, 0.4 * t))
		Rig.set(h.rig, "LeftForearm", CFrame.Angles(0.3 * t, 0, 0))
		Rig.set(h.rig, "RightForearm", CFrame.Angles(0.3 * t, 0, 0))
	end
	-- Flutua acima do chão, a subir e descer devagar.
	place(h, bob + c.Hover + math.sin(now * 1.5 + h.traits.seed) * 0.25)
end

local lastTip: { [Player]: number } = {}

local function updateNordico(h: Hunter, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	local center = h.pos + Vector3.new(0, 2, 0)
	Aliens.safeSpots[h] = center

	-- Quem está a ser perseguido (e ainda não tem outro Nórdico a protegê-lo) e quem está perto.
	local guarded: { [Player]: boolean } = {}
	for _, other in hunters do
		if other ~= h and other.protecting then
			guarded[other.protecting] = true
		end
	end
	local chasedPlayer: Player? = nil
	local chasedDist = c.ProtectRange
	local watched: BasePart? = nil
	local watchedPlayer: Player? = nil
	local watchedDist = c.WatchRange
	for _, player in Players:GetPlayers() do
		local root = Stats.root(player)
		local data = Stats.data(player)
		if root and data then
			local d = flat(root.Position - h.pos).Magnitude
			if (claims[player] or 0) > 0 and not guarded[player] and d < chasedDist then
				chasedDist, chasedPlayer = d, player
			end
			if d < watchedDist and now >= (h.ignore[player] or 0) then
				watched, watchedDist, watchedPlayer = root, d, player
			end
			-- Telepatia: uma dica para quem se aproxima.
			if d <= c.TipRange and now - (lastTip[player] or -math.huge) > c.TipCooldown then
				lastTip[player] = now
				local tip = c.Tips[rng:NextInteger(1, #c.Tips)]
				Stats.notify(player, `O Nórdico fala na sua mente: "{tip}"`, Color3.fromRGB(170, 225, 255))
			end
			if d <= c.AuraRadius and #data.Cargo > 0 and now - (lastAuraNotice[player] or 0) > 20 then
				lastAuraNotice[player] = now
				Stats.notify(
					player,
					"Está dentro da aura do Nórdico: aqui os ETs não pegam a carga.",
					Color3.fromRGB(170, 225, 255)
				)
			end
		end
	end

	-- Proteção: só um Nórdico por jogador, durante ProtectTime, e depois descansa (ProtectCooldown).
	if h.protecting and (now >= h.protectUntil or (claims[h.protecting] or 0) == 0) then
		h.protecting = nil
		h.protectCooldown = now + c.ProtectCooldown
	end
	if not h.protecting and chasedPlayer and now >= h.protectCooldown then
		h.protecting = chasedPlayer
		h.protectUntil = now + c.ProtectTime
	end
	local protectRoot = if h.protecting then Stats.root(h.protecting) else nil

	if protectRoot then
		-- Protetor: vai até quem está a ser perseguido, para o cobrir com a aura.
		h.state = "protect"
		local d = flat(protectRoot.Position - h.pos).Magnitude
		walk(h, protectRoot.Position, if d > 4 then c.ProtectSpeed else 0, dt)
		lookAt(h, protectRoot.Position)
	elseif watched and watchedPlayer then
		-- Observa de longe durante um tempo (paciência) e depois segue o seu caminho.
		if h.state ~= "watch" then
			setState(h, "watch", h.traits.patience * 1.5)
		end
		local away = flat(h.pos - watched.Position)
		if watchedDist < c.WatchDistance - 3 and away.Magnitude > 0.1 then
			walk(h, clampToRoute(watched.Position + away.Unit * c.WatchDistance), c.WalkSpeed, dt)
		else
			idle(h, dt)
			turn(h, yawOf(flat(watched.Position - h.pos)), dt, 1.5)
		end
		lookAt(h, watched.Position)
		if now >= h.stateUntil then
			h.ignore[watchedPlayer] = now + 20
			setState(h, "wander")
		end
	else
		wander(h, c.WalkSpeed, dt)
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 1), now)
	if h.amount < 0.2 then
		-- Parado e sereno: mãos juntas à frente do corpo.
		for _, side in { "Left", "Right" } do
			Rig.set(h.rig, side .. "UpperArm", CFrame.Angles(0.35, 0, if side == "Left" then -0.25 else 0.25))
			Rig.set(h.rig, side .. "Forearm", CFrame.Angles(0.9, 0, 0))
		end
	end
	place(h, bob)
end

-- Planeta 2 ------------------------------------------------------------------------------------

-- O jogador está virado para este ET (e perto)? É assim que os Tall Whites "sentem o olhar".
local function isWatched(t: Target, h: Hunter, angle: number, range: number): boolean
	local toHunter = flat(h.pos - t.root.Position)
	local d = toHunter.Magnitude
	if d > range or d < 0.1 then
		return false
	end
	local look = flat(t.root.CFrame.LookVector)
	if look.Magnitude < 0.01 then
		return false
	end
	return look.Unit:Dot(toHunter.Unit) >= math.cos(math.rad(angle))
end

local function updateTallWhite(h: Hunter, targets: { Target }, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	local target, _dist = nearest(h, targets, c.DetectRange)
	local frozen = false

	if target then
		claim(h, target)
		-- Cada um tem o seu tempo de reação: alguns ainda dão um passo depois de serem vistos.
		local seen = isWatched(target, h, c.WatchedAngle, c.WatchedRange)
		if seen then
			h.watchedSince = h.watchedSince or now
		else
			h.watchedSince = nil
		end
		if seen and now - (h.watchedSince :: number) >= h.traits.reaction then
			-- Está a ser observado: pára de repente e finge que não é nada.
			frozen = true
			h.state = "frozen"
			h.speed = 0
			idle(h, dt)
			lookAt(h, target.root.Position)
		else
			-- Não está a ser visto: aproxima-se pelas costas, em silêncio.
			h.state = "stalk"
			local speed = c.StalkSpeed * target.tier.Speed * (if target.tier.Specials then 1.2 else 1)
			-- Uns vêm a direito, outros dão a volta por um lado (o desvio diminui ao chegar perto).
			local to = flat(target.root.Position - h.pos)
			local sideDir = if to.Magnitude > 0.1 then Vector3.new(-to.Unit.Z, 0, to.Unit.X) else Vector3.zero
			local goal = target.root.Position + sideDir * h.traits.flank * math.min(7, to.Magnitude * 0.4)
			walk(h, clampToRoute(goal), speed + Aliens.rarityBonus(target.rarity), dt)
			lookAt(h, target.root.Position)
			tryCatch(h, targets, c.CatchRange, "Os Tall Whites")
		end
	else
		claim(h, nil)
		if not puzzled(h, targets, c.WalkSpeed, now, dt) then
			local leader = h.leader
			if leader then
				-- A família anda junta: os outros seguem o primeiro, cada um no seu lugar.
				local spot = clampToRoute(leader.pos + h.familyOffset)
				if flat(spot - h.pos).Magnitude > 2.5 then
					walk(h, spot, c.WalkSpeed * 1.2, dt)
					lookAt(h, nil)
				else
					idle(h, dt)
					turn(h, leader.yaw, dt, 1.5)
					idleLook(h, now)
				end
				h.state = "follow"
			else
				wander(h, c.WalkSpeed, dt)
			end
		end
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 1), now)
	if frozen then
		-- Pose "inocente", diferente em cada um: braços caídos, mãos juntas à frente, ou uma
		-- mão levantada como quem cumprimenta. Cabeça um pouco de lado.
		local pose = h.traits.pose
		for _, side in { "Left", "Right" } do
			local s = if side == "Left" then -1 else 1
			if pose == 2 then
				Rig.set(h.rig, side .. "UpperArm", CFrame.Angles(0.35, 0, -s * 0.15))
				Rig.set(h.rig, side .. "Forearm", CFrame.Angles(1.1, 0, -s * 0.3))
			elseif pose == 3 and side == "Right" then
				local wave = math.sin(now * 3 + h.traits.seed) * 0.25
				Rig.set(h.rig, "RightUpperArm", CFrame.Angles(2.4, 0, 0))
				Rig.set(h.rig, "RightForearm", CFrame.Angles(0.5 + wave, 0, 0))
			else
				Rig.set(h.rig, side .. "UpperArm", CFrame.Angles(0, 0, s * 0.05))
				Rig.set(h.rig, side .. "Forearm", CFrame.Angles(0.1, 0, 0))
			end
		end
		Rig.set(h.rig, "Neck", CFrame.Angles(0, 0, math.sin(h.traits.seed) * 0.25))
	elseif h.state == "stalk" then
		-- Curvado para a frente, braços compridos ligeiramente à frente.
		Rig.lean(h.rig, 0.22)
		for _, side in { "Left", "Right" } do
			Rig.set(h.rig, side .. "UpperArm", CFrame.Angles(0.35, 0, 0))
		end
		Rig.set(h.rig, "Neck", CFrame.identity)
	else
		Rig.set(h.rig, "Neck", CFrame.identity)
	end
	place(h, bob)
end

-- Cerco dos Orelhudos: um raio por jogador, que vai fechando (partilhado pelo enxame).
local swarmRadius: { [Player]: { radius: number, stamp: number } } = {}

local function updateOrelhudo(h: Hunter, targets: { Target }, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	-- O enxame não respeita o limite de perseguidores: cercam todos juntos.
	local target: Target? = nil
	local best = c.DetectRange * h.traits.detect
	for _, t in targets do
		local d = flat(t.root.Position - h.pos).Magnitude
		if not elevated(t) and d < best then
			target, best = t, d
		end
	end

	local hopping = false
	if target then
		if h.swarmTarget ~= target.player then
			h.swarmTarget = target.player
			showAlert(h)
		end
		local circle = swarmRadius[target.player]
		if not circle or best > circle.radius + c.EscapeDistance then
			-- Começa (ou recomeça, se o jogador fugiu) um cerco novo.
			circle = { radius = c.CircleRadius, stamp = now }
			swarmRadius[target.player] = circle
		elseif circle.stamp ~= now then
			-- Fecha o cerco (uma vez por frame, seja qual for o Orelhudo).
			local rate = c.CloseRate * target.tier.Speed * (if target.tier.Specials then 1.4 else 1)
			circle.radius = math.max(1.2, circle.radius - rate * dt)
			circle.stamp = now
		end
		-- Cada um fica no seu lugar da roda, a rodar devagar à volta do jogador.
		local count = math.max(1, c.Count)
		-- Cada um roda ao seu ritmo (alguns ao contrário) e os mais nervosos param de vez em
		-- quando a olhar antes de continuar.
		local angle = (h.slot - 1) / count * math.pi * 2 + now * 0.7 * h.traits.orbit
		-- Matilha com papéis: os que antecipam ou cortam correm para a frente do jogador (fecham-lhe
		-- a fuga), os outros apertam por trás e pelos lados.
		local ahead = Vector3.zero
		if h.traits.mood == "Antecipa" or h.traits.mood == "Corta" then
			local vel = flat(target.root.AssemblyLinearVelocity)
			ahead = vel * (if h.traits.mood == "Corta" then 1.1 else 0.6) * h.traits.lead
		end
		local spot = target.root.Position
			+ ahead
			+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * circle.radius
		local hesitate = math.sin(now * 0.9 + h.traits.seed) > 1 - h.traits.nervous * 0.15
		local pace = if hesitate then 0.15 else 1
		-- Arrancadas, cada um ao seu ritmo (como em "chase").
		if not hesitate and (now + h.traits.seed) % h.traits.burst < 1.2 then
			pace = if h.traits.mood == "Arisco" then 1.4 else 1.25
		end
		walk(h, clampToRoute(spot), c.HopSpeed * target.tier.Speed * 1.6 * pace, dt)
		hopping = not hesitate
		lookAt(h, target.root.Position)
		if circle.radius < 2.5 and tryCatch(h, targets, c.CatchRange, "Os Orelhudos") then
			swarmRadius[target.player] = nil
		end
	else
		h.swarmTarget = nil
		if not puzzled(h, targets, c.HopSpeed * 0.5, now, dt) then
			wander(h, c.HopSpeed * 0.5, dt)
		end
		hopping = h.amount > 0.2
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 1), now)
	if hopping then
		-- Saltinhos: o corpo sobe e desce bem mais do que a andar.
		bob = math.abs(math.sin(now * (7 + 3 * h.traits.hop) + h.traits.seed)) * 0.9 * h.traits.hop
	end
	-- Orelhas sempre a mexer, mais depressa quando caçam.
	local speed = if target then 3 else 1
	for _, side in { "Left", "Right" } do
		local s = if side == "Left" then 1 else -1
		Rig.set(
			h.rig,
			side .. "Ear",
			CFrame.Angles(
				math.sin(now * 2.5 * speed + h.traits.seed) * 0.15,
				0,
				s * math.sin(now * 1.7 * speed) * 0.12
			)
		)
	end
	place(h, bob)
end

-- A Professora: fica perto da chegada ao planeta, observa quem chega e ensina.
local lastLesson: { [Player]: number } = {}

local function updateProfessora(h: Hunter, now: number, dt: number)
	local c = (cfg :: any)[h.kind] -- parâmetros do próprio (animais usam o comportamento de um ET)
	local closest: BasePart? = nil
	local best = 26
	for _, player in Players:GetPlayers() do
		local root = Stats.root(player)
		if root then
			local d = flat(root.Position - h.pos).Magnitude
			if d < best then
				closest, best = root, d
			end
			if d <= c.TipRange and now - (lastLesson[player] or -math.huge) > c.TipCooldown then
				lastLesson[player] = now
				local tip = c.Tips[rng:NextInteger(1, #c.Tips)]
				Stats.notify(player, `A Professora diz: "{tip}"`, Color3.fromRGB(200, 230, 255))
			end
		end
	end

	if closest then
		idle(h, dt)
		turn(h, yawOf(flat(closest.Position - h.pos)), dt, 1.2)
		lookAt(h, closest.Position)
		h.state = "teach"
	else
		-- Passeia devagar à volta do seu sítio.
		if h.state ~= "stroll" or not h.goal or flat((h.goal :: Vector3) - h.pos).Magnitude < 1 then
			h.state = "stroll"
			h.goal = clampToRoute(h.home + Vector3.new(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8)))
		end
		walk(h, h.goal :: Vector3, c.WalkSpeed, dt)
		idleLook(h, now)
	end

	local bob = Rig.biped(h.rig, h.gait, h.phase, math.min(h.amount, 1), now)
	if h.amount < 0.2 then
		-- A segurar a placa de cristal à frente, a "ler".
		Rig.set(h.rig, "LeftUpperArm", CFrame.Angles(0.5, 0, -0.15))
		Rig.set(h.rig, "LeftForearm", CFrame.Angles(1.1, 0, 0))
	end
	place(h, bob)
end

-- Arranque ------------------------------------------------------------------------------------

-- Modelos 3D importados (feitos no Tripo3D, Meshy ou Blender e importados no Studio com
-- Model → Import 3D) ficam em ServerStorage > ModelosImportados, com o nome da espécie (ex.:
-- "Yeti"). Se existir, o ET usa esse modelo por fora: o boneco feito por código fica invisível e
-- continua a dar o movimento (andar, virar, balançar); o modelo importado vai soldado a ele.
-- Config.Hunters[kind].Import: Height (altura em studs) e Yaw (graus, se vier virado ao contrário).
type ImportJoints = {
	[string]: { motor: any, c0: CFrame, bone: boolean?, axis: Vector3?, down: CFrame? },
}

-- Esqueletos de ossos (malha com Bones, ex.: modelos estilo Unreal como o "Trog"): nome do osso
-- para cada articulação que animamos (o primeiro nome que existir).
local BONE_NAMES = {
	LeftHip = { "thigh_l", "LeftUpLeg", "LeftUpperLeg", "Thigh_L", "L_Thigh" },
	RightHip = { "thigh_r", "RightUpLeg", "RightUpperLeg", "Thigh_R", "R_Thigh" },
	LeftKnee = { "calf_l", "LeftLeg", "LeftLowerLeg", "Calf_L", "L_Calf" },
	RightKnee = { "calf_r", "RightLeg", "RightLowerLeg", "Calf_R", "R_Calf" },
	LeftShoulder = { "upperarm_l", "LeftArm", "LeftUpperArm", "UpperArm_L", "L_UpperArm" },
	RightShoulder = { "upperarm_r", "RightArm", "RightUpperArm", "UpperArm_R", "R_UpperArm" },
	LeftElbow = { "lowerarm_l", "LeftForeArm", "LeftLowerArm", "LowerArm_L", "L_Forearm" },
	RightElbow = { "lowerarm_r", "RightForeArm", "RightLowerArm", "LowerArm_R", "R_Forearm" },
	Neck = { "neck_01", "Neck", "neck" },
	Waist = { "spine_01", "Spine", "spine" },
}

-- Articulações de um personagem R6 (o modelo importado pode ser um boneco do Roblox, como o
-- Yeti da Creator Store): braços e pernas mexem por estas juntas.
local R6_JOINTS = { "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip", "Neck" }
-- E as de um personagem R15 (a maioria dos monstros modernos da Creator Store), com cotovelos e joelhos.
local R15_JOINTS = {
	"LeftShoulder",
	"RightShoulder",
	"LeftElbow",
	"RightElbow",
	"LeftHip",
	"RightHip",
	"LeftKnee",
	"RightKnee",
	"Neck",
	"Waist",
}

local function dressImported(kind: string, model: Model, rig: Rig.Rig): ImportJoints?
	-- Procura primeiro em ServerStorage > ModelosImportados e, se não estiver lá, em qualquer sítio
	-- do ServerStorage com o nome da espécie.
	local folder = ServerStorage:FindFirstChild("ModelosImportados")
	if ((cfg :: any)[kind].Import or {}).Off then
		return nil -- Import.Off: sempre o boneco feito por código
	end
	if (cfg :: any)[kind].Animal then
		return nil -- animal caçador: o modelo é posto por dressAnimal (senão vinha em dobro)
	end
	local from = ((cfg :: any)[kind].Import or {}).From or kind -- ex.: o Pé-Grande usa o Yeti
	local source = (folder and folder:FindFirstChild(from)) or ServerStorage:FindFirstChild(from, true)
	if not source then
		if (cfg :: any)[kind].Import then
			print(
				`[Hunters] {kind}: sem modelo importado (procurei ServerStorage > ModelosImportados > {from}); a usar o boneco feito por código`
			)
		end
		return nil
	end
	local settings = (cfg :: any)[kind].Import or {}
	local copy = source:Clone() :: Instance
	local visual: Model
	if copy:IsA("Model") then
		visual = copy
	else
		visual = Instance.new("Model")
		copy.Parent = visual
	end
	visual.Name = "ModeloImportado"
	-- Segurança e física: fora scripts e animadores (quem manda é este código). O Humanoid fica
	-- (os CharacterMesh dos bonecos de pacote, como o Yeti, só aparecem com ele), mas desligado:
	-- sem física própria, sem nome nem barra de vida, sem morrer.
	for _, d in visual:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("AnimationController") or d:IsA("Animator") then
			d:Destroy()
		elseif d:IsA("Humanoid") then
			d.EvaluateStateMachine = false
			d.PlatformStand = true
			d.BreakJointsOnDeath = false
			d.RequiresNeck = false
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end

	-- Pintar o modelo (Import.Tint, ex.: o Pé-Grande feito a partir do Yeti): tira as texturas de
	-- cor (o pelo fica com a forma da malha) e põe a cor nova; a cabeça fica um pouco mais escura (Shade).
	local tint: Color3? = settings.Tint
	if tint then
		local shade: Color3 = settings.Shade or tint:Lerp(Color3.new(0, 0, 0), 0.45)
		local function colorFor(name: string): Color3
			if name == "Head" then
				return tint:Lerp(shade, 0.4)
			end
			return tint
		end
		for _, d in visual:GetDescendants() do
			if d:IsA("CharacterMesh") then
				d.BaseTextureId = 0
			elseif d:IsA("BodyColors") then
				d.HeadColor3 = colorFor("Head")
				d.TorsoColor3 = tint
				d.LeftArmColor3 = tint
				d.RightArmColor3 = tint
				d.LeftLegColor3 = tint
				d.RightLegColor3 = tint
			elseif d:IsA("SpecialMesh") then
				d.TextureId = ""
			elseif d:IsA("MeshPart") then
				d.TextureID = ""
				d.Color = colorFor(d.Name)
			elseif d:IsA("BasePart") then
				d.Color = colorFor(d.Name)
			elseif d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
				d:Destroy()
			elseif d:IsA("Decal") and d.Name ~= "face" then
				d.Color3 = tint
			end
		end
	end

	-- Escala para a altura pedida e pousa com os pés no chão, virado para -Z (como o boneco).
	local _, size = visual:GetBoundingBox()
	if size.Y > 0 then
		visual:ScaleTo(visual:GetScale() * (settings.Height or 9) / size.Y)
	end
	local cf, scaled = visual:GetBoundingBox()
	local yaw = math.rad(settings.Yaw or 0)
	local bottom = Vector3.new(cf.Position.X, cf.Position.Y - scaled.Y / 2, cf.Position.Z)
	visual:PivotTo(CFrame.Angles(0, yaw, 0) * (CFrame.new(-bottom) * visual:GetPivot()))

	-- Boneco R6 com os membros só colados ao tronco (soldas, ou juntas com outros nomes)? Então
	-- criam-se as juntas R6 normais (ombros e ancas), para os braços e as pernas mexerem.
	local madeJoints = 0
	do
		local function findPart(key: string): BasePart?
			for _, d in visual:GetDescendants() do
				if d:IsA("BasePart") and (string.gsub(d.Name:lower(), "[%s_]", "")) == key then
					return d
				end
			end
			return nil
		end
		local torsoPart = findPart("torso")
		if torsoPart and not visual:FindFirstChild("Left Shoulder", true) then
			local LIMBS = {
				{ part = "leftarm", joint = "Left Shoulder", side = -1, arm = true },
				{ part = "rightarm", joint = "Right Shoulder", side = 1, arm = true },
				{ part = "leftleg", joint = "Left Hip", side = -1, arm = false },
				{ part = "rightleg", joint = "Right Hip", side = 1, arm = false },
			}
			for _, item in LIMBS do
				local limb = findPart(item.part)
				if limb then
					-- Tira o que prende o membro ao tronco (fica a junta nova no lugar).
					for _, d in visual:GetDescendants() do
						if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
							local a, b = (d :: any).Part0, (d :: any).Part1
							if (a == limb and b == torsoPart) or (a == torsoPart and b == limb) then
								d:Destroy()
							end
						end
					end
					local top = limb.CFrame * Vector3.new(0, limb.Size.Y / 2, 0)
					local point = if item.arm
						then top - torsoPart.CFrame.UpVector * (limb.Size.Y * 0.25)
						else top
					local frame = CFrame.new(point)
						* torsoPart.CFrame.Rotation
						* CFrame.Angles(0, item.side * math.pi / 2, 0)
					local motor = Instance.new("Motor6D")
					motor.Name = item.joint
					motor.Part0 = torsoPart
					motor.Part1 = limb
					motor.C0 = torsoPart.CFrame:ToObjectSpace(frame)
					motor.C1 = limb.CFrame:ToObjectSpace(frame)
					motor.Parent = torsoPart
					madeJoints += 1
				end
			end
		end
	end

	-- Boneco R6 com juntas? Então só o tronco é soldado (braços e pernas ficam nas juntas para
	-- mexerem); senão solda-se tudo ao tronco do boneco (move-se o corpo inteiro).
	local joints: ImportJoints = {}
	local countR6, countR15 = 0, 0
	for _, d in visual:GetDescendants() do
		-- Motor6D (atual) ou Motor (bonecos antigos): os dois têm C0.
		if d:IsA("Motor6D") or d:IsA("Motor") then
			if table.find(R6_JOINTS, d.Name) then
				joints[d.Name] = { motor = d :: any, c0 = (d :: any).C0 }
				countR6 += 1
			elseif table.find(R15_JOINTS, d.Name) then
				joints[d.Name] = { motor = d :: any, c0 = (d :: any).C0 }
				countR15 += 1
			end
		end
	end
	-- Peça que fica soldada ao boneco por código: o Torso (R6) ou o LowerTorso (R15).
	local r6Torso = visual:FindFirstChild("Torso", true)
	local r15Torso = visual:FindFirstChild("LowerTorso", true)
	local torso: Instance? = nil
	local rigKind = "peça única: mexe o corpo inteiro"
	if countR6 >= 4 and r6Torso and r6Torso:IsA("BasePart") then
		torso = r6Torso
		rigKind = if madeJoints > 0
			then `boneco R6: braços e pernas mexem ({madeJoints} juntas criadas pelo jogo)`
			else "boneco R6: braços e pernas mexem"
	elseif countR15 >= 4 and r15Torso and r15Torso:IsA("BasePart") then
		torso = r15Torso
		rigKind = "boneco R15: braços, pernas, cotovelos e joelhos mexem"
	end
	local rigged = torso ~= nil
	-- Sem juntas mas com esqueleto de ossos? Anima-se pelos ossos (a malha toda vai soldada).
	local boneRig = false
	if not rigged then
		local bones: { [string]: Bone } = {}
		local found = 0
		for role, names in BONE_NAMES do
			for _, boneName in names do
				local bone = visual:FindFirstChild(boneName, true)
				if bone and bone:IsA("Bone") then
					bones[role] = bone
					found += 1
					break
				end
			end
		end
		-- Direita do próprio modelo (do ombro/anca esquerda para a direita), seja para onde for que
		-- ele foi feito virado. O balanço para a frente/trás roda à volta deste eixo.
		local function pairRight(left: Bone?, right: Bone?): Vector3?
			if left and right then
				local v = right.WorldPosition - left.WorldPosition
				v = Vector3.new(v.X, 0, v.Z)
				if v.Magnitude > 0.01 then
					return v.Unit
				end
			end
			return nil
		end
		local rightAxis = pairRight(bones.LeftShoulder, bones.RightShoulder)
			or pairRight(bones.LeftHip, bones.RightHip)
			or Vector3.xAxis
		-- Pose em T: mede para onde aponta cada braço (ombro → cotovelo) e calcula a rotação que o
		-- deixa a apontar para baixo, só um pouco aberto (ArmDown = ângulo a baixar, ~70°).
		local armDown = settings.ArmDown or 1.25
		local lower: { [string]: CFrame } = {}
		for _, sideName in { "Left", "Right" } do
			local shoulder, elbow = bones[sideName .. "Shoulder"], bones[sideName .. "Elbow"]
			if shoulder and elbow then
				local dir = elbow.WorldPosition - shoulder.WorldPosition
				if dir.Magnitude > 0.01 then
					dir = dir.Unit
					local out = Vector3.new(dir.X, 0, dir.Z)
					out = if out.Magnitude > 0.01 then out.Unit else Vector3.zero
					local open = math.max(0, math.pi / 2 - armDown)
					local target = (-Vector3.yAxis * math.cos(open) + out * math.sin(open)).Unit
					local axis = dir:Cross(target)
					local angle = math.acos(math.clamp(dir:Dot(target), -1, 1))
					if axis.Magnitude > 1e-4 then
						lower[sideName] = CFrame.fromAxisAngle(axis.Unit, angle)
					end
				end
			end
		end
		for role, bone in bones do
			local parent = bone.Parent
			local parentCF = if parent and parent:IsA("Bone")
				then parent.WorldCFrame
				elseif parent and parent:IsA("BasePart") then parent.CFrame
				else CFrame.identity
			local sideName = if string.find(role, "Right") then "Right" else "Left"
			local down: CFrame? = nil
			local swingWorld = rightAxis
			if role == "LeftShoulder" or role == "RightShoulder" then
				down = lower[sideName]
			elseif (role == "LeftElbow" or role == "RightElbow") and lower[sideName] then
				-- O antebraço já vem baixado com o braço: o eixo visto do braço depois de baixar.
				swingWorld = lower[sideName]:VectorToObjectSpace(rightAxis)
			end
			local downLocal: CFrame? = nil
			if down then
				local ax, ang = down:ToAxisAngle()
				downLocal = CFrame.fromAxisAngle(parentCF:VectorToObjectSpace(ax), ang)
			end
			joints[role] = {
				motor = bone,
				c0 = bone.CFrame,
				bone = true,
				axis = parentCF:VectorToObjectSpace(swingWorld),
				down = downLocal,
			}
		end
		if found >= 4 then
			boneRig = true
			rigKind = `esqueleto de ossos ({found} articulações animadas, braços baixados)`
		end
	end

	-- Preso ao tronco do boneco por código (acompanha o balanço dele) ou, com Import.Anchor =
	-- "Root", à raiz (fica sempre direito: para bonecos por código que andam curvados ou inclinados).
	local anchor = if settings.Anchor == "Root" then nil else model:FindFirstChild("Torso", true)
	local base: BasePart = if anchor and anchor:IsA("BasePart") then anchor else rig.root
	local function weldTo(d: BasePart)
		local weld = Instance.new("Weld")
		weld.Part0 = base
		weld.Part1 = d
		weld.C0 = base.CFrame:ToObjectSpace(d.CFrame)
		weld.Parent = d
	end
	local bones = {}
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if d.Name == "HumanoidRootPart" then
				d.Transparency = 1
			end
			if not rigged or d == torso then
				weldTo(d)
			end
		elseif d:IsA("Bone") then
			table.insert(bones, d.Name)
		end
	end
	for _, p in rig.parts do
		p.Transparency = 1
	end
	rig.root.Transparency = 1
	-- As peças do modelo importado passam a contar para os efeitos de transparência do ET (ex.: o
	-- Grey a desvanecer no teletransporte e a Mantis camuflada).
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(rig.parts, d)
		end
	end
	for _, d in model:GetDescendants() do
		if (d:IsA("Light") or d:IsA("ParticleEmitter")) and not d:IsDescendantOf(visual) then
			d.Enabled = false
		end
	end
	visual.Parent = model
	print(
		`[Hunters] {kind}: a usar o modelo importado ({#visual:GetDescendants()} objetos, `
			.. rigKind
			.. "). Ossos: "
			.. (if #bones > 0 then table.concat(bones, ", ") else "nenhum")
	)
	return if rigged or boneRig then joints else nil
end

-- Anima as juntas R6 do modelo importado: passada (braços contra pernas), e as poses especiais
-- (braços no ar no aviso, braços à frente na pancada / investida).
animateImported = function(h: Hunter, now: number)
	local joints = h.importJoints
	if not joints then
		return
	end
	local swing = math.sin(h.phase) * math.min(h.amount, 1.2) * 0.8
	local armsUp = if h.state == "windup" or h.state == "roar" or h.state == "cast" then 1 else 0
	local armsForward = if h.state == "slam" or h.state == "charge" then 1 else 0
	local function set(name: string, angle: number)
		local j = joints[name]
		if j and j.motor.Parent then
			-- Nas juntas R6 o membro roda à volta do Z da junta; o lado esquerdo tem o sentido trocado.
			local sign = if name:find("Left") then -1 else 1
			j.motor.C0 = j.c0 * CFrame.Angles(0, 0, sign * angle)
		end
	end
	local arm = 2.8 * armsUp + 1.3 * armsForward
	-- A apontar para o jogador (conspiração): só o braço direito, esticado à frente.
	local pointing = now < h.conspireUntil and h.conspireRole == "aponta" and now - h.conspireStart >= 0.8
	if now < h.conspireUntil then
		swing = 0
	end
	if joints.LeftShoulder or joints.RightShoulder then
		-- R15: os membros rodam à volta do X da junta (positivo = para a frente); joelhos e
		-- cotovelos dobram um pouco a cada passo.
		local function rot(name: string, x: number)
			local j = joints[name]
			if j and j.motor.Parent then
				if j.bone then
					-- Ossos: primeiro baixa-se o braço (pose em T), depois balança-se à volta do eixo lateral.
					j.motor.CFrame = CFrame.new(j.c0.Position)
						* CFrame.fromAxisAngle(j.axis or Vector3.xAxis, x)
						* (j.down or CFrame.identity)
						* j.c0.Rotation
				else
					j.motor.C0 = j.c0 * CFrame.Angles(x, 0, 0)
				end
			end
		end
		rot("RightShoulder", if pointing then 1.55 elseif arm > 0 then arm else -swing)
		rot("LeftShoulder", if arm > 0 then arm else swing)
		rot("RightElbow", 0.25 + 0.2 * math.max(0, swing))
		rot("LeftElbow", 0.25 + 0.2 * math.max(0, -swing))
		rot("RightHip", swing)
		rot("LeftHip", -swing)
		rot("RightKnee", -0.6 * math.max(0, -swing))
		rot("LeftKnee", -0.6 * math.max(0, swing))
		rot("Waist", 0.15 * armsForward + 0.04 * math.sin(now * 1.3))
		rot("Neck", math.sin(now * 1.3) * 0.05)
		return
	end
	set("Right Shoulder", if pointing then 1.55 elseif arm > 0 then arm else swing)
	set("Left Shoulder", if arm > 0 then arm else -swing)
	set("Right Hip", -swing)
	set("Left Hip", swing)
	local neck = joints.Neck
	if neck and neck.motor.Parent then
		neck.motor.C0 = neck.c0 * CFrame.Angles(math.sin(now * 1.3) * 0.05, 0, 0)
	end
end

-- Animal caçador (Config.Hunters[kind].Animal): o boneco do ET que dá o comportamento fica
-- invisível e o modelo do animal (pasta Animals) vai colado à raiz dele, entre os pés. O cliente
-- anima o animal pelo esqueleto conforme ele anda (CreatureAnim, atributo "Cacador").
local function dressAnimal(kind: string, model: Model, rig: Rig.Rig): boolean
	local c = (cfg :: any)[kind]
	if not c.Animal then
		return false
	end
	local animal, animalRoot = Animals.model(c.Animal, c.Height or 5)
	if not animal or not animalRoot then
		warn(`[Hunters] {kind}: não encontrei o animal "{c.Animal}" na pasta Animals; fica o boneco`)
		return false
	end
	-- Esconde o boneco base (peças, luzes, partículas, decalques), mas deixa os letreiros.
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = 1
			d:SetAttribute("BaseTransparency", 1)
		elseif d:IsA("Decal") or d:IsA("Texture") then
			d.Transparency = 1
		elseif d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Beam") or d:IsA("Trail") then
			d.Enabled = false
		end
	end
	-- Entre os pés do boneco, virado para a frente dele.
	animal:PivotTo(rig.root.CFrame * rig.rootOffset:Inverse())
	animalRoot.Anchored = false
	animalRoot.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = rig.root
	weld.Part1 = animalRoot
	weld.Parent = animalRoot
	-- Luz suave colada ao animal: nos planetas escuros (Glacius à noite) via-se só uma silhueta.
	local glow = Instance.new("PointLight")
	glow.Name = "LuzAnimal"
	glow.Color = Color3.fromRGB(255, 245, 230)
	glow.Brightness = c.LightBrightness or 1.2
	glow.Range = math.max(8, (c.Height or 5) * 1.3)
	glow.Shadows = false
	-- Fora do corpo (por cima e à frente), senão só iluminava o lado de dentro da malha.
	local _, animalSize = animal:GetBoundingBox()
	local lamp = Instance.new("Attachment")
	lamp.Name = "PontoLuz"
	lamp.Parent = animalRoot
	lamp.WorldPosition = (rig.root.CFrame * rig.rootOffset:Inverse())
		* Vector3.new(0, animalSize.Y * 1.2, -animalSize.Z * 0.6)
	glow.Parent = lamp
	animal.Name = "Animal"
	animal:SetAttribute("Shape", "Animal")
	animal:SetAttribute("Cacador", true)
	-- Caçadores: calmos por defeito (correm muito; os modelos estranhos abanavam demasiado). Para um
	-- caçador mexer à vontade, pôr Calm = false na sua linha de Config.Animals.Species.
	local species = ((Config :: any).Animals.Species or {})[c.Animal]
	if not (species and species.Calm == false) then
		animal:SetAttribute("Calmo", true)
	end
	animal:SetAttribute("Seed", rng:NextNumber(0, 100))
	animal.Parent = model
	CollectionService:AddTag(animal, "CriaturaAnimada")
	-- As peças do animal também desvanecem (teletransporte do Morphling, camuflagem do Gremlin).
	for _, d in animal:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(rig.parts, d)
		end
	end
	return true
end

local function spawn(kind: string, folder: Folder, index: number)
	-- Comportamento (e boneco base): o do próprio ou, nos animais caçadores, o do ET que copiam.
	local base: string = (cfg :: any)[kind].Behavior or kind
	local model: Model
	local gait: Rig.Gait
	if base == "Mantis" then
		model = Mantis.build(CFrame.new())
		gait = Mantis.Gait
	elseif base == "Grey" then
		model = Grey.build(CFrame.new())
		gait = Grey.Gait
	elseif base == "Reptiliano" then
		model = Reptiliano.build(CFrame.new())
		gait = Reptiliano.Gait
	elseif base == "TallWhite" then
		-- Olhos azul-claros ou rosados (os relatos falam dos dois).
		local eye = if rng:NextNumber() < 0.5
			then Color3.fromRGB(170, 215, 255)
			else Color3.fromRGB(255, 180, 210)
		-- Cada um da família com as suas cores (sem repetir enquanto houver paletas).
		local styles = TallWhite.Styles
		model = TallWhite.build(
			CFrame.new(),
			eye,
			false,
			(index - 1) % (TallWhite.PaletteCount - 1) + 1,
			styles[(index - 1 + styleOffset) % #styles + 1]
		)
		gait = TallWhite.Gait
	elseif base == "Professora" then
		model = TallWhite.build(CFrame.new(), Color3.fromRGB(255, 180, 210), true)
		gait = TallWhite.Gait
	elseif base == "Orelhudo" then
		model = Orelhudo.build(CFrame.new(), (index - 1) % Orelhudo.PaletteCount + 1, rng:NextInteger(1, 1e6))
		gait = Orelhudo.Gait
	elseif base == "Yeti" then
		model = Yeti.build(CFrame.new(), (index - 1) % Yeti.PaletteCount + 1, rng:NextInteger(1, 1e6))
		gait = Yeti.Gait
	elseif base == "PeGrande" then
		model = PeGrande.build(CFrame.new(), rng:NextInteger(1, 1e6))
		gait = PeGrande.Gait
	elseif base == "DamaGeada" then
		model = DamaGeada.build(CFrame.new())
		gait = DamaGeada.Gait
	else
		local styles = cfg.Nordico.Styles
		model = Nordico.build(CFrame.new(), cfg.Nordico.AuraRadius, styles[(index - 1) % #styles + 1])
		gait = Nordico.Gait
	end
	-- Andar próprio: passada, ritmo, joelhos, braços e balanço ligeiramente diferentes.
	local myGait = table.clone(gait)
	myGait.StepRate *= rng:NextNumber(0.88, 1.12)
	myGait.LegSwing *= rng:NextNumber(0.85, 1.15)
	myGait.KneeBend *= rng:NextNumber(0.85, 1.15)
	myGait.ArmSwing *= rng:NextNumber(0.7, 1.35)
	myGait.Bob *= rng:NextNumber(0.7, 1.4)
	myGait.Tilt = (gait.Tilt or 0.03) * rng:NextNumber(0.6, 1.6)
	-- Animais caçadores: o boneco por baixo não balança nem sobe e desce (o animal colado a ele
	-- abanava com isso, sobretudo a cauda nas corridas); os passos são do esqueleto do animal.
	if (cfg :: any)[kind].Animal then
		myGait.Tilt = 0
		myGait.Bob = 0
	end
	gait = myGait
	model.Name = `{kind}{#hunters + 1}`
	local rig = Rig.new(model)
	local okImport, imported = pcall(dressImported, kind, model, rig)
	if not okImport then
		warn(`[Hunters] erro ao usar o modelo importado de {kind}: {imported}`)
	end
	local importJoints = if okImport then imported else nil
	-- Cone de visão (cliente): alcance máximo deste caçador e a sua atenção (multiplica o alcance).
	local kindCfg = (cfg :: any)[kind]
	model:SetAttribute("Visao", kindCfg.DetectRange or kindCfg.StalkRange or 40)
	local okAnimal, errAnimal = pcall(dressAnimal, kind, model, rig)
	if not okAnimal then
		warn(`[Hunters] erro ao vestir o animal de {kind}: {errAnimal}`)
	end
	-- Modelo importado com pernas de outro tamanho: ritmo dos passos próprio (Import.StepRate), senão
	-- os membros mexem-se mais depressa do que ele anda e parece deslizar.
	local importStep = ((cfg :: any)[kind].Import or {}).StepRate
	if importJoints and importStep then
		gait.StepRate = importStep
	end

	local routeIndex = (cfg :: any)[kind].Route or 1
	useRoute(routeIndex)
	local home = randomRoutePoint()
	local homeYaw = rng:NextNumber(-math.pi, math.pi)
	local leader: Hunter? = nil
	local offset = Vector3.zero
	if base == "Mantis" then
		-- A Mantis espera na beira da rota, virada para o meio.
		-- (Nunca em cima de uma fenda do caminho: tenta outros sítios.)
		for _ = 1, 20 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local edge, inward = World.routeEdge(routeIndex, side, rng, 3)
			home = clampToRoute(edge)
			homeYaw = yawOf(inward)
			if not World.inGap(routeIndex, home, 4) then
				break
			end
		end
	elseif base == "Professora" then
		-- Perto da chegada ao planeta (a ponta da rota do lado do planeta).
		local r = Config.World.Routes[routeIndex]
		local mid = Vector3.new((r.Min.X + r.Max.X) / 2, H, (r.Min.Y + r.Max.Y) / 2)
		local length = if r.Axis == "Z" then r.Max.Y - r.Min.Y else r.Max.X - r.Min.X
		home = clampToRoute(mid - World.routeHomeDir(routeIndex) * (length / 2 - 14))
		homeYaw = yawOf(World.routeHomeDir(routeIndex))
	elseif base == "TallWhite" then
		-- Família: o primeiro é o líder; os outros nascem e andam ao lado dele.
		for _, other in hunters do
			if other.kind == kind and other.leader == nil then
				leader = other
				break
			end
		end
		if leader then
			local a = index * 2.1
			offset = Vector3.new(math.cos(a), 0, math.sin(a)) * 4
			home = clampToRoute(leader.pos + offset)
		end
	end

	local h: Hunter = {
		kind = kind,
		behavior = base,
		rig = rig,
		gait = gait,
		-- Personalidade própria: velocidade, agilidade, atenção, paciência, curiosidade e ritmo.
		traits = {
			speed = rng:NextNumber(0.92, 1.25),
			turn = rng:NextNumber(0.75, 1.25),
			detect = rng:NextNumber(0.8, 1.2),
			patience = rng:NextNumber(2.5, 6),
			curiosity = rng:NextNumber(),
			pause = rng:NextNumber(0.6, 1.8),
			seed = rng:NextNumber(0, 100),
			flank = rng:NextNumber(-1, 1),
			reaction = rng:NextNumber(0, 0.45),
			pose = rng:NextInteger(1, 3),
			hop = rng:NextNumber(0.6, 1.3),
			orbit = rng:NextNumber(0.4, 1.1) * (if rng:NextNumber() < 0.3 then -1 else 1),
			nervous = rng:NextNumber(),
			mood = MOODS[rng:NextInteger(1, #MOODS)],
			lead = rng:NextNumber(0.7, 1.2),
			burst = rng:NextNumber(4.5, 9),
		},
		pos = home,
		yaw = homeYaw,
		yawVel = 0,
		extraRoll = 0,
		ignore = {},
		protecting = nil,
		protectUntil = 0,
		protectCooldown = 0,
		route = routeIndex,
		slot = index,
		leader = leader,
		familyOffset = offset,
		swarmTarget = nil,
		phase = rng:NextNumber(0, math.pi * 2),
		speed = 0,
		amount = 0,
		state = if base == "Mantis" then "wait" else "wander",
		stateStart = os.clock(),
		stateUntil = 0,
		home = home,
		homeYaw = homeYaw,
		goal = nil,
		dir = nil,
		nextSpecial = 0,
		noCatchUntil = 0,
		targetPlayer = nil,
		tierSpeed = 1,
		alpha = 0,
		alphaShown = 0,
		importJoints = importJoints,
		lastSafe = home,
		conspireStart = 0,
		conspireUntil = 0,
		conspireWith = nil,
		conspireRole = nil,
		conspireTarget = nil,
		conspireCooldown = 0,
		patrolA = nil,
		patrolB = nil,
		patrolToB = true,
		scanBase = homeYaw,
	}
	-- Sempre carregado em todos os jogadores: sem isto, com o Streaming, os ETs só "apareciam" já
	-- muito perto (o jogo carrega o mapa aos bocados à volta de cada jogador).
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = folder -- primeiro no Workspace, para as juntas já estarem ativas
	Rig.place(rig, CFrame.new(home) * CFrame.Angles(0, homeYaw, 0))
	table.insert(hunters, h)
	-- De vez em quando, a patrulhar, faz o seu som (se houver alguém por perto para ouvir).
	local idleVoice = (cfg :: any)[kind].IdleVoice
	if idleVoice then
		local every = (cfg :: any)[kind].IdleEvery or 20
		task.spawn(function()
			while h.rig.model.Parent do
				task.wait(every * (0.6 + math.random() * 0.8))
				if h.targetPlayer then
					continue
				end
				local here = h.rig.root.Position
				for _, player in Players:GetPlayers() do
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") and (root.Position - here).Magnitude < 200 then
						voice(h, idleVoice)
						break
					end
				end
			end
		end)
	end
	model:SetAttribute("Atencao", h.traits.detect)
	model:SetAttribute("Temperamento", h.traits.mood) -- só para ver no Explorer quem é quem

	-- Diagnóstico: se alguma peça se soltar (e cair no espaço), avisa no Output.
	local total = #rig.parts
	task.delay(4, function()
		local now = 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				now += 1
			end
		end
		if now < total then
			warn(`[Hunters] {model.Name}: perderam-se {total - now} de {total} peças (soldas)`)
		else
			print(`[Hunters] {model.Name}: {total} peças, todas presas`)
		end
	end)
end

-- Os dois ETs da "conspiração": primeiro viram-se um para o outro, depois para o jogador, e o que
-- aponta estica o braço direito na direção dele. Quando acaba, cada um volta ao seu comportamento
-- (e, como já repararam no jogador, vêm atrás dele).
local function updateConspire(h: Hunter, now: number, dt: number)
	local t = now - h.conspireStart
	idle(h, dt)
	local player = h.conspireTarget
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local buddy = h.conspireWith
	if t < 0.8 and buddy then
		turn(h, yawOf(flat(buddy.pos - h.pos)), dt, 6)
		lookAt(h, buddy.pos + Vector3.new(0, 5, 0))
	elseif root then
		turn(h, yawOf(flat(root.Position - h.pos)), dt, 6)
		lookAt(h, root.Position)
	end
	local bob = Rig.biped(h.rig, h.gait, h.phase, 0, now)
	if h.conspireRole == "aponta" and t >= 0.8 then
		Rig.set(h.rig, "RightUpperArm", CFrame.Angles(1.55, 0, 0.1))
		Rig.set(h.rig, "RightForearm", CFrame.Angles(0.05, 0, 0))
	end
	place(h, bob)
end

local function step(dt: number)
	local now = os.clock()
	local targets = Aliens.targets()
	-- Quem deixou de ser alvo (entregou a carga, saiu da rota) liberta os perseguidores.
	local valid: { [Player]: boolean } = {}
	for _, t in targets do
		valid[t.player] = true
	end
	for _, h in hunters do
		if h.targetPlayer and not valid[h.targetPlayer] and h.state ~= "windup" and h.state ~= "lunge" then
			claim(h, nil)
		end
	end

	-- Cada ET só vê os jogadores da sua rota.
	local byRoute: { [number]: { Target } } = {}
	for _, t in targets do
		byRoute[t.route] = byRoute[t.route] or {}
		table.insert(byRoute[t.route], t)
	end

	for _, h in hunters do
		local ok, err = pcall(function()
			useRoute(h.route)
			local mine = byRoute[h.route] or {}
			if now < h.conspireUntil then
				updateConspire(h, now, dt)
			elseif h.behavior == "Mantis" then
				updateMantis(h, mine, now, dt)
			elseif h.behavior == "Grey" then
				updateGrey(h, mine, now, dt)
			elseif h.behavior == "Reptiliano" then
				updateReptiliano(h, mine, now, dt)
			elseif h.behavior == "TallWhite" then
				updateTallWhite(h, mine, now, dt)
			elseif h.behavior == "Orelhudo" then
				updateOrelhudo(h, mine, now, dt)
			elseif h.behavior == "Yeti" then
				updateYeti(h, mine, now, dt)
			elseif h.behavior == "PeGrande" then
				updatePeGrande(h, mine, now, dt)
			elseif h.behavior == "DamaGeada" then
				updateDamaGeada(h, mine, now, dt)
			elseif h.behavior == "Professora" then
				updateProfessora(h, now, dt)
			else
				updateNordico(h, now, dt)
			end
		end)
		if not ok then
			warn(`[Hunters] erro em {h.rig.model.Name}: {err}`)
		end
		-- Para o cone de visão no chão (cliente): quem está a perseguir (0 = ninguém).
		-- (As matilhas guardam o alvo em swarmTarget.)
		local chasing = h.targetPlayer or h.swarmTarget
		local alvo = if chasing then chasing.UserId else 0
		-- A caçar: nunca a farejar (a matilha às vezes "pausa" a cercar) e com a cabeça erguida.
		local hunting = chasing ~= nil
		if
			h.rig.model:GetAttribute("Farejar") and (hunting or (h.state ~= "pause" and h.state ~= "sniff"))
		then
			h.rig.model:SetAttribute("Farejar", false)
		end
		if h.rig.model:GetAttribute("Caca") ~= hunting then
			h.rig.model:SetAttribute("Caca", hunting)
		end
		if h.rig.model:GetAttribute("Alvo") ~= alvo then
			h.rig.model:SetAttribute("Alvo", alvo)
		end
	end

	-- Quantos ETs perseguem cada jogador: o cliente usa para a música de perseguição.
	for _, player in Players:GetPlayers() do
		local count = claims[player] or 0
		if player:GetAttribute("Perseguido") ~= count then
			player:SetAttribute("Perseguido", count)
		end
	end
end

function Hunters.start()
	obstaclesByRoute = World.get().Obstacles
	local folder = Instance.new("Folder")
	folder.Name = "Aliens"
	folder.Parent = World.get().Folder
	-- (A galeria de ETs parados junto ao spawn foi retirada: estragava a surpresa.)

	for _, kind in
		{
			"Nordico",
			"Mantis",
			"Grey",
			"Reptiliano",
			"TallWhite",
			"Orelhudo",
			"Professora",
			"Yeti",
			"PeGrande",
			"DamaGeada",
			"TripleCobra",
			"Ossimite",
			"Mischief",
			"EvilDog",
			"Hyena",
			"MiniRaptor",
			"Crocodile",
			"EvilWolf",
			"PolarBear",
			"FrostUnicorn",
			"Gorilla",
			"RaptorPack",
		}
	do
		for i = 1, (cfg :: any)[kind].Count do
			local ok, err = pcall(spawn, kind, folder, i)
			if not ok then
				warn(`[Hunters] erro ao criar {kind}: {err}`)
			end
		end
	end

	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		lastAuraNotice[player] = nil
		lastTip[player] = nil
		lastLesson[player] = nil
		swarmRadius[player] = nil
		claims[player] = nil
		for _, h in hunters do
			if h.targetPlayer == player then
				h.targetPlayer = nil
			end
		end
	end)
end

return Hunters
