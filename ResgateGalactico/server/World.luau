--!strict
-- World: constrói o mapa por código ao iniciar o servidor. Nada precisa ser montado no Studio.
-- Estação (laboratório, melhorias, portais), praça dos zoos, rotas dos ETs e os planetas.
-- Outros módulos chamam World.get() para receber as referências (o mapa é construído uma vez só).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Trees = require(script.Parent:WaitForChild("Models"):WaitForChild("Trees"))
local SpaceStation = require(script.Parent:WaitForChild("Models"):WaitForChild("SpaceStation"))

export type Plot = {
	Model: Model,
	Center: Vector3,
	Release: ProximityPrompt, -- entrada do zoo (soltar a criatura)
	ReleaseAnywhere: ProximityPrompt, -- "Soltar" que o cliente leva para junto do dono, dentro do lote
	Slots: { CFrame },
	Pedestals: { BasePart },
	Sign: TextLabel,
	Photo: ImageLabel, -- foto redonda do dono, por cima da entrada
	Creatures: Folder,
}

export type Refs = {
	Folder: Folder,
	StationSpawn: CFrame,
	PlanetSpawns: { CFrame }, -- chegada a cada planeta
	LabPrompt: ProximityPrompt,
	CollectPrompt: ProximityPrompt,
	PortalPrompts: { ProximityPrompt }, -- um portal por planeta
	ReturnPrompts: { ProximityPrompt },
	UpgradePrompts: { [string]: ProximityPrompt },
	Plots: { Plot },
	Mounds: { Folder }, -- montes de escavação de cada planeta
	Effects: Folder,
	Obstacles: { { Obstacle } }, -- pedras e árvores de cada rota (os ETs contornam-nas)
}

local World = {}

local H = Config.World.Height
local refs: Refs? = nil

-- Peça ancorada simples.
function World.part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Modelo importado (ex.: da Creator Store) no ServerStorage com o nome "name" (procura em qualquer
-- pasta do ServerStorage). Devolve uma cópia sem scripts, ancorada, com "wanted" studs de largura
-- (ou de altura, se byHeight) e o pivô no centro, ou nil se não existir (usa-se o feito por código).
-- collide = true deixa as peças sólidas (obstáculos).
function World.importedModel(name: string, wanted: number, byHeight: boolean?, collide: boolean?): Model?
	local storage = game:GetService("ServerStorage")
	local source = storage:FindFirstChild(name, true)
	if not source then
		-- Sem olhar a maiúsculas ("portal1" serve para "Portal1").
		local lowered = name:lower()
		for _, d in storage:GetDescendants() do
			if d.Name:lower() == lowered and (d:IsA("Model") or d:IsA("BasePart")) then
				source = d
				break
			end
		end
	end
	if not source then
		return nil
	end
	local copy = source:Clone()
	local model: Model
	if copy:IsA("Model") then
		model = copy
	else
		model = Instance.new("Model")
		copy.Parent = model
	end
	model.Name = name .. "Importado"
	for _, d in model:GetDescendants() do
		local junk = d:IsA("LuaSourceContainer")
			or d:IsA("Humanoid")
			or d:IsA("AnimationController")
			or d:IsA("SpawnLocation") -- (o modelo "Portal" traz um: os jogadores nasceriam lá)
		if junk or d:IsA("JointInstance") or d:IsA("Constraint") then
			d:Destroy()
		end
	end
	local parts = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = collide == true
			d.CanTouch = false
			d.CanQuery = collide == true
			d.Massless = true
			parts += 1
		end
	end
	if parts == 0 then
		model:Destroy()
		return nil
	end
	model.PrimaryPart = nil -- caixa alinhada com o mundo (não com a peça principal)
	local cf, size = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(cf.Position)
	local current = if byHeight then size.Y else math.max(size.X, size.Z)
	if current > 0 then
		model:ScaleTo(model:GetScale() * wanted / current)
	end
	return model
end

-- Grupo de cenário importado (Model ou pasta com peças, ex.: o embondeiro com pedras e arbustos):
-- cópia sem scripts, ancorada, com "height" studs de altura e o pivô no centro da base. As peças
-- grandes (tronco, pedras) são sólidas; as pequenas (fetos, ervas) deixam-se atravessar.
local function findStored(name: string): Instance?
	local storage = game:GetService("ServerStorage")
	local source = storage:FindFirstChild(name, true)
	if not source then
		for _, d in storage:GetDescendants() do
			if d.Name:lower() == name:lower() then
				return d
			end
		end
	end
	return source
end

-- Peças de um grupo importado cujo nome tem uma das palavras (ex.: só as árvores "Tree1",
-- "Tree2"... da pasta "Savanna"). Se o grupo for só um modelo lá dentro, procura nele.
function World.importedPieces(name: string, words: { string }): { Instance }
	local group = findStored(name)
	local found: { Instance } = {}
	if not group then
		return found
	end
	local children = group:GetChildren()
	if #children == 1 and (children[1]:IsA("Model") or children[1]:IsA("Folder")) then
		children = children[1]:GetChildren()
	end
	for _, child in children do
		local lower = child.Name:lower()
		for _, w in words do
			if lower:find(w, 1, true) and (child:IsA("Model") or child:IsA("BasePart")) then
				table.insert(found, child)
				break
			end
		end
	end
	return found
end

function World.importedGroup(name: string | Instance, height: number): Model?
	local source = if typeof(name) == "Instance" then name else findStored(name :: string)
	if not source or not (source:IsA("Model") or source:IsA("Folder") or source:IsA("BasePart")) then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = source.Name .. "Importado"
	local copy = source:Clone()
	if copy:IsA("Folder") or copy:IsA("Model") then
		for _, child in copy:GetChildren() do
			child.Parent = model
		end
		copy:Destroy()
	else
		copy.Parent = model
	end
	local parts = 0
	for _, d in model:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("Humanoid")
			or d:IsA("JointInstance")
			or d:IsA("Constraint")
			or d:IsA("SpawnLocation")
		then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			parts += 1
		end
	end
	if parts == 0 then
		model:Destroy()
		return nil
	end
	local cf, size = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
	if size.Y > 0 then
		model:ScaleTo(model:GetScale() * height / size.Y)
	end
	-- Depois de escalar: só as peças grandes e visíveis são sólidas.
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = d.Size.Magnitude > 4 and d.Transparency < 0.5
			d.CanQuery = d.CanCollide
		end
	end
	return model
end

-- Ponto mais baixo (Y) de um modelo, medido nos cantos de cada peça visível já rodada (a caixa do
-- GetBoundingBox segue a rotação da peça principal e conta peças invisíveis, e pode enganar).
function World.lowestY(model: Model): number
	local low = math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local h = d.Size / 2
			for _, c in
				{
					Vector3.new(h.X, h.Y, h.Z),
					Vector3.new(h.X, h.Y, -h.Z),
					Vector3.new(h.X, -h.Y, h.Z),
					Vector3.new(h.X, -h.Y, -h.Z),
					Vector3.new(-h.X, h.Y, h.Z),
					Vector3.new(-h.X, h.Y, -h.Z),
					Vector3.new(-h.X, -h.Y, h.Z),
					Vector3.new(-h.X, -h.Y, -h.Z),
				}
			do
				low = math.min(low, (d.CFrame * c).Y)
			end
		end
	end
	return low
end

-- Base real de um modelo importado: lança uma grelha de raios de baixo para cima contra a forma
-- do modelo e devolve o Y mais baixo onde bate. Serve para malhas inclinadas dentro da peça, em
-- que a caixa da peça desce muito abaixo da malha. Se nenhum raio bater, usa World.lowestY.
-- (O modelo tem de estar no Workspace e com CanQuery ligado.)
function World.scanBottom(model: Model): number
	local fallback = World.lowestY(model)
	local cf, size = model:GetBoundingBox()
	local half = size / 2
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = cf * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)
				minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
				minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	local startY = fallback - 1
	local reach = Vector3.new(0, size.Magnitude + 2, 0)
	local best = math.huge
	local n = 8
	for ix = 0, n do
		for iz = 0, n do
			local x = minX + (maxX - minX) * ix / n
			local z = minZ + (maxZ - minZ) * iz / n
			local hit = workspace:Raycast(Vector3.new(x, startY, z), reach, params)
			if hit then
				best = math.min(best, hit.Position.Y)
			end
		end
	end
	return if best < math.huge then best else fallback
end

-- Disco voador importado: ServerStorage > "DiscoVoador", com "diameter" studs de largura.
function World.importedSaucer(diameter: number): Model?
	return World.importedModel("DiscoVoador", diameter)
end

-- Cilindro deitado no chão (no Roblox, o eixo do cilindro é o X; aqui fica na vertical).
function World.disc(
	parent: Instance,
	name: string,
	center: Vector3,
	radius: number,
	thickness: number,
	color: Color3,
	material: Enum.Material?
): Part
	return World.part(
		parent,
		name,
		Vector3.new(thickness, radius * 2, radius * 2),
		CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		Enum.PartType.Cylinder
	)
end

-- Texto flutuante por cima de uma peça.
function World.label(
	adornee: BasePart,
	text: string,
	offsetY: number,
	width: number?,
	color: Color3?
): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(width or 220, 50)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 150
	gui.Adornee = adornee
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.3
	t.Text = text
	t.Parent = gui
	gui.Parent = adornee
	return t
end

function World.prompt(
	parent: Instance,
	name: string,
	action: string,
	object: string,
	hold: number?
): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function setupLighting()
	Lighting.ClockTime = 0 -- noite: o céu fica cheio de estrelas
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(110, 110, 135)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 175)
end

