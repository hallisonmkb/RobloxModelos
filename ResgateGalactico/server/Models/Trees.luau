--!strict
-- Trees: árvores da Savana Dracena, feitas em código (peças ancoradas, paradas).
-- - Árvore-de-sangue-de-dragão (Dracaena cinnabari, Socotra): tronco claro e curto, ramos que se
--   dividem em dois várias vezes a abrir para cima, e uma copa densa e achatada em guarda-chuva.
-- - Embondeiro / baobá (Adansonia, Madagáscar): tronco enorme em forma de garrafa, casca lisa
--   castanho-avermelhada e uma coroa pequena de ramos curtos com tufos de folhas no topo.
-- Cada função devolve o raio do tronco junto ao chão (para os ETs contornarem).

local Trees = {}

local BARK_DRAGON = Color3.fromRGB(200, 190, 178)
local BRANCH_DRAGON = Color3.fromRGB(150, 128, 105)
local LEAF_DRAGON = Color3.fromRGB(70, 110, 55)
local BARK_BAOBAB = Color3.fromRGB(160, 120, 100)
local BARK_BAOBAB_DARK = Color3.fromRGB(130, 95, 80)
local LEAF_BAOBAB = Color3.fromRGB(90, 130, 60)

local function part(parent: Instance, name: string, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function along(a: Vector3, c: Vector3): CFrame
	local dir = (c - a).Unit
	local up = if math.abs(dir.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
	return CFrame.lookAt((a + c) / 2, c, up)
end

-- Ramo/tronco em cilindro de "a" até "c".
local function limb(
	parent: Instance,
	a: Vector3,
	c: Vector3,
	thickness: number,
	color: Color3,
	material: Enum.Material
)
	local p = part(parent, "Ramo", color, material)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new((c - a).Magnitude, thickness, thickness)
	p.CFrame = along(a, c) * CFrame.Angles(0, math.pi / 2, 0)
	-- Junta redonda para não se verem as pontas cortadas.
	local knot = part(parent, "No", color, material)
	knot.Shape = Enum.PartType.Ball
	knot.Size = Vector3.one * thickness
	knot.Position = c
	knot.CanCollide = false
end

local function blob(
	parent: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local p = part(parent, name, color, material)
	p.Size = size
	p.CFrame = cf
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Árvore-de-sangue-de-dragão com a base em "pos" (no chão). Proporções da foto de referência:
-- tronco curto e claro, um leque denso de ramos que se abre em funil e uma copa larguíssima e
-- achatada em guarda-chuva (quase o dobro da altura da árvore). scale ~1 = 14 de altura, 24 de largura.
function Trees.dragon(parent: Instance, pos: Vector3, scale: number, rng: Random): number
	local model = Instance.new("Model")
	model.Name = "ArvoreSangueDeDragao"
	local s = scale
	local trunkHeight = 5 * s
	local fanHeight = 6 * s
	local R = 12 * s -- raio da copa
	local trunkRadius = 0.85 * s
	local lean = Vector3.new(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3)) * s
	local trunkTop = pos + Vector3.new(0, trunkHeight, 0) + lean

	limb(model, pos + Vector3.new(0, -0.5, 0), trunkTop, trunkRadius * 2, BARK_DRAGON, Enum.Material.Concrete)
	blob(
		model,
		"Raiz",
		CFrame.new(pos + Vector3.new(0, 0.2, 0)),
		Vector3.new(3, 1, 3) * s,
		BARK_DRAGON,
		Enum.Material.Concrete
	)
	-- Manchas escuras no tronco (como na foto).
	for i = 1, 2 do
		local y = trunkHeight * (0.3 + i * 0.25)
		local a = rng:NextNumber(0, math.pi * 2)
		blob(
			model,
			"Mancha",
			CFrame.new(
				pos
					+ lean * (y / trunkHeight)
					+ Vector3.new(math.cos(a) * trunkRadius * 0.9, y, math.sin(a) * trunkRadius * 0.9)
			),
			Vector3.new(0.6, 0.9, 0.6) * s,
			Color3.fromRGB(60, 55, 50),
			Enum.Material.Concrete
		)
	end

	-- Leque de ramos em três níveis: 5 grossos, que se dividem em 10, e depois em 20 pontas que
	-- tocam a copa perto da borda. Cada nível abre mais para fora e sobe.
	local base = Vector3.new(trunkTop.X, trunkTop.Y, trunkTop.Z)
	local function point(azimuth: number, radiusFraction: number, heightFraction: number): Vector3
		return base
			+ Vector3.new(
				math.cos(azimuth) * R * radiusFraction,
				fanHeight * heightFraction,
				math.sin(azimuth) * R * radiusFraction
			)
	end
	local first = 5
	local offset = rng:NextNumber(0, math.pi * 2)
	for i = 1, first do
		local a1 = offset + (i / first) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local p1 = point(a1, 0.22, 0.35)
		limb(model, base, p1, trunkRadius * 1.15, BARK_DRAGON, Enum.Material.Wood)
		for _, k1 in { -1, 1 } do
			local a2 = a1 + k1 * 0.32 + rng:NextNumber(-0.06, 0.06)
			local p2 = point(a2, 0.52, 0.68)
			limb(model, p1, p2, trunkRadius * 0.75, BRANCH_DRAGON, Enum.Material.Wood)
			for _, k2 in { -1, 1 } do
				local a3 = a2 + k2 * 0.16 + rng:NextNumber(-0.04, 0.04)
				local p3 = point(a3, 0.84 + rng:NextNumber(-0.05, 0.05), 1)
				limb(model, p2, p3, trunkRadius * 0.45, BRANCH_DRAGON, Enum.Material.Wood)
			end
		end
	end

	-- Copa em guarda-chuva: cúpula larga e achatada, com a base escura das folhas por baixo.
	local center = base + Vector3.new(0, fanHeight, 0)
	blob(
		model,
		"Copa",
		CFrame.new(center + Vector3.new(0, 0.6 * s, 0)),
		Vector3.new(R * 2.05, 3.6 * s, R * 2.05),
		LEAF_DRAGON,
		Enum.Material.Grass
	)
	blob(
		model,
		"Copa",
		CFrame.new(center + Vector3.new(0, 1.7 * s, 0)),
		Vector3.new(R * 1.55, 3.0 * s, R * 1.55),
		LEAF_DRAGON:Lerp(Color3.new(0, 0, 0), 0.06),
		Enum.Material.Grass
	)
	blob(
		model,
		"Copa",
		CFrame.new(center + Vector3.new(0, 2.5 * s, 0)),
		Vector3.new(R * 0.9, 1.8 * s, R * 0.9),
		LEAF_DRAGON:Lerp(Color3.new(1, 1, 1), 0.05),
		Enum.Material.Grass
	)
	blob(
		model,
		"Sombra",
		CFrame.new(center + Vector3.new(0, -0.9 * s, 0)),
		Vector3.new(R * 2.0, 0.5 * s, R * 2.0),
		Color3.fromRGB(45, 70, 38),
		Enum.Material.Grass
	)
	model.Parent = parent
	return trunkRadius
end

-- Embondeiro (baobá) com a base em "pos". scale ~1 = cerca de 20 studs de altura.
function Trees.baobab(parent: Instance, pos: Vector3, scale: number, rng: Random): number
	local model = Instance.new("Model")
	model.Name = "Embondeiro"
	local s = scale
	local height = 15 * s
	local baseRadius = 2.6 * s

	-- Tronco em garrafa: secções empilhadas, mais largas em baixo, a estreitar no topo.
	local sections = 6
	for i = 0, sections - 1 do
		local t = i / sections
		local radius = baseRadius * (1 - 0.35 * t * t)
		local y = height * (t + 0.5 / sections)
		blob(
			model,
			"Tronco",
			CFrame.new(pos + Vector3.new(0, y, 0)),
			Vector3.new(radius * 2, height / sections * 1.5, radius * 2),
			if i % 2 == 0 then BARK_BAOBAB else BARK_BAOBAB_DARK,
			Enum.Material.Wood
		)
	end
	-- Corpo sólido para os jogadores não atravessarem.
	local core = part(model, "Corpo", BARK_BAOBAB, Enum.Material.Wood)
	core.Shape = Enum.PartType.Cylinder
	core.Size = Vector3.new(height, baseRadius * 1.7, baseRadius * 1.7)
	core.CFrame = CFrame.new(pos + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	-- Base alargada e raízes.
	blob(
		model,
		"Base",
		CFrame.new(pos + Vector3.new(0, 0.6, 0)),
		Vector3.new(baseRadius * 2.5, 2.2, baseRadius * 2.5),
		BARK_BAOBAB_DARK,
		Enum.Material.Wood
	)

	-- Coroa: ramos curtos a sair do topo, cada um com um tufo de folhas.
	local top = pos + Vector3.new(0, height, 0)
	local count = rng:NextInteger(5, 8)
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local mid = top + out * 2.2 * s + Vector3.new(0, 1.8 * s, 0)
		limb(model, top - Vector3.new(0, 0.5, 0), mid, 0.9 * s, BARK_BAOBAB, Enum.Material.Wood)
		for _, k in { -1, 1 } do
			local side = Vector3.new(-out.Z, 0, out.X) * k
			local tip = mid + (out + side * 0.6).Unit * 1.8 * s + Vector3.new(0, 1.1 * s, 0)
			limb(model, mid, tip, 0.45 * s, BARK_BAOBAB, Enum.Material.Wood)
			blob(
				model,
				"Folhas",
				CFrame.new(tip + Vector3.new(0, 0.6 * s, 0)),
				Vector3.new(3.2, 1.6, 3.2) * s,
				LEAF_BAOBAB,
				Enum.Material.LeafyGrass
			)
		end
	end
	model.Parent = parent
	return baseRadius * 0.95
end

return Trees
