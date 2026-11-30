--!strict
-- Configuração do Resgate Galáctico. Balanceie aqui, sem mexer no código das mecânicas.
-- Os números partem do documento de game design e devem ser ajustados nos testes.

local Config = {}

Config.GameName = "Resgate Galáctico"

-- Nome do save (DataStore). Mudar o número começa tudo do zero para todos os jogadores, sem
-- apagar os saves antigos (ficam no nome anterior). v1 e v2 = saves de teste (até 25/11/2026).
Config.SaveName = "PlayerData_v4" -- v4: recomeço com os animais da pasta Animals (os dados v3 ficam guardados)

-- Dados iniciais de todo jogador novo. Campos novos aparecem
-- automaticamente para jogadores antigos (o DataService completa).
Config.DefaultData = {
	Coins = 0,
	TotalCoinsEarned = 0,
	Level = 1,
	XP = 0,
	Rebirths = 0,
	LastLogin = 0,
	DailyStreak = 0, -- dias seguidos com a recompensa diária recebida
	DailyDay = 0, -- dia (UTC) da última recompensa diária recebida
	-- Resgate Galáctico
	Cargo = {}, -- criaturas sujas carregadas: { Species, Rarity, Variant, Planet }
	Lab = {}, -- criaturas a descontaminar: { Creature, ReadyAt, StartAt }
	Zoo = {}, -- (antigo) lista do zoo; passa para ZooSlots ao carregar
	ZooSlots = {}, -- criaturas do zoo: { ["1"] = criatura, ... } (criatura.Scale = tamanho, 1 a 3)
	Ready = {}, -- criaturas reveladas à espera no laboratório
	Carrying = false, -- criatura nos braços a caminho do zoo (false = nenhuma)
	Upgrades = { Nave = 1, Broca = 1, Laboratorio = 1, Vitrine = 1, Tanque = 1 },
	Discovered = {}, -- [espécie] = true (índice de criaturas)
	ZooLastSeen = 0, -- para a renda offline do zoo
	Deliveries = 0, -- criaturas entregues no laboratório (sobe o nível de perigo)
	Items = { Comida = 0 }, -- consumíveis (Comida = refeições do zoo compradas com Robux)
	Purchases = {}, -- compras com Robux já entregues (ReceiptId → true), para não dar duas vezes
	Passes = {}, -- passes de jogo (Robux) que o jogador tem: [Key] = true (confirmado ao entrar)
	Suits = { Basico = true }, -- fatos de astronauta que tem: [Key] = true (o Básico vem de início)
	Suit = "Basico", -- fato vestido ("" = roupa normal do avatar)
	SuitOff = false, -- true se o jogador escolheu tirar o fato (não se volta a vestir sozinho)
	SuitColor = 0, -- cor do Fato Básico (índice em Config.Suits.Basico.Colors; 0 = sortear)
}

-- Testes no Studio: ao dar Play no Studio, o jogador fica com pelo menos estes Créditos (para
-- experimentar tudo). No jogo publicado isto nunca acontece. Pôr 0 para desligar.
Config.Dev = {
	StudioCredits = 2000000,
}

Config.Currency = {
	Name = "Créditos",
	StartingMultiplier = 1,
	OfflinePerSecond = 0, -- a renda offline do zoo é calculada pelo Zoo.luau
	-- Renda do zoo enquanto o jogador está fora: só uma parte, e no máximo umas horas (antes eram
	-- 8 h a 100 %, o que dava milhões de Créditos depois de um dia sem jogar).
	OfflineRate = 0.25,
	MaxOfflineSeconds = 2 * 60 * 60,
}

-- Posições do mundo (construído por código em World.luau). Tudo flutua no espaço.
Config.World = {
	Height = 100, -- altura do chão da estação, das pontes e do planeta
	FallLimit = 70, -- quem cair mais do que isto abaixo do chão volta para a estação
	-- Terra por baixo da estação. Para ficar realista, carregar no Roblox uma fotografia da Terra
	-- (mapa-múndi achatado, 2:1, ex.: "Blue Marble" da NASA) e pôr aqui "rbxassetid://número".
	-- Em alternativa, um modelo chamado "Terra" no ServerStorage. Latitude/Longitude: que ponto
	-- da imagem fica virado para cima (mudar à vista até a Europa/África aparecer bem).
	-- Clouds: transparência das nuvens (1 = desligadas, 0.6 = leves, 0 = cheias).
	-- Portais: modelos opcionais "Portal1" e "Portal2" no ServerStorage ("Teleport Portal" da Creator
	-- Store; alternam entre portais). Tint = pintar a parte colorida com a cor do planeta; Plain =
	-- tirar as texturas e pintar com cores lisas. Height =
	-- altura em studs; Yaw = graus a rodar se aparecer de lado ou de costas (90, 180, -90); Sink =
	-- studs a enterrar no chão (se ainda flutuar, aumentar).
	Portal = { Height = 17, Yaw = 90, Sink = 0.3, Plain = false, Tint = false },
	Earth = { Texture = "", Latitude = 45, Longitude = 0, Depth = 1100, Clouds = 1 },
	Station = { Center = Vector3.new(0, 100, 0), Radius = 60 },
	-- Praça dos zoos, atrás da estação (lado +Z).
	ZooArea = { Center = Vector3.new(0, 100, 155), Size = Vector2.new(290, 200) },
	-- Rotas (pontes) entre a estação e cada planeta. É onde os ETs atacam.
	-- Min/Max = retângulo no chão (X, Z do mundo). Axis = direção da ponte. Planet = destino.
	Routes = {
		{
			Name = "Rota da Lua Poeira",
			Planet = 1,
			Axis = "Z",
			Min = Vector2.new(-20, -362),
			Max = Vector2.new(20, -58),
			Obstacles = "Asteroides",
		},
		{
			Name = "Trilho da Savana",
			Planet = 2,
			Axis = "X",
			Min = Vector2.new(58, -20),
			Max = Vector2.new(362, 20),
			Obstacles = "Embondeiros",
		},
		{
			Name = "Caminho Arco-íris",
			Planet = 3,
			Axis = "X",
			Min = Vector2.new(-362, -20),
			Max = Vector2.new(-58, 20),
			Obstacles = "Cristais",
			Style = "ArcoIris",
		},
	},
	-- Obstáculos de percurso nas rotas (At = fração do caminho a partir da estação):
	-- Fenda = buraco na ponte para saltar (quem cai vai para o espaço); Zigue = paredes altas
	-- alternadas dos dois lados (obrigam a fugir em zigue-zague); Barreira = muro baixo para saltar, que anda Move studs para a frente e
	-- para trás (ida e volta em Period segundos).
	-- Os ETs contornam as paredes e saltam as fendas e as barreiras.
	RouteFeatures = {
		{ Kind = "Fenda", At = 0.16, Width = 7 },
		{ Kind = "Barreira", At = 0.34, Move = 4, Period = 4 },
		{ Kind = "Barreira", At = 0.52, Move = 5, Period = 5 },
		{ Kind = "Fenda", At = 0.64, Width = 8 },
		{ Kind = "Fenda", At = 0.8, Width = 6 },
		{ Kind = "Barreira", At = 0.9, Move = 4, Period = 3.5 },
	},
}

-- Planetas. O MVP sai só com a Lua Poeira; os outros entram como atualizações.
Config.Planets = {
	{
		Id = "LuaPoeira",
		Name = "Lua Poeira",
		Center = Vector3.new(0, 100, -470),
		Radius = 110,
		Gravity = 70, -- gravidade baixa: pulos longos (a da Terra no Roblox é 196,2)
		Color = Color3.fromRGB(175, 172, 165),
		Mounds = 18, -- montes de escavação ao mesmo tempo
		MoundRespawn = 6, -- segundos até um monte novo aparecer
		-- Relevo (terreno do Roblox feito por código): crateras com borda, buracos fundos, colinas e
		-- crateras de "anomalia gravitacional" onde a gravidade é ainda mais baixa.
		Terrain = Enum.Material.Basalt,
		Relief = { Craters = 14, Pits = 3, Hills = 5, Boulders = 14, GravityWells = 2, WellGravity = 25 },
	},
	{
		-- Savana alienígena com árvores-de-sangue-de-dragão e embondeiros (baobás).
		-- Habitada pelos Tall Whites (que se aproximam quando não estamos a olhar) e pelos Orelhudos.
		Id = "SavanaDracena",
		Name = "Savana Dracena",
		Center = Vector3.new(470, 100, 0),
		Radius = 110,
		Gravity = 150, -- quase normal
		ClockTime = 17.3, -- fim de tarde dourado (como a foto da Socotra), só visto no planeta e no trilho
		Color = Color3.fromRGB(176, 120, 72),
		Material = Enum.Material.Ground,
		Terrain = Enum.Material.Ground,
		Relief = { Craters = 3, Pits = 0, Hills = 12, Boulders = 10, Gullies = 2, GrassPatches = 12 },
		Unlock = { Nave = 2 }, -- nível da Nave necessário para ir lá
		IncomeMultiplier = 3, -- as criaturas daqui rendem o triplo
		Mounds = 18,
		MoundRespawn = 6,
		DragonTrees = 8, -- árvores-de-sangue-de-dragão (copa em guarda-chuva)
		Baobabs = 6, -- embondeiros (tronco em garrafa)
		-- Cenário da Creator Store (ServerStorage > "SavannaTree", ou a pasta "Savanna" com as peças):
		-- árvores, rochas e arbustos no lugar das árvores feitas por código. É pesado: poucas cópias.
		ImportedTree = {
			Names = { "SavannaTree", "Savanna" },
			-- No planeta: peças soltas espalhadas por igual (árvores, rochas, arbustos).
			Count = 10, -- árvores
			Height = 24,
			Rocks = 8,
			RockHeight = 6,
			Bushes = 30,
			BushHeight = 3,
			RouteCount = 6, -- árvores no trilho (só as árvores da composição, nas bordas)
			RouteExclude = { "Tree1" }, -- árvores que não vão para o trilho (o embondeiro, grosso)
			RouteBushes = 10, -- arbustos pequenos nas bordas do trilho
			RouteStones = 22, -- pedras pequenas espalhadas no chão do trilho (decoração)
			RouteGrass = 40, -- ervas espalhadas no chão do trilho (decoração)
			RouteHeight = 18,
		},
	},
	{
		-- Planeta gelado: neve, lagos de gelo, cristais e auroras. Chega-se por um caminho arco-íris.
		Id = "Glacius",
		Name = "Glacius",
		Center = Vector3.new(-470, 100, 0),
		Radius = 110,
		Gravity = 110,
		ClockTime = 14,
		Color = Color3.fromRGB(232, 242, 252),
		Material = Enum.Material.Snow,
		Terrain = Enum.Material.Snow,
		Relief = { Craters = 4, Pits = 0, Hills = 14, Boulders = 0, IcePatches = 8, Crystals = 18 },
		Snow = true, -- neve a cair (cliente)
		CrashedSaucer = true, -- disco voador acidentado, meio enterrado e a fumegar
		Unlock = { Nave = 3 },
		IncomeMultiplier = 8,
		Mounds = 18,
		MoundRespawn = 6,
	},
}

