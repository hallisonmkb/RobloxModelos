--!strict
-- Mounds: anima no cliente os montes por cavar (etiqueta "MonteVivo"), como se alguma coisa
-- estivesse a tentar sair lá de dentro, sem mostrar o que é. De poucos em poucos segundos há
-- uma de três mexidas, ao acaso:
-- - "empurrão": a lomba sobe, as fendas abrem e brilham por dentro, os torrões saltam e rolam;
-- - "arranhar": tremores rápidos e curtos na lomba e nos torrões, as fendas piscam;
-- - "pancada": o monte inteiro dá um solavanco, as pedrinhas à volta saltam e espirra terra.
-- Entre mexidas, algo anda às voltas por baixo: a terra do buraco revolve-se e desloca-se,
-- levantando a terra da borda por onde passa. Cada cova tem a sua força (atributo "Forca").

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Mounds = {}

local MAX_DISTANCE = 140
local KINDS = { "empurrao", "arranhar", "pancada" }
local DURATION = { empurrao = 0.9, arranhar = 1.2, pancada = 0.45 }

type Piece = { part: BasePart, base: CFrame, size: Vector3, phase: number }
type State = {
	bump: Piece?,
	glow: Piece?,
	light: PointLight?,
	domes: { Piece },
	rim: { Piece },
	cracks: { Piece },
	clods: { Piece },
	pebbles: { Piece },
	spray: ParticleEmitter?,
	seed: number,
	force: number,
	center: Vector3,
	kind: string,
	start: number,
	nextTwitch: number,
	count: number, -- peças que o modelo tinha quando foi preparado
}

local states: { [Model]: State } = {}
local rng = Random.new()

local function piece(part: Instance?): Piece?
	if part and part:IsA("BasePart") then
		return { part = part, base = part.CFrame, size = part.Size, phase = rng:NextNumber(0, 6.28) }
	end
	return nil
end

local function setup(model: Model, now: number): State
	local domes, rim, cracks, clods, pebbles = {}, {}, {}, {}, {}
	for _, child in model:GetChildren() do
		local p = piece(child)
		if not p then
			continue
		end
		if child.Name == "Borda" then
			table.insert(rim, p)
		elseif child.Name == "Terra" or child.Name == "Terra2" or child.Name == "Buraco" then
			table.insert(domes, p)
		elseif child.Name == "Fenda" or child.Name == "FendaGrande" then
			table.insert(cracks, p)
		elseif child.Name == "Torrao" then
			table.insert(clods, p)
		elseif child.Name == "Pedrinha" then
			table.insert(pebbles, p)
		end
	end
	local bump = piece(model:FindFirstChild("Lomba"))
	local spray = bump and bump.part:FindFirstChild("Terra")
	local light = bump and bump.part:FindFirstChild("LuzInterna")
	local seed = tonumber(model:GetAttribute("Seed")) or 0
	return {
		bump = bump,
		glow = piece(model:FindFirstChild("Brilho")),
		light = if light and light:IsA("PointLight") then light else nil,
		domes = domes,
		rim = rim,
		cracks = cracks,
		clods = clods,
		pebbles = pebbles,
		spray = if spray and spray:IsA("ParticleEmitter") then spray else nil,
		seed = seed,
		force = tonumber(model:GetAttribute("Forca")) or 1,
		center = if bump then bump.base.Position else model:GetPivot().Position,
		kind = "",
		start = -math.huge,
		nextTwitch = now + (seed % 3),
		count = #model:GetChildren(),
	}
end

-- 0 → 1 → 0 ao longo da mexida (k de 0 a 1).
local function hump(k: number): number
	return if k >= 0 and k <= 1 then math.sin(k * math.pi) else 0
end

-- Repõe as peças na posição e tamanho de repouso (antes de voltar a preparar o modelo).
local function restore(state: State)
	local function back(p: Piece?)
		if p and p.part.Parent then
			p.part.CFrame = p.base
			p.part.Size = p.size
		end
	end
	back(state.bump)
	back(state.glow)
	for _, list in { state.domes, state.rim, state.cracks, state.clods, state.pebbles } do
		for _, p in list do
			back(p)
		end
	end
end

