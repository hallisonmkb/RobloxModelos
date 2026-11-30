--!strict
-- Zoo: cada jogador recebe um terreno na praça dos zoos. As criaturas reveladas no laboratório
-- ficam prontas lá; o jogador leva-as nos braços até à entrada do seu zoo ("Soltar no zoo") e
-- elas passam a andar soltas pelo terreno. Rendem Créditos por segundo, também com o jogador
-- fora (até 8 h). Cada criatura pode ser alimentada com Comida Intergaláctica (cresce até 3×
-- e rende mais) ou vendida.
-- Dados: data.ZooSlots = { ["1"] = criatura, ... } (chaves em texto para o DataStore);
-- criatura.Scale = tamanho (1 a Config.Comida.MaxScale).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))
local Animals = require(script.Parent:WaitForChild("Animals"))
local Carry = require(script.Parent:WaitForChild("Carry"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local CurrencyService = require(Services:WaitForChild("CurrencyService")) :: any
local DataService = require(Services:WaitForChild("DataService")) :: any

local Zoo = {}

local plotOf: { [Player]: number } = {}
local plotOwner: { [number]: Player } = {}

local MAX_DISTANCE = 14
local PLOT_REACH = 48 -- distância ao centro do terreno para alimentar/vender (as criaturas andam)
local ROAM = 24 -- metade do lado do quadrado onde as criaturas passeiam
local food = Config.Comida

local function formatNumber(n: number): string
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if formatted:sub(1, 1) == "." then
		formatted = formatted:sub(2)
	end
	return formatted
end
Zoo.formatNumber = formatNumber

local function scaleOf(c: Creatures.Creature): number
	return math.clamp(tonumber(c.Scale) or 1, 1, food.MaxScale)
end

-- Preço em Créditos da próxima refeição desta criatura.
local function foodPrice(c: Creatures.Creature): number
	local base = Creatures.income({
		Species = c.Species,
		Rarity = c.Rarity,
		Variant = c.Variant,
		Planet = c.Planet,
	})
	return math.max(food.MinPrice, math.floor(base * food.PriceSeconds * scaleOf(c)))
end

local function sellPrice(c: Creatures.Creature): number
	return math.floor(Creatures.income(c) * Config.Creatures.SellMultiplier)
end

local function tagText(c: Creatures.Creature): string
	local size = scaleOf(c)
	local sizeText = if size > 1.001 then ` · {string.format("%.1f", size)}×` else ""
	return `{Creatures.describe(c)}{sizeText}\n{Creatures.traitsText(c)}\n+{formatNumber(Creatures.income(c))} CR/s`
end

-- Atualiza o letreiro, o tamanho e os botões de uma criatura já no mapa.
local function refreshModel(model: Model, c: Creatures.Creature)
	model:SetAttribute("Escala", scaleOf(c))
	local root = model.PrimaryPart
	if not root then
		return
	end
	local tag = root:FindFirstChild("Etiqueta")
	local label = tag and tag:FindFirstChildOfClass("TextLabel")
	if label then
		label.Text = tagText(c)
	end
	local feed = root:FindFirstChild("Alimentar", true)
	if feed then
		feed:SetAttribute("Preco", foodPrice(c))
		feed:SetAttribute("Maximo", scaleOf(c) >= food.MaxScale - 0.001)
	end
	local sell = root:FindFirstChild("Vender", true)
	if sell and sell:IsA("ProximityPrompt") then
		sell.ActionText = `Vender ({formatNumber(sellPrice(c))} CR)`
	end
end

-- Põe uma criatura do zoo no terreno. "at" (opcional) = onde começa (ex.: onde o dono a soltou);
-- sem ele, começa num ponto próprio do terreno (sempre o mesmo para a mesma chave).
local function spawnCreature(player: Player, index: number, key: string, c: Creatures.Creature, at: CFrame?)
	Creatures.ensureTraits(c) -- animais de antes ganham sexo e peso (fica guardado)
	local plot = World.get().Plots[index]
	local n = tonumber(key) or 0
	local old = plot.Creatures:FindFirstChild("Criatura_" .. key)
	if old then
		old:Destroy()
	end
	local start = at
	if not start then
		local rng = Random.new(player.UserId + n * 7919)
		local pos = plot.Center + Vector3.new(rng:NextNumber(-ROAM, ROAM), 0.4, rng:NextNumber(-ROAM, ROAM))
		start = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	end
	local model = Creatures.build(c, start :: CFrame)
	model.Name = "Criatura_" .. key
	model:SetAttribute("Livre", true)
	model:SetAttribute("Centro", plot.Center + Vector3.new(0, 0.4, 0))
	model:SetAttribute("Raio", ROAM)
	model:SetAttribute("Chave", key)
	local root = model.PrimaryPart :: BasePart
	local tag = World.label(root, "", 3.5, 170, Creatures.rarityColor(c))
	local tagGui = tag.Parent :: BillboardGui
	tagGui.Name = "Etiqueta"
	tagGui.MaxDistance = 45
	tagGui.Size = UDim2.fromOffset(190, 72) -- três linhas: nome, sexo e peso, renda
	tag.RichText = true -- cores do sexo e do peso
	-- Logo acima do topo do animal (cada espécie tem a sua altura).
	do
		local box, size = model:GetBoundingBox()
		local top = box.Position.Y + size.Y / 2 - root.Position.Y
		tagGui.StudsOffsetWorldSpace = Vector3.new(0, top + 2, 0)
	end
	-- Botões (só aparecem ao dono; o cliente desliga-os nos zoos dos outros).
	-- Botões aos pés do animal, empilhados para baixo (por cima tapavam o animal todo).
	local buttons = Instance.new("Attachment")
	buttons.Name = "PontoBotoes"
	buttons.Parent = root
	do
		local box, size = model:GetBoundingBox()
		buttons.WorldPosition = box.Position - Vector3.new(0, size.Y / 2, 0)
	end
	local feed = World.prompt(buttons, "Alimentar", "Alimentar", food.Label)
	feed.KeyboardKeyCode = Enum.KeyCode.E
	feed.MaxActivationDistance = 80 -- grande no servidor (a criatura passeia só no cliente); curta no ecrã
	feed:SetAttribute("Plot", index)
	local sell = World.prompt(buttons, "Vender", "Vender", Creatures.describe(c), 1)
	sell.KeyboardKeyCode = Enum.KeyCode.R
	sell.GamepadKeyCode = Enum.KeyCode.ButtonY
	sell.MaxActivationDistance = 80
	sell.UIOffset = Vector2.new(0, -60)
	sell:SetAttribute("Plot", index)
	local pet = World.prompt(buttons, "Acariciar", "Acariciar", "Deixe-o feliz", 0.4)
	pet.KeyboardKeyCode = Enum.KeyCode.F
	pet.GamepadKeyCode = Enum.KeyCode.ButtonX
	pet.MaxActivationDistance = 80
	pet.UIOffset = Vector2.new(0, -120)
	pet:SetAttribute("Plot", index)
	pet.Triggered:Connect(function(who)
		local okPet, errPet = pcall(Zoo.pet, who, index, key)
		if not okPet then
			warn(`[Zoo] erro ao acariciar ({who.Name}): {errPet}`)
		end
	end)
	refreshModel(model, c)
	model.Parent = plot.Creatures
	feed.Triggered:Connect(function(who)
		local okFeed, errFeed = pcall(Zoo.feed, who, index, key)
		if not okFeed then
			warn(`[Zoo] erro ao alimentar ({who.Name}): {errFeed}`)
		end
	end)
	sell.Triggered:Connect(function(who)
		local okSell, errSell = pcall(Zoo.sell, who, index, key)
		if not okSell then
			warn(`[Zoo] erro ao vender ({who.Name}): {errSell}`)
		end
	end)
end

-- Acrescenta as criaturas que faltam no terreno (ex.: depois de comprar mais espaço), sem
-- mexer nas que já lá andam.
function Zoo.addMissing(player: Player)
	local index = plotOf[player]
	local data = Stats.data(player)
	if not index or not data then
		return
	end
	local plot = World.get().Plots[index]
	local slots = Stats.slots(data)
	for key, c in data.ZooSlots do
		local n = tonumber(key)
		if n and n <= slots and not plot.Creatures:FindFirstChild("Criatura_" .. key) then
			local ok, err = pcall(spawnCreature, player, index, key, c)
			if not ok then
				warn(`[Zoo] erro ao mostrar criatura de {player.Name}: {err}`)
			end
		end
	end
end

-- Redesenha as criaturas do terreno do jogador (todas soltas a passear).
function Zoo.render(player: Player)
	local index = plotOf[player]
	local data = Stats.data(player)
	if not index or not data then
		return
	end
	local plot = World.get().Plots[index]
	plot.Creatures:ClearAllChildren()
	local slots = Stats.slots(data)
	for key, c in data.ZooSlots do
		local n = tonumber(key)
		if not n or n > slots then
			continue
		end
		local ok, err = pcall(spawnCreature, player, index, key, c)
		if not ok then
			warn(`[Zoo] erro ao mostrar criatura de {player.Name}: {err}`)
		end
	end
	-- Passe VIP: coroa e nome dourado no letreiro do zoo.
	local vip = data.Passes ~= nil and data.Passes.VIP == true
	plot.Sign.Text = if vip then `👑 {player.DisplayName}` else player.DisplayName
	plot.Sign.TextColor3 = if vip then Color3.fromRGB(255, 215, 90) else Color3.fromRGB(150, 255, 230)
	plot.Photo.Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`
	plot.Photo.Visible = true
end

-- O jogador está no seu terreno (perto o bastante para mexer nas suas criaturas)?
local function inOwnPlot(player: Player, plotIndex: number): boolean
	if plotOf[player] ~= plotIndex then
		return false
	end
	local root = Stats.root(player)
	local center = World.get().Plots[plotIndex].Center
	return root ~= nil and (root.Position - center).Magnitude <= PLOT_REACH
end

local lastMeal: { [string]: number } = {}

-- Dá uma refeição à criatura "key": gasta uma refeição comprada (Item_Comida) ou Créditos.
function Zoo.feed(player: Player, plotIndex: number, key: string)
	local data = Stats.data(player)
	if not data or not inOwnPlot(player, plotIndex) then
		return
	end
	local c = data.ZooSlots[key]
	if not c then
		return
	end
	local stamp = `{player.UserId}:{key}`
	local now = os.clock()
	if now - (lastMeal[stamp] or 0) < food.Cooldown then
		return
	end
	if scaleOf(c) >= food.MaxScale - 0.001 then
		Stats.notify(
			player,
			`{Creatures.describe(c)} já está do tamanho máximo!`,
			Color3.fromRGB(255, 220, 120)
		)
		return
	end
	data.Items = data.Items or {}
	local meals = tonumber(data.Items.Comida) or 0
	if meals > 0 then
		data.Items.Comida = meals - 1
	else
		local price = foodPrice(c)
		if not CurrencyService.spend(player, price) then
			Stats.notify(
				player,
				`Faltam Créditos: a refeição custa {formatNumber(price)} CR.`,
				Color3.fromRGB(255, 180, 60)
			)
			return
		end
	end
	lastMeal[stamp] = now
	c.Scale = math.min(food.MaxScale, scaleOf(c) + food.Growth)
	local model = World.get().Plots[plotIndex].Creatures:FindFirstChild("Criatura_" .. key)
	if model and model:IsA("Model") then
		refreshModel(model, c)
		-- Conta a refeição: o cliente mostra corações, brilho e um pulinho (client/FeedFx).
		model:SetAttribute("Refeicoes", (tonumber(model:GetAttribute("Refeicoes")) or 0) + 1)
	end
	Stats.notify(
		player,
		`🍖 {Creatures.describe(c)} cresceu: {string.format("%.1f", scaleOf(c))}× · +{formatNumber(
			Creatures.income(c)
		)} CR/s`,
		Creatures.rarityColor(c)
	)
	Stats.publish(player)
end

-- Acaricia a criatura "key": fica feliz uns segundos (o cliente mostra corações e um pulinho).
local lastPet: { [string]: number } = {}
function Zoo.pet(player: Player, plotIndex: number, key: string)
	local data = Stats.data(player)
	if not data or not inOwnPlot(player, plotIndex) or not data.ZooSlots[key] then
		return
	end
	local stamp = `{player.UserId}:{key}`
	local now = os.clock()
	if now - (lastPet[stamp] or 0) < 1.5 then
		return
	end
	lastPet[stamp] = now
	local model = World.get().Plots[plotIndex].Creatures:FindFirstChild("Criatura_" .. key)
	if model then
		model:SetAttribute("Carinhos", (tonumber(model:GetAttribute("Carinhos")) or 0) + 1)
		model:SetAttribute("FelizAte", workspace:GetServerTimeNow() + 30)
	end
end

-- Vende a criatura "key" do zoo (abre espaço para outra).
function Zoo.sell(player: Player, plotIndex: number, key: string)
	local data = Stats.data(player)
	if not data or not inOwnPlot(player, plotIndex) then
		return
	end
	local c = data.ZooSlots[key]
	if not c then
		return
	end
	local price = sellPrice(c)
	data.ZooSlots[key] = nil
	CurrencyService.add(player, price, true)
	Stats.notify(
		player,
		`Vendeu {Creatures.describe(c)} por {formatNumber(price)} CR.`,
		Color3.fromRGB(255, 220, 120)
	)
	Stats.publish(player)
	-- Só sai a vendida: as outras continuam a passear onde estão.
	local model = World.get().Plots[plotIndex].Creatures:FindFirstChild("Criatura_" .. key)
	if model then
		model:Destroy()
	end
end

-- Revela uma criatura no laboratório: bónus de descoberta e fica pronta para levar.
function Zoo.reveal(player: Player, c: Creatures.Creature)
	local data = Stats.data(player)
	if not data then
		return
	end
	local income = Creatures.income(c)
	CurrencyService.add(player, income * Config.Creatures.DiscoveryBonus, true)
	Stats.notify(
		player,
		`Revelado: {Creatures.describe(c)}! +{formatNumber(income)} CR/s. Pegue-a no laboratório.`,
		Creatures.rarityColor(c)
	)
	if not data.Discovered[c.Species] then
		local before = Stats.completedPlanets(data)
		data.Discovered[c.Species] = true
		-- Completou os animais de um planeta? Prémio em Créditos e renda extra para sempre.
		for planet, done in Stats.completedPlanets(data) do
			if done and not before[planet] then
				local prize = Config.Colecao.Credits[planet] or 0
				CurrencyService.add(player, prize, true)
				local percent = math.floor(Config.Colecao.IncomeBonus * 100)
				Stats.notify(
					player,
					`🏆 Todos os animais de {Config.Planets[planet].Name}! +{formatNumber(prize)} CR e renda +{percent}% para sempre.`,
					Color3.fromRGB(255, 225, 120)
				)
			end
		end
		CurrencyService.add(player, Config.Creatures.NewSpeciesBonus, true)
		Stats.notify(
			player,
			`Animal novo descoberto: {c.Species}! +{Config.Creatures.NewSpeciesBonus} CR`,
			Color3.fromRGB(255, 230, 120)
		)
	end
	table.insert(data.Ready, c)
	Stats.publish(player)
end

-- Solta no zoo a criatura que o jogador traz nos braços (entrada do terreno).
local function onRelease(player: Player, plotIndex: number, gate: BasePart)
	local data = Stats.data(player)
	local root = Stats.root(player)
	if not data or not root then
		return
	end
	-- Ao pé do portão ou em qualquer sítio dentro do lote (com uma folga).
	local center = World.get().Plots[plotIndex].Center
	local half = Config.Zoo.PlotSize / 2 + 4
	local offset = root.Position - center
	local inside = math.abs(offset.X) <= half and math.abs(offset.Z) <= half and math.abs(offset.Y) < 30
	if not inside and (root.Position - gate.Position).Magnitude > MAX_DISTANCE then
		return
	end
	if plotOf[player] ~= plotIndex then
		Stats.notify(player, "Este zoo não é seu.", Color3.fromRGB(255, 180, 60))
		return
	end
	local carrying = data.Carrying
	if not carrying then
		Stats.notify(player, "Traga uma criatura do laboratório nos braços.", Color3.fromRGB(200, 200, 220))
		return
	end
	for n = 1, Stats.slots(data) do
		local key = tostring(n)
		if data.ZooSlots[key] == nil then
			data.ZooSlots[key] = carrying
			data.Carrying = false
			Carry.setHeld(player, nil)
			Stats.notify(
				player,
				`{Creatures.describe(carrying)} anda solta no seu zoo! +{formatNumber(
					Creatures.income(carrying)
				)} CR/s`,
				Creatures.rarityColor(carrying)
			)
			Stats.publish(player)
			-- Aparece aos pés do dono (à frente dele, dentro do terreno), virada para onde ele olha.
			-- Só esta criatura é acrescentada: as outras continuam a passear onde estão.
			local front = root.CFrame * CFrame.new(0, 0, -3)
			local local3 = front.Position - center
			local pos = center
				+ Vector3.new(math.clamp(local3.X, -ROAM, ROAM), 0.4, math.clamp(local3.Z, -ROAM, ROAM))
			local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			local start = if look.Magnitude > 0.01 then CFrame.lookAt(pos, pos + look) else CFrame.new(pos)
			local ok, err = pcall(spawnCreature, player, plotIndex, key, carrying, start)
			if not ok then
				warn(`[Zoo] erro ao soltar a criatura de {player.Name}: {err}`)
				Zoo.render(player)
			end
			return
		end
	end
	Stats.notify(
		player,
		"Zoo cheio: melhore o Espaço do Zoo na estação ou venda uma criatura (tecla R ao pé dela).",
		Color3.fromRGB(255, 180, 60)
	)
end

local function assignPlot(player: Player)
	for i = 1, #World.get().Plots do
		if not plotOwner[i] then
			plotOwner[i] = player
			plotOf[player] = i
			player:SetAttribute("Plot", i)
			return
		end
	end
	warn(`[Zoo] sem terreno livre para {player.Name}; reduza o número máximo de jogadores do servidor`)
end

local function releasePlot(player: Player)
	local index = plotOf[player]
	if not index then
		return
	end
	local plot = World.get().Plots[index]
	plot.Creatures:ClearAllChildren()
	plot.Sign.Text = "Terreno disponível"
	plot.Photo.Image = ""
	plot.Photo.Visible = false
	plotOwner[index] = nil
	plotOf[player] = nil
	for stamp in lastMeal do
		if stamp:sub(1, #tostring(player.UserId) + 1) == `{player.UserId}:` then
			lastMeal[stamp] = nil
		end
	end
end

-- Saves antigos: o zoo em lista (data.Zoo) e o "Recinto Livre" (chaves 101, 102, ...), que já
-- não existe. As criaturas do recinto passam para os lugares normais (as que não couberem são
-- vendidas) e quem comprou o recinto recebe o dinheiro de volta.
local function migrate(player: Player, data: { [string]: any })
	if type(data.Zoo) == "table" and #data.Zoo > 0 then
		for i, c in data.Zoo do
			if data.ZooSlots[tostring(i)] == nil then
				data.ZooSlots[tostring(i)] = c
			end
		end
		data.Zoo = {}
	end
	if data.Carrying == nil then
		data.Carrying = false
	end

	local extras = {}
	for key, c in data.ZooSlots do
		if (tonumber(key) or 0) > 100 then
			table.insert(extras, c)
			data.ZooSlots[key] = nil
		end
	end
	local refund = 0
	local level = math.floor(tonumber(data.Upgrades and data.Upgrades.Recinto) or 1)
	for i = 2, math.min(level, #Config.Zoo.OldRecintoPrices) do
		refund += Config.Zoo.OldRecintoPrices[i]
	end
	if data.Upgrades then
		data.Upgrades.Recinto = nil
	end
	local sold = 0
	for _, c in extras do
		local placed = false
		for n = 1, Stats.slots(data) do
			if data.ZooSlots[tostring(n)] == nil then
				data.ZooSlots[tostring(n)] = c
				placed = true
				break
			end
		end
		if not placed then
			sold += sellPrice(c)
		end
	end
	if refund + sold > 0 then
		CurrencyService.add(player, refund + sold, true)
		task.delay(4, function()
			if player.Parent == Players then
				Stats.notify(
					player,
					`O zoo agora é todo livre! Devolvemos {formatNumber(refund + sold)} CR do antigo Recinto Livre.`,
					Color3.fromRGB(255, 230, 120)
				)
			end
		end)
	end
end

-- Modelos do catálogo: uma criatura de cada espécie numa pasta do ReplicatedStorage, para o
-- cliente mostrar no painel "Catálogo" (client/Catalog.luau). Ficam fora do mapa.
local function buildCatalog()
	local folder = Instance.new("Folder")
	folder.Name = "CatalogoCriaturas"
	-- Lista: os animais da pasta Animals.
	local list: { { name: string, planet: number, rarity: number, order: number, event: boolean } } = {}
	for _, entry in Animals.list() do
		table.insert(list, {
			name = entry.Name,
			planet = entry.Planet,
			rarity = entry.Rarity,
			order = entry.Order,
			event = entry.Event,
		})
	end
	for _, item in list do
		local ok, err = pcall(function()
			local model = Creatures.build(
				{ Species = item.name, Rarity = item.rarity, Variant = 1, Planet = math.max(item.planet, 1) },
				CFrame.new()
			)
			CollectionService:RemoveTag(model, "CriaturaAnimada")
			model.Name = item.name
			model:SetAttribute("Planeta", item.planet) -- 0 = só nos eventos
			model:SetAttribute("Ordem", item.order)
			model:SetAttribute("Raridade", item.rarity)
			model:SetAttribute("Evento", item.event)
			model.Parent = folder
		end)
		if not ok then
			warn(`[Zoo] erro no catálogo ({item.name}): {err}`)
		end
	end
	folder.Parent = ReplicatedStorage
end

function Zoo.start()
	local refs = World.get()
	buildCatalog()
	for plotIndex, plot in refs.Plots do
		plot.Release.Triggered:Connect(function(player)
			local ok, err = pcall(onRelease, player, plotIndex, plot.Release.Parent :: BasePart)
			if not ok then
				warn(`[Zoo] erro ao soltar ({player.Name}): {err}`)
			end
		end)
		plot.ReleaseAnywhere.Triggered:Connect(function(player)
			local ok, err = pcall(onRelease, player, plotIndex, plot.Release.Parent :: BasePart)
			if not ok then
				warn(`[Zoo] erro ao soltar ({player.Name}): {err}`)
			end
		end)
	end

	Stats.onLoaded(function(player, data)
		migrate(player, data)
		assignPlot(player)
		Zoo.render(player)
		if data.Carrying then
			task.delay(1, function()
				if player.Parent == Players then
					Carry.setHeld(player, data.Carrying)
				end
			end)
		end

		-- Renda enquanto o jogador esteve fora.
		local now = os.time()
		if data.ZooLastSeen > 0 then
			local seconds = math.clamp(now - data.ZooLastSeen, 0, Config.Currency.MaxOfflineSeconds)
			local rate = (Config.Currency :: any).OfflineRate or 1
			local amount = math.floor(Stats.zooIncome(data) * seconds * rate)
			if amount > 0 then
				CurrencyService.add(player, amount, true)
				-- Diz quanto tempo contou e qual é o limite, para se perceber de onde vem o valor.
				local minutes = math.floor(seconds / 60)
				local away = if minutes >= 60
					then `{math.floor(minutes / 60)} h {minutes % 60} min`
					else `{math.max(minutes, 1)} min`
				local percent = math.floor(rate * 100)
				local capHours = Config.Currency.MaxOfflineSeconds / 3600
				task.delay(3, function()
					if player.Parent == Players then
						Stats.notify(
							player,
							`💤 Seu zoo rendeu {formatNumber(amount)} CR em {away} fora ({percent}% da renda, até {capHours} h).`,
							Color3.fromRGB(255, 230, 120)
						)
					end
				end)
			end
		end
		data.ZooLastSeen = now
		Stats.publish(player)
	end)

	DataService.onBeforeRelease(function(_player, data)
		data.ZooLastSeen = os.time()
	end)

	Players.PlayerRemoving:Connect(releasePlot)

	-- Renda por segundo.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = Stats.data(player)
				if data then
					local income = Stats.zooIncome(data)
					if income > 0 then
						CurrencyService.add(player, income)
					end
					data.ZooLastSeen = os.time()
				end
			end
		end
	end)
end

return Zoo