-- Raridades: Weight = chance relativa ao cavar; Income = Créditos por segundo no zoo.
Config.Rarities = {
	{ Name = "Comum", Weight = 600, Income = 1, Color = Color3.fromRGB(200, 200, 200) },
	{ Name = "Incomum", Weight = 250, Income = 3, Color = Color3.fromRGB(90, 220, 90) },
	{ Name = "Raro", Weight = 100, Income = 8, Color = Color3.fromRGB(70, 150, 255) },
	{ Name = "Épico", Weight = 40, Income = 25, Color = Color3.fromRGB(190, 90, 255) },
	{ Name = "Lendário", Weight = 9, Income = 120, Color = Color3.fromRGB(255, 180, 40) },
	{ Name = "Mítico", Weight = 1, Income = 600, Color = Color3.fromRGB(255, 70, 110) },
}

-- Economia (medida em 25/11/2026): uma criatura vale em média ~5,9 CR/s na lua (×3 na savana);
-- zoo cheio na lua ~70 CR/s. As melhorias todas (~170 mil) levam ~1 a 2 horas de jogo.
-- Antes eram ~27 CR/s por criatura e tudo comprado em 10 a 15 minutos.

-- Variantes especiais (cores raras da mesma espécie) multiplicam a renda da criatura.
-- Weight = probabilidade relativa. A ordem não pode mudar (os saves guardam o número); novas no fim.
Config.Variants = {
	{ Name = "Normal", Weight = 900, Multiplier = 1 },
	{ Name = "Dourada", Weight = 35, Multiplier = 3 }, -- ouro brilhante
	{ Name = "Arco-íris", Weight = 18, Multiplier = 4 },
	{ Name = "Galáctica", Weight = 5, Multiplier = 6 },
	{ Name = "Prateada", Weight = 80, Multiplier = 2 }, -- prata, a mais comum das raras
}

