--!strict
-- Boss: o chefe de cada planeta (Config.Bosses). Um animal enorme que anda solto pelo planeta
-- (não fica no caminho): patrulha, fareja e, se vir um jogador, ruge e persegue-o. O ataque é
-- mortal: o jogador renasce na estação e a carga volta para o planeta (Aliens.capture).
-- À volta do ponto de chegada há uma zona segura (SafeRadius) onde o chefe não entra nem caça.
-- O cone de visão no chão e a animação são do cliente (VisionCone, CreatureAnim), como nos
-- caçadores dos caminhos: por isso o chefe vive na mesma pasta (Mundo > Aliens).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Animals = require(script.Parent:WaitForChild("Animals"))
local Aliens = require(script.Parent:WaitForChild("Aliens"))

local Boss = {}

local rng = Random.new()

type BossState = {
	cfg: any,
	planet: number,
	center: Vector3,
	radius: number,
	safe: Vector3,
	model: Model,
	root: BasePart,
	pos: Vector3,
	yaw: number,
	state: string, -- "wander" | "pause" | "roar" | "chase" | "rest"
	stateUntil: number,
	goal: Vector3?,
	target: Player?,
	nextIdleVoice: number,
	airTime: number, -- há quanto tempo o alvo está no ar (Mochila-Jato)
	blindUntil: number, -- depois de despistado, não repara em ninguém até aqui
	walked: number, -- studs andados (balanço do corpo)
	alt: number, -- altura acima do chão (a voar)
	flying: boolean, -- esta viagem da patrulha é feita a voar
	nextFire: number,
	fireTick: number,
	burned: { [Player]: boolean }, -- quem já foi avisado neste sopro
	flame: ParticleEmitter?,
	flameLight: PointLight?,
}

local bosses: { BossState } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Ângulo que faz o modelo (virado para -Z) olhar na direção "d".
local function yawOf(d: Vector3): number
	return math.atan2(-d.X, -d.Z)
end

local function forwardOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

local function voice(b: BossState, key: string?)
	local s = if key then (Config.Sounds :: any)[key] else nil
	if not s then
		return
	end
	local sound = b.root:FindFirstChild("Voz" .. tostring(key)) :: Sound?
	if not sound then
		local newSound = Instance.new("Sound")
		newSound.Name = "Voz" .. tostring(key)
		newSound.SoundId = `rbxassetid://{s.Id}`
		newSound.Volume = s.Volume
		newSound.PlaybackSpeed = s.Speed or 1
		newSound.RollOffMinDistance = s.Near or 12
		newSound.RollOffMaxDistance = s.Range or 120
		newSound.Parent = b.root
		sound = newSound
	end
	local playing = sound :: Sound
	if not playing.IsPlaying then
		playing:Play()
	end
end

-- O ponto está dentro do planeta (com folga da borda) e fora da zona segura?
local function allowed(b: BossState, p: Vector3, margin: number): boolean
	return flat(p - b.center).Magnitude <= b.radius - margin
		and flat(p - b.safe).Magnitude >= b.cfg.SafeRadius
end

local function randomGoal(b: BossState): Vector3
	for _ = 1, 12 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = math.sqrt(rng:NextNumber()) * (b.radius - 18)
		local p = b.center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		if allowed(b, p, 14) then
			return p
		end
	end
	return b.pos
end

type Prey = { player: Player, root: BasePart, dist: number, air: boolean }

