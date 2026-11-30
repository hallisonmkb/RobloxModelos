--!strict
-- Dig: montes de escavação em cada planeta. Segurar o botão (tempo da Broca) desenterra uma criatura
-- "suja", com a raridade escondida, que vai para a carga da nave.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))
local Carry = require(script.Parent:WaitForChild("Carry"))

local MAX_DISTANCE = 16 -- distância máxima do jogador ao monte (validação no servidor)

local Dig = {}

local rng = Random.new()
local lastDig: { [Player]: number } = {}

-- Há árvores ou rochas (pastas "Arvores" do mapa) a menos de 6 studs deste ponto?
local sceneryParams: OverlapParams? = nil
local function nearScenery(pos: Vector3): boolean
	if not sceneryParams then
		local folders = {}
		for _, d in World.get().Folder:GetDescendants() do
			if d:IsA("Folder") and d.Name == "Arvores" then
				table.insert(folders, d)
			end
		end
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = folders
		sceneryParams = params
	end
	local hits = workspace:GetPartBoundsInRadius(pos, 6, sceneryParams :: OverlapParams)
	return #hits > 0
end

local function randomSpot(index: number): Vector3
	local planet = Config.Planets[index]
	local pad = World.landing(index)
	for _ = 1, 20 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = math.sqrt(rng:NextNumber()) * (planet.Radius - 12)
		local pos = planet.Center + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
		-- Longe das outras covas, para não ficarem em cima umas das outras.
		local crowded = false
		for _, other in World.get().Mounds[index]:GetChildren() do
			if
				other:IsA("Model")
				and ((other:GetPivot().Position - pos) * Vector3.new(1, 0, 1)).Magnitude < 14
			then
				crowded = true
				break
			end
		end
		if (pos - pad).Magnitude > 16 and not nearScenery(pos) and not crowded then
			return pos
		end
	end
	return planet.Center
end

local spawnMound: (index: number, at: Vector3?, meteor: boolean?) -> Model?

-- A criatura já está enterrada quando a cova aparece (o tamanho da cova depende dela).
local buried: { [Model]: any } = {}

local function onDig(player: Player, mound: Model, index: number)
	if not mound.Parent then
		return
	end
	local data = Stats.data(player)
	local root = Stats.root(player)
	if not data or not root then
		return
	end
	local center = mound:GetPivot().Position
	if (root.Position - center).Magnitude > MAX_DISTANCE then
		return
	end
	-- Não deixa cavar mais rápido do que a broca permite.
	local now = os.clock()
	if now - (lastDig[player] or 0) < Stats.digTime(data) * 0.8 then
		return
	end
	if data.Carrying then
		Stats.notify(
			player,
			"Tem uma criatura nos braços: leve-a primeiro ao seu zoo.",
			Color3.fromRGB(255, 180, 60)
		)
		return
	end
	if #data.Cargo >= Stats.capacity(data) then
		Stats.notify(
			player,
			"Carga cheia! Leve as criaturas ao laboratório da estação.",
			Color3.fromRGB(255, 180, 60)
		)
		return
	end
	lastDig[player] = now

	local meteor = mound:GetAttribute("Meteorito") == true
	local blizzardCfg = (Config.Events :: any).Blizzard
	local inBlizzard = blizzardCfg ~= nil
		and index == blizzardCfg.Planet
		and workspace:GetAttribute("Nevasca") == true
	local boost = if meteor
		then Config.Events.Meteor.RareBoost
		elseif inBlizzard then blizzardCfg.RareBoost
		else nil
	-- Sai a criatura que já estava enterrada; na nevasca sorteia-se de novo (mais raras).
	local creature = if inBlizzard and not meteor then nil else buried[mound]
	if not creature then
		creature = Creatures.roll(index, boost, meteor or inBlizzard)
	end
	buried[mound] = nil
	-- Sorte do nível (Config.Nivel): a cada nível do jogador há mais hipóteses de a criatura ser
	-- trocada por uma mais rara (sorteada com um bónus que também cresce com o nível).
	local playerLevel = Stats.playerLevel(data)
	local luck = (playerLevel - 1) * Config.Nivel.LuckPerLevel
	if luck > 0 and rng:NextNumber() < luck then
		local better = Creatures.roll(
			index,
			(boost or 1) * (1 + (playerLevel - 1) * Config.Nivel.LuckBoost),
			meteor or inBlizzard
		)
		if better.Rarity > creature.Rarity then
			creature = better
			Stats.notify(
				player,
				`⭐ Sorte de nível {playerLevel}: saiu uma criatura mais rara!`,
				Color3.fromRGB(255, 225, 120)
			)
		end
	end
	table.insert(data.Cargo, creature)
	Stats.publish(player)
	Stats.notify(
		player,
		`Criatura suja desenterrada! ({#data.Cargo}/{Stats.capacity(data)}) Volte pela rota até o laboratório.`,
		Color3.fromRGB(200, 170, 120)
	)

	-- Poeira a subir e o monte some; outro aparece noutro lugar.
	local dust = Instance.new("Part")
	dust.Anchored = true
	dust.CanCollide = false
	dust.Transparency = 1
	dust.Size = Vector3.one
	dust.Position = center + Vector3.new(0, 1, 0)
	local smoke = Instance.new("Smoke")
	smoke.Color = Config.Planets[index].Color
	smoke.Size = 4
	smoke.RiseVelocity = 4
	smoke.Parent = dust
	dust.Parent = World.get().Effects
	task.delay(1.5, function()
		smoke.Enabled = false
	end)
	task.delay(4, function()
		dust:Destroy()
	end)

	mound:Destroy()
	-- Os meteoritos são extra: não dão lugar a uma cova nova.
	if not meteor then
		task.delay(Config.Planets[index].MoundRespawn, spawnMound, index)
	end