-- Animais (ServerStorage > Animals, modelos "Animals w" da Creator Store): são as criaturas que se
-- desenterram. Planet: 1 Lua Poeira, 2 Savana Dracena, 3 Glacius, 0 = só nos eventos (covas de
-- meteorito e nevasca, em qualquer planeta). Rarity: 1 Comum ... 6 Mítico (fixa por espécie).
-- Yaw (opcional): graus para virar o modelo se andar de lado ou de costas.
-- Os animais da pasta que não estejam aqui são arrumados sozinhos (ver server/Animals.luau).
Config.Animals = {
	Folder = "Animals",
	EventChance = 0.35, -- numa cova de evento, chance de sair um animal de evento
	Height = { Base = 3.5, PerRarity = 1 }, -- tamanho no zoo: Base + raridade × PerRarity studs
	-- Peso típico de um adulto de cada espécie (kg), para o letreiro do zoo. Cada animal varia
	-- ±20 % e o peso sobe com o tamanho (Comida Intergaláctica). Os que faltam usam DefaultKg.
	DefaultKg = 20,
	Kg = {
		["Bunny"] = 2,
		["Hamster"] = 0.15,
		["Goldfish"] = 0.3,
		["Coral Goby"] = 0.05,
		["Snail"] = 0.02,
		["Chicken"] = 2.5,
		["Pigeon"] = 0.35,
		["Guienna Pig"] = 1,
		["Cat"] = 4.5,
		["Golden Retriver"] = 30,
		["Boxfish"] = 0.5,
		["Cowfish"] = 0.6,
		["Butterflyfish"] = 0.2,
		["Moorish Idol"] = 0.3,
		["Frog"] = 0.2,
		["Crab"] = 1,
		["Seahorse"] = 0.02,
		["Pufferfish"] = 1.5,
		["Regal Angelfish"] = 0.3,
		["Archerfish"] = 0.4,
		["Trumpetfish"] = 1,
		["Jellyfish"] = 2,
		["Lionfish"] = 1,
		["Turtle"] = 150,
		["Barracuda"] = 25,
		["Tuna"] = 250,
		["Stingray"] = 30,
		["Wobbegong"] = 40,
		["Swordfish"] = 300,
		["Sailfish"] = 90,
		["Evil Cat"] = 6,
		["Gremlin"] = 15,
		["Wumpy"] = 25,
		["Whale"] = 40000,
		["Sky Ray"] = 800,
		["Mischief"] = 30,
		["Morphling"] = 60,
		["Lizard"] = 0.5,
		["Capybara"] = 50,
		["Ostrich"] = 110,
		["Pony"] = 200,
		["Aardvark"] = 60,
		["Jackal"] = 10,
		["Serval"] = 15,
		["Caracal"] = 15,
		["HoneyBadger"] = 10,
		["Kangaroo"] = 70,
		["Parrot"] = 1,
		["Zebra"] = 350,
		["Hyena"] = 55,
		["Horse"] = 500,
		["Koala"] = 10,
		["SecretaryBird"] = 4,
		["Shoebill"] = 6,
		["Crocodile"] = 500,
		["Lion"] = 190,
		["Gorilla"] = 160,
		["Giraffe"] = 1200,
		["Triple Cobra"] = 15,
		["Evil Dog"] = 35,
		["Elephant"] = 5000,
		["Unicorn"] = 550,
		["Seal"] = 100,
		["Goat"] = 60,
		["Owl"] = 1.5,
		["Llama"] = 150,
		["Bat"] = 0.05,
		["Wolf"] = 45,
		["Bear"] = 300,
		["Prehistoric Moth"] = 0.5,
		["Polar Bear"] = 450,
		["Evil Wolf"] = 70,
		["Sky Turtle"] = 3000,
		["Mammoth"] = 6000,
		["Dark Unicorn"] = 600,
		["Spinosaurus"] = 7000,
		["T-Rex"] = 8000,
		["Ankylosaurus"] = 6000,
		["Triceratops"] = 9000,
		["Velociraptor"] = 15,
		["Gallimimus"] = 450,
		["MICRORAPTOR"] = 1,
		["ARCHAEOPTERYX"] = 1,
		["Brachiosaurus"] = 40000,
		["PLESIOSAUR"] = 800,
		["Prehistoric Dragonfly"] = 0.5,
		["PEGASUS"] = 600,
		["Griffin"] = 400,
		["WYVERN"] = 2000,
		["GARUDA"] = 300,
		["SIMURGH"] = 250,
		["STYMPHALIANBIRD"] = 80,
		["Ossirhino"] = 1500,
		["Ossuary"] = 500,
		["Ossimite"] = 200,
		["Skeleton Crocodile"] = 200,
		["Skeleton Mini Raptor"] = 6,
		["Skeleton Ankylosaurus"] = 2500,
		["Skeleton Triceratops"] = 3500,
		["Skeleton T-Rex"] = 3000,
		["Skeleton Megalodon"] = 20000,
		["Hydra"] = 9000,
		["Dark Dragon"] = 12000,
		["Kraken"] = 30000,
		["FIRE PHOENIX"] = 40,
		["Sky Wyvern"] = 2500,
		["Shadow Skeleton T-Rex"] = 3200,
		["Skeleton Dragon"] = 5000,
		["Skeleton Hydra"] = 4000,
		["Shadow Skeleton Hydra"] = 4200,
		["Aether Serpent"] = 8000,
		["Withered Angel"] = 70,
		["Cloud Leviathan"] = 50000,
		["CLASSIC DRAGON"] = 10000,
		["Admin Brainrot"] = 77,
	},
	Species = {
		-- Lua Poeira: peixes a flutuar na gravidade baixa e bichos pequenos.
		["Bunny"] = { Planet = 1, Rarity = 1 },
		["Hamster"] = { Planet = 1, Rarity = 1 },
		["Goldfish"] = { Planet = 1, Rarity = 1 },
		["Coral Goby"] = { Planet = 1, Rarity = 1 },
		["Snail"] = { Planet = 1, Rarity = 1 },
		["Chicken"] = { Planet = 1, Rarity = 1, Yaw = 180 }, -- ave: andava de costas
		["Pigeon"] = { Planet = 1, Rarity = 1, Yaw = 180 }, -- ave: andava de costas
		["Guienna Pig"] = { Planet = 1, Rarity = 1 },
		["Cat"] = { Planet = 1, Rarity = 2 },
		["Golden Retriver"] = { Planet = 1, Rarity = 2 },
		["Boxfish"] = { Planet = 1, Rarity = 2 },
		["Cowfish"] = { Planet = 1, Rarity = 2 },
		["Butterflyfish"] = { Planet = 1, Rarity = 2 },
		["Moorish Idol"] = { Planet = 1, Rarity = 2 },
		["Frog"] = { Planet = 1, Rarity = 2 },
		["Crab"] = { Planet = 1, Rarity = 2 },
		["Seahorse"] = { Planet = 1, Rarity = 2 },
		["Pufferfish"] = { Planet = 1, Rarity = 3 },
		["Regal Angelfish"] = { Planet = 1, Rarity = 3 },
		["Archerfish"] = { Planet = 1, Rarity = 3 },
		["Trumpetfish"] = { Planet = 1, Rarity = 3 },
		["Jellyfish"] = { Planet = 1, Rarity = 3 },
		["Lionfish"] = { Planet = 1, Rarity = 3 },
		["Turtle"] = { Planet = 1, Rarity = 3 },
		["Barracuda"] = { Planet = 1, Rarity = 4 },
		["Tuna"] = { Planet = 1, Rarity = 4 },
		["Stingray"] = { Planet = 1, Rarity = 4 },
		["Wobbegong"] = { Planet = 1, Rarity = 4 },
		["Swordfish"] = { Planet = 1, Rarity = 4 },
		["Sailfish"] = { Planet = 1, Rarity = 4 },
		["Evil Cat"] = { Planet = 1, Rarity = 4 },
		["Gremlin"] = { Planet = 1, Rarity = 4, Hunter = true }, -- não usado (o modelo não ficou bom)
		["Wumpy"] = { Planet = 1, Rarity = 4 },
		["Whale"] = { Planet = 1, Rarity = 5 },
		["Sky Ray"] = { Planet = 1, Rarity = 5 },
		["Mischief"] = { Planet = 1, Rarity = 5, Hunter = true }, -- não usado (retirado)
		["Morphling"] = { Planet = 1, Rarity = 5, Hunter = true }, -- não usado (o esqueleto treme)
		-- Savana Dracena.
		["Lizard"] = { Planet = 2, Rarity = 1 },
		["Capybara"] = { Planet = 2, Rarity = 1 },
		["Ostrich"] = { Planet = 2, Rarity = 1, Yaw = 180 }, -- ave: andava de costas
		["Pony"] = { Planet = 2, Rarity = 1 },
		["Aardvark"] = { Planet = 2, Rarity = 2 },
		["Jackal"] = { Planet = 2, Rarity = 2, Hunter = true }, -- retirado do jogo (não sai nas covas nem no catálogo)
		["Serval"] = { Planet = 2, Rarity = 2 },
		["Caracal"] = { Planet = 2, Rarity = 2 },
		["HoneyBadger"] = { Planet = 2, Rarity = 2 },
		["Kangaroo"] = { Planet = 2, Rarity = 2 },
		["Parrot"] = { Planet = 2, Rarity = 2, Yaw = 180 }, -- ave: andava de costas
		["Zebra"] = { Planet = 2, Rarity = 3 },
		["Hyena"] = { Planet = 2, Rarity = 3, Hunter = true },
		["Horse"] = { Planet = 2, Rarity = 3 },
		["Koala"] = { Planet = 2, Rarity = 3 },
		["SecretaryBird"] = { Planet = 2, Rarity = 3, Yaw = 180 }, -- ave: andava de costas
		["Shoebill"] = { Planet = 2, Rarity = 3, Yaw = 180 }, -- ave: andava de costas
		["Crocodile"] = { Planet = 2, Rarity = 3, Hunter = true, StillTail = true },
		["Lion"] = { Planet = 2, Rarity = 4 },
		["Gorilla"] = { Planet = 2, Rarity = 4, Hunter = true }, -- caçador da Lua Poeira
		["Giraffe"] = { Planet = 2, Rarity = 4 },
		["Triple Cobra"] = { Planet = 2, Rarity = 4, Hunter = true, Calm = true },
		["Evil Dog"] = { Planet = 2, Rarity = 4 },
		["Elephant"] = { Planet = 2, Rarity = 5 },
		["Unicorn"] = { Planet = 2, Rarity = 5 },
		-- Glacius.
		["Seal"] = { Planet = 3, Rarity = 1 },
		["Goat"] = { Planet = 3, Rarity = 1 },
		["Owl"] = { Planet = 3, Rarity = 1, Yaw = 180 }, -- ave: andava de costas
		["Llama"] = { Planet = 3, Rarity = 2 },
		["Bat"] = { Planet = 3, Rarity = 2 },
		["Wolf"] = { Planet = 3, Rarity = 2 },
		["Bear"] = { Planet = 3, Rarity = 3 },
		["Prehistoric Moth"] = { Planet = 3, Rarity = 3 },
		["Polar Bear"] = { Planet = 3, Rarity = 4, Hunter = true },
		["Evil Wolf"] = { Planet = 3, Rarity = 4, Hunter = true },
		["Sky Turtle"] = { Planet = 3, Rarity = 4 },
		["Mammoth"] = { Planet = 3, Rarity = 5 },
		["Dark Unicorn"] = { Planet = 3, Rarity = 5, Hunter = true, Yaw = 180, Calm = true }, -- andava de costas; cabeça calma
		-- Só nos eventos: dinossauros, esqueletos e criaturas lendárias.
		["Spinosaurus"] = { Planet = 0, Rarity = 5 },
		["T-Rex"] = { Planet = 0, Rarity = 5, Hunter = true, StillTail = true }, -- caçador grande do Trilho da Savana (cauda quieta)
		["Ankylosaurus"] = { Planet = 0, Rarity = 5 },
		["Triceratops"] = { Planet = 0, Rarity = 5 },
		["Velociraptor"] = { Planet = 0, Rarity = 5, Hunter = true, StillTail = true, Yaw = 180 }, -- matilha do caminho da Lua Poeira
		["Gallimimus"] = { Planet = 0, Rarity = 5 },
		["MICRORAPTOR"] = { Planet = 0, Rarity = 5 },
		["ARCHAEOPTERYX"] = { Planet = 0, Rarity = 5 },
		["Brachiosaurus"] = { Planet = 0, Rarity = 5 },
		["PLESIOSAUR"] = { Planet = 0, Rarity = 5 },
		["Prehistoric Dragonfly"] = { Planet = 0, Rarity = 5 },
		["PEGASUS"] = { Planet = 0, Rarity = 5 },
		["Griffin"] = { Planet = 0, Rarity = 5 },
		["WYVERN"] = { Planet = 0, Rarity = 5 },
		["GARUDA"] = { Planet = 0, Rarity = 5 },
		["SIMURGH"] = { Planet = 0, Rarity = 5 },
		["STYMPHALIANBIRD"] = { Planet = 0, Rarity = 5 },
		["Ossirhino"] = { Planet = 0, Rarity = 5 },
		["Ossuary"] = { Planet = 0, Rarity = 5 },
		["Ossimite"] = { Planet = 0, Rarity = 5, Hunter = true }, -- não usada (retirada do caminho)
		["Skeleton Crocodile"] = { Planet = 0, Rarity = 5 },
		["Skeleton Mini Raptor"] = { Planet = 0, Rarity = 5 }, -- (o esqueleto tremia como caçador: voltou às covas)
		["Skeleton Ankylosaurus"] = { Planet = 0, Rarity = 5 },
		["Skeleton Triceratops"] = { Planet = 0, Rarity = 5 },
		["Skeleton T-Rex"] = { Planet = 0, Rarity = 5 },
		["Skeleton Megalodon"] = { Planet = 0, Rarity = 5 },
		["Hydra"] = { Planet = 0, Rarity = 6 },
		["Dark Dragon"] = { Planet = 0, Rarity = 6, Rig = "Bones", StillTail = true }, -- 54 ossos (malha com pele): anima pelos ossos, não pelas 17 juntas
		["Kraken"] = { Planet = 0, Rarity = 6 },
		["FIRE PHOENIX"] = { Planet = 0, Rarity = 6 },
		["Sky Wyvern"] = { Planet = 0, Rarity = 6 },
		["Shadow Skeleton T-Rex"] = { Planet = 0, Rarity = 6 },
		["Skeleton Dragon"] = { Planet = 0, Rarity = 6 },
		["Skeleton Hydra"] = { Planet = 0, Rarity = 6 },
		["Shadow Skeleton Hydra"] = { Planet = 0, Rarity = 6 },
		["Aether Serpent"] = { Planet = 0, Rarity = 6 },
		["Withered Angel"] = { Planet = 0, Rarity = 6 },
		["Cloud Leviathan"] = { Planet = 0, Rarity = 6 },
		["CLASSIC DRAGON"] = { Planet = 0, Rarity = 6 },
		["Admin Brainrot"] = { Planet = 0, Rarity = 6 },
	},
}

Config.Creatures = {
	DiscoveryBonus = 5, -- ao revelar, ganha Renda × isto em Créditos na hora
	SellMultiplier = 10, -- criatura que não cabe no zoo é vendida por Renda × isto
	NewSpeciesBonus = 100, -- bônus por cada espécie nova no índice
}

-- Melhorias. Price = custo para chegar a esse nível (o nível 1 é o inicial).
Config.Upgrades = {
	Order = { "Nave", "Broca", "Laboratorio", "Vitrine", "Tanque" },
	Nave = {
		Label = "Mochila-Jato",
		Levels = {
			{ Price = 0, Capacity = 1, Speed = 20 },
			{ Price = 400, Capacity = 2, Speed = 22 },
			{ Price = 5000, Capacity = 3, Speed = 25 },
			{ Price = 60000, Capacity = 4, Speed = 28 },
			{ Price = 400000, Capacity = 5, Speed = 30 },
			{ Price = 2500000, Capacity = 6, Speed = 32 },
		},
	},
	Broca = {
		Label = "Broca",
		Levels = {
			{ Price = 0, DigTime = 3 },
			{ Price = 200, DigTime = 2 },
			{ Price = 2500, DigTime = 1.2 },
			{ Price = 30000, DigTime = 0.6 },
			{ Price = 250000, DigTime = 0.45 },
			{ Price = 1500000, DigTime = 0.3 },
		},
	},
	Laboratorio = {
		Label = "Laboratório",
		Levels = {
			{ Price = 0, LabTime = 15 },
			{ Price = 300, LabTime = 12 },
			{ Price = 4000, LabTime = 9 },
			{ Price = 45000, LabTime = 5 },
			{ Price = 300000, LabTime = 3.5 },
			{ Price = 1800000, LabTime = 2 },
		},
	},
	-- Espaço do zoo: quantas criaturas podem andar soltas no terreno (a chave "Vitrine" fica por
	-- causa dos saves antigos).
	Vitrine = {
		Label = "Espaço do Zoo",
		Levels = {
			{ Price = 0, Slots = 4 },
			{ Price = 2000, Slots = 8 },
			{ Price = 20000, Slots = 12 },
			{ Price = 120000, Slots = 20 },
			{ Price = 500000, Slots = 30 },
			{ Price = 3000000, Slots = 36 },
			{ Price = 12000000, Slots = 42 },
		},
	},
	-- Tanque da Mochila-Jato: quantos segundos se pode subir/voar com o depósito cheio.
	Tanque = {
		Label = "Tanque de Combustível",
		Levels = {
			{ Price = 0, FlyTime = 2.5 },
			{ Price = 1500, FlyTime = 4 },
			{ Price = 12000, FlyTime = 6 },
			{ Price = 80000, FlyTime = 9 },
			{ Price = 500000, FlyTime = 12 },
			{ Price = 3000000, FlyTime = 16 },
		},
	},
}

