--!strict
-- Animals: os animais da pasta ServerStorage > Animals (modelos da Creator Store, "Animals w") são
-- as criaturas que se desenterram. Cada animal pertence a um planeta, tem uma raridade fixa e
-- alguns só aparecem nos eventos (covas de meteorito e nevasca).
--
-- A arrumação vem de Config.Animals.Species (por nome do modelo). Os que lá não estão são
-- arrumados sozinhos: pelo nome (frio → Glacius, savana → Savana, peixes → Lua Poeira, dinossauros
-- e criaturas míticas → só nos eventos) e, dentro de cada planeta, os maiores são os mais raros.
-- No arranque escreve-se no Output a lista completa, para se poder corrigir na Config.
-- Sem a pasta Animals, o jogo usa as criaturas antigas feitas por código (Creatures.luau).

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local AnimalRig = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("AnimalRig"))

export type Entry = {
	Name: string,
	Planet: number, -- 0 = qualquer planeta (só nos eventos)
	Rarity: number,
	Event: boolean,
	Size: number, -- maior medida do modelo original (para ordenar)
	Order: number,
}

local Animals = {}

local cfg = (Config :: any).Animals or {}
local entries: { Entry }? = nil
local byName: { [string]: Entry } = {}
local folderRef: Instance? = nil

-- Palavras do nome (em inglês, como vêm no modelo) que decidem o planeta, quando a Config não diz.
local EVENT_WORDS = {
	"dragon",
	"leviathan",
	"serpent",
	"phoenix",
	"admin",
	"brainrot",
	"kraken",
	"hydra",
	"griffin",
	"gryphon",
	"unicorn",
	"pegasus",
	"titan",
	"cosmic",
	"galaxy",
	"void",
	"aether",
	"celestial",
	"spirit",
	"ghost",
	"demon",
	"angel",
	"saurus",
	"raptor",
	"rex",
	"archaeopteryx",
	"ptero",
	"triceratops",
	"dino",
	"mammoth",
}
local COLD_WORDS = {
	"penguin",
	"polar",
	"seal",
	"walrus",
	"arctic",
	"snow",
	"ice",
	"frost",
	"yak",
	"reindeer",
	"husky",
	"wolf",
	"owl",
	"orca",
	"narwhal",
	"beluga",
	"puffin",
	"otter",
	"ermine",
	"lynx",
	"moose",
	"bear",
	"fox",
	"hare",
	"goat",
	"elk",
	"deer",
}
local SAVANNA_WORDS = {
	"lion",
	"zebra",
	"giraffe",
	"elephant",
	"rhino",
	"hippo",
	"cheetah",
	"hyena",
	"aardvark",
	"caracal",
	"meerkat",
	"ostrich",
	"antelope",
	"gazelle",
	"gnu",
	"wildebeest",
	"leopard",
	"jackal",
	"warthog",
	"baboon",
	"monkey",
	"gorilla",
	"croc",
	"alligator",
	"lizard",
	"snake",
	"cobra",
	"scorpion",
	"camel",
	"vulture",
	"buffalo",
	"bison",
	"kangaroo",
	"tortoise",
	"chameleon",
	"gecko",
	"iguana",
	"tiger",
	"panther",
	"jaguar",
	"horse",
	"donkey",
	"cow",
	"bull",
	"capybara",
	"armadillo",
	"spider",
	"ant",
	"beetle",
}
local WATER_WORDS = {
	"fish",
	"shark",
	"whale",
	"ray",
	"eel",
	"octopus",
	"squid",
	"jelly",
	"crab",
	"goby",
	"barracuda",
	"seahorse",
	"turtle",
	"dolphin",
	"coral",
	"clam",
	"lobster",
	"shrimp",
	"star",
	"angler",
	"puffer",
	"tuna",
	"salmon",
	"piranha",
	"manta",
	"urchin",
	"snail",
	"axolotl",
	"frog",
	"duck",
}

local function hasWord(name: string, words: { string }): boolean
	local lower = name:lower()
	for _, w in words do
		if lower:find(w, 1, true) then
			return true
		end
	end
	return false
end

local function findFolder(): Instance?
	local name = cfg.Folder or "Animals"
	local f = ServerStorage:FindFirstChild(name)
	if not f then
		for _, d in ServerStorage:GetChildren() do
			if d.Name:lower() == name:lower() then
				return d
			end
		end
	end
	return f
end

