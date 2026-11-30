--!strict
-- CreatureAnim: anima no cliente as criaturas (animais) do zoo, do laboratório e dos braços.
-- O servidor marca cada criatura com a etiqueta "CriaturaAnimada" e os atributos "Shape" e "Seed";
-- aqui rodam-se as juntas (Motor6D) e, se a raiz estiver ancorada (na vitrine), move-se o corpo.
-- Só anima as que estão a menos de 150 studs da câmara.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimalRig = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("AnimalRig"))

local CreatureAnim = {}

type State = {
	root: BasePart,
	base: CFrame,
	motors: { [string]: { motor: Motor6D, c0: CFrame } },
	scale: number, -- tamanho aplicado aqui no cliente (1 = como veio do servidor)
	baseScale: number, -- escala do modelo vinda do servidor (raridade)
	-- Raiz em relação ao ponto entre os pés (altura e rotação própria: em algumas espécies a peça
	-- do corpo está rodada dentro do modelo, e sem isto a criatura passeava deitada).
	rootOffset: CFrame,
	-- Animais importados (Shape "Animal"): esqueleto analisado e ciclo do passo.
	rig: AnimalRig.Rig?,
	rigTried: boolean,
	stepPhase: number,
	moveAmount: number,
	height: number,
	length: number, -- maior medida do modelo (passada dos caçadores)
	model: Model,
	fedAt: number, -- quando comeu pela última vez (pulinho de contente)
	lastPos: Vector3?, -- caçadores: posição no frame anterior (para saber quanto andaram)
	fly: number, -- caçadores: 0 a 1, a voar (atributo "Voar" do chefe)
	sniff: number, -- caçadores: 0 a 1, cabeça baixa a farejar (atributo "Farejar" do caçador)
	speedAvg: number, -- caçadores: velocidade média (suavizada)
}

local states: { [Model]: State } = {}
local MAX_DISTANCE = 150

local function setup(model: Model): State?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part1 then
			motors[(d.Part1 :: BasePart).Name] = { motor = d, c0 = d.C0 }
		end
	end
	return {
		root = root,
		base = root.CFrame,
		motors = motors,
		scale = 1,
		baseScale = model:GetScale(),
		rootOffset = model:GetPivot():ToObjectSpace(root.CFrame),
		rig = nil,
		rigTried = false,
		stepPhase = 0,
		moveAmount = 0,
		height = model:GetExtentsSize().Y,
		length = (function()
			local e = model:GetExtentsSize()
			return math.max(e.X, e.Y, e.Z)
		end)(),
		model = model,
		fedAt = 0,
		sniff = 0,
		fly = 0,
		speedAvg = 0,
	}
end

-- Criatura a descontaminar no tanque: o casulo pulsa cada vez mais depressa e mais forte à medida
-- que o tempo passa, e a barra por cima mostra a percentagem.
local function showProgress(model: Model, root: BasePart, t: number)
	local readyAt = tonumber(model:GetAttribute("ReadyAt"))
	local startAt = tonumber(model:GetAttribute("StartAt"))
	if not readyAt or not startAt then
		return
	end
	local total = math.max(readyAt - startAt, 1)
	local k = math.clamp((workspace:GetServerTimeNow() - startAt) / total, 0, 1)
	local beat = 0.5 + 0.5 * math.sin(t * (2 + 6 * k))
	local glow = model:FindFirstChild("Casulo")
	if glow and glow:IsA("BasePart") then
		glow.Transparency = 0.85 - 0.35 * k - 0.15 * beat
		glow.Size = Vector3.one * (1.4 + 0.25 * beat)
	end
	local light = root:FindFirstChild("Luz")
	if light and light:IsA("PointLight") then
		light.Brightness = 0.5 + 1.5 * k * (0.6 + 0.4 * beat)
	end
	local board = root:FindFirstChild("Progresso")
	if board then
		local label = board:FindFirstChild("Texto")
		if label and label:IsA("TextLabel") then
			local left = math.max(math.ceil(readyAt - workspace:GetServerTimeNow()), 0)
			label.Text = `{math.floor(k * 100)}% · {left}s`
		end
		local back = board:FindFirstChild("Fundo")
		local fill = back and back:FindFirstChild("Barra")
		if fill and fill:IsA("Frame") then
			fill.Size = UDim2.fromScale(k, 1)
		end
	end