-- Nível do jogador (barra no topo do ecrã). Ganha-se experiência (XP) a entregar criaturas no
-- laboratório; as mais raras dão mais. O nível decide duas coisas:
--   - que melhorias se podem comprar com Créditos (UpgradeGate);
--   - quão perigosos estão os caçadores nos caminhos (Config.Difficulty, pela ordem).
-- Com Robux pode-se subir já de nível (produto "SubirNivel" em Config.Monetization).
Config.Nivel = {
	XpPerDelivery = 10, -- XP por criatura entregue, × a raridade dela
	-- XP total para estar em cada nível (o 1.º é sempre 0).
	Levels = { 0, 30, 80, 150, 250, 400, 600, 850, 1150, 1500 },
	-- Nível do jogador preciso para comprar o nível N de qualquer melhoria (N = posição).
	UpgradeGate = { 1, 2, 4, 6, 8, 9, 10 },
	-- Sorte a cavar por nível: DESLIGADA (0). O nível pode ser comprado com Robux (produto
	-- "Subir de nível"), e uma compra que melhora a sorte conta para o Roblox como item aleatório
	-- pago (obriga a mostrar probabilidades e bloqueia o jogo em alguns países). No questionário
	-- de conteúdo respondeu-se que NÃO há isso: não voltar a ligar sem rever essa resposta.
	LuckPerLevel = 0, -- antes 0.07 (+7 % por nível de trocar a criatura por uma mais rara)
	LuckBoost = 0, -- antes 0.6 (bónus de raridade por nível nesse sorteio)
}

-- Comida Intergaláctica: no zoo, "Alimentar" uma criatura faz com que cresça um pouco, até
-- MaxScale vezes o tamanho inicial. Maior = rende mais. Paga-se em Créditos (o preço sobe com a
-- renda e o tamanho da criatura) ou com uma refeição comprada com Robux (Item_Comida).
Config.Comida = {
	Label = "Comida Intergaláctica",
	Growth = 0.1, -- quanto cresce por refeição (0,1 = +10 % do tamanho inicial)
	MaxScale = 3, -- tamanho máximo (3 = três vezes maior)
	IncomePerScale = 1, -- renda extra por cada +100 % de tamanho (3× maior = 3× a renda)
	PriceSeconds = 60, -- preço = renda inicial × isto × tamanho atual
	MinPrice = 30,
	Cooldown = 1, -- segundos entre refeições da mesma criatura
}

-- Loja de consumíveis (paga com Créditos, no botão "Loja" do ecrã).
-- Já não há consumíveis pagos com Créditos (o Turbo passou a ser a velocidade normal e o Escudo
-- saiu). Para voltar a ter, pôr a chave em Order e a sua definição aqui.
Config.Shop = {
	Order = {} :: { string },
}

-- Fatos de astronauta (comprados com Créditos no painel da Loja; ficam para sempre e vestem-se
-- ou tiram-se quando se quiser). Cores inspiradas nas fotos de referência, com emblemas genéricos
-- do jogo (sem marcas reais).
Config.Suits = {
	Order = { "Basico", "Polar", "Prata", "Laranja", "Branco" },
	-- Fato simples com que todos começam (de graça).
	Basico = {
		Label = "Fato Básico",
		Description = "O fato simples com que todos começam",
		Price = 0,
		Color = Color3.fromRGB(226, 224, 216),
		-- Cada jogador começa com uma destas cores (sorteada) e pode trocar de graça na Loja.
		Colors = {
			Color3.fromRGB(60, 90, 170), -- azul
			Color3.fromRGB(235, 120, 170), -- rosa
			Color3.fromRGB(160, 120, 220), -- lilás
			Color3.fromRGB(80, 150, 90), -- verde
			Color3.fromRGB(235, 130, 50), -- laranja
			Color3.fromRGB(200, 60, 60), -- vermelho
			Color3.fromRGB(60, 180, 190), -- turquesa
			Color3.fromRGB(240, 200, 60), -- amarelo
			Color3.fromRGB(120, 125, 135), -- cinzento
			Color3.fromRGB(130, 40, 70), -- bordô
			Color3.fromRGB(226, 224, 216), -- bege
		},
		Material = Enum.Material.Fabric,
		Trim = Color3.fromRGB(128, 132, 142),
	},
	-- Roupa de frio: a única que protege do frio do Glacius (Thermal).
	Polar = {
		Label = "Roupa Polar",
		Description = "Casaco térmico: protege do frio do Glacius",
		Price = 8000,
		Color = Color3.fromRGB(236, 242, 250),
		Material = Enum.Material.Fabric,
		Trim = Color3.fromRGB(50, 110, 190),
		Thermal = true,
	},
	Prata = {
		Label = "Fato Prateado",
		Description = "Prateado brilhante com capacete de vidro",
		Price = 5000,
		Color = Color3.fromRGB(196, 200, 210),
		Material = Enum.Material.Foil,
		Trim = Color3.fromRGB(150, 155, 168),
		Helmet = true,
	},
	Laranja = {
		Label = "Fato Laranja",
		Description = "Laranja de missão, com arnês preto",
		Price = 15000,
		Color = Color3.fromRGB(240, 112, 32),
		Material = Enum.Material.Fabric,
		Trim = Color3.fromRGB(30, 30, 34),
	},
	Branco = {
		Label = "Fato Branco",
		Description = "Branco com riscas vermelhas e arnês",
		Price = 40000,
		Color = Color3.fromRGB(244, 244, 246),
		Material = Enum.Material.Fabric,
		Trim = Color3.fromRGB(30, 30, 34),
		Stripes = Color3.fromRGB(220, 50, 60),
	},
}

-- Compras com Robux. Os números (Id) criam-se no Creator Dashboard do jogo (Monetization →
-- Developer Products / Passes) e põem-se aqui. Com Id = 0 a compra fica escondida na loja.
Config.Monetization = {
	Products = {
		{
			Key = "Creditos1",
			Quick = "💰", -- botão rápido à esquerda do ecrã
			QuickLabel = "Créditos",
			Label = "Saco de Créditos",
			Description = "30 minutos da renda do zoo (mínimo 2.500)",
			Credits = 2500,
			Seconds = 1800, -- dá o maior entre Credits e estes segundos da renda do zoo
			Id = 0,
		},
		{
			Key = "Creditos2",
			Label = "Cofre de Créditos",
			Description = "4 horas da renda do zoo (mínimo 15.000)",
			Credits = 15000,
			Seconds = 14400,
			Id = 0,
		},
		{
			Key = "Comida10",
			Label = "Banquete Galáctico",
			Description = "10 refeições para as criaturas do zoo crescerem",
			Items = { Comida = 10 },
			Id = 0,
		},
		-- Pacote de iniciante: só se pode comprar uma vez e só aparece até ao nível MaxLevel.
		{
			Key = "PacoteIniciante",
			Quick = "🎁", -- botão rápido à esquerda do ecrã
			QuickLabel = "Iniciante",
			Label = "Pacote de Iniciante",
			Description = "5.000 Créditos + 10 refeições + 60 XP (uma vez)",
			Credits = 5000,
			Items = { Comida = 10 },
			XP = 60,
			Once = true,
			MaxLevel = 4,
			Id = 0,
		},
		-- Reviver: depois de um chefe devorar o jogador, volta ao sítio com a carga que levava.
		-- Não aparece na Loja: o botão surge no ecrã durante ReviveWindow segundos após a morte.
		{
			Key = "Reviver",
			Label = "Reviver com a carga",
			Description = "Volta ao planeta com a carga que levava",
			Revive = true,
			Hidden = true,
			Id = 0,
		},
		{
			Key = "SubirNivel",
			Quick = "⭐", -- botão rápido à esquerda do ecrã
			QuickLabel = "Nível +1",
			Label = "Subir de nível",
			Description = "Sobe já para o nível seguinte",
			LevelUp = true,
			Id = 0,
		},
		{
			Key = "LabAgora",
			Label = "Laboratório instantâneo",
			Description = "Acaba já a descontaminação",
			FinishLab = true,
			Id = 0,
		},
	},
	ReviveWindow = 30, -- segundos depois de morrer para um chefe em que se pode comprar "Reviver"
	VipIncome = 0.25, -- renda extra do zoo com o passe VIP (0,25 = +25 %)
	Passes = {
		{
			Key = "VIP",
			Quick = "👑", -- botão rápido à esquerda do ecrã
			QuickLabel = "VIP",
			Label = "VIP",
			Description = "Zoo rende +25% e coroa dourada no nome do zoo",
			Id = 0,
		},
		{
			Key = "TanqueInfinito",
			Quick = "🔥", -- botão rápido à esquerda do ecrã
			QuickLabel = "Tanque ∞",
			Label = "Tanque infinito",
			Description = "A Mochila-Jato nunca fica sem combustível",
			Id = 0,
		},
		{
			Key = "BrocaTurbo",
			Label = "Broca turbo",
			Description = "Cava duas vezes mais depressa para sempre",
			Id = 0,
		},
		{
			Key = "RendaX2",
			Quick = "💸", -- botão rápido à esquerda do ecrã
			QuickLabel = "Renda ×2",
			Label = "Renda ×2",
			Description = "O zoo rende o dobro para sempre",
			Id = 0,
		},
		{
			Key = "CargaExtra",
			Label = "Mochila extra",
			Description = "+1 criatura na carga para sempre",
			Id = 0,
		},
	},
}

