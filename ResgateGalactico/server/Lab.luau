--!strict
-- Lab: no laboratório da estação, a carga é descontaminada (as criaturas sujas voam das costas
-- do jogador para o tanque). Quando o tempo acaba, a criatura é revelada (espécie, raridade,
-- variante) e fica pronta no laboratório. O jogador pega nela ("Pegar criatura") e leva-a nos
-- braços até ao seu zoo, onde anda solta. O tempo conta mesmo com o jogador fora.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Zoo = require(script.Parent:WaitForChild("Zoo"))
local Carry = require(script.Parent:WaitForChild("Carry"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))
local ServerScriptService = game:GetService("ServerScriptService")
local CurrencyService = require(
	ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("CurrencyService")
) :: any

local MAX_DISTANCE = 18

local Lab = {}

local function nearLab(player: Player): boolean
	local root = Stats.root(player)
	local labPart = World.get().LabPrompt.Parent :: BasePart
	return root ~= nil and (root.Position - labPart.Position).Magnitude <= MAX_DISTANCE
end

local function onDeposit(player: Player)
	local data = Stats.data(player)
	if not data or not nearLab(player) then
		return
	end
	if #data.Cargo == 0 then
		Stats.notify(
			player,
			"Sem criaturas na carga. Vá cavar na Lua Poeira (portal roxo ou pela rota).",
			Color3.fromRGB(200, 200, 220)
		)
		return
	end
	local readyAt = os.time() + Stats.labTime(data)
	local count = #data.Cargo
	local before = Stats.danger(data)
	local levelBefore = Stats.playerLevel(data)
	-- Experiência: cada criatura entregue dá XP, mais quanto mais rara.
	local gained = 0
	for _, c in data.Cargo do
		gained += Config.Nivel.XpPerDelivery * math.max(tonumber(c.Rarity) or 1, 1)
	end
	data.XP = Stats.xp(data) + gained
	data.Deliveries = (tonumber(data.Deliveries) or 0) + count
	local levelAfter = Stats.playerLevel(data)
	if levelAfter > levelBefore then
		Stats.notify(
			player,
			`⭐ Nível {levelAfter}! Há melhorias novas para comprar.`,
			Color3.fromRGB(255, 225, 120)
		)
	end
	local after, tier = Stats.danger(data)
	if after > before then
		local extra = if tier.Specials and not Config.Difficulty[before].Specials
			then " Os caçadores agora usam poderes especiais!"
			elseif tier.Disc and not Config.Difficulty[before].Disc then " O disco voador também vai caçar!"
			else " Os caçadores estão mais rápidos!"
		task.delay(1.5, function()
			Stats.notify(player, `Caçadores nas rotas: nível {after} ({tier.Name}).{extra}`, tier.Color)
		end)
	end
	for _, c in data.Cargo do
		table.insert(data.Lab, { Creature = c, ReadyAt = readyAt, StartAt = os.time() })
	end
	data.Cargo = {}
	local tank = World.get().CollectPrompt.Parent :: BasePart
	Carry.deposit(player, tank.Position, count)
	Stats.publish(player)
	Stats.notify(
		player,
		`{count} criatura(s) a descontaminar: prontas em {Stats.labTime(data)} s.`,
		Color3.fromRGB(120, 255, 210)
	)
end

-- Vende já no laboratório a próxima criatura pronta (sem a levar ao zoo).
local function onSellReady(player: Player)
	local data = Stats.data(player)
	if not data or not nearLab(player) then
		return
	end
	if #data.Ready == 0 then
		Stats.notify(player, "Nenhuma criatura pronta para vender.", Color3.fromRGB(200, 200, 220))
		return
	end
	local creature = table.remove(data.Ready, 1)
	local price = math.floor(Creatures.income(creature) * Config.Creatures.SellMultiplier)
	CurrencyService.add(player, price, true)
	Stats.publish(player)
	Stats.notify(
		player,
		`Vendeu {Creatures.describe(creature)} por {Zoo.formatNumber(price)} CR.`,
		Color3.fromRGB(255, 220, 120)
	)
end

