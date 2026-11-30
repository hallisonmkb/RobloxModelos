--!strict
-- ShopUI: botões "Catálogo" e "Loja" no canto do ecrã, painel com os consumíveis (Créditos) e as compras com
-- Robux. Só pede ao servidor; o servidor decide.
-- Compras com Robux só aparecem se o Id estiver preenchido em Config.Monetization.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local ShopUI = {}

local player = Players.LocalPlayer

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function button(parent: Instance, text: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.Text = text
	b.AutoButtonColor = true
	corner(b, 8)
	b.Parent = parent
	return b
end

function ShopUI.start()
	local comprar = Remotes.get("Comprar")

	local gui = Instance.new("ScreenGui")
	gui.Name = "LojaHUD"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Botões no canto inferior direito.
	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(1, 1)
	bar.Position = UDim2.new(1, -16, 1, -16)
	bar.Size = UDim2.fromOffset(340, 50)
	bar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.Padding = UDim.new(0, 8)
	layout.Parent = bar

	local catalog = button(bar, "Catálogo", Color3.fromRGB(90, 110, 200))
	catalog.Size = UDim2.fromOffset(120, 50)
	local open = button(bar, "Loja", Color3.fromRGB(70, 160, 90))
	open.Size = UDim2.fromOffset(110, 50)
	local Catalog = require(script.Parent:WaitForChild("Catalog"))
	Catalog.start(gui)
	catalog.Activated:Connect(Catalog.toggle)

	-- Painel da loja.
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(1, 1)
	panel.Position = UDim2.new(1, -16, 1, -76)
	panel.Size = UDim2.fromOffset(420, 400)
	panel.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	corner(panel, 12)
	panel.Parent = gui
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -16, 1, -16)
	list.Position = UDim2.fromOffset(8, 8)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	-- Ordem das linhas: cada título e cada linha recebe o número seguinte (sem isto os títulos
	-- iam todos parar ao fim da lista).
	local order = 0
	listLayout.Parent = list

	local function title(text: string)
		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, -8, 0, 26)
		t.BackgroundTransparency = 1
		t.TextColor3 = Color3.fromRGB(255, 220, 120)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Text = text
		order += 1
		t.LayoutOrder = order
		t.Parent = list
	end

	local function row(label: string, description: string, buttonText: string, color: Color3): TextButton
		local r = Instance.new("Frame")
		r.Size = UDim2.new(1, -8, 0, 66)
		r.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
		corner(r, 8)
		order += 1
		r.LayoutOrder = order
		r.Parent = list
		local name = Instance.new("TextLabel")
		name.Size = UDim2.new(0.68, -12, 0, 24)
		name.Position = UDim2.fromOffset(8, 5)
		name.BackgroundTransparency = 1
		name.TextColor3 = Color3.new(1, 1, 1)
		name.Font = Enum.Font.GothamBold
		name.TextScaled = true
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Text = label
		name.Parent = r
		local desc = name:Clone()
		desc.Position = UDim2.fromOffset(8, 30)
		desc.Size = UDim2.new(0.68, -12, 0, 32)
		-- Descrição em até duas linhas, com letra legível (antes encolhia até não se ler).
		desc.TextWrapped = true
		desc.TextYAlignment = Enum.TextYAlignment.Top
		local descLimit = Instance.new("UITextSizeConstraint")
		descLimit.MinTextSize = 11
		descLimit.MaxTextSize = 14
		descLimit.Parent = desc
		desc.Font = Enum.Font.Gotham
		desc.TextColor3 = Color3.fromRGB(180, 190, 210)
		desc.Text = description
		desc.Parent = r
		local b = button(r, buttonText, color)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -6, 0.5, 0)
		b.Size = UDim2.new(0.3, 0, 0, 40)
		return b
	end

	-- Nível do jogador: mostra quanto falta e deixa subir já de nível com Robux.
	local levelProduct: any = nil
	for _, p in Config.Monetization.Products do
		if (p :: any).LevelUp then
			levelProduct = p
		end
	end
	if levelProduct then
		title("Nível")
		local levelButton = row("Nível 1", "", "Em breve", Color3.fromRGB(0, 150, 90))
		local levelRow = levelButton.Parent :: Frame
		local labels = {}
		for _, child in levelRow:GetChildren() do
			if child:IsA("TextLabel") then
				table.insert(labels, child)
			end
		end
		local price: string? = nil
		local function refreshLevel()
			local level = tonumber(player:GetAttribute("Nivel")) or 1
			local xp = tonumber(player:GetAttribute("XP")) or 0
			local nextXp = tonumber(player:GetAttribute("XPNext")) or 0
			local top = nextXp <= 0
			if labels[1] then
				labels[1].Text = `⭐ Nível {level}`
			end
			if labels[2] then
				labels[2].Text = if top
					then "Nível máximo!"
					else `Faltam {nextXp - xp} XP · subir abre melhorias novas`
			end
			levelButton.Text = if top
				then "Máximo"
				elseif levelProduct.Id == 0 then "Em breve"
				else price or "Robux"
		end
		if levelProduct.Id ~= 0 then
			task.spawn(function()
				local ok, info = pcall(
					MarketplaceService.GetProductInfo,
					MarketplaceService,
					levelProduct.Id,
					Enum.InfoType.Product
				)
				if ok and info and info.PriceInRobux then
					price = `Subir · R$ {info.PriceInRobux}`
					refreshLevel()
				end
			end)
		end
		for _, name in { "Nivel", "XP", "XPNext" } do
			player:GetAttributeChangedSignal(name):Connect(refreshLevel)
		end
		refreshLevel()
		levelButton.Activated:Connect(function()
			local top = (tonumber(player:GetAttribute("XPNext")) or 0) <= 0
			if levelProduct.Id ~= 0 and not top then
				MarketplaceService:PromptProductPurchase(player, levelProduct.Id)
			end
		end)
	end

	-- Renascer: com as melhorias todas no máximo, recomeça-as em troca de renda permanente.
	title("Renascer")
	local rebirthButton = row("Renascer", "", "", Color3.fromRGB(170, 110, 30))
	local rebirthLabels = {}
	for _, child in (rebirthButton.Parent :: Frame):GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(rebirthLabels, child)
		end
	end
	local confirmUntil = 0
	local function rebirthState(): (number, number, boolean)
		local count = tonumber(player:GetAttribute("Rebirths")) or 0
		local cost = math.floor(Config.Rebirth.BaseCost * Config.Rebirth.CostGrowth ^ count)
		local ready = true
		for _, system in Config.Upgrades.Order do
			local level = tonumber(player:GetAttribute("Lvl_" .. system)) or 1
			if level < #(Config.Upgrades :: any)[system].Levels then
				ready = false
			end
		end
		return count, cost, ready
	end
	local function money(n: number): string
		if n >= 1e6 then
			return string.format("%.1f M", n / 1e6)
		end
		return string.format("%d mil", math.floor(n / 1000))
	end
	local function refreshRebirth()
		local count, cost, ready = rebirthState()
		local bonus = math.floor(Config.Rebirth.IncomeBonus * 100)
		if rebirthLabels[1] then
			rebirthLabels[1].Text = `♻️ Renascer ({count} feito{if count == 1 then "" else "s"})`
		end
		if rebirthLabels[2] then
			rebirthLabels[2].Text = if ready
				then `Melhorias voltam ao nível 1 · renda +{bonus}% para sempre`
				else `Precisa de todas as melhorias no máximo · dá renda +{bonus}%`
		end
		rebirthButton.Text = if not ready
			then "🔒"
			elseif os.clock() < confirmUntil then "Confirmar?"
			else `{money(cost)} CR`
		rebirthButton.BackgroundColor3 = if not ready
			then Color3.fromRGB(70, 75, 90)
			elseif os.clock() < confirmUntil then Color3.fromRGB(200, 70, 60)
			else Color3.fromRGB(170, 110, 30)
	end
	rebirthButton.Activated:Connect(function()
		local _, _, ready = rebirthState()
		if not ready then
			return
		end
		-- Dois toques: o primeiro pede confirmação (é uma decisão grande), o segundo renasce.
		if os.clock() < confirmUntil then
			confirmUntil = 0
			Remotes.get("Renascer"):FireServer()
		else
			confirmUntil = os.clock() + 4
			task.delay(4.1, refreshRebirth)
		end
		refreshRebirth()
	end)
	player:GetAttributeChangedSignal("Rebirths"):Connect(refreshRebirth)
	for _, system in Config.Upgrades.Order do
		player:GetAttributeChangedSignal("Lvl_" .. system):Connect(refreshRebirth)
	end
	refreshRebirth()

	if #Config.Shop.Order > 0 then
		title("Com Créditos")
	end
	for _, key in Config.Shop.Order do
		local item = (Config.Shop :: any)[key]
		local b = row(item.Label, item.Description, `{item.Price} CR`, Color3.fromRGB(60, 140, 80))
		b.Activated:Connect(function()
			comprar:FireServer(key)
		end)
	end

	title("Fatos de astronauta")
	local fato = Remotes.get("Fato")
	for _, key in Config.Suits.Order do
		local suit = (Config.Suits :: any)[key]
		local b = row(suit.Label, suit.Description, "", suit.Color:Lerp(Color3.new(0, 0, 0), 0.25))
		local function state(): string
			local owned = string.find(
				"|" .. tostring(player:GetAttribute("FatosTem") or "") .. "|",
				"|" .. key .. "|",
				1,
				true
			) ~= nil
			if player:GetAttribute("Fato") == key then
				return "vestido"
			end
			return if owned then "tem" else "loja"
		end
		local function refresh()
			local s = state()
			b.Text = if s == "vestido" then "Tirar" elseif s == "tem" then "Vestir" else `{suit.Price} CR`
		end
		refresh()
		player:GetAttributeChangedSignal("FatosTem"):Connect(refresh)
		player:GetAttributeChangedSignal("Fato"):Connect(refresh)
		b.Activated:Connect(function()
			local s = state()
			if s == "vestido" then
				fato:FireServer("vestir", "")
			elseif s == "tem" then
				fato:FireServer("vestir", key)
			else
				fato:FireServer("comprar", key)
			end
		end)
	end

	-- Fato Básico: trocar de cor de graça (passa para a cor seguinte e veste-o).
	local colorButton = row(
		"Cor do Fato Básico",
		"Troca a cor do fato inicial (grátis)",
		"Mudar cor",
		Color3.fromRGB(90, 110, 170)
	)
	colorButton.Activated:Connect(function()
		fato:FireServer("cor", "Basico")
	end)

	local robux = {}
	for _, p in Config.Monetization.Products do
		if p.Id ~= 0 and not (p :: any).LevelUp and not (p :: any).Hidden then
			table.insert(robux, { item = p, pass = false })
		end
	end
	for _, p in Config.Monetization.Passes do
		if p.Id ~= 0 then
			table.insert(robux, { item = p, pass = true })
		end
	end
	if #robux > 0 then
		order = -1000 -- a secção de Robux fica no topo da Loja
		title("Com Robux")
		for _, entry in robux do
			local item = entry.item
			local b = row(item.Label, item.Description, "Robux", Color3.fromRGB(0, 150, 90))
			-- Compras únicas (Pacote de Iniciante): somem depois de compradas e acima do nível MaxLevel.
			if (item :: any).Once then
				local function once()
					local tooHigh = (item :: any).MaxLevel ~= nil
						and (tonumber(player:GetAttribute("Nivel")) or 1) > (item :: any).MaxLevel
					local frame = b.Parent :: Frame
					frame.Visible = player:GetAttribute("Unico_" .. item.Key) ~= true and not tooHigh
				end
				once()
				player:GetAttributeChangedSignal("Unico_" .. item.Key):Connect(once)
				player:GetAttributeChangedSignal("Nivel"):Connect(once)
			end
			-- Preço real vindo do Roblox (pode demorar um pouco).
			task.spawn(function()
				local ok, info = pcall(
					MarketplaceService.GetProductInfo,
					MarketplaceService,
					item.Id,
					if entry.pass then Enum.InfoType.GamePass else Enum.InfoType.Product
				)
				if ok and info and info.PriceInRobux then
					b.Text = `R$ {info.PriceInRobux}`
				end
			end)
			if entry.pass then
				local function owned()
					if player:GetAttribute("Pass_" .. item.Key) == true then
						b.Text = "Ativo"
						b.AutoButtonColor = false
						b.BackgroundColor3 = Color3.fromRGB(80, 80, 90)
					end
				end
				owned()
				player:GetAttributeChangedSignal("Pass_" .. item.Key):Connect(owned)
			end
			b.Activated:Connect(function()
				if entry.pass then
					if player:GetAttribute("Pass_" .. item.Key) ~= true then
						MarketplaceService:PromptGamePassPurchase(player, item.Id)
					end
				else
					MarketplaceService:PromptProductPurchase(player, item.Id)
				end
			end)
		end
	end

	open.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)

	-- Botões rápidos (à esquerda, por baixo do painel): as vendas principais, um botão por item
	-- com o seu ícone (Config.Monetization: Quick e QuickLabel). Abrem logo a compra do Roblox.
	local quickBar = Instance.new("Frame")
	quickBar.Name = "VendasRapidas"
	quickBar.BackgroundTransparency = 1
	quickBar.Position = UDim2.new(0, 16, 0.5, 84)
	quickBar.Size = UDim2.fromOffset(250, 130)
	quickBar.Parent = gui
	local quickScale = Instance.new("UIScale")
	quickScale.Parent = quickBar
	local quickGrid = Instance.new("UIGridLayout")
	quickGrid.CellSize = UDim2.fromOffset(58, 62)
	quickGrid.CellPadding = UDim2.fromOffset(6, 6)
	quickGrid.SortOrder = Enum.SortOrder.LayoutOrder
	quickGrid.Parent = quickBar
	local quickOrder = 0
	local function quick(item: any, pass: boolean)
		if item.Id == 0 or not item.Quick then
			return
		end
		quickOrder += 1
		local b = Instance.new("TextButton")
		b.LayoutOrder = quickOrder
		b.BackgroundColor3 = if pass then Color3.fromRGB(92, 60, 150) else Color3.fromRGB(20, 110, 80)
		b.BackgroundTransparency = 0.1
		b.Text = ""
		b.AutoButtonColor = true
		corner(b, 10)
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(255, 225, 120)
		stroke.Thickness = 1.5
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = b
		local icon = Instance.new("TextLabel")
		icon.BackgroundTransparency = 1
		icon.Size = UDim2.new(1, 0, 0, 40)
		icon.Position = UDim2.fromOffset(0, 2)
		icon.TextScaled = true
		icon.Text = item.Quick
		icon.Parent = b
		local caption = Instance.new("TextLabel")
		caption.BackgroundTransparency = 1
		caption.Size = UDim2.new(1, -4, 0, 16)
		caption.Position = UDim2.new(0, 2, 1, -19)
		caption.Font = Enum.Font.GothamBold
		caption.TextScaled = true
		caption.TextColor3 = Color3.new(1, 1, 1)
		caption.Text = item.QuickLabel or item.Label
		caption.Parent = b
		b.Parent = quickBar
		-- Some quando já não faz sentido: passe já comprado, compra única já feita ou nível alto.
		local function refreshQuick()
			local show = true
			if pass then
				show = player:GetAttribute("Pass_" .. item.Key) ~= true
			elseif item.Once then
				local level = tonumber(player:GetAttribute("Nivel")) or 1
				show = player:GetAttribute("Unico_" .. item.Key) ~= true
					and (item.MaxLevel == nil or level <= item.MaxLevel)
			elseif item.LevelUp then
				show = (tonumber(player:GetAttribute("XPNext")) or 0) > 0
			end
			b.Visible = show
		end
		refreshQuick()
		for _, name in { "Pass_" .. item.Key, "Unico_" .. item.Key, "Nivel", "XPNext" } do
			player:GetAttributeChangedSignal(name):Connect(refreshQuick)
		end
		b.Activated:Connect(function()
			if pass then
				MarketplaceService:PromptGamePassPurchase(player, item.Id)
			else
				MarketplaceService:PromptProductPurchase(player, item.Id)
			end
		end)
	end
	for _, p in Config.Monetization.Products do
		quick(p, false)
	end
	for _, p in Config.Monetization.Passes do
		quick(p, true)
	end
	-- Ecrãs baixos (telemóvel deitado): os botões encolhem para caberem por baixo do painel.
	local function fitQuick()
		local camera = workspace.CurrentCamera
		if camera then
			quickScale.Scale = math.clamp(camera.ViewportSize.Y / 720, 0.6, 1)
		end
	end
	fitQuick()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitQuick)
	end

	-- Botão "+" ao lado dos Créditos (topo do ecrã): abre a Loja já na secção de Robux.
	local plus = button(gui, "+", Color3.fromRGB(0, 150, 90))
	plus.Name = "MaisCreditos"
	plus.AnchorPoint = Vector2.new(0, 0)
	plus.Position = UDim2.new(0.5, 136, 0, 26)
	plus.Size = UDim2.fromOffset(38, 38)
	plus.Font = Enum.Font.GothamBlack
	plus.Activated:Connect(function()
		panel.Visible = true
		list.CanvasPosition = Vector2.zero
	end)
end

return ShopUI