local function buildStation(folder: Folder)
	local st = Config.World.Station
	local c = st.Center
	local model = Instance.new("Model")
	model.Name = "Estacao"
	model.Parent = folder

	World.disc(
		model,
		"Borda",
		c - Vector3.new(0, 2.2, 0),
		st.Radius + 1,
		3.6,
		Color3.fromRGB(0, 200, 255),
		Enum.Material.Neon
	)
	World.disc(
		model,
		"Piso",
		c - Vector3.new(0, 2, 0),
		st.Radius,
		4,
		SpaceStation.FLOOR,
		Enum.Material.SmoothPlastic
	)
	SpaceStation.discSeams(model, c, st.Radius)
	-- Braços com painéis solares nas diagonais livres (entre o caminho da Lua e os outros).
	for _, s in { -1, 1 } do
		local dir = Vector3.new(s, 0, -1).Unit
		SpaceStation.arm(model, c + dir * (st.Radius - 2) - Vector3.new(0, 2.5, 0), dir, 140)
	end

	-- Spawn (os outros SpawnLocation do lugar são desligados).
	-- Outros SpawnLocation que haja no place (ex.: vindos com modelos da Toolbox): desligados e
	-- escondidos (o quadrado cinzento com uma estrela), com o caminho no Output para os apagar.
	for _, d in workspace:GetDescendants() do
		if d:IsA("SpawnLocation") then
			d.Enabled = false
			d.Transparency = 1
			d.CanCollide = false
			for _, decal in d:GetChildren() do
				if decal:IsA("Decal") then
					decal.Transparency = 1
				end
			end
			print(`[World] SpawnLocation a mais escondido: {d:GetFullName()} (pode apagá-lo no Explorer)`)
		end
	end
	local spawnPos = c + Vector3.new(0, 0.5, 30)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnEstacao"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(spawnPos)
	-- Invisível: os jogadores nascem aqui, mas não se vê nenhum quadrado no chão.
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = model

	-- Laboratório.
	local labPos = c + Vector3.new(-30, 0, -15)
	local labBase = World.part(
		model,
		"Laboratorio",
		Vector3.new(14, 1, 14),
		CFrame.new(labPos + Vector3.new(0, 0.5, 0)),
		Color3.fromRGB(40, 45, 60),
		Enum.Material.Metal
	)
	local tank = World.part(
		model,
		"Tanque",
		Vector3.new(8, 7, 7),
		CFrame.new(labPos + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(80, 255, 200),
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	tank.Transparency = 0.45
	World.disc(
		model,
		"TampaLab",
		labPos + Vector3.new(0, 9.2, 0),
		4,
		0.6,
		Color3.fromRGB(80, 255, 200),
		Enum.Material.Neon
	)
	-- Letreiro preso à base (e não ao tanque): o tanque está deitado a 90° e o deslocamento do
	-- letreiro segue a rotação da peça, por isso saía para o lado em vez de ficar por cima.
	World.label(labBase, "LABORATÓRIO", 11.5, 260, Color3.fromRGB(120, 255, 210))
	local labPrompt = World.prompt(labBase, "Descontaminar", "Descontaminar", "Laboratório", 0.5)
	-- Recolher uma criatura já revelada para a levar ao zoo nos braços.
	local collectPrompt = World.prompt(tank, "Recolher", "Pegar criatura", "Laboratório", 0.3)
	collectPrompt.UIOffset = Vector2.new(0, 60)

	-- Terminais de melhoria.
	local upgradePrompts: { [string]: ProximityPrompt } = {}
	for i, system in Config.Upgrades.Order do
		local pos = c + Vector3.new(14 + (i - 1) * 10, 0, -15)
		local console = World.part(
			model,
			"Terminal_" .. system,
			Vector3.new(6, 4, 3),
			CFrame.new(pos + Vector3.new(0, 2, 0)),
			Color3.fromRGB(50, 55, 75),
			Enum.Material.Metal
		)
		World.part(
			model,
			"Tela_" .. system,
			Vector3.new(5, 2.5, 0.3),
			CFrame.new(pos + Vector3.new(0, 2.6, 1.6)),
			Color3.fromRGB(255, 200, 60),
			Enum.Material.Neon
		)
		-- (O nome do terminal está no painel por cima dele, client/UpgradeBoards: o letreiro amarelo
		-- que havia aqui sobrepunha-se aos dos vizinhos.)
		upgradePrompts[system] =
			World.prompt(console, "Upgrade_" .. system, "Melhorar", (Config.Upgrades :: any)[system].Label)
	end

	-- Um portal para cada planeta.
	local portalPrompts: { ProximityPrompt } = {}
	-- Cada portal fica do lado da saída do caminho do seu planeta: Lua a sul (-Z), Savana a
	-- leste (+X) e Glacius a oeste (-X), junto ao Caminho Arco-íris.
	local portalSpots = { Vector3.new(32, 0, -38), Vector3.new(38, 0, 22), Vector3.new(-38, 0, 22) }
	local portalColors =
		{ Color3.fromRGB(170, 80, 255), Color3.fromRGB(255, 150, 60), Color3.fromRGB(150, 230, 255) }
	for i, planet in Config.Planets do
		local portalPos = c + (portalSpots[i] or Vector3.new(0, 0, 40 + i * 10))
		local color = portalColors[i] or Color3.fromRGB(170, 80, 255)
		-- Arco metálico com vórtice (Models/SpaceStation); o vórtice leva o letreiro e o botão.
		-- Modelos "Portal1" / "Portal2" no ServerStorage (Creator Store, "Teleport Portal"), se
		-- existirem: alternam entre os portais e a parte colorida ganha a cor do planeta.
		local portalCfg = (Config.World :: any).Portal or {}
		-- De frente para quem está na estação a olhar para o início do caminho deste planeta
		-- (aponta para o lado da estação, ao longo do caminho); sem caminho, para o centro.
		local facing = c
		for routeIndex, route in Config.World.Routes do
			if route.Planet == i then
				facing = portalPos + World.routeHomeDir(routeIndex) * 10
			end
		end
		local variant = "Portal" .. ((i - 1) % 2 + 1)
		local importedPortal = World.importedModel(variant, portalCfg.Height or 17, true, true) -- sólido
			or World.importedModel(
				if variant == "Portal1" then "Portal2" else "Portal1",
				portalCfg.Height or 17,
				true,
				true
			)
		if importedPortal and portalCfg.Tint ~= false then
			-- Partes coloridas (vermelho/azul do modelo) com a cor deste planeta; o cinzento fica.
			local hue = color:ToHSV()
			local function recolor(c3: Color3): Color3
				local _, s, v = c3:ToHSV()
				if s > 0.3 and v > 0.2 then
					return Color3.fromHSV(hue, math.max(s, 0.5), v)
				end
				return c3
			end
			for _, d in importedPortal:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Light") then
					(d :: any).Color = recolor((d :: any).Color)
				elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
					d.Color = ColorSequence.new(color)
				end
			end
		end
		local ring = SpaceStation.portal(
			model,
			"Portal" .. i,
			portalPos,
			color,
			facing,
			importedPortal,
			portalCfg.Yaw,
			portalCfg.Plain == true
		)
		-- Modelo importado: a malha pode começar acima do fundo da caixa (ficava a flutuar). Mede a
		-- base real com raios e pousa-o no chão (Sink = studs a mais para dentro do chão).
		local portalModel = ring.Parent
		if portalModel and portalModel:IsA("Model") and importedPortal then
			local holder = portalModel.Parent
			local queryOff: { BasePart } = {}
			for _, d in importedPortal:GetDescendants() do
				if d:IsA("BasePart") and not d.CanQuery then
					d.CanQuery = true
					table.insert(queryOff, d)
				end
			end
			portalModel.Parent = workspace
			local bottom = World.scanBottom(importedPortal)
			portalModel.Parent = holder
			for _, p in queryOff do
				p.CanQuery = false
			end
			local drop = bottom - portalPos.Y + (portalCfg.Sink or 0)
			portalModel:PivotTo(portalModel:GetPivot() - Vector3.new(0, drop, 0))
		end
		local unlock = (planet :: any).Unlock
		local text = `PORTAL: {planet.Name:upper()}`
		if unlock and unlock.Nave then
			text ..= ` (Mochila-Jato {unlock.Nave})`
		end
		World.label(ring, text, 9, 320, color:Lerp(Color3.new(1, 1, 1), 0.4))
		local price = Config.Travel.PortalPrice[i] or 0
		local action = if price > 0 then `Viajar ({price} CR)` else "Viajar"
		local prompt = World.prompt(ring, "Portal", action, `Portal para {planet.Name}`)
		prompt:SetAttribute("Planet", i)
		portalPrompts[i] = prompt
	end

	return CFrame.new(spawnPos + Vector3.new(0, 4, 0)),
		labPrompt,
		collectPrompt,
		portalPrompts,
		upgradePrompts
end

local ENCLOSURE_FRAME = Color3.fromRGB(236, 240, 246) -- branco frio, como as montras da referência
local ENCLOSURE_TRIM = Color3.fromRGB(150, 220, 255) -- luz azul-gelo

-- Montra futurista à volta de cada zoo (inspirada na referência do utilizador): base branca com
-- uma faixa de luz azul, vidro alto e limpo com perfis finos, beiral branco por cima com luzes
-- embutidas por baixo, cantos arredondados e, na entrada (-Z), um portal curvo branco com a orla
-- de dentro a brilhar.
local function buildEnclosure(
	parent: Instance,
	c: Vector3,
	sizeX: number,
	sizeZ: number,
	gate: number,
	height: number
)
	local model = Instance.new("Model")
	model.Name = "CercaDoZoo"
	model.Parent = parent
	local white = ENCLOSURE_FRAME
	local glow = ENCLOSURE_TRIM
	local glassColor = Color3.fromRGB(215, 235, 255)
	local hx, hz = sizeX / 2, sizeZ / 2
	local cornerR = 4 -- raio dos cantos arredondados

	local function noCollide(p: BasePart)
		p.CanCollide = false
		p.CastShadow = false
	end

	-- Troço reto de montra de "a" a "b" (sem os cantos).
	local function wall(a: Vector3, b: Vector3)
		local length = (b - a).Magnitude
		if length < 0.5 then
			return
		end
		local mid = (a + b) / 2
		local look = CFrame.lookAt(mid, mid + (b - a).Unit)
		local function piece(
			name: string,
			size: Vector3,
			y: number,
			out: number,
			color: Color3,
			material: Enum.Material
		): BasePart
			return World.part(model, name, size, look * CFrame.new(out, y, 0), color, material)
		end
		piece("Base", Vector3.new(1.6, 0.9, length), 0.45, 0, white, Enum.Material.SmoothPlastic)
		noCollide(piece("LuzBase", Vector3.new(1.65, 0.15, length), 0.95, 0, glow, Enum.Material.Neon))
		local pane = piece(
			"Vidro",
			Vector3.new(0.25, height - 1.9, length),
			0.9 + (height - 1.9) / 2,
			0,
			glassColor,
			Enum.Material.SmoothPlastic -- "Glass" esconde as peças transparentes atrás (linhas, pedestais)
		)
		pane.Transparency = 0.72
		pane.Reflectance = 0.25
		-- Beiral: faixa branca mais funda, com luzes embutidas por baixo.
		piece("Beiral", Vector3.new(3, 0.9, length), height, -0.6, white, Enum.Material.SmoothPlastic)
		noCollide(
			piece("LuzBeiral", Vector3.new(0.25, 0.1, length), height - 0.5, -1.6, glow, Enum.Material.Neon)
		)
		local lamps = math.floor(length / 6)
		for i = 1, lamps do
			local z = -length / 2 + (i - 0.5) * length / lamps
			local lamp = World.part(
				model,
				"Foco",
				Vector3.new(0.6, 0.08, 0.6),
				look * CFrame.new(-1.2, height - 0.5, z),
				Color3.fromRGB(255, 255, 255),
				Enum.Material.Neon
			)
			noCollide(lamp)
		end
		-- Perfis finos a dividir o vidro.
		local mullions = math.max(1, math.floor(length / 9))
		for i = 1, mullions - 1 do
			local z = -length / 2 + i * length / mullions
			World.part(
				model,
				"Perfil",
				Vector3.new(0.35, height - 1.9, 0.3),
				look * CFrame.new(0, 0.9 + (height - 1.9) / 2, z),
				white,
				Enum.Material.Metal
			)
		end
	end

	-- Canto arredondado (quarto de círculo em segmentos) à volta de "corner", entre os ângulos a0 e a1.
	local function roundCorner(corner: Vector3, a0: number, a1: number)
		local segments = 5
		for i = 1, segments do
			local t0 = a0 + (a1 - a0) * (i - 1) / segments
			local t1 = a0 + (a1 - a0) * i / segments
			local p0 = corner + Vector3.new(math.cos(t0), 0, math.sin(t0)) * cornerR
			local p1 = corner + Vector3.new(math.cos(t1), 0, math.sin(t1)) * cornerR
			wall(p0, p1)
		end
	end

	local front, back = c.Z - hz, c.Z + hz
	local left, right = c.X - hx, c.X + hx
	-- Lados retos (encurtados pelos cantos).
	wall(Vector3.new(left + cornerR, c.Y, back), Vector3.new(right - cornerR, c.Y, back))
	wall(Vector3.new(left, c.Y, front + cornerR), Vector3.new(left, c.Y, back - cornerR))
	wall(Vector3.new(right, c.Y, front + cornerR), Vector3.new(right, c.Y, back - cornerR))
	wall(Vector3.new(left + cornerR, c.Y, front), Vector3.new(c.X - gate / 2, c.Y, front))
	wall(Vector3.new(c.X + gate / 2, c.Y, front), Vector3.new(right - cornerR, c.Y, front))
	-- Quatro cantos arredondados.
	roundCorner(Vector3.new(left + cornerR, c.Y, front + cornerR), math.pi, math.pi * 1.5)
	roundCorner(Vector3.new(right - cornerR, c.Y, front + cornerR), math.pi * 1.5, math.pi * 2)
	roundCorner(Vector3.new(right - cornerR, c.Y, back - cornerR), 0, math.pi * 0.5)
	roundCorner(Vector3.new(left + cornerR, c.Y, back - cornerR), math.pi * 0.5, math.pi)

	-- Portal da entrada: arco branco grosso em meia-lua, com a orla de dentro a brilhar.
	local radius = gate / 2 + 1
	local base = Vector3.new(c.X, c.Y + 0.9, front)
	local segments = 16
	for i = 1, segments do
		local t0 = math.pi * (i - 1) / segments
		local t1 = math.pi * i / segments
		local function at(t: number, r: number): Vector3
			return base + Vector3.new(math.cos(t) * r, math.sin(t) * r * (height + 2) / radius, 0)
		end
		local o0, o1 = at(t0, radius + 0.8), at(t1, radius + 0.8)
		World.part(
			model,
			"Portal",
			Vector3.new(2.4, 1.6, (o1 - o0).Magnitude + 0.15),
			CFrame.lookAt((o0 + o1) / 2, o1, Vector3.zAxis),
			white,
			Enum.Material.SmoothPlastic
		)
		local i0, i1 = at(t0, radius - 0.1), at(t1, radius - 0.1)
		noCollide(
			World.part(
				model,
				"PortalLuz",
				Vector3.new(1.8, 0.35, (i1 - i0).Magnitude + 0.1),
				CFrame.lookAt((i0 + i1) / 2, i1, Vector3.zAxis),
				glow,
				Enum.Material.Neon
			)
		)
	end
end

-- Portal de entrada da praça dos zoos (virado para a estação): dois pilares e um arco com o nome.
local function buildPlazaArch(parent: Instance, area: { Center: Vector3, Size: Vector2 })
	local model = Instance.new("Model")
	model.Name = "PortalDosZoos"
	model.Parent = parent
	local frame = ENCLOSURE_FRAME
	local trim = ENCLOSURE_TRIM
	local c = area.Center
	local front = c.Z - area.Size.Y / 2
	local gate = 40
	local height = 12
	for _, s in { -1, 1 } do
		World.part(
			model,
			"PilarEntrada",
			Vector3.new(height + 8, 4, 4),
			CFrame.new(c.X + s * gate / 2, c.Y + (height + 8) / 2, front) * CFrame.Angles(0, 0, math.rad(90)),
			frame,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
	end
	local arch = World.part(
		model,
		"ArcoEntrada",
		Vector3.new(gate + 4, 3, 3),
		CFrame.new(c.X, c.Y + height + 7, front),
		frame,
		Enum.Material.SmoothPlastic
	)
	World.part(
		model,
		"ArcoLuz",
		Vector3.new(gate + 4.2, 0.4, 3.2),
		CFrame.new(c.X, c.Y + height + 5.4, front),
		trim,
		Enum.Material.Neon
	).CanCollide =
		false
	World.label(arch, "ZOOLÓGICO GALÁCTICO", 3, 520, Color3.fromRGB(255, 200, 230))
end

local function buildZooArea(folder: Folder): { Plot }
	local area = Config.World.ZooArea
	local model = Instance.new("Model")
	model.Name = "PracaDosZoos"
	model.Parent = folder
	-- Chão claro de painéis com janelas de vidro no corredor entre as duas filas de zoos: por
	-- baixo vê-se a Terra. Atrás da praça, uma treliça comprida com painéis solares.
	local ac = area.Center
	local band = { ac.Z - 10, ac.Z + 10 }
	local windows = {}
	for _, span in { { -120, -64 }, { -28, 28 }, { 64, 120 } } do
		table.insert(
			windows,
			{ MinX = ac.X + span[1], MaxX = ac.X + span[2], MinZ = band[1], MaxZ = band[2] }
		)
	end
	-- Cada lote de zoo tem o chão todo de vidro (64 × 64, nos mesmos sítios dos terrenos abaixo).
	for _, offset in Config.Zoo.PlotOffsets do
		table.insert(windows, {
			MinX = ac.X + offset.X - 32,
			MaxX = ac.X + offset.X + 32,
			MinZ = ac.Z + offset.Y - 32,
			MaxZ = ac.Z + offset.Y + 32,
		})
	end
	SpaceStation.floor(
		model,
		ac.X - area.Size.X / 2,
		ac.X + area.Size.X / 2,
		ac.Z - area.Size.Y / 2,
		ac.Z + area.Size.Y / 2,
		ac.Y,
		windows
	)
	local back = Vector3.new(ac.X, ac.Y - 2.5, ac.Z + area.Size.Y / 2 + 3)
	for _, s in { -1, 1 } do
		SpaceStation.arm(model, back, Vector3.new(s, 0, 0), 170)
	end
	buildPlazaArch(model, area)

	local plots: { Plot } = {}
	for index, offset in Config.Zoo.PlotOffsets do
		do
			if index > Config.Zoo.Plots then
				break
			end
			local center = area.Center + Vector3.new(offset.X, 0, offset.Y)
			local plotModel = Instance.new("Model")
			plotModel.Name = "Zoo" .. (#plots + 1)
			plotModel.Parent = model
			-- Marca do terreno, invisível: o chão do lote é a janela de vidro do chão da praça.
			local plotFloor = World.part(
				plotModel,
				"Terreno",
				Vector3.new(64, 0.4, 64),
				CFrame.new(center + Vector3.new(0, 0.2, 0)),
				Color3.fromRGB(58, 80, 112),
				Enum.Material.SmoothPlastic
			)
			plotFloor.Transparency = 1
			plotFloor.CanCollide = false
			plotFloor.CanQuery = false

			-- Letreiro do dono por cima da entrada do zoo, ao centro: foto redonda e o nome por baixo.
			local signAnchor = World.part(
				plotModel,
				"Placa",
				Vector3.one,
				CFrame.new(center + Vector3.new(0, 26, -34)),
				Color3.new(1, 1, 1)
			)
			signAnchor.Transparency = 1
			signAnchor.CanCollide = false
			signAnchor.CanQuery = false
			signAnchor.CanTouch = false
			local board = Instance.new("BillboardGui")
			board.Name = "LetreiroDono"
			board.Size = UDim2.fromOffset(240, 146)
			board.MaxDistance = 220
			board.LightInfluence = 0
			board.Adornee = signAnchor
			local photo = Instance.new("ImageLabel")
			photo.Name = "Foto"
			photo.AnchorPoint = Vector2.new(0.5, 0)
			photo.Position = UDim2.fromScale(0.5, 0)
			photo.Size = UDim2.fromOffset(84, 84)
			photo.BackgroundColor3 = Color3.fromRGB(30, 40, 60)
			photo.Image = ""
			photo.Visible = false
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(1, 0)
			round.Parent = photo
			local ring = Instance.new("UIStroke")
			ring.Color = Color3.fromRGB(150, 255, 230)
			ring.Thickness = 3
			ring.Parent = photo
			photo.Parent = board
			local sign = Instance.new("TextLabel")
			sign.Name = "Nome"
			sign.AnchorPoint = Vector2.new(0.5, 1)
			sign.Position = UDim2.fromScale(0.5, 1)
			sign.Size = UDim2.new(1, 0, 0, 50)
			sign.BackgroundTransparency = 1
			sign.TextScaled = true
			sign.Font = Enum.Font.GothamBold
			sign.TextColor3 = Color3.fromRGB(150, 255, 230)
			sign.TextStrokeTransparency = 0.3
			sign.Text = "Terreno disponível"
			sign.Parent = board
			board.Parent = signAnchor
			-- Portão do zoo: soltar aqui a criatura que se traz nos braços (as criaturas andam todas
			-- soltas pelo terreno).
			local gate = World.part(
				plotModel,
				"PortaoRecinto",
				Vector3.new(6, 5, 1),
				CFrame.new(center + Vector3.new(12, 2.5, -30)),
				Color3.fromRGB(120, 230, 200),
				Enum.Material.Glass
			)
			-- Já não se vê: solta-se em qualquer sítio do lote (o ponto de soltar abaixo). Fica só como
			-- referência, com o botão desligado.
			gate.Transparency = 1
			gate.CanCollide = false
			gate.CanQuery = false
			gate.CanTouch = false
			local release = World.prompt(gate, "SoltarPortao", "Soltar no zoo", "Entrada do zoo", 0.3)
			release.Enabled = false
			release:SetAttribute("Plot", #plots + 1)
			-- Ponto de soltar invisível: o cliente do dono põe-no à sua frente enquanto anda pelo
			-- lote com uma criatura nos braços (client/ZooBarrier), para soltar em qualquer sítio.
			local spot = World.part(
				plotModel,
				"PontoSoltar",
				Vector3.one,
				CFrame.new(center + Vector3.new(0, 2, 0)),
				Color3.new(1, 1, 1)
			)
			spot.Transparency = 1
			spot.CanCollide = false
			spot.CanQuery = false
			spot.CanTouch = false
			spot:SetAttribute("Plot", #plots + 1)
			local releaseAnywhere = World.prompt(spot, "Soltar", "Soltar aqui", "Seu zoo", 0.3)
			-- Grande no servidor (o Roblox confirma a distância com a posição do servidor, que fica no
			-- centro do lote); o cliente põe-na curta, porque o ponto está à frente do jogador.
			releaseAnywhere.MaxActivationDistance = 60
			releaseAnywhere:SetAttribute("Plot", #plots + 1)

			-- (Já não há vitrines: as criaturas passeiam soltas por todo o terreno.)
			local slots: { CFrame } = {}
			local pedestals: { BasePart } = {}

			buildEnclosure(plotModel, center, 68, 68, 16, 9)
			local creatures = Instance.new("Folder")
			creatures.Name = "Criaturas"
			creatures.Parent = plotModel

			table.insert(plots, {
				Model = plotModel,
				Center = center,
				Release = release,
				ReleaseAnywhere = releaseAnywhere,
				Slots = slots,
				Pedestals = pedestals,
				Sign = sign,
				Photo = photo,
				Creatures = creatures,
			})
		end
	end
	return plots
end

export type Obstacle = { Position: Vector3, Radius: number }

-- Rotas ---------------------------------------------------------------------------------------
-- Cada rota é um retângulo no chão (Config.World.Routes): Min/Max em X e Z do mundo.

function World.routeContains(index: number, pos: Vector3, margin: number?): boolean
	local r = Config.World.Routes[index]
	local m = margin or 0
	return pos.X >= r.Min.X - m and pos.X <= r.Max.X + m and pos.Z >= r.Min.Y - m and pos.Z <= r.Max.Y + m
end

-- Em que rota está este ponto (ou nil).
function World.routeAt(pos: Vector3, margin: number?): number?
	for i in Config.World.Routes do
		if World.routeContains(i, pos, margin) then
			return i
		end
	end
	return nil
end

-- Mantém o ponto dentro da rota (com uma folga das bordas), à altura do chão.
function World.clampRoute(index: number, pos: Vector3, inset: number): Vector3
	local r = Config.World.Routes[index]
	return Vector3.new(
		math.clamp(pos.X, r.Min.X + inset, r.Max.X - inset),
		H,
		math.clamp(pos.Z, r.Min.Y + inset, r.Max.Y - inset)
	)
end

function World.randomRoutePoint(index: number, rng: Random, inset: number): Vector3
	local r = Config.World.Routes[index]
	return Vector3.new(
		rng:NextNumber(r.Min.X + inset, r.Max.X - inset),
		H,
		rng:NextNumber(r.Min.Y + inset, r.Max.Y - inset)
	)
end

-- Ponto na beira da rota (lado -1 ou 1) e direção para o meio (para a emboscada da Mantis).
function World.routeEdge(index: number, side: number, rng: Random, inset: number): (Vector3, Vector3)
	local r = Config.World.Routes[index]
	if r.Axis == "Z" then
		local x = if side < 0 then r.Min.X + inset else r.Max.X - inset
		return Vector3.new(x, H, rng:NextNumber(r.Min.Y + 25, r.Max.Y - 25)), Vector3.new(-side, 0, 0)
	end
	local z = if side < 0 then r.Min.Y + inset else r.Max.Y - inset
	return Vector3.new(rng:NextNumber(r.Min.X + 25, r.Max.X - 25), H, z), Vector3.new(0, 0, -side)
end

-- Direção, ao longo da rota, de volta à estação (para onde foge quem leva carga).
function World.routeHomeDir(index: number): Vector3
	local r = Config.World.Routes[index]
	local mid = Vector3.new((r.Min.X + r.Max.X) / 2, 0, (r.Min.Y + r.Max.Y) / 2)
	local toStation = Vector3.new(-mid.X, 0, -mid.Z)
	if r.Axis == "Z" then
		return Vector3.new(0, 0, if toStation.Z >= 0 then 1 else -1)
	end
	return Vector3.new(if toStation.X >= 0 then 1 else -1, 0, 0)
end

-- Cores do caminho arco-íris (de fora para dentro).
local RAINBOW = {
	Color3.fromRGB(255, 70, 80),
	Color3.fromRGB(255, 150, 50),
	Color3.fromRGB(255, 225, 70),
	Color3.fromRGB(80, 220, 110),
	Color3.fromRGB(70, 170, 255),
	Color3.fromRGB(110, 90, 240),
	Color3.fromRGB(230, 110, 230),
}

-- Obstáculos de percurso de cada rota, para os ETs saberem onde saltar: { u, meia-largura, altura }.
-- u = distância ao longo da rota a partir da ponta da estação.
type Hop = { u: number, half: number, height: number, gap: boolean? }
local routeHops: { [number]: { Hop } } = {}
local routeGaps: { [number]: { { number } } } = {}

-- Eixo da rota: ponto de partida (ponta da estação), direção para o planeta e comprimento.
local function routeFrame(index: number): (Vector3, Vector3, number, number)
	local route = Config.World.Routes[index]
	local sizeX = route.Max.X - route.Min.X
	local sizeZ = route.Max.Y - route.Min.Y
	local mid = Vector3.new((route.Min.X + route.Max.X) / 2, H, (route.Min.Y + route.Max.Y) / 2)
	local home = World.routeHomeDir(index)
	local length = if route.Axis == "Z" then sizeZ else sizeX
	local width = if route.Axis == "Z" then sizeX else sizeZ
	return mid + home * (length / 2), -home, length, width
end

-- Altura a que um ET salta neste ponto da rota (0 fora das fendas e barreiras).
-- skipGaps: para quem não sabe saltar (pára na beira das fendas; só salta as barreiras).
function World.routeHop(index: number, pos: Vector3, skipGaps: boolean?): number
	local hops = routeHops[index]
	if not hops then
		return 0
	end
	local start, along = routeFrame(index)
	local u = (pos - start):Dot(along)
	for _, h in hops do
		if skipGaps and h.gap then
			continue
		end
		local du = math.abs(u - h.u)
		if du < h.half then
			return h.height * math.cos(du / h.half * math.pi / 2)
		end
	end
	return 0
end

-- Está este ponto por cima de uma fenda da rota (com "margin" studs de folga)?
function World.inGap(index: number, pos: Vector3, margin: number?): boolean
	local gaps = routeGaps[index]
	if not gaps then
		return false
	end
	local start, along = routeFrame(index)
	local u = (pos - start):Dot(along)
	local m = margin or 0
	for _, g in gaps do
		if u >= g[1] - m and u <= g[2] + m then
			return true
		end
	end
	return false
end

-- Para um salto a sério por cima de uma fenda: se "pos" está em cima de uma (com "margin" de folga),
-- devolve o ponto de aterragem do outro lado, vindo de "from" (o último sítio seguro).
function World.gapLanding(index: number, pos: Vector3, from: Vector3, margin: number): Vector3?
	local gaps = routeGaps[index]
	if not gaps then
		return nil
	end
	local start, along = routeFrame(index)
	local u = (pos - start):Dot(along)
	local uFrom = (from - start):Dot(along)
	for _, g in gaps do
		if u >= g[1] - margin and u <= g[2] + margin then
			local target = if uFrom < (g[1] + g[2]) / 2 then g[2] + margin + 1 else g[1] - margin - 1
			return from + along * (target - uFrom)
		end
	end
	return nil
end

-- Ponte partida pelas fendas, paredes em zigue-zague e barreiras baixas (Config.World.RouteFeatures).
-- Devolve as zonas ocupadas (para não pôr asteroides/árvores lá) e acrescenta as paredes aos
-- obstáculos dos ETs.
local function buildRouteFeatures(
	model: Model,
	index: number,
	obstacles: { Obstacle },
	savanna: boolean
): { { number } }
	local start, along, length, width = routeFrame(index)
	local side = Vector3.new(along.Z, 0, -along.X)
	local features = (Config.World :: any).RouteFeatures or {}
	local busy: { { number } } = {}
	local hops: { Hop } = {}
	local gapZones: { { number } } = {}
	local gaps: { { number } } = {}
	local floorColor = if savanna then Color3.fromRGB(150, 105, 65) else Color3.fromRGB(60, 60, 78)
	local floorMaterial = if savanna then Enum.Material.Ground else Enum.Material.DiamondPlate
	local warnColor = Color3.fromRGB(255, 200, 40)
	local rainbow = (Config.World.Routes[index] :: any).Style == "ArcoIris"

	local function at(u: number, s: number, y: number): Vector3
		return start + along * u + side * s + Vector3.new(0, y, 0)
	end
	-- Bloco orientado pela rota: comprimento "l" ao longo, largura "w" de lado, altura "h".
	local function block(
		name: string,
		u: number,
		s: number,
		l: number,
		w: number,
		h: number,
		y: number,
		color: Color3,
		material: Enum.Material
	): BasePart
		local cf = CFrame.lookAt(at(u, s, y), at(u, s, y) + along)
		return World.part(model, name, Vector3.new(w, h, l), cf, color, material)
	end

	for _, f in features do
		local u = f.At * length
		if f.Kind == "Fenda" then
			local w = f.Width or 7
			table.insert(gaps, { u - w / 2, u + w / 2 })
			table.insert(busy, { u - w / 2 - 6, u + w / 2 + 6 })
			table.insert(hops, { u = u, half = w / 2 + 4, height = 3, gap = true })
			table.insert(gapZones, { u - w / 2, u + w / 2 })
			-- Faixas de aviso amarelas nas duas beiras e placa "SALTE!".
			for _, edge in { -1, 1 } do
				local stripe = block(
					"AvisoFenda",
					u + edge * (w / 2 + 0.6),
					0,
					1,
					width,
					0.15,
					0.05,
					warnColor,
					Enum.Material.Neon
				)
				stripe.CanCollide = false
			end
			local sign = block(
				"PlacaSalte",
				u - w / 2 - 3,
				width / 2 - 1.5,
				0.6,
				0.6,
				5,
				2.5,
				Color3.fromRGB(200, 200, 210),
				Enum.Material.Metal
			)
			World.label(sign, "SALTE!", 4, 160, warnColor)
		elseif f.Kind == "Zigue" then
			local count = f.Count or 4
			local spacing = f.Spacing or 16
			local wallLen = width * 0.62
			for i = 1, count do
				local wu = u + (i - 1) * spacing
				local s = (if i % 2 == 0 then 1 else -1) * (width / 2 - wallLen / 2)
				local wall = block(
					"Parede",
					wu,
					s,
					2,
					wallLen,
					9,
					4.5,
					Color3.fromRGB(80, 85, 100),
					Enum.Material.Metal
				)
				wall.Name = "ParedeZigue"
				local top = block(
					"ParedeLuz",
					wu,
					s,
					2.2,
					wallLen,
					0.4,
					9,
					if savanna then Color3.fromRGB(255, 150, 60) else Color3.fromRGB(255, 60, 90),
					Enum.Material.Neon
				)
				top.CanCollide = false
				-- Para os ETs, a parede é uma fila de círculos.
				local steps = math.ceil(wallLen / 3)
				for k = 0, steps do
					local ss = s - wallLen / 2 + k * (wallLen / steps)
					table.insert(obstacles, { Position = at(wu, ss, 0), Radius = 1.8 })
				end
			end
			table.insert(busy, { u - 8, u + (count - 1) * spacing + 8 })
		elseif f.Kind == "Barreira" then
			local bar =
				block("Barreira", u, 0, 1.6, width, 2.6, 1.3, Color3.fromRGB(70, 70, 85), Enum.Material.Metal)
			bar.Name = "BarreiraBaixa"
			local glow = block("BarreiraLuz", u, 0, 1.7, width, 0.3, 2.65, warnColor, Enum.Material.Neon)
			glow.CanCollide = false
			-- Anda devagar para a frente e para trás ao longo do caminho (Move studs, ida e volta em
			-- Period segundos): é preciso acertar o momento do salto.
			local move = f.Move or 0
			if move > 0 then
				local info = TweenInfo.new(
					(f.Period or 3) / 2,
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					-1,
					true
				)
				for _, p in { bar, glow } do
					p.CFrame = p.CFrame - along * move
					TweenService:Create(p, info, { CFrame = p.CFrame + along * move * 2 }):Play()
				end
			end
			table.insert(busy, { u - 6 - move, u + 6 + move })
			table.insert(hops, { u = u, half = 5 + move, height = 3.5 })
		end
	end

	-- Ponte em troços entre as fendas.
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	local from = 0
	local pieces = {}
	for _, g in gaps do
		table.insert(pieces, { from, g[1] })
		from = g[2]
	end
	table.insert(pieces, { from, length })
	for i, p in pieces do
		local l = p[2] - p[1]
		if l > 0.5 and rainbow then
			-- Caminho arco-íris: 7 faixas de cor ao comprido.
			for k, color in RAINBOW do
				local s = -width / 2 + (k - 0.5) * width / #RAINBOW
				local stripe = block(
					"Ponte" .. i,
					(p[1] + p[2]) / 2,
					s,
					l,
					width / #RAINBOW,
					4,
					-1.95, -- 0,05 acima do chão da estação (onde se sobrepõem as texturas misturavam-se)
					color,
					Enum.Material.SmoothPlastic
				)
				stripe.Reflectance = 0.1
			end
		elseif l > 0.5 then
			block("Ponte" .. i, (p[1] + p[2]) / 2, 0, l, width, 4, -1.95, floorColor, floorMaterial)
		end
	end
	routeHops[index] = hops
	routeGaps[index] = gapZones
	return busy
end

-- Está a posição (distância u ao longo da rota) numa zona de obstáculo de percurso?
local function inBusy(busy: { { number } }, u: number): boolean
	for _, z in busy do
		if u >= z[1] and u <= z[2] then
			return true
		end
	end
	return false
end

local function buildRoute(folder: Folder, index: number): { Obstacle }
	local obstacles: { Obstacle } = {}
	local route = Config.World.Routes[index]
	local model = Instance.new("Model")
	model.Name = "Rota" .. index
	model.Parent = folder
	local sizeX = route.Max.X - route.Min.X
	local sizeZ = route.Max.Y - route.Min.Y
	local mid = Vector3.new((route.Min.X + route.Max.X) / 2, H, (route.Min.Y + route.Max.Y) / 2)
	local savanna = route.Obstacles == "Embondeiros"
	local busy = buildRouteFeatures(model, index, obstacles, savanna)
	local start, along = routeFrame(index)
	local function busyAt(pos: Vector3): boolean
		return inBusy(busy, (pos - start):Dot(along))
	end
	-- Faixas de luz nas bordas compridas.
	for _, side in { -1, 1 } do
		local edge = if route.Axis == "Z"
			then Vector3.new(side * sizeX / 2, 0.3, 0)
			else Vector3.new(0, 0.3, side * sizeZ / 2)
		local size = if route.Axis == "Z" then Vector3.new(0.6, 0.6, sizeZ) else Vector3.new(sizeX, 0.6, 0.6)
		local strip = World.part(
			model,
			"Faixa",
			size,
			CFrame.new(mid + edge),
			if savanna
				then Color3.fromRGB(255, 170, 60)
				elseif route.Style == "ArcoIris" then Color3.fromRGB(255, 255, 255)
				else Color3.fromRGB(255, 60, 90),
			Enum.Material.Neon
		)
		strip.CanCollide = false -- não serve de ponte por cima das fendas
	end

	local rng = Random.new(42 + index)
	if savanna then
		-- Árvores no trilho e tufos de erva seca: obrigam a desviar durante a fuga. Com o
		-- embondeiro importado (Config do planeta, ImportedTree) usam-se só as árvores e arbustos
		-- dessa composição (sem as rochas), ao longo das duas bordas, alternando os lados, com o
		-- meio do caminho livre; senão, os embondeiros feitos por código.
		local imported = (Config.Planets[route.Planet] :: any).ImportedTree
		local treePieces: { Instance } = {}
		local bushPieces: { Instance } = {}
		if imported then
			for _, name in imported.Names or {} do
				if #treePieces == 0 then
					treePieces = World.importedPieces(name, { "tree", "arvore", "baobab" })
					-- No caminho só as árvores magras: tira as da lista RouteExclude (ex.: o embondeiro).
					local slim = {}
					for _, piece in treePieces do
						if not table.find(imported.RouteExclude or {}, piece.Name) then
							table.insert(slim, piece)
						end
					end
					if #slim > 0 then
						treePieces = slim
					end
					bushPieces = World.importedPieces(name, { "bush", "fern", "grass", "arbusto" })
				end
			end
		end
		if #treePieces > 0 then
			local count = imported.RouteCount or 6
			for i = 1, count do
				local side = if i % 2 == 0 then 1 else -1
				local treeX = route.Min.X + 20 + (i - 0.5) / count * (sizeX - 40) + rng:NextNumber(-6, 6)
				local edge = if side > 0 then route.Max.Y - 4 else route.Min.Y + 4
				local pos = Vector3.new(treeX, H, edge)
				if busyAt(pos) then
					continue
				end
				local piece = treePieces[rng:NextInteger(1, #treePieces)]
				local copy =
					World.importedGroup(piece, (imported.RouteHeight or 18) * rng:NextNumber(0.85, 1.15))
				if copy then
					copy:PivotTo(CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
					-- Copa a pender para fora do caminho: o centro da caixa fica do lado de fora.
					local box = copy:GetBoundingBox()
					local lean = Vector3.new(0, 0, (box.Position.Z - pos.Z))
					if lean.Z * side < 0 then
						copy:PivotTo(copy:GetPivot() * CFrame.Angles(0, math.pi, 0))
					end
					local low = World.lowestY(copy)
					copy:PivotTo(copy:GetPivot() - Vector3.new(0, low - H + 0.4, 0))
					copy.Name = "Arvore"
					copy.Parent = model
					table.insert(obstacles, { Position = pos, Radius = 2.5 })
				end
			end
			-- Alguns arbustos pequenos junto às bordas (decoração, atravessam-se).
			for _ = 1, (if #bushPieces > 0 then imported.RouteBushes or 10 else 0) do
				local side = if rng:NextNumber() < 0.5 then 1 else -1
				local pos = Vector3.new(
					rng:NextNumber(route.Min.X + 10, route.Max.X - 10),
					H,
					if side > 0
						then route.Max.Y - rng:NextNumber(1, 3)
						else route.Min.Y + rng:NextNumber(1, 3)
				)
				local piece = bushPieces[rng:NextInteger(1, #bushPieces)]
				local copy = World.importedGroup(piece, rng:NextNumber(2, 3.5))
				if copy then
					copy:PivotTo(CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
					local low = World.lowestY(copy)
					copy:PivotTo(copy:GetPivot() - Vector3.new(0, low - H + 0.2, 0))
					for _, d in copy:GetDescendants() do
						if d:IsA("BasePart") then
							d.CanCollide = false
							d.CanQuery = false
						end
					end
					copy.Name = "Arbusto"
					copy.Parent = model
				end
			end
		else
			for i = 1, 7 do
				local pos = World.randomRoutePoint(index, rng, 5)
				pos = Vector3.new(route.Min.X + 20 + (i - 0.5) / 7 * (sizeX - 40), H, pos.Z)
				if busyAt(pos) then
					continue
				end
				local radius = Trees.baobab(model, pos, rng:NextNumber(0.55, 0.8), rng)
				table.insert(obstacles, { Position = pos, Radius = radius })
			end
		end
		-- Pedras pequenas e ervas espalhadas pelo chão (as mesmas peças do planeta Savana). São
		-- só decoração: atravessam-se, para não prender ninguém a meio de uma fuga.
		local rockPieces: { Instance } = {}
		local grassPieces: { Instance } = bushPieces
		for _, name in (if imported then imported.Names or {} else {}) do
			if #rockPieces == 0 then
				rockPieces = World.importedPieces(name, { "rock", "stone", "boulder", "pedra" })
			end
			if #grassPieces == 0 then
				grassPieces = World.importedPieces(name, { "bush", "fern", "grass", "moss", "arbusto" })
			end
		end
		local function sprinkle(pieces: { Instance }, count: number, low: number, high: number, label: string)
			if #pieces == 0 then
				return
			end
			for _ = 1, count do
				local pos = World.randomRoutePoint(index, rng, 2)
				if busyAt(pos) then
					continue
				end
				local copy =
					World.importedGroup(pieces[rng:NextInteger(1, #pieces)], rng:NextNumber(low, high))
				if not copy then
					continue
				end
				copy:PivotTo(CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
				local bottom = World.lowestY(copy)
				copy:PivotTo(copy:GetPivot() - Vector3.new(0, bottom - H + 0.15, 0))
				for _, d in copy:GetDescendants() do
					if d:IsA("BasePart") then
						d.CanCollide = false
						d.CanQuery = false
					end
				end
				copy.Name = label
				copy.Parent = model
			end
		end
		local scatter = imported or {}
		sprinkle(rockPieces, scatter.RouteStones or 22, 0.5, 1.3, "Pedrinha")
		sprinkle(grassPieces, scatter.RouteGrass or 40, 1.2, 2.4, "Erva")
	elseif route.Obstacles == "Cristais" then
		-- Espigões de gelo no caminho arco-íris (os ETs contornam-nos) e arcos-íris por cima.
		for i = 1, 12 do
			local pos = World.randomRoutePoint(index, rng, 5)
			if busyAt(pos) then
				continue
			end
			local h = rng:NextNumber(5, 10)
			local w = rng:NextNumber(2, 3.5)
			for k = 1, 3 do
				local spike = World.part(
					model,
					"Cristal" .. i,
					Vector3.new(w * (1 - k * 0.2), h * (1 - k * 0.15), w * (1 - k * 0.2)),
					CFrame.new(pos + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)))
						* CFrame.Angles(
							rng:NextNumber(-0.25, 0.25),
							rng:NextNumber(0, 6.28),
							rng:NextNumber(-0.25, 0.25)
						)
						* CFrame.new(0, h * 0.4, 0),
					Color3.fromRGB(170, 225, 255):Lerp(Color3.fromRGB(230, 190, 255), rng:NextNumber()),
					Enum.Material.Ice
				)
				spike.Transparency = 0.2
			end
			table.insert(obstacles, { Position = pos, Radius = w * 0.8 + 1 })
		end
		local length = if route.Axis == "Z" then sizeZ else sizeX
		local width = if route.Axis == "Z" then sizeX else sizeZ
		local side = Vector3.new(along.Z, 0, -along.X)
		for _, frac in { 0.25, 0.72 } do
			local center = start + along * (length * frac)
			for k, color in RAINBOW do
				local radius = width / 2 + 4 + (k - 1) * 1.3
				local segments = 18
				for s = 1, segments do
					local a0 = (s - 1) / segments * math.pi
					local a1 = s / segments * math.pi
					local p0 = center
						+ side * math.cos(a0) * radius
						+ Vector3.new(0, math.sin(a0) * radius, 0)
					local p1 = center
						+ side * math.cos(a1) * radius
						+ Vector3.new(0, math.sin(a1) * radius, 0)
					local seg = World.part(
						model,
						"ArcoIris",
						Vector3.new(1.3, 0.6, (p1 - p0).Magnitude + 0.2),
						CFrame.lookAt((p0 + p1) / 2, p1, along),
						color,
						Enum.Material.Neon
					)
					seg.CanCollide = false
					seg.Transparency = 0.15
				end
			end
		end
	else
		-- Asteroides no caminho.
		local CRYSTAL_LANES = { -0.7, 0.3, -0.2, 0.75, -0.45, 0.5, 0 }
		local CRYSTALS = 16
		local loggedCrystal = false
		-- Distribuição por igual no espaço LIVRE: primeiro tiram-se do caminho as zonas das fendas e
		-- das barreiras que andam (com folga para o cristal não ficar onde o muro passa); o que
		-- sobra é repartido em partes iguais, um cristal por parte, trocando de faixa (esquerda,
		-- direita, meio…). Assim não ficam troços vazios nem cristais em cima dos obstáculos.
		local rStart, rAlong, rLength, rWidth = routeFrame(index)
		local rSide = Vector3.new(-rAlong.Z, 0, rAlong.X)
		local CLEAR = 4 -- folga a mais (studs) junto às fendas e barreiras
		local zones = table.clone(busy)
		table.sort(zones, function(z1, z2)
			return z1[1] < z2[1]
		end)
		local free: { { number } } = {}
		local freeTotal = 0
		local cursor = 15
		for _, z in zones do
			if z[1] - CLEAR > cursor then
				table.insert(free, { cursor, z[1] - CLEAR })
				freeTotal += z[1] - CLEAR - cursor
			end
			cursor = math.max(cursor, z[2] + CLEAR)
		end
		if rLength - 15 > cursor then
			table.insert(free, { cursor, rLength - 15 })
			freeTotal += rLength - 15 - cursor
		end
		for i = 1, CRYSTALS do
			local size = rng:NextNumber(4, 9)
			if freeTotal <= 0 then
				break
			end
			-- Ponto i ao longo do espaço livre (com um pequeno acaso), convertido em posição.
			local f = (i - 0.5 + rng:NextNumber(-0.25, 0.25)) / CRYSTALS * freeTotal
			local u = free[#free][2]
			for _, seg in free do
				if f <= seg[2] - seg[1] then
					u = seg[1] + f
					break
				end
				f -= seg[2] - seg[1]
			end
			local half = rWidth / 2 - 4 - size * 0.42
			local lane = CRYSTAL_LANES[(i - 1) % #CRYSTAL_LANES + 1]
			local pos = rStart
				+ rAlong * u
				+ rSide * math.clamp(lane + rng:NextNumber(-0.15, 0.15), -1, 1) * half
			pos = Vector3.new(pos.X, H, pos.Z)
			-- Cristal importado (ServerStorage > "Cristal")? Usa-o no lugar da rocha: altura
			-- parecida, virado ao acaso, pousado no chão e com um brilho rosa suave.
			local crystal = World.importedModel("Cristal", size * 1.3, true, true)
			if crystal then
				crystal.Name = "Cristal" .. i
				local _, cSize = crystal:GetBoundingBox()
				crystal:PivotTo(
					CFrame.new(pos + Vector3.new(0, cSize.Y / 2 - 0.3, 0))
						* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
				)
				-- Assenta no chão pela base real da malha (raios de baixo), bem enterrado (~1 stud). Os raios
				-- só funcionam no Workspace, por isso fica lá um instante antes de ir para a rota.
				crystal.Parent = workspace
				local low = World.scanBottom(crystal)
				if not loggedCrystal then
					loggedCrystal = true
					print(
						`[World] Cristal: chão {pos.Y}, base da malha {low}, caixa {World.lowestY(crystal)}`
					)
				end
				local sink = 0.6 + size * 0.1
				crystal:PivotTo(crystal:GetPivot() - Vector3.new(0, low - (pos.Y - sink), 0))
				crystal.Parent = model
				local glowPart = crystal:FindFirstChildWhichIsA("BasePart", true)
				if glowPart then
					local glow = Instance.new("PointLight")
					glow.Color = Color3.fromRGB(255, 90, 200)
					glow.Range = size * 1.6
					glow.Brightness = 1.2
					glow.Parent = glowPart
				end
				table.insert(obstacles, { Position = pos, Radius = size * 0.42 })
				continue
			end
			World.part(
				model,
				"Asteroide" .. i,
				Vector3.new(size, size, size),
				CFrame.new(pos + Vector3.new(0, size * 0.3, 0)),
				Color3.fromRGB(105, 95, 90),
				Enum.Material.Slate,
				Enum.PartType.Ball
			)
			-- No chão, a bola ocupa um círculo de raio ~0,4 × tamanho; os ETs contornam-no.
			table.insert(obstacles, { Position = pos, Radius = size * 0.42 })
		end
	end

	-- Aviso na entrada da rota (lado da estação).
	local home = World.routeHomeDir(index)
	local entrance = mid + home * ((if route.Axis == "Z" then sizeZ else sizeX) / 2 - 4)
	local sideOffset = if route.Axis == "Z"
		then Vector3.new(sizeX / 2 - 2, 0, 0)
		else Vector3.new(0, 0, sizeZ / 2 - 2)
	local post = World.part(
		model,
		"Aviso",
		Vector3.new(1, 8, 1),
		CFrame.new(entrance + sideOffset + Vector3.new(0, 4, 0)),
		Color3.fromRGB(200, 200, 210),
		Enum.Material.Metal
	)
	World.label(post, `{route.Name:upper()}: cuidado com a carga!`, 6, 380, Color3.fromRGB(255, 110, 130))
	return obstacles
end

-- Altura do chão (terreno) num ponto: raio de cima para baixo só contra o Terrain.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }

-- O raio só "vê" o terreno depois de a física o processar; logo a seguir a criá-lo (no arranque)
-- lê-se a altura diretamente das células do terreno (voxels de 4 studs).
local function voxelGround(pos: Vector3): number?
	local region =
		Region3.new(Vector3.new(pos.X - 1, H - 40, pos.Z - 1), Vector3.new(pos.X + 1, H + 40, pos.Z + 1))
			:ExpandToGrid(4)
	local materials, occupancies = workspace.Terrain:ReadVoxels(region, 4)
	local size = materials.Size
	local bottom = region.CFrame.Position.Y - region.Size.Y / 2
	for y = size.Y, 1, -1 do
		local occ = occupancies[1][y][1]
		if occ > 0 and materials[1][y][1] ~= Enum.Material.Air then
			return bottom + (y - 1) * 4 + occ * 4
		end
	end
	return nil
end

function World.groundAt(pos: Vector3): Vector3
	local hit = workspace:Raycast(Vector3.new(pos.X, H + 40, pos.Z), Vector3.new(0, -90, 0), groundParams)
	if hit then
		return hit.Position
	end
	return Vector3.new(pos.X, voxelGround(pos) or H, pos.Z)
end

-- Relevo de um planeta com o terreno do Roblox: chão grosso de borda irregular, colinas, crateras
-- com borda levantada, buracos fundos e (na lua) crateras de anomalia gravitacional.
-- O ponto de chegada fica plano. Devolve as zonas de gravidade criadas.
local function buildRelief(model: Model, index: number, padPos: Vector3, rng: Random)
	local planet = Config.Planets[index] :: any
	local relief = planet.Relief or {}
	local c = planet.Center
	local R = planet.Radius
	local terrain = workspace.Terrain
	local mat = planet.Terrain or Enum.Material.Ground
	terrain:SetMaterialColor(mat, planet.Color)

	local function spot(margin: number, avoidPad: number): Vector3?
		for _ = 1, 20 do
			local angle = rng:NextNumber(0, math.pi * 2)
			local dist = math.sqrt(rng:NextNumber()) * (R - margin)
			local pos = c + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
			if (pos - padPos).Magnitude > avoidPad then
				return pos
			end
		end
		return nil
	end

	-- Chão: 20 studs de espessura (os buracos não chegam ao fundo) e borda com saliências.
	terrain:FillCylinder(CFrame.new(c - Vector3.new(0, 10, 0)), 20, R, mat)
	for i = 1, 10 do
		local angle = i / 10 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local bulge = rng:NextNumber(10, 20)
		local at = c + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (R - bulge * 0.4)
		terrain:FillCylinder(CFrame.new(at - Vector3.new(0, 10, 0)), 20, bulge, mat)
	end

	-- Colinas (bolas meio enterradas).
	for _ = 1, relief.Hills or 0 do
		local pos = spot(25, 40)
		if pos then
			local r = rng:NextNumber(10, 22)
			terrain:FillBall(pos - Vector3.new(0, r * rng:NextNumber(0.6, 0.75), 0), r, mat)
		end
	end

	-- Crateras: borda levantada (anel de bolas) e depois a tigela escavada.
	local craters: { { pos: Vector3, r: number } } = {}
	for _ = 1, relief.Craters or 0 do
		local r = rng:NextNumber(7, 20)
		local pos = spot(r + 8, r + 30)
		if pos then
			for k = 1, 12 do
				local a = k / 12 * math.pi * 2
				local rim = pos + Vector3.new(math.cos(a) * r, -r * 0.12, math.sin(a) * r)
				terrain:FillBall(rim, r * 0.3, mat)
			end
			terrain:FillBall(pos + Vector3.new(0, r * 0.6, 0), r, Enum.Material.Air)
			table.insert(craters, { pos = pos, r = r })
		end
	end

	-- Buracos fundos e estreitos (com gravidade baixa dá para sair a saltar).
	for _ = 1, relief.Pits or 0 do
		local pos = spot(20, 40)
		if pos then
			local r = rng:NextNumber(5, 7)
			terrain:FillCylinder(CFrame.new(pos + Vector3.new(0, 4, 0)), 26, r, Enum.Material.Air)
			terrain:FillBall(pos + Vector3.new(0, 1.5, 0), r + 2.5, Enum.Material.Air)
		end
	end

	-- Leitos secos de rio: fila de bolas escavadas numa curva.
	for _ = 1, relief.Gullies or 0 do
		local start = spot(30, 45)
		if start then
			local dir = rng:NextNumber(0, math.pi * 2)
			local p = start
			for _ = 1, 14 do
				dir += rng:NextNumber(-0.35, 0.35)
				p += Vector3.new(math.cos(dir), 0, math.sin(dir)) * 4
				if (p - c).Magnitude > R - 12 or (p - padPos).Magnitude < 32 then
					break
				end
				terrain:FillBall(p + Vector3.new(0, 2.6, 0), 4.5, Enum.Material.Air)
			end
		end
	end

	-- Manchas de erva seca.
	if (relief.GrassPatches or 0) > 0 then
		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(150, 140, 70))
		for _ = 1, relief.GrassPatches do
			local pos = spot(15, 0)
			if pos then
				local half = Vector3.new(rng:NextNumber(5, 11), 0, rng:NextNumber(5, 11))
				local region =
					Region3.new(pos - half - Vector3.new(0, 16, 0), pos + half + Vector3.new(0, 16, 0))
				terrain:ReplaceMaterial(region:ExpandToGrid(4), 4, mat, Enum.Material.Grass)
			end
		end
	end

	-- Lagos de gelo (manchas de glaciar no chão de neve).
	if (relief.IcePatches or 0) > 0 then
		terrain:SetMaterialColor(Enum.Material.Glacier, Color3.fromRGB(170, 215, 245))
		for _ = 1, relief.IcePatches do
			local pos = spot(18, 0)
			if pos then
				local half = Vector3.new(rng:NextNumber(6, 14), 0, rng:NextNumber(6, 14))
				local region =
					Region3.new(pos - half - Vector3.new(0, 16, 0), pos + half + Vector3.new(0, 16, 0))
				terrain:ReplaceMaterial(region:ExpandToGrid(4), 4, mat, Enum.Material.Glacier)
			end
		end
	end

	-- Ponto de chegada (e teleporte de volta) plano.
	terrain:FillCylinder(CFrame.new(padPos - Vector3.new(0, 10, 0)), 20, 28, mat)
	terrain:FillCylinder(CFrame.new(padPos + Vector3.new(0, 16, 0)), 32, 28, Enum.Material.Air)

	-- Pedregulhos assentes no chão.
	for i = 1, relief.Boulders or 0 do
		local pos = spot(10, 30)
		if pos then
			local size = rng:NextNumber(2.5, 7)
			local ground = World.groundAt(pos)
			local rock = World.part(
				model,
				"Pedregulho" .. i,
				Vector3.new(size * rng:NextNumber(1, 1.5), size * rng:NextNumber(0.6, 0.9), size),
				CFrame.new(ground + Vector3.new(0, size * 0.2, 0))
					* CFrame.Angles(
						rng:NextNumber(-0.3, 0.3),
						rng:NextNumber(0, 6.28),
						rng:NextNumber(-0.3, 0.3)
					),
				planet.Color:Lerp(Color3.fromRGB(60, 55, 50), rng:NextNumber(0.3, 0.6)),
				Enum.Material.Slate,
				Enum.PartType.Block
			)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = rock
		end
	end

	-- Cristais de gelo: tufos de agulhas translúcidas espetadas no chão.
	for i = 1, relief.Crystals or 0 do
		local pos = spot(10, 30)
		if pos then
			local ground = World.groundAt(pos)
			for k = 1, rng:NextInteger(3, 6) do
				local h = rng:NextNumber(3, 9)
				local w = rng:NextNumber(0.8, 1.8)
				local tilt = CFrame.Angles(
					rng:NextNumber(-0.35, 0.35),
					rng:NextNumber(0, 6.28),
					rng:NextNumber(-0.35, 0.35)
				)
				local crystal = World.part(
					model,
					"Cristal" .. i .. "_" .. k,
					Vector3.new(w, h, w),
					CFrame.new(ground + Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5)))
						* tilt
						* CFrame.new(0, h / 2 - 0.5, 0),
					Color3.fromRGB(160, 220, 255):Lerp(Color3.fromRGB(220, 180, 255), rng:NextNumber()),
					Enum.Material.Ice
				)
				crystal.Transparency = 0.25
				crystal.Reflectance = 0.2
			end
		end
	end

	-- Anomalias gravitacionais: as maiores crateras ficam com gravidade ainda mais baixa
	-- (o cliente lê as zonas). Poeira a subir devagar mostra onde estão.
	table.sort(craters, function(a, b)
		return a.r > b.r
	end)
	for i = 1, math.min(relief.GravityWells or 0, #craters) do
		local crater = craters[i]
		local zone = Instance.new("Part")
		zone.Name = "ZonaGravidade"
		zone.Shape = Enum.PartType.Ball
		zone.Size = Vector3.one * crater.r * 2.2
		zone.Position = crater.pos
		zone.Anchored = true
		zone.CanCollide = false
		zone.CanQuery = false
		zone.CanTouch = false
		zone.Transparency = 1
		zone:SetAttribute("Gravity", relief.WellGravity or 30)
		CollectionService:AddTag(zone, "ZonaGravidade")
		local dust = Instance.new("ParticleEmitter")
		dust.Color = ColorSequence.new(Color3.fromRGB(170, 200, 255))
		dust.LightEmission = 0.5
		dust.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) })
		dust.Transparency = NumberSequence.new(0.3)
		dust.Lifetime = NumberRange.new(4, 6)
		dust.Rate = 10
		dust.Speed = NumberRange.new(1, 2)
		dust.EmissionDirection = Enum.NormalId.Top
		dust.Shape = Enum.ParticleEmitterShape.Sphere
		dust.Parent = zone
		zone.Parent = model
	end
end

-- Disco voador acidentado (primo maior do Disco Batedor): casco duplo metálico com juntas de
-- painéis, aro de luzes (algumas apagadas), cúpula rachada com o piloto tombado, motor verde por
-- baixo, pernas de aterragem (uma partida), destroços e queimaduras na neve, fumo verde e escuro,
-- faíscas e luzes a falhar. Inclinado, com a borda da frente enterrada no monte de neve.
-- É só cenário (não mexe nem ataca).
local function buildCrashedSaucer(parent: Instance, ground: Vector3, yaw: number)
	local model = Instance.new("Model")
	model.Name = "DiscoAcidentado"
	model.Parent = parent
	local S = 1.6 -- escala (o disco tem ~26 studs de diâmetro)
	local metal = Color3.fromRGB(165, 170, 182)
	local darkMetal = Color3.fromRGB(85, 90, 104)
	local seam = Color3.fromRGB(70, 74, 86)
	local tilt = CFrame.new(ground + Vector3.new(0, 3.2 * S, 0))
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(math.rad(-24), 0, math.rad(-7)) -- frente (-Z) para baixo, enterrada no monte

	local function piece(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): BasePart
		local cf = tilt * CFrame.new(offset.Position * S) * offset.Rotation
		local p = World.part(model, name, size * S, cf, color, material, shape)
		p.CanCollide = false
		return p
	end
	local function shell(name: string, size: Vector3, offset: CFrame, color: Color3): BasePart
		local p = piece(name, size, offset, color, Enum.Material.Metal)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		return p
	end
	local function disc(
		name: string,
		diameter: number,
		thick: number,
		y: number,
		color: Color3,
		material: Enum.Material
	): BasePart
		local cf = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90))
		return piece(
			name,
			Vector3.new(thick, diameter, diameter),
			cf,
			color,
			material,
			Enum.PartType.Cylinder
		)
	end

	-- Casco: concha de cima, concha de baixo e o aro do meio.
	local top = shell("CascoCima", Vector3.new(16, 2.6, 16), CFrame.new(0, 0.4, 0), metal)
	top.CanCollide = true
	top.Reflectance = 0.2
	shell("CascoBaixo", Vector3.new(15, 2, 15), CFrame.new(0, -0.5, 0), darkMetal)
	disc("Aro", 16.4, 0.7, 0, Color3.fromRGB(120, 125, 140), Enum.Material.DiamondPlate)
	-- Juntas dos painéis: anéis finos e raios escuros por cima.
	for i, d in { 13, 10, 7 } do
		disc("Junta", d, 0.06, 0.95 + i * 0.12, seam, Enum.Material.SmoothPlastic)
	end
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local cf = CFrame.new(math.cos(a) * 5, 1.25, math.sin(a) * 5) * CFrame.Angles(0, -a + math.pi / 2, 0)
		piece("JuntaRaio", Vector3.new(0.08, 0.06, 4.5), cf, seam, Enum.Material.SmoothPlastic)
	end
	-- Amolgadela e um painel arrancado (vê-se o interior escuro).
	shell("Amolgadela", Vector3.new(3, 0.6, 2.4), CFrame.new(-4.5, 0.9, 2.5), darkMetal)
	local holeCf = CFrame.new(3.8, 1.05, -3.2) * CFrame.Angles(0.05, 0.4, 0.08)
	piece(
		"Buraco",
		Vector3.new(2.2, 0.1, 1.6),
		holeCf,
		Color3.fromRGB(20, 22, 26),
		Enum.Material.SmoothPlastic
	)

	-- Cúpula com base e rachas (vazia: o piloto fugiu).
	disc("BaseCupula", 7.2, 0.5, 1.45, Color3.fromRGB(200, 205, 215), Enum.Material.Metal)
	local dome = piece(
		"Cupula",
		Vector3.one * 6.6,
		CFrame.new(0, 1.7, 0),
		Color3.fromRGB(150, 255, 180),
		Enum.Material.Glass,
		Enum.PartType.Ball
	)
	dome.Transparency = 0.5
	dome.Reflectance = 0.2
	for i = 1, 6 do
		local cf = CFrame.new(math.cos(i * 1.1) * 1.8, 3.6, math.sin(i * 1.1) * 1.8)
			* CFrame.Angles(0.5, i * 1.1, 0.4)
		piece("Racha", Vector3.new(0.08, 0.08, 2.4), cf, Color3.fromRGB(230, 255, 235), Enum.Material.Neon)
	end

	-- Aro de luzes (algumas apagadas) e motor verde por baixo.
	local lamps: { BasePart } = {}
	for i = 1, 14 do
		local a = (i / 14) * math.pi * 2
		local lamp = piece(
			"Luz",
			Vector3.one * 0.7,
			CFrame.new(math.cos(a) * 8, 0, math.sin(a) * 8),
			Color3.fromRGB(255, 225, 90),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		if i % 4 == 0 then
			lamp.Material = Enum.Material.SmoothPlastic
			lamp.Color = Color3.fromRGB(70, 65, 40)
		else
			table.insert(lamps, lamp)
		end
	end
	local engine = disc("Motor", 5.5, 0.4, -1.45, Color3.fromRGB(90, 255, 120), Enum.Material.Neon)
	engine.Transparency = 0.2
	disc("MotorAro", 6.5, 0.3, -1.4, darkMetal, Enum.Material.Metal)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(120, 255, 160)
	glow.Range = 16
	glow.Brightness = 1.2
	glow.Parent = engine

	-- Pernas de aterragem: duas inteiras, uma partida e dobrada.
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2 + 0.5
		local base = Vector3.new(math.cos(a) * 5, -1.2, math.sin(a) * 5)
		local broken = i == 2
		local legCf = CFrame.new(base + Vector3.new(0, if broken then -0.6 else -1.2, 0))
			* CFrame.Angles(if broken then 0.9 else 0.25, a, 0)
		piece(
			"Perna",
			Vector3.new(0.4, if broken then 1.4 else 2.6, 0.4),
			legCf,
			darkMetal,
			Enum.Material.Metal
		)
		if not broken then
			piece(
				"Pe",
				Vector3.new(1.2, 0.25, 1.2),
				CFrame.new(base + Vector3.new(0, -2.5, 0)),
				darkMetal,
				Enum.Material.Metal
			)
		end
	end

	-- Fumo verde (como na referência) e fumo escuro a sair das rachas; faíscas no buraco.
	local function vent(name: string, offset: Vector3, color: Color3, opacity: number, size: number): BasePart
		local p = piece(
			name,
			Vector3.one * 0.5,
			CFrame.new(offset),
			Color3.new(0, 0, 0),
			Enum.Material.SmoothPlastic
		)
		p.Transparency = 1
		local smoke = Instance.new("Smoke")
		smoke.Color = color
		smoke.Opacity = opacity
		smoke.Size = size
		smoke.RiseVelocity = 6
		smoke.Parent = p
		return p
	end
	vent("FumoVerde", Vector3.new(-1, 3.5, 1), Color3.fromRGB(110, 230, 90), 0.35, 8)
	local holeVent = vent("FumoEscuro", Vector3.new(3.8, 1.3, -3.2), Color3.fromRGB(55, 55, 60), 0.3, 6)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 210, 90))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.18, 0)
	sparks.Lifetime = NumberRange.new(0.3, 0.7)
	sparks.Rate = 14
	sparks.Speed = NumberRange.new(6, 10)
	sparks.SpreadAngle = Vector2.new(60, 60)
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Parent = holeVent

	-- Destroços espalhados na neve (atrás, por onde veio a arrastar) e marcas de queimado.
	local debris = Random.new(7)
	local back = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	for i = 1, 10 do
		local d = back * debris:NextNumber(10, 30)
			+ Vector3.new(debris:NextNumber(-8, 8), 0, debris:NextNumber(-8, 8))
		local at = ground + d * S * 0.6
		local cf = CFrame.new(at + Vector3.new(0, 1.7, 0))
			* CFrame.Angles(
				debris:NextNumber(-0.5, 0.5),
				debris:NextNumber(0, 6.28),
				debris:NextNumber(-0.5, 0.5)
			)
		local size = Vector3.new(debris:NextNumber(0.8, 2.6), 0.2, debris:NextNumber(0.6, 1.8))
		local plate = World.part(
			model,
			"Destroco" .. i,
			size,
			cf,
			if i % 3 == 0 then darkMetal else metal,
			Enum.Material.Metal
		)
		plate.CanCollide = false
	end
	for i = 1, 3 do
		local at = ground + back * (6 + i * 7) * S * 0.6
		local scorch = World.part(
			model,
			"Queimado",
			Vector3.new(0.1, 7 - i, 7 - i),
			CFrame.new(at + Vector3.new(0, 1.62, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(45, 45, 50),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		scorch.CanCollide = false
		scorch.Transparency = 0.35
	end

	-- Modelo importado (ServerStorage > "DiscoVoador")? Então o casco feito por peças fica
	-- invisível (o de cima continua a dar para pisar) e o modelo ocupa o lugar dele, inclinado e
	-- meio enterrado. Pernas, fumo, faíscas, destroços e marcas de queimado continuam.
	local imported = World.importedSaucer(16.4 * S)
	if imported then
		local BODY = {
			CascoCima = true,
			CascoBaixo = true,
			Aro = true,
			Junta = true,
			JuntaRaio = true,
			Amolgadela = true,
			Buraco = true,
			BaseCupula = true,
			Cupula = true,
			Racha = true,
			Luz = true,
			Motor = true,
			MotorAro = true,
		}
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and BODY[d.Name] then
				d.Transparency = 1
			end
		end
		table.clear(lamps)
		imported:PivotTo(tilt)
		imported.Parent = model
	end

	-- Luzes a falhar.
	task.spawn(function()
		local flicker = Random.new()
		while model.Parent do
			for _, lamp in lamps do
				lamp.Transparency = if flicker:NextNumber() < 0.25 then 0.85 else 0
			end
			glow.Brightness = flicker:NextNumber(0.4, 1.6)
			if not imported then
				engine.Transparency = flicker:NextNumber(0.1, 0.6)
			end
			task.wait(flicker:NextNumber(0.08, 0.4))
		end
	end)
end

local function buildPlanet(folder: Folder, index: number): (CFrame, ProximityPrompt, Folder)
	local planet = Config.Planets[index] :: any
	local c = planet.Center
	local model = Instance.new("Model")
	model.Name = planet.Id
	model.Parent = folder

	-- Ponto de chegada, do lado da estação.
	local toStation = Vector3.new(-c.X, 0, -c.Z).Unit
	local padPos = c + toStation * (planet.Radius - 18)
	local rng = Random.new(7 + index)
	buildRelief(model, index, padPos, rng)
	if planet.CrashedSaucer then
		-- Disco acidentado do lado oposto à chegada: primeiro afunda-se a neve à volta (cratera do
		-- impacto) e amontoa-se à frente, depois o disco fica meio enterrado.
		local side = Vector3.new(-toStation.Z, 0, toStation.X)
		local at = c - toStation * 45 + side * 25
		-- A altura do chão lê-se ANTES de mexer no terreno (logo a seguir o raio ainda não vê as
		-- mudanças e o disco ficava enterrado).
		local ground = World.groundAt(at)
		local terrain = workspace.Terrain
		local yaw = rng:NextNumber(0, math.pi * 2)
		local ahead = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		-- Cratera rasa do impacto e monte de neve empurrado à frente (onde a borda se enterra).
		terrain:FillBall(ground + Vector3.new(0, 10, 0), 12, Enum.Material.Air)
		terrain:FillBall(ground + ahead * 15 - Vector3.new(0, 3, 0), 7, planet.Terrain or Enum.Material.Snow)
		buildCrashedSaucer(model, ground - Vector3.new(0, 1.5, 0), yaw)
	end
	local function farFromPad(pos: Vector3, distance: number): boolean
		return (Vector3.new(pos.X, c.Y, pos.Z) - padPos).Magnitude > distance
	end

	if planet.Id == "SavanaDracena" then
		-- Savana: as árvores das fotos de referência (a erva seca é do terreno).
		local trees = Instance.new("Folder")
		trees.Name = "Arvores"
		trees.Parent = model
		local function treeSpot(): Vector3?
			for _ = 1, 15 do
				local angle = rng:NextNumber(0, math.pi * 2)
				local dist = rng:NextNumber(20, planet.Radius - 12)
				local pos = c + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
				if farFromPad(pos, 32) then
					return World.groundAt(pos) - Vector3.new(0, 0.4, 0)
				end
			end
			return nil
		end
		-- Cenário importado (árvores, rochas e arbustos da composição "SavannaTree"/"Savanna"),
		-- peça a peça, em pontos espalhados por igual pelo planeta (espiral de girassol, com um
		-- pouco de acaso) e sempre dentro da borda, conforme o tamanho de cada peça.
		local imported = (planet :: any).ImportedTree
		local placedImported = 0
		if imported then
			local kinds = {
				{
					words = { "tree", "arvore", "baobab" },
					count = imported.Count or 10,
					height = imported.Height or 30,
					solid = true,
				},
				{
					words = { "rock", "stone", "boulder", "pedra" },
					count = imported.Rocks or 8,
					height = imported.RockHeight or 6,
					solid = true,
				},
				{
					words = { "bush", "fern", "grass", "moss", "arbusto" },
					count = imported.Bushes or 30,
					height = imported.BushHeight or 3,
					solid = false,
				},
			}
			local spots: { { pos: Vector3, kind: any } } = {}
			local total = 0
			for _, kind in kinds do
				local pieces: { Instance } = {}
				for _, name in imported.Names or {} do
					if #pieces == 0 then
						pieces = World.importedPieces(name, kind.words)
					end
				end
				kind.pieces = pieces
				if #pieces > 0 then
					total += kind.count
				end
			end
			-- Pontos em espiral: o i-ésimo a raio √(i/n) e ângulo dourado, misturando os tipos.
			local order = {}
			for _, kind in kinds do
				if #kind.pieces > 0 then
					for _ = 1, kind.count do
						table.insert(order, kind)
					end
				end
			end
			for i = #order, 2, -1 do
				local j = rng:NextInteger(1, i)
				order[i], order[j] = order[j], order[i]
			end
			local golden = math.pi * (3 - math.sqrt(5))
			for i, kind in order do
				local f = math.sqrt((i - 0.5) / math.max(total, 1))
				local angle = i * golden + rng:NextNumber(-0.25, 0.25)
				local dist = f * (planet.Radius - 8) + rng:NextNumber(-3, 3)
				local pos = c + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
				table.insert(spots, { pos = pos, kind = kind })
			end
			for _, spot in spots do
				local kind = spot.kind
				if not farFromPad(spot.pos, if kind.solid then 30 else 14) then
					continue
				end
				local piece = kind.pieces[rng:NextInteger(1, #kind.pieces)]
				local copy = World.importedGroup(piece, kind.height * rng:NextNumber(0.8, 1.25))
				if not copy then
					continue
				end
				local m = copy :: Model
				-- Dentro da borda: puxa para o centro se a peça for larga.
				local _, size = m:GetBoundingBox()
				local halfWidth = math.max(size.X, size.Z) / 2
				local flat = Vector3.new(spot.pos.X - c.X, 0, spot.pos.Z - c.Z)
				local maxDist = math.max(planet.Radius - halfWidth - 4, 0)
				if flat.Magnitude > maxDist and flat.Magnitude > 0 then
					flat = flat.Unit * maxDist
				end
				local ground = World.groundAt(c + flat)
				m:PivotTo(CFrame.new(ground) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
				-- Centra a peça no ponto (a malha pode estar longe do pivô) e pousa-a no chão.
				local box = m:GetBoundingBox()
				m:PivotTo(m:GetPivot() + Vector3.new(ground.X - box.Position.X, 0, ground.Z - box.Position.Z))
				local low = World.lowestY(m)
				m:PivotTo(m:GetPivot() - Vector3.new(0, low - ground.Y + 0.5, 0))
				if not kind.solid then
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							d.CanCollide = false
							d.CanQuery = false
						end
					end
				end
				m.Parent = trees
				placedImported += 1
			end
		end
		if placedImported == 0 then
			for _ = 1, planet.DragonTrees or 0 do
				local pos = treeSpot()
				if pos then
					Trees.dragon(trees, pos, rng:NextNumber(0.8, 1.2), rng)
				end
			end
			for _ = 1, planet.Baobabs or 0 do
				local pos = treeSpot()
				if pos then
					Trees.baobab(trees, pos, rng:NextNumber(0.9, 1.3), rng)
				end
			end
		end
	end

	World.disc(
		model,
		"Pouso",
		padPos + Vector3.new(0, 0.1, 0),
		10,
		0.4,
		Color3.fromRGB(0, 200, 255),
		Enum.Material.Neon
	)
	local sideways = Vector3.new(-toStation.Z, 0, toStation.X)
	local beacon = World.part(
		model,
		"Teleporte",
		Vector3.new(2, 7, 2),
		CFrame.new(padPos + sideways * 12 + Vector3.new(0, 3.5, 0)),
		Color3.fromRGB(170, 80, 255),
		Enum.Material.Neon
	)
	World.label(beacon, planet.Name:upper(), 7, 300, Color3.fromRGB(230, 230, 255))
	local returnPrompt = World.prompt(beacon, "Voltar", "Voltar à estação", "Teleporte (só sem carga)")
	returnPrompt:SetAttribute("Planet", index)

	local mounds = Instance.new("Folder")
	mounds.Name = "Montes"
	mounds.Parent = model

	local spawnCf = CFrame.lookAt(padPos + Vector3.new(0, 4, 0), c + Vector3.new(0, 4, 0))
	return spawnCf, returnPrompt, mounds
end

-- Ponto de chegada do planeta (onde não devem nascer montes nem árvores).
function World.landing(index: number): Vector3
	local planet = Config.Planets[index]
	local c = planet.Center
	return c + Vector3.new(-c.X, 0, -c.Z).Unit * (planet.Radius - 18)
end

function World.get(): Refs
	if refs then
		return refs
	end
	local old = workspace:FindFirstChild("Mundo")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Mundo"

	setupLighting()
	local stationSpawn, labPrompt, collectPrompt, portalPrompts, upgradePrompts = buildStation(folder)
	local earth = (Config.World :: any).Earth or {}
	SpaceStation.earth(
		folder,
		Config.World.Station.Center,
		earth.Depth or 150,
		earth.Texture,
		World.importedModel("Terra", 2000),
		earth.Latitude,
		earth.Longitude,
		earth.Clouds
	)
	local plots = buildZooArea(folder)
	local obstacles: { { Obstacle } } = {}
	for i in Config.World.Routes do
		obstacles[i] = buildRoute(folder, i)
	end
	local planetSpawns: { CFrame } = {}
	local returnPrompts: { ProximityPrompt } = {}
	local mounds: { Folder } = {}
	for i in Config.Planets do
		planetSpawns[i], returnPrompts[i], mounds[i] = buildPlanet(folder, i)
	end

	local effects = Instance.new("Folder")
	effects.Name = "Efeitos"
	effects.Parent = folder

	folder.Parent = workspace
	if workspace:FindFirstChild("Baseplate") then
		warn("[World] há uma Baseplate no Workspace; pode apagá-la (o jogo flutua no espaço)")
	end

	local built: Refs = {
		Folder = folder,
		StationSpawn = stationSpawn,
		PlanetSpawns = planetSpawns,
		LabPrompt = labPrompt,
		CollectPrompt = collectPrompt,
		PortalPrompts = portalPrompts,
		ReturnPrompts = returnPrompts,
		UpgradePrompts = upgradePrompts,
		Plots = plots,
		Mounds = mounds,
		Effects = effects,
		Obstacles = obstacles,
	}
	refs = built
	return built
end

function World.start()
	World.get()
end

return World