end

-- Bloco de terra (as covas são quadradas e retangulares, sem peças redondas).
local function soilBlock(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): BasePart
	return World.part(parent, name, size, cf, color, Enum.Material.Ground, Enum.PartType.Block)
end

-- Formatos das covas (sorteados): quadrados e retângulos de vários tamanhos, de terra remexida
-- onde algo foi enterrado. Cada cova tem uma placa de terra fresca, um buraco escuro no meio e
-- torrões de terra solta à volta da borda.
local MOUND_SHAPES = { "Quadrado", "Comprido", "Largo", "Rachado" } -- uma só cova: um animal em cada

-- Tamanho da cova conforme o peso do animal (Config.Animals.Kg): caracol ≈ 0,85× (mais
-- pequena perdia-se na erva), cão ≈ 1,1×, crocodilo ≈ 1,4×, os maiores até 1,7×.
local function moundScale(creature: any): number
	local kg = (Config.Animals.Kg :: any)[creature.Species] or Config.Animals.DefaultKg
	local mass = kg * (tonumber(creature.Mass) or 1)
	return math.clamp(0.85 + 0.2 * math.log10(1 + mass), 0.85, 1.7)
end

type Cova = { center: Vector3, rx: number, rz: number }

-- Rocha do meteorito meio enterrada no meio da cova, ainda em brasa e a fumegar.
local function addMeteorRock(mound: Model, pos: Vector3)
	mound:SetAttribute("Meteorito", true)
	local rock = World.part(
		mound,
		"Meteorito",
		Vector3.new(3.2, 2.4, 2.8),
		CFrame.new(pos + Vector3.new(0.6, 0.5, -0.4)) * CFrame.Angles(0.4, rng:NextNumber(0, 6.28), 0.3),
		Color3.fromRGB(70, 45, 35),
		Enum.Material.CrackedLava,
		Enum.PartType.Ball
	)
	rock.CanCollide = false
	local heat = Instance.new("PointLight")
	heat.Color = Color3.fromRGB(255, 120, 40)
	heat.Range = 12
	heat.Brightness = 2
	heat.Parent = rock
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(80, 70, 65)
	smoke.Size = 2
	smoke.Opacity = 0.15
	smoke.RiseVelocity = 3
	smoke.Parent = rock
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 170, 60))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.15, 0)
	sparks.Lifetime = NumberRange.new(0.6, 1.2)
	sparks.Rate = 6
	sparks.Speed = NumberRange.new(2, 4)
	sparks.SpreadAngle = Vector2.new(40, 40)
	sparks.Parent = rock
end