local function onCollect(player: Player)
	local data = Stats.data(player)
	if not data or not nearLab(player) then
		return
	end
	if data.Carrying then
		Stats.notify(
			player,
			"Já tem uma criatura nos braços: leve-a primeiro ao seu zoo.",
			Color3.fromRGB(255, 180, 60)
		)
		return
	end
	if #data.Ready == 0 then
		Stats.notify(
			player,
			"Nenhuma criatura pronta. Espere o laboratório terminar.",
			Color3.fromRGB(200, 200, 220)
		)
		return
	end
	local creature = table.remove(data.Ready, 1)
	data.Carrying = creature
	Carry.setHeld(player, creature)
	Stats.publish(player)
	Stats.notify(
		player,
		"Leve a criatura ao seu zoo (atrás da estação) e carregue E em qualquer sítio do lote para a soltar.",
		Color3.fromRGB(150, 230, 255)
	)
end

-- Revela as criaturas prontas e atualiza o tempo restante mostrado na interface.
local function tick(player: Player)
	local data = Stats.data(player)
	if not data then
		return
	end
	local now = os.time()
	local i = 1
	local changed = false
	while i <= #data.Lab do
		local entry = data.Lab[i]
		if now >= entry.ReadyAt then
			table.remove(data.Lab, i)
			changed = true
			Zoo.reveal(player, entry.Creature)
		else
			i += 1
		end
	end
	local nextReady = math.huge
	for _, entry in data.Lab do
		nextReady = math.min(nextReady, entry.ReadyAt)
	end
	player:SetAttribute("LabRemaining", if nextReady == math.huge then 0 else nextReady - now)
	if changed then
		Stats.publish(player)
	end
end

-- Tanque: mostra o que cada jogador tem no laboratório, a flutuar dentro do vidro.
-- Bolas de terra = a descontaminar; criatura pequena = pronta para pegar.
local tankFolder: Folder? = nil
local shownKey: { [Player]: string } = {}
local MAX_IN_TANK = 6

local function tankShape(): (Vector3, number, number)
	local tank = World.get().CollectPrompt.Parent :: BasePart
	-- O tanque é um cilindro deitado no eixo X e rodado para ficar de pé: X = altura, Y/Z = diâmetro.
	return tank.Position, tank.Size.Y / 2, tank.Size.X
end