local function animate(state: State, now: number)
	if now >= state.nextTwitch then
		state.kind = KINDS[rng:NextInteger(1, #KINDS)]
		state.start = now
		-- Às vezes duas mexidas seguidas (como quem tenta de novo), às vezes uma pausa.
		state.nextTwitch = now
			+ DURATION[state.kind]
			+ (if rng:NextNumber() < 0.35 then 0.25 else rng:NextNumber(0.8, 2.5))
		if state.spray and state.kind ~= "arranhar" then
			state.spray:Emit(
				math.floor(
					rng:NextInteger(8, 16) * state.force * (if state.kind == "pancada" then 1.5 else 1)
				)
			)
		end
	end
	local f = state.force
	local kind = state.kind
	local k = (now - state.start) / (DURATION[kind] or 1)
	local active = k >= 0 and k <= 1
	local push = if active and kind == "empurrao" then hump(k) else 0
	local scratch = if active and kind == "arranhar" then hump(k) else 0
	local knock = if active and kind == "pancada" then hump(k) else 0
	local t = now + state.seed

	-- Algo anda às voltas por baixo do buraco: a lomba de terra desloca-se devagar num caminho
	-- irregular, sempre a revolver; no empurrão sobe e incha muito; ao arranhar treme depressa.
	local bump = state.bump
	local under = state.center
	if bump then
		local reach = bump.size.X * 0.2
		local crawl = Vector3.new(
			math.cos(t * 0.9) * reach + math.sin(t * 2.3) * reach * 0.3,
			0,
			math.sin(t * 1.3) * reach + math.cos(t * 1.7) * reach * 0.3
		)
		local churn = 0.06 * math.sin(t * 4) + 0.03 * math.sin(t * 7.3)
		local jitter = scratch * 0.22 * f * math.sin(t * 60)
		bump.part.Size = bump.size * (1 + 0.08 * math.sin(t * 3) + 0.6 * push * f)
		bump.part.CFrame = (bump.base + crawl)
			* CFrame.new(jitter, churn + (1.0 * push + 0.3 * knock) * f, jitter * 0.7)
			* CFrame.Angles(jitter * 0.6 + churn * 0.5, 0, -jitter * 0.6)
		under = bump.base.Position + crawl
	end

	-- Terra solta da borda: levanta quando o que está por baixo passa perto, e abre para fora
	-- em onda no empurrão.
	for i, r in state.rim do
		local pos = r.base.Position
		local out = (pos - state.center) * Vector3.new(1, 0, 1)
		local outDir = if out.Magnitude > 0.01 then out.Unit else Vector3.new(1, 0, 0)
		local near = math.max(0, 1 - ((pos - under) * Vector3.new(1, 0, 1)).Magnitude / 2.5)
		local wave = if active and kind == "empurrao" then hump(k * 1.4 - i * 0.03) else 0
		local shake = scratch * 0.1 * math.sin(t * 50 + r.phase)
		r.part.CFrame = r.base
			+ outDir * (0.4 * wave * f + shake)
			+ Vector3.new(0, near * 0.15 + 0.3 * wave * f + knock * 0.2 * f, 0)
	end

	-- Cova inteira: solavanco na pancada.
	for _, d in state.domes do
		local jolt = knock * 0.25 * f
		d.part.CFrame = d.base * CFrame.new(jolt * math.sin(t * 40), jolt, 0)
	end

	-- Fendas: abrem muito no empurrão; piscam ao arranhar.
	for _, c in state.cracks do
		local open = math.max(push, scratch * (0.5 + 0.5 * math.sin(t * 25 + c.phase)))
		c.part.Size = Vector3.new(c.size.X * (1 + 2.5 * open * f), c.size.Y, c.size.Z * (1 + 0.2 * open))
	end

	-- Torrões: sempre a remexer um pouco; no empurrão voam para cima e caem para fora a rodar.
	for i, c in state.clods do
		local delay = (i - 1) * 0.07
		local hop = if active and kind == "empurrao" then hump((k - delay) / 0.75) else 0
		local out = (c.base.Position - state.center) * Vector3.new(1, 0, 1)
		local outDir = if out.Magnitude > 0.01 then out.Unit else Vector3.new(1, 0, 0)
		local near = math.max(0, 1 - ((c.base.Position - under) * Vector3.new(1, 0, 1)).Magnitude / 1.8)
		local wobble = 0.05 * math.sin(t * 6 + c.phase) + near * 0.25
		local shake = scratch * 0.14 * math.sin(t * 55 + c.phase)
		c.part.CFrame = (
			c.base
			+ outDir * hop * 1.2 * f
			+ Vector3.new(shake, wobble + hop * 1.8 * f + knock * 0.45 * f, shake)
		) * CFrame.Angles(hop * 4 + near * 0.4, 0, hop * 2.5)
	end

	-- Pedrinhas no chão: saltam desencontradas na pancada.
	for i, p in state.pebbles do
		local hop = if active and kind == "pancada" then hump(k * 1.3 - i * 0.05) else 0
		p.part.CFrame = p.base * CFrame.new(0, hop * 1.0 * f, 0) * CFrame.Angles(hop * 3, 0, 0)
	end

	-- Brilho e luz de dentro: pulsam e acendem quando algo mexe.
	local glow = state.glow
	local flare = math.max(push, knock, scratch * 0.6)
	if glow then
		glow.part.Transparency = 0.35 + 0.2 * math.sin(t * 3) - 0.3 * flare
		glow.part.CFrame = glow.base * CFrame.new(0, 0.4 * push * f, 0)
	end
	if state.light then
		state.light.Brightness = 0.4 + 0.3 * math.sin(t * 3) + 3 * flare
	end
end

function Mounds.start()
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		local camPos = if camera then camera.CFrame.Position else Vector3.zero
		local now = os.clock()
		for _, model in CollectionService:GetTagged("MonteVivo") do
			if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
				continue
			end
			local state = states[model]
			-- Com streaming, as peças podem chegar depois do modelo: se o número mudou, prepara de novo.
			if state and #model:GetChildren() ~= state.count then
				restore(state)
				state = nil
			end
			if not state then
				state = setup(model, now)
				states[model] = state
			end
			if (state.center - camPos).Magnitude <= MAX_DISTANCE then
				animate(state, now)
			end
		end
		for model in states do
			if not model.Parent then
				states[model] = nil
			end
		end
	end)
end

return Mounds