-- Catálogo de criaturas (botão "Catálogo" no ecrã): todas as espécies, as que faltam descobrir em
-- silhueta. Cada espécie pode ser comprada com Robux: cria-se um Developer Product para ela no
-- Creator Dashboard (Monetization → Developer Products) e põe-se o número aqui. Com Id = 0 o
-- botão mostra "Em breve". A criatura comprada chega ao laboratório, pronta para levar ao zoo.
Config.Catalogo = {
	Rarity = 4, -- (só se o animal não tiver raridade própria)
	-- Id do produto de cada animal, pelo nome do modelo (ex.: ["Lion"] = 123456789). Os que não
	-- estão aqui mostram "Em breve".
	Products = {} :: { [string]: number },
}

Config.Zoo = {
	Plots = 6, -- terrenos de zoo (um por jogador no servidor)
	-- Centro de cada terreno em relação ao centro da praça (X, Z), pela ordem dos números dos zoos,
	-- e o lado da cerca. O cliente usa isto para fechar os zoos dos outros (client/ZooBarrier).
	PlotOffsets = {
		Vector2.new(-92, -48),
		Vector2.new(0, -48),
		Vector2.new(92, -48),
		Vector2.new(-92, 48),
		Vector2.new(0, 48),
		Vector2.new(92, 48),
	},
	PlotSize = 68,
	MaxSlots = 42, -- criaturas por terreno (o nível máximo do Espaço do Zoo)
	-- Preços do antigo "Recinto Livre" (já não se vende): quem o comprou recebe o dinheiro de volta.
	OldRecintoPrices = { 0, 60000, 250000, 800000 },
}

-- Disco Batedor (nave dos Greys) e regras comuns a todos os ETs caçadores.
-- Só atacam na rota e só quem carrega criaturas.
Config.Aliens = {
	Count = 1,
	Chases = false, -- o disco não persegue ninguém: anda ao acaso e paralisa quem apanha na luz
	HoverHeight = 14, -- altura de patrulha acima da rota
	PatrolSpeed = 10,
	ChaseSpeed = 12, -- velocidade base a perseguir (o jogador anda a 16 no início)
	ChasePerRarity = 1, -- velocidade extra por nível de raridade da melhor criatura na carga
	DetectRange = 60, -- distância a que vê o jogador
	CatchRange = 4, -- distância para capturar a carga
	CooldownAfterCatch = 6, -- segundos que o ET fica parado depois de capturar
	-- Foco de luz do disco: quem ficar debaixo dele fica paralisado uns segundos (desviar da luz!).
	BeamRadius = 5, -- raio do círculo de luz no chão
	ParalyzeTime = 2.5, -- segundos paralisado
	ParalyzeImmune = 3, -- segundos depois de soltar em que a luz não volta a prender
	-- Caminho de volta (com carga): os ETs ficam mais perigosos, por cima do nível de perigo.
	Return = {
		SpeedPerCargo = 0.06, -- +6 % de velocidade por criatura na carga...
		MaxSpeedBonus = 0.3, -- ...até +30 %
		DetectMultiplier = 1.4, -- reparam no jogador de mais longe
		ExtraChasers = 1, -- mais um ET pode persegui-lo de longe
	},
}

-- Sons (bibliotecas licenciadas pelo Roblox para todos os jogos: ProSoundEffects e APM).
-- Para trocar um som, pôr outro número do Creator Store (separador Audio).
Config.Sounds = {
	Chase = { Id = 1847683499, Volume = 0.08 }, -- "Running Faster A": música de perseguição
	Heartbeat = { Id = 9043365842, Volume = 0.4 }, -- batimento cardíaco durante a perseguição
	Alert = { Id = 9113089704, Volume = 0.7 }, -- ET repara no jogador ("!")
	Caught = { Id = 9116534262, Volume = 0.7 }, -- carga perdida num ataque
	Drill = { Id = 9114243723, Volume = 0.5 }, -- broca a cavar (em loop)
	Dirt = { Id = 9114083260, Volume = 0.6 }, -- terra a saltar enquanto cava
	DigDone = { Id = 9114083537, Volume = 0.7 }, -- criatura desenterrada
	Deposit = { Id = 9125648149, Volume = 0.3 }, -- carga a voar para o tanque
	LabHum = { Id = 9114245063, Volume = 0.25 }, -- zumbido do laboratório
	LabBubbles = { Id = 9125409816, Volume = 0.35 }, -- bolhas no tanque
	LabScan = { Id = 9118777437, Volume = 0.4 }, -- bipe de análise enquanto descontamina
	Ready = { Id = 9126073001, Volume = 0.7 }, -- criatura pronta no laboratório
	Teleport = { Id = 9116226701, Volume = 0.23 }, -- portal / teletransporte
	Knock = { Id = 9120769331, Volume = 0.8 }, -- ET atira o jogador para fora da rota
	MeteorFall = { Id = 9126229255, Volume = 0.8 }, -- meteoro a cair
	MeteorHit = { Id = 9120769331, Volume = 1 }, -- impacto do meteoro
	Wind = { Id = 9125742262, Volume = 0.5 }, -- ventania (em loop)
	Paralyze = { Id = 9116386800, Volume = 0.6 }, -- preso na luz do disco (em loop)
	JetBurst = { Id = 9120006280, Volume = 0.6 }, -- Mochila-Jato: impulso no ar ("Thruster Blast 1")
	JetLoop = { Id = 9119414091, Volume = 0.35 }, -- Mochila-Jato: a voar com a tecla presa (em loop)
	JetEmpty = { Id = 9117869243, Volume = 0.7 }, -- Mochila-Jato: combustível acabou ("Power Down 1")
	-- Vozes dos caçadores (ProSoundEffects, da biblioteca do Roblox). Speed < 1 = mais grave.
	TRexRoar = { Id = 9116308749, Volume = 2.2, Speed = 0.75, Range = 220, Near = 40 }, -- T-Rex repara no jogador ("Lion Roar Very Deep 1")
	TRexGrowl = { Id = 9116301007, Volume = 1.3, Speed = 0.7, Range = 180, Near = 40 }, -- T-Rex a patrulhar ("Lion Roar Growl Low Rumble")
	BossRoar = { Id = 9120031442, Volume = 2, Speed = 0.8, Range = 220, Near = 40 }, -- chefes: rugido com trovão
	RaptorScreech = { Id = 9125474863, Volume = 0.8, Range = 110, Gap = 15 }, -- velociraptor repara no jogador ("Creature Screech Pterodactyl")
	RaptorCall = { Id = 9125474518, Volume = 0.5, Speed = 0.9, Range = 160, Gap = 12 }, -- velociraptor a patrulhar
	WolfGrowl = { Id = 9120788137, Volume = 0.8, Range = 90, Gap = 30 }, -- lobo repara no jogador ("Wolf Growl 3")
	WolfHowl = { Id = 9120790529, Volume = 0.55, Range = 200 }, -- lobo a patrulhar ("Wolf Howl Two Versions 1")
}

-- Eventos nos planetas.
-- Chuva de meteoros: de MeteorEvery em MeteorEvery segundos, num planeta de cada vez. Cada meteoro
-- mostra uma sombra no chão WarnTime segundos antes de cair; quem estiver a menos de KillRadius
-- morre (e perde a carga). Alguns deixam uma cova de meteorito com criaturas mais raras.
-- Ventania: só na savana (planeta e trilho); o vento empurra e a poeira tapa a vista.
Config.Events = {
	Meteor = {
		Every = 600, -- segundos entre chuvas de meteoros
		FirstAfter = 120, -- a primeira chuva, depois de o servidor arrancar
		NoticeBefore = 10, -- aviso antes de começar
		WarnBefore = { 120, 30 }, -- avisos (segundos antes) para todos os jogadores
		Duration = 40, -- quanto dura a chuva
		Interval = { 1.2, 2.4 }, -- segundos entre meteoros
		WarnTime = 3, -- segundos da sombra antes do impacto
		KillRadius = 6,
		AimAtPlayers = 0.4, -- probabilidade de um meteoro cair perto de um jogador
		SiteChance = 0.25, -- probabilidade de deixar uma cova de meteorito
		RareBoost = 6, -- quanto as covas de meteorito favorecem criaturas raras
		SiteLifetime = 180, -- segundos até a cova de meteorito desaparecer
	},
	-- Nevasca no Glacius: neve forte de lado, vento que empurra, ar branco e frio a dobrar.
	Blizzard = {
		Planet = 3,
		Every = 300,
		FirstAfter = 90,
		WarnBefore = { 120, 30 },
		Duration = 40,
		Push = 70,
		RareBoost = 3, -- durante a nevasca, cavar no Glacius dá criaturas mais raras (o risco compensa)
	},
	Wind = {
		Planet = 2, -- savana
		Every = 240,
		FirstAfter = 60,
		WarnBefore = { 120, 30 }, -- avisos a todos os jogadores (segundos antes de começar)
		Duration = 35,
		Push = 110, -- força do vento (aceleração em studs/s²); aumentar se empurrar pouco
	},
}

-- Frio do Glacius: sem uma roupa térmica (Config.Suits[...].Thermal) perde-se vida aos poucos,
-- com o ecrã a piscar azul. Fora da nevasca o frio não mata (pára em MinHealth); na nevasca
-- tira mais e pode matar (e a carga perde-se).
Config.Cold = {
	Planet = 3,
	Interval = 2, -- segundos entre cada perda de vida
	Damage = 6, -- (a vida volta sozinha ~1 por segundo, por isso o frio tem de tirar mais)
	MinHealth = 15,
	BlizzardDamage = 12,
	Color = Color3.fromRGB(90, 170, 255), -- cor do ecrã ao perder vida com frio
}