-- at = ponto fixo (cratera de um meteorito); meteor = cova de meteorito (criaturas mais raras).
spawnMound = function(index: number, fixedAt: Vector3?, meteor: boolean?): Model?
	local refs = World.get()
	local planet = Config.Planets[index]
	local pos = World.groundAt(fixedAt or randomSpot(index))
	local ground = pos.Y

	local mound = Instance.new("Model")
	mound.Name = "Monte"
	-- Chega ao cliente inteiro de uma vez (com streaming, as peças chegavam aos poucos e a
	-- animação via a cova vazia).
	mound.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local shape = MOUND_SHAPES[rng:NextInteger(1, #MOUND_SHAPES)]
	local creature =
		Creatures.roll(index, if meteor then Config.Events.Meteor.RareBoost else 1, meteor == true)
	buried[mound] = creature
	mound.Destroying:Connect(function()
		buried[mound] = nil
	end)
	local s = moundScale(creature)
	local rot = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local soil = planet.Color:Lerp(Color3.fromRGB(70, 52, 38), 0.65 + rng:NextNumber(-0.08, 0.08))
	local loose = soil:Lerp(planet.Color, 0.35)
	local holeColor = Color3.fromRGB(30, 22, 16)
	local function local3(x: number, z: number): Vector3
		return pos + rot:VectorToWorldSpace(Vector3.new(x, 0, z))
	end

	local covas: { Cova } = {}
	local first: BasePart? = nil
	local function cova(name: string, center: Vector3, rx: number, rz: number)
		local patch = soilBlock(
			mound,
			name,
			Vector3.new(rx * 2.5, 0.8, rz * 2.5),
			CFrame.new(center.X, ground, center.Z) * rot,
			soil
		)
		if not first then
			first = patch
		end
		local hole = soilBlock(
			mound,
			"Buraco",
			Vector3.new(rx * 1.5, 0.3, rz * 1.5),
			CFrame.new(center.X, ground + 0.32, center.Z) * rot,
			holeColor
		)
		hole.CanCollide = false
		hole.CanQuery = false
		-- Terra solta amontoada à volta do buraco.
		local count = math.floor(7 + (rx + rz) * 1.2)
		for i = 1, count do
			local a = i / count * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			-- Ponto na borda do retângulo (não de uma elipse): estica a direção até tocar num lado.
			local dx, dz = math.cos(a), math.sin(a)
			local reach = 0.9 / math.max(math.abs(dx) / rx, math.abs(dz) / rz)
			local edge = rot:VectorToWorldSpace(Vector3.new(dx * reach, 0, dz * reach))
			local size = rng:NextNumber(0.8, 1.4) * math.min(s, 1.1)
			local lump = soilBlock(
				mound,
				"Borda",
				Vector3.new(size, size * 0.95, size * rng:NextNumber(0.8, 1.3)),
				CFrame.new(center.X + edge.X, ground + 0.55, center.Z + edge.Z)
					* rot
					* CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), 0),
				loose:Lerp(soil, rng:NextNumber(0, 0.5))
			)
			lump.CanCollide = false
			lump.CanQuery = false
		end
		table.insert(covas, { center = center, rx = rx, rz = rz })
	end

	if shape == "Comprido" then
		cova("Terra", pos, 3.6 * s, 1.4 * s) -- vala comprida
	elseif shape == "Largo" then
		cova("Terra", pos, 3 * s, 2 * s) -- retângulo largo
	elseif shape == "Rachado" then
		-- Chão estalado: lajes de pedra levantadas à volta e uma fenda grande atravessada.
		cova("Terra", pos, 2.4 * s, 2.4 * s)
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local at = local3(math.cos(a) * 3.6 * s, math.sin(a) * 3.6 * s)
			local slab = World.part(
				mound,
				"Laje",
				Vector3.new(2, 0.45, 1.5) * s,
				CFrame.new(at.X, ground + 0.25, at.Z) * CFrame.Angles(0, -a, math.rad(rng:NextNumber(15, 35))),
				planet.Color:Lerp(Color3.fromRGB(90, 90, 95), 0.5),
				Enum.Material.Slate,
				Enum.PartType.Block
			)
			slab.CanCollide = false
		end
	else
		cova("Terra", pos, 2.2 * s, 2.2 * s)
	end
	local base = first :: BasePart
	mound:SetAttribute("Formato", shape)
	mound.PrimaryPart = base

	-- Sinais de que há algo vivo lá dentro, sem mostrar o que é: terra no buraco que empurra,
	-- brilho a espreitar, fendas que abrem, torrões que saltam e pedrinhas à volta.
	-- O cliente anima tudo (client/Mounds.luau); aqui fica só a posição de repouso.
	local main = covas[1]
	local c = main.center
	local k = math.min(s, 1.1)
	local glowColor = Color3.fromRGB(120, 255, 200)
	local glow = World.part(
		mound,
		"Brilho",
		Vector3.one * 0.6,
		CFrame.new(c.X + 0.5 * k, ground + 0.34, c.Z - 0.3 * k),
		glowColor,
		Enum.Material.Neon,
		Enum.PartType.Block
	)
	glow.CanCollide = false
	glow.CanQuery = false

	local bump = soilBlock(
		mound,
		"Lomba",
		Vector3.new(math.min(main.rx, main.rz) * 1.2, 0.7, math.min(main.rx, main.rz) * 1.2),
		CFrame.new(c.X, ground + 0.3, c.Z) * rot,
		soil
	)
	bump.CanCollide = false
	bump.CanQuery = false
	local inner = Instance.new("PointLight")
	inner.Name = "LuzInterna"
	inner.Color = glowColor
	inner.Range = 8
	inner.Brightness = 0.4
	inner.Parent = bump

	-- Torrões soltos dentro e à beira do buraco (saltam quando algo empurra por baixo).
	for _ = 1, rng:NextInteger(3, 6) do
		local a = rng:NextNumber(0, math.pi * 2)
		local rho = rng:NextNumber(0.2, 0.9)
		local off =
			rot:VectorToWorldSpace(Vector3.new(math.cos(a) * main.rx * rho, 0, math.sin(a) * main.rz * rho))
		local size = rng:NextNumber(0.4, 0.75)
		local clod = soilBlock(
			mound,
			"Torrao",
			Vector3.new(size, size, size * rng:NextNumber(0.8, 1.2)),
			CFrame.new(c.X + off.X, ground + 0.45 + size * 0.2, c.Z + off.Z)
				* rot
				* CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0),
			loose:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.25))
		)
		clod.CanCollide = false
		clod.CanQuery = false
	end

	-- Pedrinhas no chão, à volta.
	for _ = 1, rng:NextInteger(3, 6) do
		local a = rng:NextNumber(0, math.pi * 2)
		local rho = rng:NextNumber(1.3, 1.6)
		local off =
			rot:VectorToWorldSpace(Vector3.new(math.cos(a) * main.rx * rho, 0, math.sin(a) * main.rz * rho))
		local size = rng:NextNumber(0.3, 0.55)
		local pebble = World.part(
			mound,
			"Pedrinha",
			Vector3.one * size,
			CFrame.new(c.X + off.X, ground + size * 0.35, c.Z + off.Z),
			soil:Lerp(Color3.new(0.3, 0.3, 0.3), 0.4),
			Enum.Material.Slate,
			Enum.PartType.Block
		)
		pebble.CanCollide = false
		pebble.CanQuery = false
	end
	mound:SetAttribute("Forca", rng:NextNumber(0.35, 0.6)) -- quanto a terra mexe (pouco)
	local dirtColor = loose
	local spray = Instance.new("ParticleEmitter")
	spray.Name = "Terra"
	spray.Rate = 0
	spray.Color = ColorSequence.new(dirtColor)
	spray.Size = NumberSequence.new(0.35, 0.1)
	spray.Lifetime = NumberRange.new(0.5, 0.9)
	spray.Speed = NumberRange.new(5, 9)
	spray.SpreadAngle = Vector2.new(35, 35)
	spray.Acceleration = Vector3.new(0, -25, 0)
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Parent = bump
	mound:SetAttribute("Seed", rng:NextNumber(0, 100))
	CollectionService:AddTag(mound, "MonteVivo")

	local prompt = World.prompt(
		base,
		"Cavar",
		"Cavar",
		if meteor then "Meteorito (criatura rara!)" else "Terra remexida",
		Config.Upgrades.Broca.Levels[1].DigTime
	)
	prompt.UIOffset = Vector2.new(0, 80) -- a legenda fica abaixo da cova, para se ver o buraco
	-- Enquanto segura o botão: personagem parado, agachado, a cavar com a broca.
	prompt.PromptButtonHoldBegan:Connect(function(player)
		local data = Stats.data(player)
		if data and #data.Cargo < Stats.capacity(data) and not data.Carrying then
			Carry.dig(player, true, pos)
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		Carry.dig(player, false)
	end)
	prompt.Triggered:Connect(function(player)
		Carry.dig(player, false)
		local root = Stats.root(player)
		if root then
			Carry.sound(root, "DigDone")
		end
		local ok, err = pcall(onDig, player, mound, index)
		if not ok then
			warn(`[Dig] erro ao cavar ({player.Name}): {err}`)
		end
	end)
	if meteor then
		addMeteorRock(mound, pos)
	end
	mound.Parent = refs.Mounds[index]
	return mound
end

-- Cova de meteorito no ponto do impacto (Events). Desaparece sozinha se ninguém a cavar.
function Dig.spawnMeteorite(index: number, at: Vector3)
	local ok, result = pcall(spawnMound, index, at, true)
	if not ok then
		warn(`[Dig] erro ao criar meteorito: {result}`)
		return
	end
	local mound = result :: Model?
	if mound then
		task.delay(Config.Events.Meteor.SiteLifetime, function()
			if mound.Parent then
				mound:Destroy()
			end
		end)
	end
end

function Dig.start()
	World.get()
	-- Espera uns instantes: o terreno acabado de criar só conta para os raios (altura do chão)
	-- depois de a física o processar; sem isto as covas nasciam enterradas nas colinas.
	task.spawn(function()
		task.wait(1)
		for index, planet in Config.Planets do
			for _ = 1, planet.Mounds do
				local ok, err = pcall(spawnMound, index)
				if not ok then
					warn(`[Dig] erro ao criar cova: {err}`)
				end
			end
			print(`[Dig] {planet.Name}: {#World.get().Mounds[index]:GetChildren()} covas de escavação`)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastDig[player] = nil
	end)
end

return Dig