end

local animations: { [string]: (state: State, t: number) -> CFrame? } = {}

-- Animais importados (pasta Animals): o esqueleto é lido uma vez (shared/AnimalRig) e as
-- pernas, cauda, cabeça e asas mexem conforme o passo (stepPhase/moveAmount, dados pelo passeio).
local reported: { [string]: boolean } = {}

local function animalRig(state: State): AnimalRig.Rig?
	if not state.rigTried then
		state.rigTried = true
		local ok, rig = pcall(AnimalRig.analyze, state.model)
		state.rig = if ok then rig else nil
		-- Diagnóstico (uma vez por espécie): que partes o jogo reconheceu no esqueleto.
		local found = state.rig
		local label = state.model.Name
		if label == "Animal" and state.model.Parent then
			label = state.model.Parent.Name -- caçadores: o nome do caçador (ex.: MiniRaptor5)
		end
		label = label:gsub("%d+$", "")
		if found and not reported[label] then
			reported[label] = true
			local counts: { [string]: number } = {}
			for _, chain in found.chains do
				counts[chain.kind] = (counts[chain.kind] or 0) + 1
			end
			print(
				`[CreatureAnim] {label}: pernas {counts.leg or 0}, cauda {counts.tail or 0}, cabeça {counts.head or 0}, asas {counts.wing or 0}, corpo {counts.body or 0}`
			)
		end
		if not ok then
			warn(`[CreatureAnim] esqueleto de {state.model.Name}: {rig}`)
		end
	end
	return state.rig
end

animations.Animal = function(state, t)
	local rig = animalRig(state)
	if rig then
		AnimalRig.pose(
			rig,
			state.stepPhase,
			state.moveAmount,
			t,
			state.sniff,
			state.model:GetAttribute("Calmo") == true,
			tonumber(state.model:GetAttribute("Ritmo")),
			state.model:GetAttribute("CaudaQuieta") == true,
			state.fly
		)
	end
	return nil
end

-- Criaturas soltas no zoo (atributos "Livre", "Centro" e "Raio"): passeiam por todo o terreno,
-- de um ponto ao acaso para outro, param de vez em quando e viram-se com suavidade.
type Walker = {
	center: Vector3,
	radius: number,
	pos: Vector3,
	goal: Vector3,
	yaw: number,
	speed: number,
	pauseUntil: number,
	last: number,
}
local walkers: { [Model]: Walker } = {}
local walkRng = Random.new()

local function pickNext(w: Walker)
	-- Ponto novo ao acaso, nem muito perto nem do outro lado do terreno de uma vez.
	for _ = 1, 6 do
		local goal = w.center
			+ Vector3.new(walkRng:NextNumber(-w.radius, w.radius), 0, walkRng:NextNumber(-w.radius, w.radius))
		local d = (goal - w.pos).Magnitude
		if d > 6 and d < w.radius * 1.4 then
			w.goal = goal
			return
		end
	end
	w.goal = w.center
		+ Vector3.new(walkRng:NextNumber(-w.radius, w.radius), 0, walkRng:NextNumber(-w.radius, w.radius))
end