-- Viagens. O portal da estação é pago (por planeta); a pé pela rota é de graça, mas os ETs
-- também perseguem na ida: se apanharem alguém sem carga, atiram-no para fora da rota (para o
-- espaço) e ele volta à estação. O teletransporte de volta do planeta (sem carga) é grátis.
-- Mochila-Jato: no ar, cada toque em saltar dá um impulso e com a tecla presa voa, enquanto
-- houver combustível (barra).
-- Boost = velocidade para cima do jato, por nível da Mochila-Jato (o salto normal é ~50).
Config.Jato = {
	Boost = { 32, 36, 40, 45 },
	MinAirTime = 0.15, -- segundos no ar antes de poder usar o jato
	Cost = 0.25, -- combustível gasto por impulso (0.25 = 4 impulsos com o depósito cheio)
	Cooldown = 0.25, -- segundos mínimos entre impulsos
	RechargeTime = 3, -- segundos para encher do vazio ao cheio
	RechargeDelay = 0.3, -- segundos sem usar (e já no chão) antes de começar a recarregar
	-- Voo: com a tecla de saltar presa, sobe até acabar o combustível (a duração do depósito
	-- vem da melhoria "Tanque"); com o direcional voa para esse lado, inclinado.
	HoldDelay = 0.15, -- segundos com a tecla presa (já no ar) até o jato começar a subir
	MaxHeight = 30, -- altura máxima do voo, em studs acima do chão (perto dela pára de subir e paira)
	RiseSpeed = 9, -- velocidade a subir com a tecla presa (metade da de antes: sobe menos)
	FlyForward = 1.5, -- a voar, anda isto vezes mais depressa para a frente do que a pé
	RiseAccel = 5, -- quão depressa chega a essa velocidade (maior = mais brusco)
	Tilt = 0.3, -- inclinação do corpo para a direção do voo (radianos)
	-- Planar: sem a tecla presa, a cair e a carregar no direcional, a mochila trava a queda e o
	-- personagem avança enquanto houver combustível (gasta-o mais devagar do que a subir).
	-- Sem combustível cai a direito, para o jato não facilitar demais as rotas.
	GlideFall = 16, -- velocidade máxima a descer a planar (maior = cai mais depressa)
	GlideSpeed = 20, -- velocidade para a frente a planar
	GlideDrain = 1.5, -- planar gasta o depósito em FlyTime × isto segundos
	GlideTilt = 0.45, -- inclinação para a frente a planar (radianos)
	FlameJump = 0.3, -- segundos de fogo num salto normal
	FlameJet = 0.6, -- segundos de fogo no jato
}

Config.Travel = {
	PortalPrice = { 40, 250, 600 }, -- Créditos por viagem: [1] Lua Poeira, [2] Savana Dracena, [3] Glacius
	KnockProtect = 5, -- segundos sem ser perseguido depois de ser atirado para fora
	KnockDistance = 14, -- studs para lá da borda da rota
}

-- Dificuldade progressiva. O nível de perigo de cada jogador sobe com as criaturas que já
-- entregou: acompanha o nível do jogador (Config.Nivel), nível 1 = 1.ª linha, até à última. Speed multiplica as velocidades de perseguição e dos
-- ataques especiais; Detect = distância a que os ETs reparam no jogador; Chasers = quantos ETs
-- o perseguem de longe ao mesmo tempo (os que estão a menos de Config.Hunters.AlertRange juntam-se sempre);
-- Specials = bote da Mantis, teletransporte do Grey e investida do Reptiliano;
-- Disc = o disco voador também persegue.
Config.Difficulty = {
	{
		Name = "Calmo",
		Speed = 0.81, -- (×1,25 desde que o turbo passou a ser o normal)
		Detect = 17, -- (veem menos longe: só reparam mais perto)
		Chasers = 2,
		Specials = false,
		Disc = false,
		Color = Color3.fromRGB(120, 230, 140),
	},
	{
		Name = "Atenção",
		Speed = 0.94,
		Detect = 22,
		Chasers = 2,
		Specials = true,
		Disc = false,
		Color = Color3.fromRGB(240, 220, 90),
	},
	{
		Name = "Perigo",
		Speed = 1.1,
		Detect = 31,
		Chasers = 2,
		Specials = true,
		Disc = true,
		Color = Color3.fromRGB(255, 150, 60),
	},
	{
		Name = "Extremo",
		Speed = 1.25,
		Detect = 42,
		Chasers = 3,
		Specials = true,
		Disc = true,
		Color = Color3.fromRGB(255, 70, 90),
	},
}