-- Jogadores neste planeta que o chefe pode caçar (vivos e fora da zona segura).
local function prey(b: BossState): { Prey }
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = Stats.root(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local p = root.Position
		if
			flat(p - b.center).Magnitude <= b.radius + 6
			and math.abs(p.Y - b.center.Y) < 80
			and flat(p - b.safe).Magnitude >= b.cfg.SafeRadius
		then
			-- No ar (a voar com a Mochila-Jato): bem acima do chão por baixo dele.
			local air = p.Y - World.groundAt(p).Y > b.cfg.AirHeight
			table.insert(list, { player = player, root = root, dist = flat(p - b.pos).Magnitude, air = air })
		end
	end
	return list
end

-- Quem o chefe vê: dentro do cone à frente até ao alcance (limitado pelo nível de perigo do
-- jogador, como nos caminhos e como o cone desenhado no cliente), ou muito perto (ouve-o).
local function spot(b: BossState, list: { Prey }): Prey?
	local half = math.rad(((Config.Hunters :: any).ViewAngle or 70) / 2)
	local hear = (Config.Hunters :: any).HearRange or 12
	local look = forwardOf(b.yaw)
	if os.clock() < b.blindUntil then
		return nil
	end
	local best: Prey? = nil
	for _, t in list do
		if t.air then
			continue -- quem vai a voar não é visto
		end
		local data = Stats.data(t.player)
		if not data then
			continue
		end
		local _, tier = Stats.danger(data)
		local reach = math.min(b.cfg.DetectRange, tier.Detect * b.cfg.Attention)
		local to = flat(t.root.Position - b.pos)
		local seen = t.dist <= hear + b.cfg.Height * 0.2
			or (t.dist <= reach and t.dist > 0.1 and to.Unit:Dot(look) >= math.cos(half))
		if seen and (not best or t.dist < best.dist) then
			best = t
		end
	end
	return best
end

local function setState(b: BossState, state: string, duration: number?)
	b.state = state
	b.stateUntil = os.clock() + (duration or math.huge)
end

-- Anda em direção a "goal" à velocidade dada, virando devagar (é grande e pesado).
local function walk(b: BossState, goal: Vector3, speed: number, dt: number)
	local to = flat(goal - b.pos)
	if to.Magnitude < 0.05 then
		return
	end
	local diff = wrap(yawOf(to) - b.yaw)
	local maxTurn = b.cfg.TurnSpeed * dt
	b.yaw += math.clamp(diff, -maxTurn, maxTurn)
	-- Só avança bem quando já está mais ou menos virado para lá.
	local facing = math.clamp(1 - math.abs(diff) / 1.6, 0.15, 1)
	local nextPos = b.pos + forwardOf(b.yaw) * speed * facing * dt
	if allowed(b, nextPos, 4) then
		b.pos = nextPos
	end
end

local function update(b: BossState, now: number, dt: number)
	local c = b.cfg
	local before = b.pos
	local list = prey(b)
	local model = b.model

	-- O alvo continua válido? (ainda no planeta, fora da zona segura e não longe demais)
	local chasing: Prey? = nil
	if b.target then
		for _, t in list do
			if t.player == b.target and t.dist <= c.DetectRange * 1.6 then
				chasing = t
			end
		end
		-- Voar despista: com o alvo no ar durante LoseAirTime segundos, perde-o de vista e fica
		-- uns segundos confuso, sem reparar em ninguém.
		if chasing and chasing.air then
			b.airTime += dt
			if b.airTime >= c.LoseAirTime then
				Stats.notify(
					chasing.player,
					`Você despistou {c.Label} a voar!`,
					Color3.fromRGB(120, 255, 160)
				)
				b.blindUntil = now + c.ConfusedTime
				chasing = nil
			end
		else
			b.airTime = 0
		end
		if not chasing then
			b.target = nil
			b.airTime = 0
			if b.flame then
				b.flame.Enabled = false
			end
			if b.flameLight then
				b.flameLight.Enabled = false
			end
			if b.state == "chase" or b.state == "roar" or b.state == "fire" then
				setState(b, "pause", if now < b.blindUntil then c.ConfusedTime else 2)
			end
		end
	end

	if b.state == "rest" then
		if now >= b.stateUntil then
			setState(b, "wander")
		end
	elseif b.state == "roar" then
		-- Aviso: pára virado para o jogador e ruge antes de correr.
		if chasing then
			local to = flat(chasing.root.Position - b.pos)
			local maxTurn = c.TurnSpeed * 2 * dt
			b.yaw += math.clamp(wrap(yawOf(to) - b.yaw), -maxTurn, maxTurn)
		end
		if now >= b.stateUntil then
			b.nextFire = math.min(b.nextFire, now + 0.4) -- abre a perseguição com um sopro
			setState(b, "chase")
		end
	elseif b.state == "fire" then
		-- Sopro de fogo: primeiro o aviso (parado, a rugir), depois as chamas num cone à frente.
		local fire = c.Fire
		if chasing then
			local to = flat(chasing.root.Position - b.pos)
			local maxTurn = c.TurnSpeed * 0.6 * dt
			b.yaw += math.clamp(wrap(yawOf(to) - b.yaw), -maxTurn, maxTurn)
		end
		local burning = now >= b.stateUntil - fire.Time
		if b.flame then
			b.flame.Enabled = burning
		end
		if b.flameLight then
			b.flameLight.Enabled = burning
		end
		if burning and now >= b.fireTick then
			b.fireTick = now + 0.3
			local look = forwardOf(b.yaw)
			local from = b.pos
			for _, t in list do
				local to = flat(t.root.Position - from)
				if
					to.Magnitude <= fire.Range
					and to.Magnitude > 0.1
					and to.Unit:Dot(look) >= math.cos(math.rad(fire.Angle))
					and t.root.Position.Y - b.pos.Y < c.Height
				then
					local character = t.player.Character
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					if humanoid and humanoid.Health > 0 then
						-- Avisa uma vez por sopro que está a ser atingido, e diz do que morreu, para
						-- se distinguir do ataque físico ("devorou você").
						if not b.burned[t.player] then
							b.burned[t.player] = true
							Stats.notify(
								t.player,
								if fire.Ice
									then "❄️ O gelo está a atingir você! Saia do sopro!"
									else "🔥 Você está a arder! Saia das chamas!",
								Color3.fromRGB(255, 140, 60)
							)
						end
						if humanoid.Health <= fire.Damage then
							Stats.notify(
								t.player,
								if fire.Ice
									then `❄️ O sopro de gelo de {c.Label} acabou com você!`
									else `🔥 O fogo de {c.Label} queimou você!`,
								Color3.fromRGB(255, 70, 70)
							)
						end
						humanoid:TakeDamage(fire.Damage)
						-- Sopro de gelo: além de tirar vida, congela por instantes.
						if fire.Freeze then
							Aliens.freeze(t.player, `❄️ {c.Label} congelou você!`, fire.Freeze)
						end
					end
				end
			end
		end
		if now >= b.stateUntil then
			if b.flame then
				b.flame.Enabled = false
			end
			if b.flameLight then
				b.flameLight.Enabled = false
			end
			if chasing then
				setState(b, "chase")
			else
				setState(b, "pause", 2)
			end
		end
	elseif b.state == "chase" and chasing then
		walk(b, chasing.root.Position, c.ChaseSpeed, dt)
		-- De vez em quando, a meia distância e virado para o jogador, pára e cospe fogo.
		local fire = c.Fire
		if fire and now >= b.nextFire and b.alt < 1 then
			local to = flat(chasing.root.Position - b.pos)
			if
				to.Magnitude > 6
				and to.Magnitude <= fire.Range * 0.95
				and to.Unit:Dot(forwardOf(b.yaw)) > 0.6
			then
				b.nextFire = now + fire.Every
				b.fireTick = 0
				table.clear(b.burned)
				voice(b, c.Voice)
				Stats.notify(
					chasing.player,
					if fire.Ice
						then `❄️ {c.Label} vai soprar gelo! Saia da frente!`
						else `🔥 {c.Label} vai cuspir fogo! Saia da frente!`,
					Color3.fromRGB(255, 140, 60)
				)
				setState(b, "fire", fire.WindUp + fire.Time)
			end
		end
		-- A boca fica à frente do corpo: apanha quem estiver junto dela.
		local mouth = b.pos + forwardOf(b.yaw) * c.Height * 0.3
		if
			flat(chasing.root.Position - mouth).Magnitude <= c.CatchRange
			and not chasing.air
			and b.alt < 2
		then
			local attack: Aliens.Attack = {
				from = b.pos,
				forward = forwardOf(b.yaw),
				power = 0,
				deadly = true,
			}
			local ok, result = pcall(Aliens.capture, chasing.player, c.Label, attack)
			if not ok then
				warn(`[Boss] erro ao atacar {chasing.player.Name}: {result}`)
			elseif result then
				model:SetAttribute("Ataque", workspace:GetServerTimeNow())
				b.target = nil
				setState(b, "rest", c.RestTime)
			end
		end
	else
		-- A patrulhar: se vir alguém, ruge e vai atrás.
		local seen = spot(b, list)
		if seen then
			b.target = seen.player
			voice(b, c.Voice)
			Stats.notify(
				seen.player,
				`👑 {c.Label} viu você! Fuja para longe!`,
				Color3.fromRGB(255, 90, 70)
			)
			setState(b, "roar", c.RoarTime)
		elseif b.state == "pause" then
			if now >= b.stateUntil then
				b.goal = nil
				setState(b, "wander")
			end
		else
			local goal = b.goal
			if not goal then
				b.goal = randomGoal(b)
				-- Algumas viagens são feitas a voar (Config.Bosses[].Fly).
				b.flying = c.Fly ~= nil and rng:NextNumber() < c.Fly.Chance
			elseif flat(goal - b.pos).Magnitude < 5 and b.alt > 0.5 then
				b.flying = false -- chegou: desce antes de parar
			elseif flat(goal - b.pos).Magnitude < 5 then
				b.goal = nil
				b.flying = false
				setState(b, "pause", rng:NextNumber(2, 5)) -- pára a farejar
			else
				local stuckFrom = b.pos
				walk(b, goal, if b.flying then c.Fly.Speed else c.WalkSpeed, dt)
				-- Destino do outro lado da zona segura ou da borda: escolhe outro.
				if
					(b.pos - stuckFrom).Magnitude < 0.001
					and math.abs(wrap(yawOf(flat(goal - b.pos)) - b.yaw)) < 0.2
				then
					b.goal = nil
				end
			end
		end
	end

	-- Som de patrulha de vez em quando (se houver alguém no planeta para ouvir).
	if now >= b.nextIdleVoice then
		b.nextIdleVoice = now + c.IdleEvery * rng:NextNumber(0.6, 1.4)
		if not b.target and #list > 0 then
			voice(b, c.IdleVoice)
		end
	end

	local ground = World.groundAt(b.pos)
	b.pos = Vector3.new(b.pos.X, ground.Y, b.pos.Z)
	-- Balanço do corpo a andar (mesmo os modelos sem esqueleto parecem vivos): sobe e desce e
	-- inclina-se de um lado para o outro a cada passo.
	b.walked += flat(b.pos - before).Magnitude
	local moving = math.clamp(flat(b.pos - before).Magnitude / math.max(dt, 1e-3) / c.WalkSpeed, 0, 1.5)
	local stride = b.walked / (c.Height * 0.35) * math.pi
	-- Altura de voo: sobe na patrulha a voar (longe do destino) e desce para aterrar ou caçar.
	local wantAlt = 0
	local flyGoal = b.goal
	if b.state == "wander" and b.flying and flyGoal and flat(flyGoal - b.pos).Magnitude > 16 then
		wantAlt = c.Fly.Height
	end
	local climb = (if c.Fly then c.Fly.Climb else 6) * dt
	b.alt += math.clamp(wantAlt - b.alt, -climb, climb)
	local airborne = b.alt > 1
	if model:GetAttribute("Voar") ~= airborne then
		model:SetAttribute("Voar", airborne)
	end
	local onGround = if airborne then 0 else 1
	local bob = math.abs(math.sin(stride)) * c.Height * 0.02 * moving * onGround
		+ b.alt
		+ (if airborne then math.sin(now * 2.2) * 0.8 else 0)
	local sway = math.sin(stride) * 0.035 * moving * onGround
	b.root.CFrame = CFrame.new(b.pos + Vector3.new(0, bob, 0))
		* CFrame.Angles(0, b.yaw, 0)
		* CFrame.Angles(0, 0, sway)
	local hunting = b.state == "chase" or b.state == "roar" or b.state == "fire"
	if model:GetAttribute("Caca") ~= hunting then
		model:SetAttribute("Caca", hunting)
	end
	local sniffing = b.state == "pause"
	if model:GetAttribute("Farejar") ~= sniffing then
		model:SetAttribute("Farejar", sniffing)
	end
	local alvo = if b.target then b.target.UserId else 0
	if model:GetAttribute("Alvo") ~= alvo then
		model:SetAttribute("Alvo", alvo)
	end
end

local function spawn(c: any, folder: Instance)
	local planet = Config.Planets[c.Planet]
	local refs = World.get()
	if not planet or not refs.PlanetSpawns[c.Planet] then
		return
	end
	local animal, animalRoot = Animals.model(c.Animal, c.Height)
	if not animal or not animalRoot then
		warn(`[Boss] não encontrei o animal "{c.Animal}" na pasta Animals: o planeta fica sem chefe`)
		return
	end
	local model = Instance.new("Model")
	model.Name = "Chefe_" .. c.Animal
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local root = Instance.new("Part")
	root.Name = "Raiz"
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Transparency = 1
	root.Size = Vector3.one
	root.Parent = model
	model.PrimaryPart = root

	local safe = refs.PlanetSpawns[c.Planet].Position
	local b: BossState = {
		cfg = c,
		planet = c.Planet,
		center = planet.Center,
		radius = planet.Radius,
		safe = safe,
		model = model,
		root = root,
		pos = planet.Center,
		yaw = rng:NextNumber(-math.pi, math.pi),
		state = "wander",
		stateUntil = math.huge,
		goal = nil,
		target = nil,
		nextIdleVoice = os.clock() + c.IdleEvery,
		airTime = 0,
		blindUntil = 0,
		walked = 0,
		alt = 0,
		flying = false,
		nextFire = 0,
		fireTick = 0,
		burned = {},
		flame = nil,
		flameLight = nil,
	}
	-- Nasce do lado oposto ao ponto de chegada.
	local away = flat(planet.Center - safe)
	local dir = if away.Magnitude > 1 then away.Unit else Vector3.xAxis
	b.pos = World.groundAt(planet.Center + dir * planet.Radius * 0.45)
	root.CFrame = CFrame.new(b.pos) * CFrame.Angles(0, b.yaw, 0)

	animal:PivotTo(root.CFrame)
	animalRoot.Anchored = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = animalRoot
	weld.Parent = animalRoot
	for _, d in animal:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.Massless = true
		end
	end
	animal.Name = "Animal"
	animal:SetAttribute("Shape", "Animal")
	animal:SetAttribute("Cacador", true)
	local species = ((Config :: any).Animals.Species or {})[c.Animal]
	if not (species and species.Calm == false) then
		animal:SetAttribute("Calmo", true)
	end
	animal:SetAttribute("Seed", rng:NextNumber(0, 100))
	animal.Parent = model
	CollectionService:AddTag(animal, "CriaturaAnimada")
	-- Cor do planeta (ex.: a Hidra azul-gelo no Glacius): um brilho por cima, que mantém a textura.
	if c.Tint then
		local tint = Instance.new("Highlight")
		tint.Name = "CorDoChefe"
		tint.FillColor = c.Tint
		tint.FillTransparency = c.TintStrength and (1 - c.TintStrength) or 0.5
		tint.OutlineTransparency = 1
		tint.DepthMode = Enum.HighlightDepthMode.Occluded
		tint.Parent = animal
	end

	-- Luz suave (nos planetas escuros via-se só uma silhueta) e a coroa de chefe por cima.
	local lamp = Instance.new("Attachment")
	lamp.Name = "PontoLuz"
	lamp.Position = Vector3.new(0, c.Height * 1.1, -c.Height * 0.4)
	lamp.Parent = root
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 240, 220)
	glow.Brightness = 1.4
	glow.Range = c.Height * 1.4
	glow.Shadows = false
	glow.Parent = lamp
	local sign = Instance.new("BillboardGui")
	sign.Name = "Letreiro"
	sign.Size = UDim2.fromOffset(220, 44)
	-- Logo por cima do ponto mais alto do animal (a "Height" é o maior lado: num dragão comprido
	-- e baixo o letreiro ficava muito acima).
	local boxCFrame, boxSize = animal:GetBoundingBox()
	local box = root.CFrame:ToObjectSpace(boxCFrame)
	sign.StudsOffsetWorldSpace = Vector3.new(0, box.Position.Y + boxSize.Y / 2 + 2.5, 0)
	sign.MaxDistance = 220
	sign.AlwaysOnTop = false
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = `👑 Chefe: {c.Name}`
	text.TextScaled = true
	text.Font = Enum.Font.GothamBlack
	text.TextColor3 = Color3.fromRGB(255, 210, 90)
	text.TextStrokeTransparency = 0.2
	text.Parent = sign
	sign.Parent = root

	if c.Fire then
		-- Boca: à frente e um pouco acima do meio do corpo; as chamas saem para a frente.
		local mouth = Instance.new("Attachment")
		mouth.Name = "Boca"
		mouth.Position = Vector3.new(0, box.Position.Y + boxSize.Y * 0.1, box.Position.Z - boxSize.Z * 0.42)
		mouth.Parent = root
		local flame = Instance.new("ParticleEmitter")
		flame.Name = "Fogo"
		flame.Enabled = false
		flame.Texture = "rbxasset://textures/particles/fire_main.dds"
		flame.EmissionDirection = Enum.NormalId.Front
		flame.Rate = 140
		flame.Lifetime = NumberRange.new(0.7, 0.9)
		flame.Speed = NumberRange.new(c.Fire.Range * 1.1, c.Fire.Range * 1.3)
		flame.SpreadAngle = Vector2.new(c.Fire.Angle * 0.6, c.Fire.Angle * 0.6)
		flame.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.5),
			NumberSequenceKeypoint.new(0.6, 6),
			NumberSequenceKeypoint.new(1, 8),
		})
		flame.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.7, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
		flame.Color = if c.Fire.Ice
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.4, Color3.fromRGB(170, 225, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 150, 230)),
			})
			else ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 150)),
				ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 140, 40)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 30, 20)),
			})
		if c.Fire.Ice then
			flame.Texture = "rbxasset://textures/particles/smoke_main.dds" -- névoa gelada
		end
		flame.LightEmission = 0.9
		flame.Rotation = NumberRange.new(0, 360)
		flame.Parent = mouth
		local flameLight = Instance.new("PointLight")
		flameLight.Enabled = false
		flameLight.Color = if c.Fire.Ice then Color3.fromRGB(150, 210, 255) else Color3.fromRGB(255, 150, 60)
		flameLight.Brightness = 4
		flameLight.Range = c.Fire.Range
		flameLight.Parent = mouth
		b.flame, b.flameLight = flame, flameLight
	end
	-- Para o cone de visão do cliente (VisionCone).
	model:SetAttribute("Visao", c.DetectRange)
	model:SetAttribute("Atencao", c.Attention)
	model:SetAttribute("Chefe", true)
	model.Parent = folder
	table.insert(bosses, b)
end

function Boss.start()
	task.spawn(function()
		local refs = World.get()
		-- A pasta dos caçadores é criada pelo Hunters; se não aparecer, o chefe faz a sua.
		local folder: Instance? = refs.Folder:WaitForChild("Aliens", 15)
		if not folder then
			local made = Instance.new("Folder")
			made.Name = "Aliens"
			made.Parent = refs.Folder
			folder = made
		end
		for _, c in Config.Bosses do
			local ok, err = pcall(spawn, c, folder :: Instance)
			if not ok then
				warn(`[Boss] erro ao criar o chefe {(c :: any).Animal}: {err}`)
			end
		end
		RunService.Heartbeat:Connect(function(dt)
			local now = os.clock()
			for _, b in bosses do
				local ok, err = pcall(update, b, now, math.min(dt, 0.1))
				if not ok then
					warn(`[Boss] erro no chefe {b.cfg.Animal}: {err}`)
				end
			end
		end)
	end)
end

return Boss