local function build()
	local list: { Entry } = {}
	entries = list
	local folder = findFolder()
	folderRef = folder
	if not folder then
		return
	end
	local fixed: { [string]: any } = cfg.Species or {}
	local auto: { [number]: { Entry } } = {}
	for _, m in folder:GetChildren() do
		if not (m:IsA("Model") or m:IsA("BasePart")) then
			continue
		end
		local size = 1
		if m:IsA("Model") then
			local ok, extents = pcall(function()
				return m:GetExtentsSize()
			end)
			if ok then
				size = extents.Magnitude
			end
		else
			size = (m :: BasePart).Size.Magnitude
		end
		local set = fixed[m.Name]
		if set and set.Hunter then
			continue -- caçador na rota (Config.Hunters): não sai nas covas nem aparece no catálogo
		end
		local entry: Entry = {
			Name = m.Name,
			Planet = 1,
			Rarity = 1,
			Event = false,
			Size = size,
			Order = 0,
		}
		if set then
			entry.Planet = set.Planet or 0
			entry.Event = set.Event == true or entry.Planet == 0
			entry.Rarity = math.clamp(set.Rarity or 1, 1, #Config.Rarities)
		elseif hasWord(m.Name, EVENT_WORDS) then
			-- Dinossauros e criaturas míticas: só nos eventos, Lendário ou Mítico.
			entry.Planet = 0
			entry.Event = true
			entry.Rarity = if hasWord(
					m.Name,
					{ "dragon", "leviathan", "admin", "brainrot", "kraken", "titan" }
				)
				then 6
				else 5
		else
			entry.Planet = if hasWord(m.Name, COLD_WORDS)
				then 3
				elseif hasWord(m.Name, SAVANNA_WORDS) then 2
				elseif hasWord(m.Name, WATER_WORDS) then 1
				else 1 + (#m.Name * 7 + string.byte(m.Name, 1)) % 3 -- os outros, espalhados
			entry.Planet = math.clamp(entry.Planet, 1, #Config.Planets)
			auto[entry.Planet] = auto[entry.Planet] or {}
			table.insert(auto[entry.Planet], entry)
		end
		table.insert(list, entry)
		byName[entry.Name] = entry
	end
	-- Raridade automática: dentro de cada planeta, do mais pequeno (Comum) ao maior (Lendário).
	local cuts = cfg.AutoRarityCuts or { 0.4, 0.65, 0.83, 0.95 } -- fração acumulada por raridade
	for _, group in auto do
		table.sort(group, function(a, b)
			return a.Size < b.Size
		end)
		for i, entry in group do
			local f = (i - 0.5) / #group
			local rarity = #cuts + 1
			for r, cut in cuts do
				if f <= cut then
					rarity = r
					break
				end
			end
			entry.Rarity = rarity
		end
	end
	table.sort(list, function(a, b)
		local pa = if a.Planet == 0 then 99 else a.Planet
		local pb = if b.Planet == 0 then 99 else b.Planet
		if pa ~= pb then
			return pa < pb
		end
		if a.Rarity ~= b.Rarity then
			return a.Rarity < b.Rarity
		end
		return a.Name < b.Name
	end)
	for i, entry in list do
		entry.Order = i
	end
	-- Resumo no Output (para corrigir na Config.Animals.Species o que estiver mal arrumado).
	local lines = {}
	for _, entry in list do
		local where = if entry.Planet == 0
			then "EVENTO"
			else (Config.Planets[entry.Planet] and Config.Planets[entry.Planet].Name or "?")
		local rarity = Config.Rarities[entry.Rarity]
		local tag = if fixed[entry.Name] then "" else " (auto)"
		table.insert(lines, `  {entry.Name}: {where} · {rarity and rarity.Name or entry.Rarity}{tag}`)
	end
	print(`[Animals] {#list} animais da pasta {folder.Name}:\n` .. table.concat(lines, "\n"))
end

function Animals.list(): { Entry }
	if not entries then
		build()
	end
	return entries :: { Entry }
end

function Animals.available(): boolean
	return #Animals.list() > 0
end

function Animals.info(name: string): Entry?
	Animals.list()
	return byName[name]
end

-- Animal para uma cova: planeta e raridade já sorteados. Se não houver nenhum dessa raridade no
-- planeta, usa a mais próxima (primeiro para baixo). "event" deixa sair os animais de evento.
function Animals.pick(planet: number, rarity: number, event: boolean, rng: Random): Entry?
	local list = Animals.list()
	if event and rng:NextNumber() < (cfg.EventChance or 0.35) then
		local pool = {}
		for _, e in list do
			if e.Event and (e.Planet == 0 or e.Planet == planet) then
				table.insert(pool, e)
			end
		end
		-- Os mais raros saem menos vezes (peso da raridade).
		local total = 0
		for _, e in pool do
			total += (Config.Rarities[e.Rarity] or Config.Rarities[1]).Weight
		end
		local roll = rng:NextNumber(0, total)
		for _, e in pool do
			roll -= (Config.Rarities[e.Rarity] or Config.Rarities[1]).Weight
			if roll <= 0 then
				return e
			end
		end
		if #pool > 0 then
			return pool[#pool]
		end
	end
	local function poolFor(r: number): { Entry }
		local pool = {}
		for _, e in list do
			if not e.Event and e.Planet == planet and e.Rarity == r then
				table.insert(pool, e)
			end
		end
		return pool
	end
	for delta = 0, #Config.Rarities do
		for _, r in { rarity - delta, rarity + delta } do
			if r >= 1 and r <= #Config.Rarities then
				local pool = poolFor(r)
				if #pool > 0 then
					return pool[rng:NextInteger(1, #pool)]
				end
			end
		end
	end
	return nil
end

-- Cópia do modelo do animal, limpa (sem scripts nem humanoides), com o pivô entre os pés,
-- virado com a cabeça para a frente (-Z) e "height" studs de maior medida. As juntas (Motor6D)
-- e os ossos ficam, para o cliente o animar a andar (shared/AnimalRig). A raiz fica ancorada; o
-- resto pende dela pelas juntas, e as peças soltas ficam soldadas à raiz.
function Animals.model(name: string, height: number): (Model?, BasePart?)
	Animals.list()
	local folder = folderRef
	local source = folder and folder:FindFirstChild(name)
	if not source then
		return nil, nil
	end
	local copy = source:Clone()
	local model: Model
	if copy:IsA("Model") then
		model = copy
	else
		model = Instance.new("Model")
		copy.Parent = model
	end
	for _, d in model:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("Humanoid")
			or d:IsA("AnimationController")
			or d:IsA("Animator")
			or d:IsA("Constraint")
			or d:IsA("SpawnLocation")
			or (d:IsA("JointInstance") and not d:IsA("Motor6D"))
		then
			d:Destroy()
		end
	end
	local parts: { BasePart } = {}
	local isChild: { [BasePart]: boolean } = {}
	local links: { [BasePart]: { BasePart } } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		elseif d:IsA("Motor6D") and d.Part0 and d.Part1 then
			local p0, p1 = d.Part0 :: BasePart, d.Part1 :: BasePart
			isChild[p1] = true
			links[p0] = links[p0] or {}
			links[p1] = links[p1] or {}
			table.insert(links[p0], p1)
			table.insert(links[p1], p0)
		end
	end
	if #parts == 0 then
		model:Destroy()
		return nil, nil
	end
	-- Raiz: a peça de onde partem as juntas (nunca é Part1); senão, a maior.
	local root: BasePart = parts[1]
	local best = -1
	for _, p in parts do
		local score = p.Size.Magnitude + (if links[p] and not isChild[p] then 1e6 else 0)
		if score > best then
			best = score
			root = p
		end
	end
	-- Peças ligadas à raiz pelas juntas; as outras são soldadas à raiz.
	local reached: { [BasePart]: boolean } = { [root] = true }
	local queue = { root }
	while #queue > 0 do
		local p = table.remove(queue) :: BasePart
		for _, q in links[p] or {} do
			if not reached[q] then
				reached[q] = true
				table.insert(queue, q)
			end
		end
	end
	-- Soldaduras do modelo original (WeldConstraint) entre duas peças ligadas por juntas prendiam
	-- as juntas (as pernas não rodavam): saem. As que prendem um enfeite (ex.: a cópia "_Neon") a
	-- uma peça com junta ficam, para o enfeite a acompanhar.
	local followers: { [BasePart]: boolean } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
			local a, b = d.Part0 :: BasePart, d.Part1 :: BasePart
			if reached[a] and reached[b] then
				d:Destroy()
			elseif reached[a] then
				followers[b] = true
			elseif reached[b] then
				followers[a] = true
			end
		end
	end
	for _, p in parts do
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		if p ~= root then
			p.Anchored = false
			p.Massless = true
			if not reached[p] and not followers[p] then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = p
				weld.Parent = p
			end
		end
	end
	root.Anchored = true
	model.PrimaryPart = root
	-- Tamanho: a maior medida passa a "height" studs.
	local _, extents = model:GetBoundingBox()
	local biggest = math.max(extents.X, extents.Y, extents.Z)
	if biggest > 0 then
		model:ScaleTo(model:GetScale() * height / biggest)
	end
	-- Pivô no meio da base, com a frente (-Z) para o lado da cabeça (+ Yaw da Config, se houver).
	local forward = AnimalRig.forward(model)
	local set = (cfg.Species or {})[name]
	local yaw = if set and set.Yaw then math.rad(set.Yaw) else 0
	local box, size = model:GetBoundingBox()
	local bottom = box.Position - Vector3.new(0, size.Y / 2, 0)
	local base = CFrame.lookAt(bottom, bottom + forward) * CFrame.Angles(0, yaw, 0)
	root.PivotOffset = root.CFrame:ToObjectSpace(base)
	-- Calm (Config): cabeça e cauda mexem pouco (modelos em que o "pescoço" apanha meio corpo).
	if set and set.Calm then
		model:SetAttribute("Calmo", true)
	end
	if set and set.StillTail then
		model:SetAttribute("CaudaQuieta", true) -- a cauda não abana (shared/AnimalRig)
	end
	if set and set.Pace then
		model:SetAttribute("Ritmo", set.Pace) -- abranda a animação (shared/AnimalRig.pose)
	end
	if set and set.Rig then
		model:SetAttribute("Esqueleto", set.Rig) -- "Bones" ou "Joints" (shared/AnimalRig)
	end
	return model, root
end

return Animals