-- Aliens a pé na rota, cada um com a sua singularidade (Hunters.luau, modelos em Models/).
-- Velocidades em studs/s (antes do Speed do nível de perigo); o jogador anda a 16 no início.
-- Todos os ataques especiais têm um aviso (WindUp) para dar tempo de desviar.
Config.Hunters = {
	-- Emboscada: fica imóvel e camuflada junto à beira da rota; ergue-se e dá um bote.
	Mantis = {
		Import = { Height = 7, Yaw = 0 }, -- modelo 3D opcional: ServerStorage > ModelosImportados > "Mantis"
		Route = 1, -- em que rota vivem (Config.World.Routes)
		Count = 0, -- ETs retirados: só ficam os parâmetros (comportamento dos animais caçadores)
		WalkSpeed = 5, -- a voltar ao esconderijo
		ChaseSpeed = 11, -- a perseguir a andar (em todos os níveis)
		StalkRange = 18, -- distância a que sai do esconderijo e persegue
		AmbushRange = 11, -- distância a que se prepara para saltar
		WindUp = 0.7, -- aviso: ergue-se e abre os braços antes do bote (s)
		LungeSpeed = 32, -- velocidade do bote (a direção fica fixa no início do aviso)
		LungeTime = 0.4, -- duração do bote (s)
		RestTime = 3.5, -- cansada depois do bote (s)
		Camouflage = 0.75, -- transparência escondida (0 = visível, 1 = invisível)
		CatchRange = 3,
	},
	-- Teletransporte: lento a andar, mas aparece de repente à frente do jogador.
	Grey = {
		-- Modelo importado (Grey clássico R6): passos mais longos (StepRate) e sempre direito (Anchor).
		Import = { Height = 5, Yaw = 0, StepRate = 1.1, Anchor = "Root" },
		CanJump = false, -- não salta as fendas da rota: pára na beira (o jogador escapa a saltar)
		Route = 1, -- em que rota vivem (Config.World.Routes)
		Count = 0, -- ETs retirados: só ficam os parâmetros (comportamento dos animais caçadores)
		WalkSpeed = 6,
		ChaseSpeed = 10,
		DetectRange = 55,
		TeleportEvery = 7, -- segundos entre teletransportes enquanto persegue
		TeleportAhead = 26, -- quantos studs à frente do jogador reaparece (ao longo da rota)
		MinAppear = 18, -- nunca reaparece a menos disto do jogador
		WindUp = 1.2, -- depois de aparecer, não consegue capturar durante este tempo (s)
		CatchRange = 2.5,
	},
	-- Força: persegue a correr e faz investidas curtas muito rápidas.
	Reptiliano = {
		Import = { Height = 8, Yaw = 0 }, -- modelo 3D opcional: ServerStorage > ModelosImportados > "Reptiliano"
		Route = 1, -- em que rota vivem (Config.World.Routes)
		Count = 0, -- ETs retirados: só ficam os parâmetros (comportamento dos animais caçadores)
		WalkSpeed = 6,
		ChaseSpeed = 14,
		DetectRange = 60,
		WindUp = 0.6, -- aviso: agacha-se antes da investida (s)
		DashSpeed = 26, -- velocidade da investida (direção fixa no início do aviso)
		DashTime = 0.8,
		DashEvery = 6, -- segundos entre investidas
		CatchRange = 3.5,
	},
	-- Yeti: criatura mítica das neves no Caminho Arco-íris (rota 3). Lento a passear, persegue com
	-- passo pesado; quando chega perto ergue os braços (aviso) e bate no chão: quem estiver a menos
	-- de SlamRange é apanhado. Os Yetis são uma família com cores próprias.
	Yeti = {
		CanJump = true, -- grande e forte: passa as fendas num salto (os Grey e os Tall Whites não)
		Route = 3,
		Count = 2,
		WalkSpeed = 5.4,
		ChaseSpeed = 14.9,
		DetectRange = 50,
		CatchRange = 3.5,
		SlamRange = 7, -- alcance da pancada no chão
		SlamDistance = 10, -- começa a pancada quando o jogador está a menos disto
		WindUp = 0.9, -- braços no ar antes da pancada (s)
		SlamEvery = 5,
		-- Modelo 3D importado (ServerStorage > ModelosImportados > "Yeti"), se existir.
		Import = { Height = 9, Yaw = 0 },
	},
	-- Pé-Grande (folclore): enorme, cinzento e realista. Persegue a passos largos; às vezes ruge
	-- (aviso) e investe a correr numa direção fixa; depois fica cansado.
	PeGrande = {
		-- Off = true: usa sempre o boneco feito por código (ignora um "PeGrande" no ServerStorage).
		-- Para experimentar um modelo R15 novo (ex.: feito com Avatar > Auto Setup), pôr Off = false.
		-- StepRate: ritmo dos passos do modelo importado (mais baixo = passos mais longos e lentos).
		Import = { Off = false, Height = 10, Yaw = 0, StepRate = 0.6 }, -- modelo "Bigfoot Boarder" (R15) da Creator Store
		Route = 3,
		Count = 1,
		WalkSpeed = 6.8,
		ChaseSpeed = 13.5,
		DetectRange = 55,
		RoarTime = 1, -- aviso antes da investida (s)
		ChargeSpeed = 32.4,
		ChargeTime = 1.2,
		ChargeEvery = 7,
		RestTime = 2.5,
		CatchRange = 4,
	},
	-- Dama-da-Geada (criação original): flutua e deixa flocos de neve; ao alcance ergue as mãos
	-- (aviso) e congela o jogador uns segundos; depois vem apanhá-lo.
	DamaGeada = {
		Import = { Height = 8, Yaw = 0 }, -- modelo 3D opcional: ServerStorage > ModelosImportados > "DamaGeada"
		Route = 3,
		Count = 0, -- substituída pelo FrostUnicorn (o comportamento fica)
		WalkSpeed = 4,
		ChaseSpeed = 9,
		DetectRange = 45,
		FreezeRange = 20,
		FreezeEvery = 9,
		WindUp = 1,
		CatchRange = 3,
		Hover = 1.2,
	},
	-- Aliado (inspirado nos relatos sobre os Nórdicos: calmos, protetores, telepatas e que
	-- observam de longe). Passeia pela rota; mantém distância dos jogadores e segue-os com o olhar;
	-- quando um ET persegue alguém, vai depressa protegê-lo. Dentro da aura ninguém é capturado.
	-- Quem se aproxima recebe uma dica "por telepatia".
	Nordico = {
		Import = { Height = 7, Yaw = 0 }, -- modelo 3D opcional: ServerStorage > ModelosImportados > "Nordico"
		Route = 1, -- em que rota vivem (Config.World.Routes)
		Count = 0, -- ETs retirados: só ficam os parâmetros (comportamento dos animais caçadores)
		Styles = { "Tunica", "Traje" }, -- um de túnica comprida, outro de fato justo
		WalkSpeed = 5,
		ProtectSpeed = 12, -- a ir proteger quem está a ser perseguido
		ProtectTime = 8, -- segundos que protege de cada vez
		ProtectCooldown = 25, -- descanso entre proteções
		ProtectRange = 40, -- até que distância repara em quem é perseguido
		WatchDistance = 16, -- distância a que gosta de ficar dos jogadores (observa de longe)
		WatchRange = 22, -- até que distância repara em quem passa para o observar
		AuraRadius = 12,
		TipRange = 18, -- distância para mandar uma dica por telepatia
		TipCooldown = 45, -- segundos entre dicas para o mesmo jogador
		Tips = {
			"Quanto mais rara a criatura que leva, mais depressa os ETs correm.",
			"A Mantis esconde-se camuflada na beira da rota. Passe pelo meio!",
			"Quando a Mantis se ergue e abre os braços, desvie para o lado.",
			"O Grey reaparece à sua frente, mas demora um instante a poder agarrar.",
			"Quando o Reptiliano se agacha, vai investir em linha reta: mude de direção.",
			"Melhore a Mochila-Jato na estação: leva mais criaturas e corre mais depressa.",
			"Se um caçador apanhar você, a carga perde-se e volta para o planeta.",
		},
	},
	-- Planeta 2 (Trilho da Savana) ----------------------------------------------------------
	-- Tall Whites: altos, magros, pele branca como giz, olhos grandes. Andam em família e
	-- aproximam-se às escondidas: só se mexem quando o jogador NÃO está virado para eles.
	TallWhite = {
		Import = { Height = 7.5, Yaw = 0 }, -- modelo 3D opcional: ServerStorage > ModelosImportados > "TallWhite"
		CanJump = false, -- não salta as fendas da rota: pára na beira (o jogador escapa a saltar)
		Route = 2,
		Count = 0, -- ETs retirados: só ficam os parâmetros (comportamento dos animais caçadores)
		WalkSpeed = 4,
		StalkSpeed = 12, -- a aproximar-se pelas costas
		DetectRange = 50,
		WatchedAngle = 60, -- graus: se o jogador estiver virado para eles dentro deste ângulo, param
		WatchedRange = 45, -- só param se estiverem a menos disto do jogador
		CatchRange = 3,
	},
	-- Orelhudos: pequenos, prateados, orelhas pontiagudas enormes, olhos amarelos a brilhar e
	-- mãos no ar. Saltitam e cercam o jogador em círculo, fechando o cerco aos poucos.
	Orelhudo = {
		Import = { Height = 3, Yaw = 0 }, -- modelo 3D opcional: ServerStorage > ModelosImportados > "Orelhudo"
		Route = 2,
		Count = 0, -- ETs retirados: só ficam os parâmetros (comportamento dos animais caçadores)
		HopSpeed = 8,
		DetectRange = 40,
		CircleRadius = 8, -- raio inicial do cerco
		CloseRate = 2.2, -- studs/s que o cerco fecha (vezes o Speed do nível de perigo)
		EscapeDistance = 16, -- se o jogador fugir para mais longe do que isto do cerco, recomeçam
		CatchRange = 2.2,
	},
	-- A Professora: uma Tall White curiosa e amiga que fica perto da chegada ao planeta e ensina.
	Professora = {
		Import = { Height = 7.5, Yaw = 0 }, -- modelo 3D opcional: ServerStorage > ModelosImportados > "Professora"
		Route = 2,
		Count = 0, -- ETs retirados: só ficam os parâmetros (comportamento dos animais caçadores)
		WalkSpeed = 3,
		TipRange = 16,
		TipCooldown = 40,
		Tips = {
			"Os Tall Whites só se mexem quando não está a olhar. Vire-se para eles!",
			"Os Orelhudos cercam em roda. Saia do círculo antes que se feche.",
			"As criaturas da savana valem o triplo das da Lua Poeira.",
			"Os embondeiros guardam água no tronco. Escondem-no bem dos Orelhudos.",
			"A árvore-de-sangue-de-dragão tem seiva vermelha. Aqui, até os lagartos são dessa cor.",
		},
	},
	-- Animais caçadores (modelos da pasta Animals) ---------------------------------------------
	-- Behavior = de que ET copiam o comportamento (usam os mesmos parâmetros, aqui com valores
	-- próprios); Animal = nome do modelo em ServerStorage > Animals; Height = tamanho (studs).
	-- (Height é a maior medida do animal: o comprimento, nos de quatro patas.)
	-- Estes animais não saem nas covas nem aparecem no catálogo.
	-- Lua Poeira: a Triple Cobra, a Ossimite e o Mischief esperam na beira e saltam; o Evil Dog
	-- aparece à frente.
	TripleCobra = {
		Label = "A Triple Cobra", -- nome nas mensagens
		Behavior = "Mantis",
		Animal = "Triple Cobra",
		Patrol = true, -- anda pelo caminho a patrulhar (sem isto fica parada à espera, de emboscada)
		Height = 10,
		Route = 1,
		Count = 1,
		WalkSpeed = 5.1,
		ChaseSpeed = 11.2,
		StalkRange = 18,
		AmbushRange = 11,
		WindUp = 0.7,
		LungeSpeed = 32.4,
		LungeTime = 0.4,
		RestTime = 3.5,
		Camouflage = 0, -- sem transparência (à espera vê-se bem)
		CatchRange = 3.9,
	},
	Ossimite = {
		Behavior = "Mantis",
		Animal = "Ossimite",
		Height = 9,
		Route = 1,
		Count = 0, -- retirada (não ficou boa)
		WalkSpeed = 5.1,
		ChaseSpeed = 11.2,
		StalkRange = 18,
		AmbushRange = 11,
		WindUp = 0.7,
		LungeSpeed = 32.4,
		LungeTime = 0.4,
		RestTime = 3.5,
		Camouflage = 0, -- sem transparência (à espera vê-se bem)
		CatchRange = 3.9,
	},
	Mischief = {
		Behavior = "Mantis",
		Animal = "Mischief",
		Height = 6,
		Route = 1,
		Count = 0, -- retirado
		WalkSpeed = 5.1,
		ChaseSpeed = 11.2,
		StalkRange = 18,
		AmbushRange = 11,
		WindUp = 0.7,
		LungeSpeed = 32.4,
		LungeTime = 0.4,
		RestTime = 3.5,
		Camouflage = 0, -- sem transparência (à espera vê-se bem)
		CatchRange = 3.9,
	},
	EvilDog = {
		Behavior = "Grey",
		Animal = "Evil Dog",
		Height = 7,
		CanJump = false,
		Route = 1,
		Count = 0, -- voltou às covas
		WalkSpeed = 6.1,
		ChaseSpeed = 10.1,
		DetectRange = 55,
		TeleportEvery = 7,
		TeleportAhead = 26,
		MinAppear = 18,
		WindUp = 1.2,
		CatchRange = 3.3,
	},
	-- Trilho da Savana: matilha de hienas que cerca, um raptor que investe e crocodilos de emboscada.
	Hyena = {
		Label = "As hienas", -- nome nas mensagens
		Behavior = "Orelhudo",
		Animal = "Hyena",
		Height = 6.6,
		Route = 2,
		Count = 4, -- uma a mais desde que o T-Rex passou a chefe do planeta
		HopSpeed = 12.5, -- 2.º caminho: mais rápidas e atentas do que a matilha da Lua
		DetectRange = 46,
		CircleRadius = 9,
		CloseRate = 3,
		EscapeDistance = 18,
		CatchRange = 3.4,
	},
	MiniRaptor = {
		Label = "O T-Rex", -- nome nas mensagens
		Deadly = true, -- o ataque mata (em vez de empurrar): renasce na estação
		Voice = "TRexRoar", -- som ao reparar no jogador (em vez do bipe)
		IdleVoice = "TRexGrowl", -- som de vez em quando, a patrulhar
		IdleEvery = 16, -- segundos (em média) entre sons de patrulha
		Behavior = "Reptiliano",
		Animal = "T-Rex",
		Height = 32.5, -- o "T-Rex" do trilho: grande
		TurnScale = 0.2, -- grande e pesado: vira devagar
		Route = 2,
		Count = 0, -- o T-Rex passou a chefe do planeta Savana (Config.Bosses)
		WalkSpeed = 7.2,
		ChaseSpeed = 15.3,
		DetectRange = 60,
		WindUp = 0.5,
		DashSpeed = 30.4,
		DashTime = 0.7,
		DashEvery = 5,
		CatchRange = 6, -- grande: apanha de mais longe
	},
	Crocodile = {
		Label = "O crocodilo", -- nome nas mensagens
		Behavior = "Mantis",
		Animal = "Crocodile",
		Patrol = true, -- anda pelo caminho a patrulhar (sem isto fica parado, de emboscada)
		Height = 14,
		Route = 2,
		Count = 2,
		WalkSpeed = 4.1,
		ChaseSpeed = 12.5,
		StalkRange = 30, -- repara no jogador de mais longe (com 14 quase não reagia)
		AmbushRange = 13,
		WindUp = 0.6,
		LungeSpeed = 30.4,
		LungeTime = 0.35,
		RestTime = 4,
		Camouflage = 0, -- sem transparência
		CatchRange = 3.9,
	},
	-- Glacius (além do Yeti, Pé-Grande e Dama-da-Geada): matilha de lobos e um urso-polar.
	EvilWolf = {
		Label = "Os lobos", -- nome nas mensagens
		Voice = "WolfGrowl",
		IdleVoice = "WolfHowl",
		IdleEvery = 30, -- são 3 lobos: cada um uiva pouco
		Behavior = "Orelhudo",
		Animal = "Evil Wolf",
		Height = 6.5,
		Route = 3,
		Count = 3,
		HopSpeed = 13.5, -- 3.º caminho: a matilha mais rápida
		DetectRange = 48,
		CircleRadius = 9,
		CloseRate = 3.3,
		EscapeDistance = 18,
		CatchRange = 3.6,
	},
	PolarBear = {
		Label = "O urso-polar", -- nome nas mensagens
		Behavior = "PeGrande",
		Animal = "Polar Bear",
		Height = 8.5,
		Route = 3,
		Count = 1,
		WalkSpeed = 4.1,
		ChaseSpeed = 12.5,
		DetectRange = 50,
		RoarTime = 1.1,
		ChargeSpeed = 30,
		ChargeTime = 1.2,
		ChargeEvery = 8,
		RestTime = 3,
		CatchRange = 5.2,
	},
	-- Glacius: o unicórnio escuro congela quem estiver ao alcance (o poder da antiga Dama-da-Geada).
	FrostUnicorn = {
		Behavior = "DamaGeada",
		Label = "O Dark Unicorn", -- nas mensagens ("O Dark Unicorn congelou-o!")
		Animal = "Dark Unicorn",
		Height = 9,
		Route = 3,
		Count = 1,
		WalkSpeed = 5.4,
		ChaseSpeed = 12.2,
		DetectRange = 45,
		FreezeRange = 20,
		FreezeEvery = 9,
		FreezeTime = 1.5, -- segundos congelado (o disco paralisa 2,5)
		WindUp = 1,
		CatchRange = 3.5,
		Hover = 0, -- anda no chão (a Dama flutuava)
	},
	-- Lua Poeira: um gorila que ruge e investe, e uma matilha de velociraptores que cerca.
	Gorilla = {
		Label = "O gorila", -- nome nas mensagens
		Behavior = "PeGrande",
		Animal = "Gorilla",
		Height = 7,
		Route = 1,
		Count = 1,
		WalkSpeed = 5.4,
		ChaseSpeed = 11,
		DetectRange = 50,
		RoarTime = 1.1,
		ChargeSpeed = 26,
		ChargeTime = 1.2,
		ChargeEvery = 8,
		RestTime = 3,
		CatchRange = 4,
	},
	RaptorPack = {
		Voice = "RaptorScreech", -- guincho ao reparar no jogador (em vez do bipe)
		IdleVoice = "RaptorCall", -- chamamento de vez em quando, a patrulhar
		IdleEvery = 30, -- são 3: cada um chama pouco
		Label = "Os velociraptores", -- nome nas mensagens
		Behavior = "Orelhudo",
		Animal = "Velociraptor",
		Height = 6,
		Route = 1,
		Count = 3,
		HopSpeed = 10.5, -- 1.º caminho: os mais lentos das matilhas
		DetectRange = 40,
		CircleRadius = 9,
		CloseRate = 2.4,
		EscapeDistance = 18,
		CatchRange = 2.6,
	},
	AlertRange = 16, -- quem estiver mais perto do que isto junta-se sempre à caça
	-- Visão em cone: só reparam em quem está à frente (ViewAngle graus de abertura total, até à
	-- distância de deteção) ou muito perto (HearRange, ouvem-no). O cone vê-se no chão (cliente).
	ViewAngle = 70,
	Push = 9, -- studs de empurrão de um ataque devagar (a correr chega ao dobro); por caçador: Push
	-- Vida (de 100) que um ataque tira; a correr tira até 1,5×. Por caçador: Damage. A vida
	-- recupera sozinha aos poucos; a zero, o jogador morre e renasce na estação.
	PushDamage = 25,
	HearRange = 12, -- (ouvem quem chega perto, mesmo pelas costas)
	TurnSpeed = 3.5, -- radianos/s a virar (no máximo; a rotação acelera e trava)
	Acceleration = 18, -- studs/s² para acelerar e travar (como os insetos)
	WanderPause = { 1, 3 }, -- pausa (s) ao chegar a um ponto do passeio
}

