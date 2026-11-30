--!strict
-- Creatures: sorteio das criaturas (animal, raridade, variante), renda e modelo 3D.
-- A criatura é decidida no servidor no momento em que é desenterrada; o jogador só a vê no laboratório.
--
-- As criaturas são os animais da pasta ServerStorage > Animals (server/Animals.luau): cada um tem
-- planeta e raridade fixos, e alguns só saem nos eventos. O modelo leva a etiqueta
-- "CriaturaAnimada" e os atributos "Shape" ("Animal") e "Seed"; o cliente anima-o pelo
-- esqueleto (shared/AnimalRig, client/CreatureAnim).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Animals = require(script.Parent:WaitForChild("Animals"))

export type Creature = {
	Species: string,
	Rarity: number,
	Variant: number,
	Planet: number,
	Scale: number?, -- tamanho no zoo (cresce com a Comida Intergaláctica; 1 = normal)
	Sex: string?, -- "M" macho, "F" fêmea
	Mass: number?, -- variação do peso deste animal (0,8 a 1,2 do peso típico da espécie)
}

local Creatures = {}

local rng = Random.new()

-- factor(i) multiplica o peso de cada opção (para dar mais chance às raras).
local function weightedPick(list: { any }, factor: ((number) -> number)?): number
	local function weight(i: number, item: any): number
		return item.Weight * (if factor then factor(i) else 1)
	end
	local total = 0
	for i, item in list do
		total += weight(i, item)
	end
	local roll = rng:NextNumber(0, total)
	for i, item in list do
		roll -= weight(i, item)
		if roll <= 0 then
			return i
		end
	end
	return 1
end

-- Sorteia-se a raridade e depois um animal desse planeta com essa raridade (ou a mais próxima).
-- rareBoost (> 1, meteoritos, nevasca): cada nível de raridade acima de Comum fica
-- rareBoost^(nível/2) vezes mais provável, e as variantes especiais rareBoost vezes mais.
-- "event" (covas de meteorito, nevasca) deixa sair também os animais só de evento.
function Creatures.roll(planetIndex: number, rareBoost: number?, event: boolean?): Creature
	local boost = rareBoost or 1
	local rarity = weightedPick(Config.Rarities, function(i)
		return boost ^ ((i - 1) / 2)
	end)
	local chosen = "?"
	local animal = Animals.pick(planetIndex, rarity, event == true, rng)
	if animal then
		chosen = animal.Name
		rarity = animal.Rarity
	else
		warn(
			`[Creatures] nenhum animal para o planeta {planetIndex}: falta a pasta Animals no ServerStorage?`
		)
	end
	return {
		Species = chosen,
		Rarity = rarity,
		Variant = weightedPick(Config.Variants, function(i)
			return if i > 1 then boost else 1
		end),
		Planet = planetIndex,
		Sex = if rng:NextNumber() < 0.5 then "M" else "F",
		Mass = math.floor(rng:NextNumber(0.8, 1.2) * 100) / 100,
	}
end

-- Dá sexo e variação de peso às criaturas que ainda não os têm (saves de antes). Devolve true
-- se mudou alguma coisa (para guardar).
function Creatures.ensureTraits(c: Creature): boolean
	local changed = false
	if c.Sex ~= "M" and c.Sex ~= "F" then
		c.Sex = if rng:NextNumber() < 0.5 then "M" else "F"
		changed = true
	end
	if type(c.Mass) ~= "number" then
		c.Mass = math.floor(rng:NextNumber(0.8, 1.2) * 100) / 100
		changed = true
	end
	return changed
end

-- Peso em kg: o típico da espécie × a variação deste animal × o tamanho ao cubo (cresce em todas
-- as direções quando come).
function Creatures.weightKg(c: Creature): number
	local animals = (Config :: any).Animals
	local base = (animals.Kg or {})[c.Species] or animals.DefaultKg or 20
	local scale = math.max(tonumber(c.Scale) or 1, 1)
	return base * (tonumber(c.Mass) or 1) * scale ^ 3
end

-- "♂ 4,2 kg", "♀ 350 g", "♂ 1,2 t".
function Creatures.traitsText(c: Creature): string
	local kg = Creatures.weightKg(c)
	local weight: string
	if kg < 1 then
		weight = `{math.floor(kg * 1000 + 0.5)} g`
	elseif kg < 10 then
		weight = string.format("%.1f kg", kg):gsub("%.", ",")
	elseif kg < 1000 then
		weight = `{math.floor(kg + 0.5)} kg`
	else
		weight = string.format("%.1f t", kg / 1000):gsub("%.", ",")
	end
	-- Cores (RichText): sexo azul ou rosa; peso de amarelo (leve) a vermelho (muito pesado), numa
	-- escala de 100 g a 50 t.
	local sex = if c.Sex == "F"
		then `<font color="#FF7AC8">♀ Fêmea</font>`
		else `<font color="#66B8FF">♂ Macho</font>`
	local heat = math.clamp((math.log10(math.max(kg, 0.001)) + 1) / 5.7, 0, 1)
	local warm = Color3.fromRGB(255, 235, 110):Lerp(Color3.fromRGB(255, 150, 40), math.min(heat * 2, 1))
	if heat > 0.5 then
		warm = Color3.fromRGB(255, 150, 40):Lerp(Color3.fromRGB(255, 45, 35), (heat - 0.5) * 2)
	end
	return `{sex} · <font color="#{warm:ToHex()}">{weight}</font>`
end

-- Créditos por segundo desta criatura no zoo.
function Creatures.income(c: Creature): number
	local rarity = Config.Rarities[c.Rarity] or Config.Rarities[1]
	local variant = Config.Variants[c.Variant] or Config.Variants[1]
	local planet = Config.Planets[c.Planet] :: any
	local planetBonus = if planet and planet.IncomeMultiplier then planet.IncomeMultiplier else 1
	local grown = math.max((tonumber(c.Scale) or 1) - 1, 0) * Config.Comida.IncomePerScale
	return rarity.Income * variant.Multiplier * planetBonus * (1 + grown)