local function renderTank(player: Player)
	local data = Stats.data(player)
	local parts: { string } = {}
	if data then
		table.insert(parts, tostring(#data.Lab))
		for _, c in data.Ready do
			table.insert(parts, `{c.Species}/{c.Rarity}/{c.Variant}`)
		end
	end
	local key = table.concat(parts, ",")
	if shownKey[player] == key then
		return
	end
	shownKey[player] = key

	local root = tankFolder :: Folder
	local old = root:FindFirstChild(tostring(player.UserId))
	if old then
		old:Destroy()
	end
	if not data then
		return
	end
	local mine = Instance.new("Folder")
	mine.Name = tostring(player.UserId)
	mine.Parent = root

	local center, radius, height = tankShape()
	local seed = (player.UserId % 97) * 0.37
	local index = 0
	local function spot(): Vector3
		index += 1
		local a = seed + index * 2.4
		local r = radius * 0.45
		local y = -height * 0.3 + ((index * 1.7 + seed) % (height * 0.55))
		return center + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
	end
	local function float(model: Model)
		model:SetAttribute("Float", true)
		CollectionService:AddTag(model, "CriaturaAnimada")
		model.Parent = mine
	end

	for n = 1, math.min(#data.Lab, MAX_IN_TANK) do
		local entry = data.Lab[n]
		local model = Instance.new("Model")
		model.Name = "CriaturaSuja"
		local at = CFrame.new(spot())
		local blob = World.part(
			model,
			"Terra",
			Vector3.one * 0.9,
			at,
			Color3.fromRGB(110, 85, 60),
			Enum.Material.Ground,
			Enum.PartType.Ball
		)
		blob.CanCollide = false
		model.PrimaryPart = blob
		-- Casulo de energia à volta da terra: o cliente faz pulsar o brilho e mostra a percentagem.
		local glow = Instance.new("Part")
		glow.Name = "Casulo"
		glow.Shape = Enum.PartType.Ball
		glow.Size = Vector3.one * 1.5
		glow.CFrame = at
		glow.Material = Enum.Material.Neon
		glow.Color = Color3.fromRGB(90, 255, 200)
		glow.Transparency = 0.7
		glow.CastShadow = false
		glow.CanCollide = false
		glow.CanQuery = false
		glow.CanTouch = false
		glow.Massless = true
		glow.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = blob
		weld.Part1 = glow
		weld.Parent = glow
		local light = Instance.new("PointLight")
		light.Name = "Luz"
		light.Color = glow.Color
		light.Range = 6
		light.Brightness = 1
		light.Parent = blob
		local board = Instance.new("BillboardGui")
		board.Name = "Progresso"
		board.Size = UDim2.fromOffset(70, 22)
		board.StudsOffset = Vector3.new(0, 1.3, 0)
		board.MaxDistance = 40
		board.AlwaysOnTop = true
		local back = Instance.new("Frame")
		back.Name = "Fundo"
		back.Size = UDim2.fromScale(1, 0.35)
		back.Position = UDim2.fromScale(0, 0.65)
		back.BackgroundColor3 = Color3.fromRGB(20, 30, 35)
		back.BackgroundTransparency = 0.3
		back.BorderSizePixel = 0
		back.Parent = board
		local fill = Instance.new("Frame")
		fill.Name = "Barra"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = glow.Color
		fill.BorderSizePixel = 0
		fill.Parent = back
		local label = Instance.new("TextLabel")
		label.Name = "Texto"
		label.Size = UDim2.fromScale(1, 0.6)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(200, 255, 235)
		label.TextStrokeTransparency = 0.4
		label.Text = ""
		label.Parent = board
		board.Parent = blob
		local readyAt = tonumber(entry.ReadyAt) or os.time()
		model:SetAttribute("ReadyAt", readyAt)
		model:SetAttribute("StartAt", tonumber(entry.StartAt) or (readyAt - Stats.labTime(data)))
		model:SetAttribute("Shape", "Terra")
		model:SetAttribute("Seed", index * 3.1)
		float(model)
	end
	for i, c in data.Ready do
		if #data.Lab + i > MAX_IN_TANK then
			break
		end
		local model = Creatures.build(c, CFrame.new())
		model:ScaleTo(model:GetScale() * 0.42)
		model:PivotTo(CFrame.new(spot()))
		float(model)
	end
end

local function guard(name: string, fn: (Player) -> ())
	return function(player: Player)
		local ok, err = pcall(fn, player)
		if not ok then
			warn(`[Lab] erro em {name} ({player.Name}): {err}`)
		end
	end
end

function Lab.start()
	local refs = World.get()
	refs.LabPrompt.Triggered:Connect(guard("descontaminar", function(player)
		onDeposit(player)
		renderTank(player)
	end))
	refs.CollectPrompt.Triggered:Connect(guard("recolher", function(player)
		onCollect(player)
		renderTank(player)
	end))
	-- Vender a criatura pronta logo no tanque (tecla R, segurar).
	local tank = refs.CollectPrompt.Parent :: BasePart
	local sellPrompt = World.prompt(tank, "VenderPronta", "Vender", "Laboratório", 1)
	sellPrompt.KeyboardKeyCode = Enum.KeyCode.R
	sellPrompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	sellPrompt.UIOffset = Vector2.new(0, 120)
	sellPrompt.Triggered:Connect(guard("vender", function(player)
		onSellReady(player)
		renderTank(player)
	end))

	local folder = Instance.new("Folder")
	folder.Name = "TanqueDoLaboratorio"
	folder.Parent = refs.Folder
	tankFolder = folder

	-- Bolhas a subir no tanque.
	local center, radius, height = tankShape()
	local bottom = Instance.new("Part")
	bottom.Name = "Bolhas"
	bottom.Anchored = true
	bottom.CanCollide = false
	bottom.CanQuery = false
	bottom.Transparency = 1
	bottom.Size = Vector3.new(radius * 1.4, 0.2, radius * 1.4)
	bottom.Position = center - Vector3.new(0, height / 2 - 0.3, 0)
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Color = ColorSequence.new(Color3.fromRGB(200, 255, 240))
	bubbles.LightEmission = 0.6
	bubbles.Size = NumberSequence.new(0.25)
	bubbles.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Lifetime = NumberRange.new(2, 3)
	bubbles.Rate = 8
	bubbles.Speed = NumberRange.new(2, 3)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = bottom
	bottom.Parent = folder
	-- Zumbido das máquinas e bolhas no tanque, sempre a tocar (ouvem-se ao chegar perto).
	for _, key in { "LabHum", "LabBubbles" } do
		local sound = Carry.sound(bottom, key, true)
		if sound then
			sound.RollOffMaxDistance = 45
		end
	end

	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				guard("revelar", tick)(player)
				guard("tanque", renderTank)(player)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		shownKey[player] = nil
		local old = folder:FindFirstChild(tostring(player.UserId))
		if old then
			old:Destroy()
		end
	end)
end

return Lab