-- Chefes dos planetas: um animal enorme por planeta, que anda solto por lá (server/Boss). O
-- ataque é mortal (renasce na estação e perde a carga). Não entra nem caça a menos de
-- SafeRadius studs do ponto de chegada ao planeta.
Config.Bosses = {
	{
		Planet = 1, -- Lua Poeira
		Animal = "Dark Dragon", -- nome do modelo na pasta Animals
		Name = "Dragão Negro", -- no letreiro por cima dele
		Label = "O Dragão Negro", -- nas mensagens
		Height = 24,
		WalkSpeed = 7,
		ChaseSpeed = 16, -- o jogador corre a 20 no início: dá para fugir em linha reta
		TurnSpeed = 1.3, -- radianos por segundo (vira devagar: dá para o despistar com curvas)
		DetectRange = 60,
		Attention = 2, -- vê mais longe do que os caçadores dos caminhos (× o alcance do nível)
		CatchRange = 6,
		RoarTime = 1.2, -- aviso: ruge parado antes de correr (s)
		RestTime = 6, -- parado depois de apanhar alguém (s)
		SafeRadius = 30,
		AirHeight = 7, -- jogador mais alto do que isto acima do chão = a voar (não é visto nem apanhado)
		LoseAirTime = 1, -- segundos seguidos no ar para o despistar
		ConfusedTime = 4, -- segundos confuso depois de despistado (não repara em ninguém)
		Voice = "BossRoar",
		IdleVoice = "TRexGrowl",
		IdleEvery = 20,
		-- Voa em parte das viagens da patrulha (a caçar anda no chão, para se poder despistar a voar).
		Fly = { Chance = 0.5, Height = 16, Speed = 13, Climb = 6 },
		-- Sopro de fogo durante a perseguição: aviso (WindUp), depois chamas num cone à frente que
		-- tiram Damage de vida a cada 0,3 s durante Time segundos.
		Fire = { Range = 34, Angle = 36, Every = 4, WindUp = 0.9, Time = 1.3, Damage = 14 },
	},
	{
		Planet = 2, -- Savana Dracena
		Animal = "T-Rex",
		Name = "T-Rex",
		Label = "O T-Rex",
		Height = 30,
		WalkSpeed = 7,
		ChaseSpeed = 16.5,
		TurnSpeed = 1.1,
		DetectRange = 60,
		Attention = 2,
		CatchRange = 7,
		RoarTime = 1.2,
		RestTime = 6,
		SafeRadius = 30,
		AirHeight = 7, -- jogador mais alto do que isto acima do chão = a voar (não é visto nem apanhado)
		LoseAirTime = 1, -- segundos seguidos no ar para o despistar
		ConfusedTime = 4, -- segundos confuso depois de despistado (não repara em ninguém)
		Voice = "TRexRoar",
		IdleVoice = "TRexGrowl",
		IdleEvery = 16,
	},
	{
		Planet = 3, -- Glacius
		Animal = "Hydra",
		Tint = Color3.fromRGB(140, 205, 255), -- azul-gelo por cima da cor do modelo
		TintStrength = 0.5, -- 0 = cor original, 1 = toda azul
		-- Sopro de gelo durante a perseguição (como o fogo do dragão): tira vida e congela (Freeze s).
		Fire = {
			Ice = true,
			Freeze = 1.2,
			Range = 32,
			Angle = 36,
			Every = 4.5,
			WindUp = 1,
			Time = 1.2,
			Damage = 8,
		},
		Name = "Hidra",
		Label = "A Hidra",
		Height = 26,
		WalkSpeed = 6.5,
		ChaseSpeed = 16,
		TurnSpeed = 1.2,
		DetectRange = 60,
		Attention = 2,
		CatchRange = 6.5,
		RoarTime = 1.2,
		RestTime = 6,
		SafeRadius = 30,
		AirHeight = 7, -- jogador mais alto do que isto acima do chão = a voar (não é visto nem apanhado)
		LoseAirTime = 1, -- segundos seguidos no ar para o despistar
		ConfusedTime = 4, -- segundos confuso depois de despistado (não repara em ninguém)
		Voice = "BossRoar",
		IdleVoice = "TRexGrowl",
		IdleEvery = 20,
	},
}

-- Recompensa diária (server/Daily, client/DailyUI): um prémio por dia, que cresce em dias
-- seguidos; depois do último volta ao primeiro. Créditos = o maior entre "Credits" (para quem está
-- a começar) e "Seconds" segundos da renda do zoo (para valer a pena mais tarde). Comida =
-- refeições do zoo; XP = experiência do nível.
Config.Daily = {
	Rewards = {
		{ Credits = 200, Seconds = 120 },
		{ Credits = 400, Seconds = 240 },
		{ Credits = 300, Seconds = 120, Comida = 3 },
		{ Credits = 800, Seconds = 480 },
		{ Credits = 500, Seconds = 240, Comida = 5 },
		{ Credits = 1500, Seconds = 900 },
		{ Credits = 3000, Seconds = 1800, Comida = 5, XP = 50 },
	},
}

-- Renascer (server/Rebirth, botão na Loja): com todas as melhorias no máximo, paga-se para as
-- recomeçar do nível 1 em troca de um bónus de renda permanente. O preço sobe de cada vez
-- (BaseCost × CostGrowth ^ renascimentos já feitos): 2 milhões, 5 milhões, 12,5 milhões, 31 milhões...
Config.Rebirth = {
	BaseCost = 2000000,
	CostGrowth = 2.5,
	IncomeBonus = 0.5, -- renda extra do zoo por cada renascimento (0,5 = +50 %)
}

-- Coleção: descobrir todos os animais de um planeta (os dos eventos e os caçadores não contam)
-- dá renda extra do zoo para sempre, por cada planeta completo, e um prémio em Créditos na hora.
Config.Colecao = {
	IncomeBonus = 0.15, -- por planeta completo (0,15 = +15 %)
	Credits = { 25000, 150000, 600000 }, -- prémio ao completar: [1] Lua, [2] Savana, [3] Glacius
}

return Config