end

function Creatures.describe(c: Creature): string
	local rarity = Config.Rarities[c.Rarity] or Config.Rarities[1]
	local text = `{c.Species} {rarity.Name}`
	if c.Variant > 1 then
		text ..= ` ({Config.Variants[c.Variant].Name})`
	end
	return text
end

function Creatures.rarityColor(c: Creature): Color3
	return (Config.Rarities[c.Rarity] or Config.Rarities[1]).Color
end

type Paint = { main: Color3, material: Enum.Material, reflectance: number }

-- Sem o modelo do animal (pasta em falta): uma bola simples, para o jogo não parar.
local function placeholder(c: Creature): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = c.Species
	local ball = Instance.new("Part")
	ball.Name = "Corpo"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * 2.5
	ball.Color = Creatures.rarityColor(c)
	ball.Anchored = true
	ball.PivotOffset = CFrame.new(0, -1.25, 0)
	ball.Parent = model
	model.PrimaryPart = ball
	return model, ball
end

-- Modelo da criatura, virado para -Z, com os pés em "base".
function Creatures.build(c: Creature, base: CFrame): Model
	local variant = Config.Variants[c.Variant] and Config.Variants[c.Variant].Name or "Normal"
	local paint: Paint? = nil
	if variant == "Dourada" then
		paint = { main = Color3.fromRGB(240, 185, 45), material = Enum.Material.Foil, reflectance = 0.35 }
	elseif variant == "Prateada" then
		paint = { main = Color3.fromRGB(205, 210, 220), material = Enum.Material.Foil, reflectance = 0.45 }
	elseif variant == "Arco-íris" then
		paint = { main = Color3.new(1, 1, 1), material = Enum.Material.Neon, reflectance = 0 }
	elseif variant == "Galáctica" then
		paint = { main = Color3.fromRGB(90, 40, 160), material = Enum.Material.Neon, reflectance = 0 }
	end

	local h = (Config :: any).Animals.Height
	local built, builtRoot = Animals.model(c.Species, h.Base + c.Rarity * h.PerRarity)
	if not built or not builtRoot then
		warn(`[Creatures] sem modelo para "{c.Species}" na pasta Animals`)
		built, builtRoot = placeholder(c)
	end
	local m = built :: Model
	local r = builtRoot :: BasePart
	m.Name = c.Species
	-- Variantes de cor (ouro, prata, arco-íris, galáctica): a textura do animal fica (olhos,
	-- pelo) e por cima vai um brilho da cor da variante (Highlight). As peças sem textura são
	-- pintadas dessa cor.
	if paint then
		local tint = if variant == "Arco-íris" then Color3.fromHSV(rng:NextNumber(), 0.7, 1) else paint.main
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.95 then
				local textured = (d:IsA("MeshPart") and d.TextureID ~= "")
					or d:FindFirstChildOfClass("SurfaceAppearance") ~= nil
				if not textured then
					d.Color = tint
					d.Material = paint.material
				end
				d.Reflectance = paint.reflectance
			end
		end
		local glow = Instance.new("Highlight")
		glow.Name = "BrilhoVariante"
		glow.FillColor = tint
		glow.FillTransparency = 0.5
		glow.OutlineColor = tint:Lerp(Color3.new(1, 1, 1), 0.5)
		glow.OutlineTransparency = 0.5
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Parent = m
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- chega inteira ao cliente (animação)

	local model = m
	local root = r
	-- Raridade: brilho e partículas; tamanho maior.
	if variant == "Galáctica" or c.Rarity >= 5 then
		-- Brilho discreto: poucas partículas pequenas da cor da raridade.
		local glitter = Instance.new("ParticleEmitter")
		glitter.Name = "Brilho"
		glitter.Color = ColorSequence.new(Creatures.rarityColor(c))
		glitter.LightEmission = 0.6
		glitter.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0) })
		glitter.Lifetime = NumberRange.new(0.8, 1.4)
		glitter.Rate = 4
		glitter.Speed = NumberRange.new(0.3, 0.8)
		glitter.SpreadAngle = Vector2.new(180, 180)
		glitter.Parent = root
	end
	-- Metal: de vez em quando um reflexo pequeno passa pelo corpo.
	if variant == "Dourada" or variant == "Prateada" then
		local glint = Instance.new("ParticleEmitter")
		glint.Name = "Reflexo"
		glint.Color = ColorSequence.new(
			if variant == "Dourada" then Color3.fromRGB(255, 240, 170) else Color3.fromRGB(240, 248, 255)
		)
		glint.LightEmission = 0.8
		glint.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.25),
			NumberSequenceKeypoint.new(1, 0),
		})
		glint.Lifetime = NumberRange.new(0.4, 0.6)
		glint.Rate = 1.5
		glint.Speed = NumberRange.new(0)
		glint.Parent = root
	end
	if c.Rarity >= 3 then
		local light = Instance.new("PointLight")
		light.Color = Creatures.rarityColor(c)
		light.Range = 6 + c.Rarity
		light.Brightness = 0.8
		light.Parent = root
	end

	-- Só a raiz fica ancorada; o resto pende dela pelas juntas (para o cliente animar).
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			if p ~= root then
				p.Anchored = false
				p.Massless = true
			end
		end
	end
	model:PivotTo(base)
	model:SetAttribute("Shape", "Animal")
	model:SetAttribute("Seed", rng:NextNumber(0, 100))
	CollectionService:AddTag(model, "CriaturaAnimada")
	return model
end

return Creatures