local function walk(model: Model, state: State, now: number, offset: CFrame?)
	local w = walkers[model]
	if not w then
		local center = model:GetAttribute("Centro")
		if typeof(center) ~= "Vector3" then
			return
		end
		local startPivot = state.base * state.rootOffset:Inverse()
		local start = startPivot.Position
		local newWalker: Walker = {
			center = center,
			radius = tonumber(model:GetAttribute("Raio")) or 24,
			pos = Vector3.new(start.X, center.Y, start.Z),
			goal = Vector3.zero,
			yaw = select(2, startPivot:ToOrientation()),
			speed = walkRng:NextNumber(2, 3.5),
			pauseUntil = now + walkRng:NextNumber(0, 3),
			last = now,
		}
		pickNext(newWalker)
		walkers[model] = newWalker
		w = newWalker
	end
	local walker = w :: Walker
	local dt = math.min(now - walker.last, 0.1)
	walker.last = now
	local moving = false
	-- As maiores dão passos maiores (andam um pouco mais depressa).
	local speed = walker.speed * (0.7 + 0.3 * state.scale)
	if now >= walker.pauseUntil then
		local to = Vector3.new(walker.goal.X - walker.pos.X, 0, walker.goal.Z - walker.pos.Z)
		if to.Magnitude < 0.3 then
			-- Às vezes pára um bocado a ver o movimento; depois escolhe outro ponto.
			if walkRng:NextNumber() < 0.5 then
				walker.pauseUntil = now + walkRng:NextNumber(1, 5)
			end
			pickNext(walker)
		else
			moving = true
			local dir = to.Unit
			walker.pos += dir * math.min(to.Magnitude, speed * dt)
			local wanted = math.atan2(-dir.X, -dir.Z)
			local diff = (wanted - walker.yaw + math.pi) % (2 * math.pi) - math.pi
			walker.yaw += diff * math.min(1, dt * 5)
		end
	end
	local bob = if moving then math.abs(math.sin(now * 9 / state.scale)) * 0.15 * state.scale else 0
	-- Animais: o ciclo do passo acompanha a distância andada (passada ≈ 0,6 × a altura), e o
	-- balanço do corpo segue as patas. Os que nadam (sem pernas) flutuam um pouco acima do chão.
	local rig = state.rig
	if rig then
		local stride = math.max(state.height * state.scale * 0.6, 0.5)
		if moving then
			state.stepPhase += speed * dt / stride * math.pi * 2
		end
		state.moveAmount += ((if moving then 1 else 0) - state.moveAmount) * math.min(1, dt * 4)
		bob = math.abs(math.cos(state.stepPhase)) * 0.04 * state.height * state.scale * state.moveAmount
		if rig.swimmer then
			bob = (1.2 + math.sin(now * 1.3) * 0.25) * state.scale
		end
	end
	-- Pulinho de contente depois de comer (meio segundo).
	local sinceMeal = now - state.fedAt
	if sinceMeal < 0.55 then
		bob += math.sin(sinceMeal / 0.55 * math.pi) * (0.6 + 0.12 * state.height) * state.scale
	end
	state.root.CFrame = CFrame.new(walker.pos.X, walker.pos.Y + bob, walker.pos.Z)
		* CFrame.Angles(0, walker.yaw, 0)
		* state.rootOffset
		* (offset or CFrame.identity)
end

-- Tamanho (atributo "Escala", Comida Intergaláctica): cresce aos poucos até ao valor pedido.
-- O modelo vem do servidor no tamanho normal; aqui é aumentado só no ecrã de cada jogador.
local function grow(model: Model, state: State, dt: number)
	local want = tonumber(model:GetAttribute("Escala")) or 1
	if math.abs(want - state.scale) < 0.001 then
		return
	end
	local step = dt * 0.6
	local scale = if want > state.scale
		then math.min(want, state.scale + step)
		else math.max(want, state.scale - step)
	-- Volta as juntas à pose de base, aumenta tudo e guarda a pose de base nova.
	if state.rig then
		AnimalRig.reset(state.rig)
		state.rig = nil
		state.rigTried = false -- volta a ler o esqueleto no tamanho novo
	end
	for _, m in state.motors do
		m.motor.C0 = m.c0
	end
	local pivot = model:GetPivot()
	model:ScaleTo(state.baseScale * scale)
	model:PivotTo(pivot)
	for _, m in state.motors do
		m.c0 = m.motor.C0
	end
	state.rootOffset = model:GetPivot():ToObjectSpace(state.root.CFrame)
	for _, gui in model:GetDescendants() do
		if gui:IsA("BillboardGui") then
			-- O letreiro fica logo acima do topo real do animal (os baixos e compridos, como o
			-- lagarto, ficavam com ele muito alto se subisse na proporção do tamanho).
			local box, size = model:GetBoundingBox()
			local top = box.Position.Y + size.Y / 2 - state.root.Position.Y
			gui.StudsOffsetWorldSpace = Vector3.new(0, top + 2, 0)
		end
	end
	state.scale = scale
end

