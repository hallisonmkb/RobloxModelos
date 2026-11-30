--!strict
-- SpaceStation: cenário de estação espacial à volta da plataforma (inspirado em fotos da ISS):
-- - a Terra lá em baixo (oceano, continentes, nuvens e atmosfera), vista pelas janelas do chão;
-- - chão claro de painéis metálicos com juntas, e janelas de vidro com moldura iluminada;
-- - braços de treliça com painéis solares;
-- - portais com arco metálico, luzes azuis, vórtice e base com vidro iluminado.
-- Tudo decorativo: ancorado e sem colisão, exceto o chão e o vidro (onde se anda).

local SpaceStation = {}

SpaceStation.FLOOR = Color3.fromRGB(196, 202, 212) -- painéis claros do chão
SpaceStation.SEAM = Color3.fromRGB(120, 128, 142) -- juntas entre painéis
local METAL = Color3.fromRGB(150, 158, 172)
local DARK_METAL = Color3.fromRGB(80, 88, 102)
local GLOW = Color3.fromRGB(90, 200, 255)

local function part(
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

-- Peça decorativa: sem colisão, sem sombra e invisível aos raios (não atrapalha o jogo).
local function deco(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = part(parent, name, size, cf, color, material, shape)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- A Terra -------------------------------------------------------------------------------------

-- Disco deitado sobre a superfície de uma esfera, no ponto da direção "n".
local function onSphere(
	parent: Instance,
	name: string,
	center: Vector3,
	radius: number,
	n: Vector3,
	size: number,
	color: Color3,
	transparency: number
)
	local up = n.Unit
	local side = if math.abs(up.Y) < 0.95 then up:Cross(Vector3.yAxis).Unit else up:Cross(Vector3.xAxis).Unit
	local cf = CFrame.fromMatrix(center + up * radius, up, side)
	local p = deco(
		parent,
		name,
		Vector3.new(1, size, size * 0.7),
		cf,
		color,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	p.Transparency = transparency
end

-- Planeta Terra enorme por baixo da estação (o topo fica "depth" studs abaixo do chão).
-- Realista: com "texture" (imagem da Terra, ex.: a "Blue Marble" da NASA, carregada no Roblox)
-- usa uma esfera com essa fotografia; com "imported" (modelo "Terra" do ServerStorage) usa esse
-- modelo. Sem nenhum dos dois, faz uma Terra simples de peças (manchas de terra e nuvens).
-- latitude/longitude: que ponto da fotografia fica virado para cima (para afinar à vista).
function SpaceStation.earth(
	parent: Instance,
	below: Vector3,
	depth: number,
	texture: string?,
	imported: Model?,
	latitude: number?,
	longitude: number?,
	clouds: number? -- transparência das nuvens do modelo importado (1 = sem nuvens)
)
	local model = Instance.new("Model")
	model.Name = "Terra"
	-- Sempre enviada a todos: as camadas do modelo importado são peças pequenas com malhas enormes, e
	-- o streaming só as mandaria com o jogador perto do centro do planeta (ou seja, nunca).
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = parent
	local radius = 1000
	local center = below - Vector3.new(0, depth + radius, 0)
	-- Roda a esfera para pôr o ponto (latitude, longitude) da imagem no topo (o eixo dos polos é o Y).
	local turn = CFrame.Angles(0, 0, math.rad(90 - (latitude or 45)))
		* CFrame.Angles(0, math.rad(longitude or 0), 0)
	local function atmosphere()
		local air = deco(
			model,
			"Atmosfera",
			Vector3.one * 2048,
			CFrame.new(center),
			Color3.fromRGB(120, 190, 255),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		air.Transparency = 0.93
	end
	if imported then
		imported:PivotTo(CFrame.new(center) * turn)
		imported.Parent = model
		-- Diagnóstico: que peças o modelo traz (para perceber se alguma camada tapa o planeta).
		local lines = {}
		for _, d in imported:GetDescendants() do
			if d:IsA("BasePart") then
				local tex = ""
				if d:IsA("MeshPart") then
					tex = ` textura={d.TextureID}`
				end
				local mesh = d:FindFirstChildOfClass("SpecialMesh")
				if mesh then
					tex ..= ` malha={mesh.MeshType.Name} {mesh.MeshId} textura={mesh.TextureId} escala={math.floor(
						mesh.Scale.X
					)}`
				end
				-- Esferas sem fotografia (casca de brilho, bola lisa) tapam as camadas com imagem
				-- (superfície, água, nuvens): ficam escondidas.
				local textured = (d:IsA("MeshPart") and d.TextureID ~= "")
					or (mesh ~= nil and mesh.TextureId ~= "")
					or d:FindFirstChildOfClass("SurfaceAppearance") ~= nil
				if not textured then
					d.Transparency = 1
					tex ..= " → escondida"
				elseif mesh then
					-- Camadas com o mesmo tamanho cintilam (o Roblox não sabe qual desenhar à frente):
					-- separa-as uns studs, a terra por baixo, a água por cima e as nuvens por fora.
					-- As transparentes são desenhadas pela distância do centro da peça à câmara: com os
					-- centros todos no mesmo ponto a ordem troca a cada frame. Por isso a terra fica
					-- opaca e a água e as nuvens sobem um pouco (ficam sempre "mais perto" de quem está
					-- em cima, e a ordem não muda).
					local name = d.Name:lower()
					local layer = if name:find("cloud") or name:find("nuv")
						then 2
						elseif name:find("water") or name:find("agua") or name:find("ocean") then 1
						else 0
					mesh.Scale *= 1 + layer * 0.012
					if layer == 0 then
						d.Transparency = 0
						-- O Neon brilha e espalha a luz (esborrata os contornos): material liso e a
						-- imagem mais clara para não ficar escura na noite do espaço.
						d.Material = Enum.Material.SmoothPlastic
						mesh.VertexColor = Vector3.one * 1.35
					elseif layer == 2 and clouds ~= nil then
						-- Nuvens: 1 = desligadas; entre 0 e 1 = mais ou menos transparentes.
						d.Transparency = clouds
						d.CFrame += Vector3.new(0, layer * 15, 0)
					else
						d.CFrame += Vector3.new(0, layer * 15, 0)
					end
				end
				if d:FindFirstChildOfClass("SurfaceAppearance") then
					tex ..= " (SurfaceAppearance)"
				end
				table.insert(
					lines,
					`  {d.Name} ({d.ClassName}) tamanho={math.floor(d.Size.X)} transp={d.Transparency} {d.Material.Name}{tex}`
				)
			elseif d:IsA("Decal") or d:IsA("Texture") then
				table.insert(lines, `  {d.Name} ({d.ClassName}) em {d.Parent and d.Parent.Name} {d.Texture}`)
			end
		end
		print(`[SpaceStation] Terra importada, {#lines} peças:\n` .. table.concat(lines, "\n"))
		return -- o modelo já traz o seu aspeto (sem a nossa atmosfera por cima)
	end
	if texture and texture ~= "" then
		local globe =
			deco(model, "Globo", Vector3.one * radius * 2, CFrame.new(center) * turn, Color3.new(1, 1, 1))
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.TextureId = texture
		mesh.Parent = globe
		atmosphere()
		return
	end
	deco(
		model,
		"Oceano",
		Vector3.one * radius * 2,
		CFrame.new(center),
		Color3.fromRGB(35, 95, 200),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	local rng = Random.new(1969)
	local function randomDir(spread: number): Vector3
		local a = rng:NextNumber(0, math.pi * 2)
		local t = rng:NextNumber(0, spread)
		return Vector3.new(math.cos(a) * math.sin(t), math.cos(t), math.sin(a) * math.sin(t))
	end
	-- Continentes: manchas verdes e castanhas.
	for i = 1, 22 do
		local color = if i % 3 == 0 then Color3.fromRGB(160, 135, 90) else Color3.fromRGB(70, 125, 70)
		onSphere(
			model,
			"Continente",
			center,
			radius + 0.6,
			randomDir(0.75),
			rng:NextNumber(120, 360),
			color,
			0
		)
	end
	-- Nuvens: muitas manchas brancas, um pouco transparentes.
	for _ = 1, 70 do
		onSphere(
			model,
			"Nuvem",
			center,
			radius + rng:NextNumber(3, 8),
			randomDir(0.8),
			rng:NextNumber(50, 240),
			Color3.fromRGB(245, 248, 255),
			rng:NextNumber(0.1, 0.4)
		)
	end
	-- Atmosfera: uma casca azul clara a brilhar à volta.
	local air = deco(
		model,
		"Atmosfera",
		Vector3.one * 2048,
		CFrame.new(center),
		Color3.fromRGB(120, 190, 255),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	air.Transparency = 0.9
end

-- Chão ----------------------------------------------------------------------------------------

-- Retângulo de chão (min/max em X e Z) com o topo à altura "top".
local function slab(parent: Instance, minX: number, maxX: number, minZ: number, maxZ: number, top: number)
	if maxX - minX < 0.05 or maxZ - minZ < 0.05 then
		return
	end
	local p = part(
		parent,
		"Piso",
		Vector3.new(maxX - minX, 4, maxZ - minZ),
		CFrame.new((minX + maxX) / 2, top - 2, (minZ + maxZ) / 2),
		SpaceStation.FLOOR,
		Enum.Material.SmoothPlastic
	)
	p.Reflectance = 0.04
end

export type Window = { MinX: number, MaxX: number, MinZ: number, MaxZ: number }

-- Janela de vidro no chão, com moldura metálica e uma faixa de luz à volta.
local function window(parent: Instance, w: Window, top: number)
	local sx, sz = w.MaxX - w.MinX, w.MaxZ - w.MinZ
	local mid = Vector3.new((w.MinX + w.MaxX) / 2, top, (w.MinZ + w.MaxZ) / 2)
	local glass = part(
		parent,
		"VidroChao",
		Vector3.new(sx, 0.6, sz),
		CFrame.new(mid - Vector3.new(0, 0.3, 0)),
		Color3.fromRGB(170, 215, 255),
		Enum.Material.SmoothPlastic
	)
	glass.Transparency = 0.82
	glass.Reflectance = 0.15
	-- Moldura (4 lados) e luz por dentro.
	local f = 1.4
	for _, s in { -1, 1 } do
		deco(
			parent,
			"Moldura",
			Vector3.new(sx + f * 2, 0.35, f),
			CFrame.new(mid + Vector3.new(0, 0.17, s * (sz / 2 + f / 2 - 0.2))),
			METAL,
			Enum.Material.Metal
		)
		deco(
			parent,
			"Moldura",
			Vector3.new(f, 0.35, sz),
			CFrame.new(mid + Vector3.new(s * (sx / 2 + f / 2 - 0.2), 0.17, 0)),
			METAL,
			Enum.Material.Metal
		)
		deco(
			parent,
			"LuzJanela",
			Vector3.new(sx, 0.12, 0.3),
			CFrame.new(mid + Vector3.new(0, 0.05, s * (sz / 2 - 0.1))),
			GLOW,
			Enum.Material.Neon
		)
		deco(
			parent,
			"LuzJanela",
			Vector3.new(0.3, 0.12, sz),
			CFrame.new(mid + Vector3.new(s * (sx / 2 - 0.1), 0.05, 0)),
			GLOW,
			Enum.Material.Neon
		)
	end
	-- Travessas finas a dividir o vidro em painéis (como a cúpula da estação).
	local bars = math.max(1, math.floor(sx / 14))
	for i = 1, bars - 1 do
		local x = w.MinX + i * sx / bars
		deco(
			parent,
			"Travessa",
			Vector3.new(0.5, 0.25, sz),
			CFrame.new(x, top + 0.1, mid.Z),
			METAL,
			Enum.Material.Metal
		)
	end
end

-- Chão retangular de painéis claros com janelas de vidro (em qualquer sítio, sem se sobreporem).
-- As juntas dos painéis desenham-se à volta das janelas.
function SpaceStation.floor(
	parent: Instance,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	top: number,
	windows: { Window }
)
	local model = Instance.new("Model")
	model.Name = "ChaoEstacao"
	model.Parent = parent
	-- Divide o retângulo numa grelha pelas bordas de todas as janelas: cada célula que não cai
	-- numa janela vira chão (as células seguidas da mesma fila juntam-se numa peça só).
	local xs, zs = { minX, maxX }, { minZ, maxZ }
	for _, w in windows do
		table.insert(xs, w.MinX)
		table.insert(xs, w.MaxX)
		table.insert(zs, w.MinZ)
		table.insert(zs, w.MaxZ)
		window(model, w, top)
	end
	table.sort(xs)
	table.sort(zs)
	local function covered(cx: number, cz: number): boolean
		for _, w in windows do
			if cx > w.MinX and cx < w.MaxX and cz > w.MinZ and cz < w.MaxZ then
				return true
			end
		end
		return false
	end
	for j = 1, #zs - 1 do
		local z0, z1 = zs[j], zs[j + 1]
		if z1 - z0 > 0.05 then
			local runStart: number? = nil
			for i = 1, #xs - 1 do
				local x0, x1 = xs[i], xs[i + 1]
				local solid = x1 - x0 > 0.05 and not covered((x0 + x1) / 2, (z0 + z1) / 2)
				if solid and not runStart then
					runStart = x0
				elseif not solid and runStart and x1 - x0 > 0.05 then
					slab(model, runStart, x0, z0, z1, top)
					runStart = nil
				end
			end
			if runStart then
				slab(model, runStart, xs[#xs], z0, z1, top)
			end
		end
	end
	-- Juntas entre painéis (de 16 em 16 studs), sem passar por cima das janelas.
	local function inWindow(px: number, pz: number): boolean
		for _, w in windows do
			if px > w.MinX - 1.5 and px < w.MaxX + 1.5 and pz > w.MinZ - 1.5 and pz < w.MaxZ + 1.5 then
				return true
			end
		end
		return false
	end
	local step = 16
	local function seamRun(fixed: number, from: number, to: number, alongX: boolean)
		-- Junta em pedaços de 4 studs (salta os que caem numa janela).
		local runStart: number? = nil
		local pos = from
		while pos <= to do
			local px, pz = if alongX then pos else fixed, if alongX then fixed else pos
			local blocked = inWindow(px, pz) or pos >= to
			if not blocked and not runStart then
				runStart = pos
			elseif blocked and runStart then
				local a, b = runStart, pos
				local len = b - a
				if len > 0.5 then
					local midPos = (a + b) / 2
					local size = if alongX then Vector3.new(len, 0.06, 0.25) else Vector3.new(0.25, 0.06, len)
					local cf = if alongX
						then CFrame.new(midPos, top + 0.03, fixed)
						else CFrame.new(fixed, top + 0.03, midPos)
					deco(model, "Junta", size, cf, SpaceStation.SEAM, Enum.Material.SmoothPlastic)
				end
				runStart = nil
			end
			pos += 4
		end
	end
	local z = minZ + step
	while z < maxZ - 1 do
		seamRun(z, minX + 1, maxX - 1, true)
		z += step
	end
	local x = minX + step
	while x < maxX - 1 do
		seamRun(x, minZ + 1, maxZ - 1, false)
		x += step
	end
	return model
end

-- Juntas em grelha sobre um disco de chão (a estação redonda).
function SpaceStation.discSeams(parent: Instance, center: Vector3, radius: number)
	local model = Instance.new("Model")
	model.Name = "JuntasEstacao"
	model.Parent = parent
	local step = 12
	local k = -math.floor(radius / step)
	while k * step < radius do
		local d = k * step
		local half = math.sqrt(math.max(radius * radius - d * d, 0)) - 1
		if half > 1 then
			deco(
				model,
				"Junta",
				Vector3.new(half * 2, 0.06, 0.25),
				CFrame.new(center + Vector3.new(0, 0.03, d)),
				SpaceStation.SEAM
			)
			deco(
				model,
				"Junta",
				Vector3.new(0.25, 0.06, half * 2),
				CFrame.new(center + Vector3.new(d, 0.03, 0)),
				SpaceStation.SEAM
			)
		end
		k += 1
	end
	-- Anel de luz à volta do bordo do disco.
	local segments = 48
	for i = 1, segments do
		local a = (i - 0.5) / segments * math.pi * 2
		local p = center + Vector3.new(math.cos(a), 0, math.sin(a)) * (radius - 1.2)
		deco(
			model,
			"LuzBordo",
			Vector3.new(0.3, 0.1, radius * math.pi * 2 / segments + 0.1),
			CFrame.lookAt(p, center) * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, math.pi / 2, 0),
			GLOW,
			Enum.Material.Neon
		)
	end
	return model
end

-- Treliça e painéis solares --------------------------------------------------------------------

-- Treliça quadrada de "a" a "b" (barras nos 4 cantos e travessas em zigue-zague).
local function truss(parent: Instance, a: Vector3, b: Vector3, width: number)
	local length = (b - a).Magnitude
	local frame = CFrame.lookAt((a + b) / 2, b)
	local h = width / 2
	for _, corner in { Vector2.new(-h, -h), Vector2.new(h, -h), Vector2.new(-h, h), Vector2.new(h, h) } do
		deco(
			parent,
			"Barra",
			Vector3.new(0.5, 0.5, length),
			frame * CFrame.new(corner.X, corner.Y, 0),
			METAL,
			Enum.Material.Metal
		)
	end
	local bays = math.max(1, math.floor(length / width))
	local bay = length / bays
	for i = 0, bays do
		local zz = -length / 2 + i * bay
		for _, side in { -h, h } do
			deco(
				parent,
				"Travessa",
				Vector3.new(width, 0.35, 0.35),
				frame * CFrame.new(0, side, zz),
				METAL,
				Enum.Material.Metal
			)
			deco(
				parent,
				"Travessa",
				Vector3.new(0.35, width, 0.35),
				frame * CFrame.new(side, 0, zz),
				METAL,
				Enum.Material.Metal
			)
		end
		if i < bays then
			local diag = math.sqrt(width * width + bay * bay)
			local angle = math.atan2(width, bay)
			for _, side in { -h, h } do
				deco(
					parent,
					"Diagonal",
					Vector3.new(0.3, 0.3, diag),
					frame
						* CFrame.new(side, 0, zz + bay / 2)
						* CFrame.Angles(angle * (if i % 2 == 0 then 1 else -1), 0, 0),
					DARK_METAL,
					Enum.Material.Metal
				)
			end
		end
	end
end

-- Par de asas de painéis solares presas num ponto da treliça, perpendiculares a ela.
local function solarArray(parent: Instance, at: CFrame, span: number)
	local cell = Color3.fromRGB(70, 60, 40) -- dourado escuro, como os painéis da estação real
	deco(parent, "Mastro", Vector3.new(0.8, span * 2 + 4, 0.8), at, METAL, Enum.Material.Metal)
	for _, s in { -1, 1 } do
		local wing = at * CFrame.new(0, s * (span / 2 + 2), 0)
		local panel = deco(parent, "PainelSolar", Vector3.new(0.3, span, 12), wing, cell, Enum.Material.Glass)
		panel.Reflectance = 0.35
		panel.Transparency = 0
		-- Grelha das células e moldura prateada.
		for k = 1, 5 do
			deco(
				parent,
				"Celula",
				Vector3.new(0.35, 0.25, 12),
				wing * CFrame.new(0, -span / 2 + k * span / 6, 0),
				Color3.fromRGB(200, 170, 110),
				Enum.Material.Metal
			)
		end
		for _, e in { -6, 6 } do
			deco(
				parent,
				"Moldura",
				Vector3.new(0.4, span, 0.4),
				wing * CFrame.new(0, 0, e),
				METAL,
				Enum.Material.Metal
			)
		end
	end
end

-- Braço da estação: treliça de "from" na direção "dir" com painéis solares ao longo.
function SpaceStation.arm(parent: Instance, from: Vector3, dir: Vector3, length: number)
	local model = Instance.new("Model")
	model.Name = "BracoSolar"
	model.Parent = parent
	local d = Vector3.new(dir.X, 0, dir.Z).Unit
	local to = from + d * length
	truss(model, from, to, 4)
	local frame = CFrame.lookAt(from, to)
	local count = math.max(1, math.floor(length / 26))
	for i = 1, count do
		local along = length * (i - 0.3) / count
		solarArray(model, frame * CFrame.new(0, 0, -along), 16)
	end
	-- Módulo cilíndrico na ponta (radiador e luzes de posição).
	local tip = deco(
		model,
		"Modulo",
		Vector3.new(10, 6, 6),
		CFrame.lookAt(to, to + d) * CFrame.Angles(0, math.pi / 2, 0),
		Color3.fromRGB(228, 230, 236),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	local blink = deco(
		model,
		"LuzPosicao",
		Vector3.one,
		tip.CFrame * CFrame.new(0, 3.2, 0),
		Color3.fromRGB(255, 60, 60),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	local light = Instance.new("PointLight")
	light.Color = blink.Color
	light.Range = 10
	light.Parent = blink
	return model
end

-- Portal --------------------------------------------------------------------------------------

-- Tira as texturas a um modelo importado e pinta-o com as cores lisas da estação: as peças que
-- brilham (Neon, campo de força, transparentes ou com nome de vórtice/luz) ficam da cor do
-- vórtice a brilhar; as outras ficam metal claro (as grandes) ou cinzento (as pequenas).
-- Escreve no Output (uma vez) a lista das peças, para se poder afinar.
local GLOW_NAMES =
	{ "portal", "vortex", "vortice", "swirl", "center", "centro", "glow", "light", "luz", "neon", "effect" }
local listedPlain = false
local function paintPlain(m: Model, swirl: Color3)
	local lines = {}
	local biggest = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			biggest = math.max(biggest, d.Size.Magnitude)
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			local name = d.Name:lower()
			local glow = d.Material == Enum.Material.Neon
				or d.Material == Enum.Material.ForceField
				or (d.Transparency > 0.05 and d.Transparency < 0.95)
			for _, word in GLOW_NAMES do
				if name:find(word, 1, true) then
					glow = true
				end
			end
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
			local mesh = d:FindFirstChildOfClass("SpecialMesh")
			if mesh then
				mesh.TextureId = ""
			end
			if glow then
				d.Color = swirl
				d.Material = Enum.Material.Neon
			else
				local big = d.Size.Magnitude > biggest * 0.35
				d.Color = if big then SpaceStation.FLOOR else METAL
				d.Material = Enum.Material.SmoothPlastic
			end
			table.insert(
				lines,
				`  {d.Name} ({d.ClassName}) tamanho={math.floor(d.Size.Magnitude)} → {if glow
					then "brilho"
					else "metal"}`
			)
		end
	end
	if not listedPlain then
		listedPlain = true
		print(`[SpaceStation] Portal importado, {#lines} peças pintadas:\n` .. table.concat(lines, "\n"))
	end
end

-- Portal de viagem: base com vidro iluminado, arco metálico com luzes e um vórtice a brilhar.
-- "ground" é o ponto no chão; o portal fica de frente para "facing" (o centro da estação), para
-- quem olha para os caminhos o ver de frente. Com "imported" (modelo "Portal" do ServerStorage)
-- usa esse modelo em vez do arco feito por código; "yaw" (graus) roda-o se vier virado de lado.
-- Devolve a peça do vórtice (invisível no modelo importado), que leva o letreiro e o botão.
function SpaceStation.portal(
	parent: Instance,
	name: string,
	ground: Vector3,
	color: Color3,
	facing: Vector3?,
	imported: Model?,
	yaw: number?,
	plain: boolean? -- pintar o modelo importado com cores lisas (sem texturas)
): Part
	local model = Instance.new("Model")
	model.Name = name .. "Arco"
	model.Parent = parent
	local function turnToFacing()
		if facing then
			local look = Vector3.new(facing.X, ground.Y, facing.Z)
			if (look - ground).Magnitude > 0.1 then
				model.WorldPivot = CFrame.new(ground)
				model:PivotTo(CFrame.lookAt(ground, look) * CFrame.Angles(0, math.rad(yaw or 0), 0))
			end
		end
	end
	if imported then
		if plain then
			paintPlain(imported, color:Lerp(Color3.fromRGB(60, 150, 255), 0.45))
		end
		local _, size = imported:GetBoundingBox()
		imported:PivotTo(CFrame.new(ground + Vector3.new(0, size.Y / 2, 0)))
		imported.Parent = model
		-- Peça invisível no meio do portal: letreiro e botão "Viajar".
		local anchor = deco(
			model,
			name,
			Vector3.new(1, size.Y * 0.6, size.Y * 0.6),
			CFrame.new(ground + Vector3.new(0, size.Y / 2, 0)),
			color,
			Enum.Material.Neon
		)
		anchor.Transparency = 1
		turnToFacing()
		return anchor
	end
	local radius = 6.5 -- raio do vórtice
	local center = ground + Vector3.new(0, radius + 2.2, 0)
	local swirl = color:Lerp(Color3.fromRGB(60, 150, 255), 0.45)

	-- Base com degrau e painéis de vidro iluminados à frente e atrás.
	local base = part(
		model,
		"BasePortal",
		Vector3.new(19, 0.8, 11),
		CFrame.new(ground + Vector3.new(0, 0.4, 0)),
		METAL,
		Enum.Material.Metal
	)
	base.Reflectance = 0.05
	for _, s in { -1, 1 } do
		local plate = deco(
			model,
			"VidroBase",
			Vector3.new(12, 0.15, 3.6),
			CFrame.new(ground + Vector3.new(0, 0.85, s * 3.2)),
			swirl,
			Enum.Material.Neon
		)
		plate.Transparency = 0.35
		for _, x in { -8.6, 8.6 } do
			deco(
				model,
				"LuzCanto",
				Vector3.new(0.8, 0.2, 0.8),
				CFrame.new(ground + Vector3.new(x, 0.9, s * 4.6)),
				GLOW,
				Enum.Material.Neon
			)
		end
	end

	-- Arco: anel de segmentos grossos com uma faixa de luz por dentro.
	local segments = 22
	for i = 1, segments do
		local a0 = (i - 1) / segments * math.pi * 2
		local a1 = i / segments * math.pi * 2
		local am = (a0 + a1) / 2
		local function at(a: number, r: number): Vector3
			return center + Vector3.new(math.cos(a) * r, math.sin(a) * r, 0)
		end
		local outer = radius + 1.4
		local chord = (at(a1, outer) - at(a0, outer)).Magnitude + 0.2
		local mid = at(am, outer)
		local seg = part(
			model,
			"Aro",
			Vector3.new(chord, 2.6, 3.2),
			CFrame.lookAt(mid, mid + Vector3.zAxis, Vector3.new(-math.sin(am), math.cos(am), 0))
				* CFrame.Angles(0, 0, 0),
			METAL,
			Enum.Material.Metal
		)
		seg.CFrame = CFrame.fromMatrix(
			mid,
			Vector3.new(-math.sin(am), math.cos(am), 0),
			Vector3.new(math.cos(am), math.sin(am), 0)
		)
		local inner = at(am, radius + 0.05)
		local strip = deco(
			model,
			"AroLuz",
			Vector3.new(chord * radius / outer, 0.3, 3.4),
			CFrame.fromMatrix(
				inner,
				Vector3.new(-math.sin(am), math.cos(am), 0),
				Vector3.new(math.cos(am), math.sin(am), 0)
			),
			GLOW,
			Enum.Material.Neon
		)
		strip.Transparency = 0.1
		-- Grampos mais escuros com luz, de 4 em 4 segmentos (como na referência).
		if i % 4 == 0 then
			local clampPos = at(am, outer + 0.3)
			local clamp = deco(
				model,
				"Grampo",
				Vector3.new(1.8, 3.2, 4),
				CFrame.fromMatrix(
					clampPos,
					Vector3.new(-math.sin(am), math.cos(am), 0),
					Vector3.new(math.cos(am), math.sin(am), 0)
				),
				DARK_METAL,
				Enum.Material.Metal
			)
			deco(
				model,
				"GrampoLuz",
				Vector3.new(0.5, 0.6, 4.1),
				clamp.CFrame * CFrame.new(0, 1.1, 0),
				GLOW,
				Enum.Material.Neon
			)
		end
	end
	-- Pilares que seguram o arco à base.
	for _, s in { -1, 1 } do
		part(
			model,
			"Pilar",
			Vector3.new(2.6, radius + 2, 3.6),
			CFrame.new(ground + Vector3.new(s * (radius + 1.6), (radius + 2) / 2 + 0.8, 0)),
			METAL,
			Enum.Material.Metal
		)
		deco(
			model,
			"PilarLuz",
			Vector3.new(0.3, radius, 0.3),
			CFrame.new(ground + Vector3.new(s * (radius + 0.25), radius / 2 + 1.5, 1.85)),
			GLOW,
			Enum.Material.Neon
		)
	end

	-- Vórtice: disco a brilhar, um núcleo mais escuro e partículas a girar.
	local vortex = part(
		model,
		name,
		Vector3.new(0.4, radius * 2, radius * 2),
		CFrame.new(center) * CFrame.Angles(0, math.rad(90), 0),
		swirl,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	vortex.Transparency = 0.25
	vortex.CanCollide = false
	local core = deco(
		model,
		"Nucleo",
		Vector3.new(0.5, radius * 1.1, radius * 1.1),
		vortex.CFrame,
		Color3.fromRGB(15, 25, 70),
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	-- Opaco: dois discos transparentes no mesmo sítio piscavam (o Roblox trocava a ordem).
	core.Transparency = 0
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Redemoinho"
	sparks.Color = ColorSequence.new(swirl:Lerp(Color3.new(1, 1, 1), 0.4), swirl)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = NumberSequence.new(0.2, 1)
	sparks.Lifetime = NumberRange.new(1, 1.8)
	sparks.Rate = 40
	sparks.Speed = NumberRange.new(0.5, 1.5)
	sparks.RotSpeed = NumberRange.new(-180, 180)
	sparks.SpreadAngle = Vector2.new(10, 10)
	sparks.Parent = vortex
	local light = Instance.new("PointLight")
	light.Color = swirl
	light.Range = 18
	light.Brightness = 2
	light.Parent = vortex
	turnToFacing()
	return vortex
end

return SpaceStation