function CreatureAnim.start()
	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		local camPos = if camera then camera.CFrame.Position else Vector3.zero
		local now = os.clock()
		for _, model in CollectionService:GetTagged("CriaturaAnimada") do
			if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
				continue
			end
			local state = states[model]
			if not state then
				state = setup(model)
				if not state then
					continue
				end
				states[model] = state
				local fresh = state
				for _, attribute in { "Refeicoes", "Carinhos" } do
					model:GetAttributeChangedSignal(attribute):Connect(function()
						fresh.fedAt = os.clock()
					end)
				end
			end
			local root = state.root
			if (root.Position - camPos).Magnitude > MAX_DISTANCE then
				continue
			end
			local shape = model:GetAttribute("Shape")
			local animate = if type(shape) == "string" then animations[shape] else nil
			local seed = tonumber(model:GetAttribute("Seed")) or 0
			if model:GetAttribute("Float") == true then
				-- No tanque do laboratório: flutua a subir e descer e roda devagar (as juntas mexem na mesma).
				if animate then
					animate(state, now + seed)
				end
				if shape == "Terra" then
					showProgress(model, root, now + seed)
				end
				if root.Anchored then
					local t = now + seed
					root.CFrame = state.base
						* CFrame.new(0, math.sin(t * 1.3) * 0.35, 0)
						* CFrame.Angles(0, t * 0.5, 0)
				end
			elseif model:GetAttribute("Cacador") == true then
				-- Animal caçador na rota (o servidor move-o): o passo acompanha o que andou desde o
				-- último frame; parado, respira e olha à volta.
				local hunter = model.Parent
				-- A farejar: cabeça em baixo (1). A caçar: cabeça erguida para a frente (-0,45).
				local wantSniff = if hunter and hunter:GetAttribute("Caca") == true
					then -0.45
					elseif hunter and hunter:GetAttribute("Farejar") == true then 1
					else 0
				-- Ataque (atributo "Ataque" = hora do golpe): ergue a cabeça e dá o bote para baixo.
				local struck = hunter and tonumber(hunter:GetAttribute("Ataque"))
				local since = if struck then workspace:GetServerTimeNow() - struck else math.huge
				if since >= 0 and since < 0.7 then
					local bite = if since < 0.18 then -0.9 else 1.2
					state.sniff += (bite - state.sniff) * math.min(1, dt * 16)
				else
					state.sniff += (wantSniff - state.sniff) * math.min(1, dt * 3)
				end
				-- A voar (chefes): asas a bater e pernas recolhidas.
				local flying = hunter ~= nil and hunter:GetAttribute("Voar") == true
				state.fly += ((if flying then 1 else 0) - state.fly) * math.min(1, dt * 2.5)
				local p = root.Position
				local last = state.lastPos
				state.lastPos = p
				if last and dt > 0 then
					local dist = Vector3.new(p.X - last.X, 0, p.Z - last.Z).Magnitude
					if dist < 8 then -- (um salto grande é teletransporte, não passo)
						-- A posição chega do servidor aos solavancos: usa-se a velocidade média (suave),
						-- senão as pernas e a cauda aceleravam aos repelões.
						state.speedAvg += (dist / dt - state.speedAvg) * math.min(1, dt * 2.5)
						-- Passada pelo tamanho do animal (o maior lado), e no máximo ~1,6 passos por
						-- segundo: nas investidas rápidas as pernas e a cauda ficavam frenéticas.
						local stride = math.max(state.length * 0.5, 1.5)
						local rate = math.min(state.speedAvg / stride, 1.6)
						state.stepPhase += rate * dt * math.pi * 2
						local want = math.clamp(state.speedAvg / 5, 0, 1) * (1 - state.fly)
						state.moveAmount += (want - state.moveAmount) * math.min(1, dt * 3)
					end
				end
				if animate then
					animate(state, now + seed)
				end
			elseif model:GetAttribute("Livre") == true then
				-- Solta no zoo: cresce se comeu e passeia (as juntas mexem na mesma).
				grow(model, state, dt)
				local offset = if animate then animate(state, now + seed) else nil
				if root.Anchored then
					walk(model, state, now, offset)
				end
			elseif animate then
				local offset = animate(state, now + seed)
				-- Na vitrine (raiz ancorada) o corpo também se mexe; nos braços só as juntas.
				if offset and root.Anchored then
					root.CFrame = state.base * offset
				end
			end
		end
		for model in states do
			if not model.Parent then
				states[model] = nil
				walkers[model] = nil
			end
		end
	end)
end

return CreatureAnim
