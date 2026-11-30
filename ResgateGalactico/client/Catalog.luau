--!strict
-- Catalog: painel "Catálogo" (botão no canto inferior, ao lado da Loja) com todas as espécies.
-- As que este jogador ainda não descobriu aparecem em silhueta escura com "???"; as descobertas
-- aparecem com as cores verdadeiras, o nome e o planeta. Cada espécie tem um botão de compra com
-- Robux (Config.Catalogo.Products); o servidor entrega a criatura no laboratório.
-- Os modelos vêm do servidor (ReplicatedStorage.CatalogoCriaturas); a lista de descobertas vem
-- do atributo do jogador "Descobertas" (nomes separados por "|").

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))

local Catalog = {}

local player = Players.LocalPlayer
local SHADOW = Color3.fromRGB(18, 18, 24)

type Card = {
	species: string,
	model: Model,
	name: TextLabel,
	planet: TextLabel,
	frame: Frame,
	group: number, -- separador: 1.. = planeta, 0 = lendários (só em eventos)
	original: { [BasePart]: { color: Color3, material: Enum.Material, reflectance: number, texture: string } },
	looks: { [Instance]: Instance }, -- SurfaceAppearance guardadas (tiradas na silhueta)
}

local panel: Frame? = nil
local header: TextLabel? = nil
local cards: { Card } = {}
local tabs: { [number]: TextButton } = {}
local selected = 1 -- separador aberto (planeta; 0 = lendários)

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function discoveredSet(): { [string]: boolean }
	local set = {}
	local raw = player:GetAttribute("Descobertas")
	if type(raw) == "string" then
		for name in string.gmatch(raw, "[^|]+") do
			set[name] = true
		end
	end
	return set
end

local function paint(card: Card, known: boolean)
	for _, d in card.model:GetDescendants() do
		if d:IsA("BasePart") then
			local saved = card.original[d]
			if not saved then
				saved = {
					color = d.Color,
					material = d.Material,
					reflectance = d.Reflectance,
					texture = if d:IsA("MeshPart") then d.TextureID else "",
				}
				card.original[d] = saved
			end
			d.Color = if known then saved.color else SHADOW
			d.Material = if known then saved.material else Enum.Material.SmoothPlastic
			d.Reflectance = if known then saved.reflectance else 0
			-- Animais com textura: a silhueta escura precisa de tirar a imagem (e repô-la depois).
			if d:IsA("MeshPart") and saved.texture ~= "" then
				d.TextureID = if known then saved.texture else ""
			end
			local look = card.looks[d] or d:FindFirstChildOfClass("SurfaceAppearance")
			if look then
				card.looks[d] = look
				look.Parent = if known then d else nil
			end
		end
	end
end

local function refresh()
	local known = discoveredSet()
	local count = 0
	local found: { [number]: number } = {}
	local total: { [number]: number } = {}
	for _, card in cards do
		local isKnown = known[card.species] == true
		total[card.group] = (total[card.group] or 0) + 1
		if isKnown then
			count += 1
			found[card.group] = (found[card.group] or 0) + 1
		end
		card.frame.Visible = card.group == selected
		paint(card, isKnown)
		card.name.Text = if isKnown then card.species else "???"
		local planetIndex = tonumber(card.model:GetAttribute("Planeta")) or 1
		local planet = Config.Planets[planetIndex]
		local rarity = Config.Rarities[tonumber(card.model:GetAttribute("Raridade")) or 0]
		local where = if planetIndex == 0 then "⭐ Só em eventos" elseif planet then planet.Name else ""
		card.planet.Text = if rarity then `{rarity.Name} · {where}` else where
		card.planet.TextColor3 = if rarity then rarity.Color else Color3.fromRGB(160, 200, 240)
	end
	local h = header
	if h then
		h.Text = `📖 Catálogo de Animais · {count}/{#cards} descobertos`
	end
	-- Separadores: nome do planeta e quantos já se descobriram lá (os lendários sem total).
	for group, tab in tabs do
		local planet = Config.Planets[group]
		tab.Text = if planet
			then `{if (found[group] or 0) >= (total[group] or 1) then "🏆 " else ""}{planet.Name} {found[group] or 0}/{total[group] or 0}`
			else `⭐ Lendários {found[group] or 0}`
		tab.BackgroundColor3 = if group == selected
			then Color3.fromRGB(60, 130, 200)
			else Color3.fromRGB(40, 48, 70)
	end
end

-- Cartão de uma espécie: vista 3D a rodar, nome, planeta e botão de compra.
local function buildCard(list: ScrollingFrame, source: Model): Card
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
	frame.LayoutOrder = tonumber(source:GetAttribute("Ordem")) or 0
	corner(frame, 10)
	frame.Parent = list

	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.new(1, -12, 0, 120)
	view.Position = UDim2.fromOffset(6, 6)
	view.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	view.Ambient = Color3.fromRGB(170, 170, 190)
	view.LightColor = Color3.fromRGB(255, 255, 255)
	view.LightDirection = Vector3.new(-1, -2, -1)
	corner(view, 8)
	view.Parent = frame
	local model = source:Clone()
	model:PivotTo(CFrame.new())
	model.Parent = view
	local camera = Instance.new("Camera")
	local cf, size = model:GetBoundingBox()
	local radius = size.Magnitude / 2
	local target = cf.Position
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(target + Vector3.new(radius * 1.6, radius * 1.0, -radius * 2.2), target)
	camera.Parent = view
	view.CurrentCamera = camera

	local function text(y: number, h: number, font: Enum.Font, color: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(0, 6, 0, y)
		t.Size = UDim2.new(1, -12, 0, h)
		t.Font = font
		t.TextScaled = true
		t.TextColor3 = color
		t.Parent = frame
		return t
	end
	local name = text(130, 22, Enum.Font.GothamBold, Color3.new(1, 1, 1))
	local planetLabel = text(152, 16, Enum.Font.Gotham, Color3.fromRGB(160, 200, 240))

	local buy = Instance.new("TextButton")
	buy.Position = UDim2.new(0, 8, 0, 174)
	buy.Size = UDim2.new(1, -16, 0, 30)
	buy.Font = Enum.Font.GothamBold
	buy.TextScaled = true
	buy.TextColor3 = Color3.new(1, 1, 1)
	corner(buy, 8)
	buy.Parent = frame
	local productId = (Config.Catalogo.Products :: any)[source.Name] or 0
	local rarity = Config.Rarities[tonumber(source:GetAttribute("Raridade")) or Config.Catalogo.Rarity]
	if productId == 0 then
		buy.Text = "Em breve"
		buy.BackgroundColor3 = Color3.fromRGB(70, 75, 90)
		buy.AutoButtonColor = false
	else
		buy.Text = `Comprar {rarity and rarity.Name or ""}`
		buy.BackgroundColor3 = Color3.fromRGB(0, 150, 90)
		task.spawn(function()
			local ok, info =
				pcall(MarketplaceService.GetProductInfo, MarketplaceService, productId, Enum.InfoType.Product)
			if ok and info and info.PriceInRobux then
				buy.Text = `R$ {info.PriceInRobux} · {rarity and rarity.Name or ""}`
			end
		end)
		buy.Activated:Connect(function()
			MarketplaceService:PromptProductPurchase(player, productId)
		end)
	end

	local group = tonumber(source:GetAttribute("Planeta")) or 1
	return {
		species = source.Name,
		model = model,
		frame = frame,
		group = if Config.Planets[group] then group else 0,
		name = name,
		planet = planetLabel,
		original = {},
		looks = {},
	}
end

local function build(gui: ScreenGui)
	local p = Instance.new("Frame")
	p.Name = "Catalogo"
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.47)
	p.Size = UDim2.new(0.8, 0, 0.72, 0)
	p.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	p.BackgroundTransparency = 0.05
	p.Visible = false
	corner(p, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(820, 560)
	limit.Parent = p
	p.Parent = gui

	local h = Instance.new("TextLabel")
	h.BackgroundTransparency = 1
	h.Position = UDim2.fromOffset(14, 8)
	h.Size = UDim2.new(1, -70, 0, 32)
	h.Font = Enum.Font.GothamBlack
	h.TextScaled = true
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.TextColor3 = Color3.fromRGB(255, 220, 120)
	h.Parent = p
	header = h

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 8)
	close.Size = UDim2.fromOffset(36, 32)
	close.Text = "X"
	close.Font = Enum.Font.GothamBlack
	close.TextScaled = true
	close.TextColor3 = Color3.new(1, 1, 1)
	close.BackgroundColor3 = Color3.fromRGB(170, 60, 60)
	corner(close, 8)
	close.Parent = p
	close.Activated:Connect(function()
		p.Visible = false
	end)

	local hint = Instance.new("TextLabel")
	hint.BackgroundTransparency = 1
	hint.Position = UDim2.fromOffset(14, 40)
	hint.Size = UDim2.new(1, -28, 0, 18)
	hint.Font = Enum.Font.Gotham
	hint.TextScaled = true
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.TextColor3 = Color3.fromRGB(180, 190, 210)
	hint.Text =
		`Descubra todos os animais de um planeta: renda +{math.floor(Config.Colecao.IncomeBonus * 100)}% para sempre e um prémio em Créditos.`
	hint.Parent = p

	-- Separadores por planeta (e um para os lendários dos eventos).
	local tabRow = Instance.new("Frame")
	tabRow.BackgroundTransparency = 1
	tabRow.Position = UDim2.fromOffset(10, 62)
	tabRow.Size = UDim2.new(1, -20, 0, 32)
	tabRow.Parent = p
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabRow
	local groups = {}
	for i in Config.Planets do
		table.insert(groups, i)
	end
	table.insert(groups, 0)
	for order, group in groups do
		local tab = Instance.new("TextButton")
		tab.LayoutOrder = order
		tab.Size = UDim2.new(1 / #groups, -5, 1, 0)
		tab.Font = Enum.Font.GothamBold
		tab.TextScaled = true
		tab.TextColor3 = Color3.new(1, 1, 1)
		tab.BackgroundColor3 = Color3.fromRGB(40, 48, 70)
		corner(tab, 8)
		tab.Parent = tabRow
		tabs[group] = tab
		tab.Activated:Connect(function()
			selected = group
			refresh()
		end)
	end

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(10, 100)
	list.Size = UDim2.new(1, -20, 1, -110)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = p
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(170, 212)
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.Parent = list
	panel = p

	-- Os modelos vêm do servidor: espera pela pasta e monta os cartões.
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("CatalogoCriaturas", 60)
		if not folder then
			warn("[Catalog] a pasta CatalogoCriaturas não chegou")
			return
		end
		task.wait(1) -- deixa chegar os modelos todos
		for _, source in folder:GetChildren() do
			if source:IsA("Model") then
				local ok, err = pcall(function()
					table.insert(cards, buildCard(list, source))
				end)
				if not ok then
					warn(`[Catalog] erro no cartão {source.Name}: {err}`)
				end
			end
		end
		refresh()
	end)
end

function Catalog.toggle()
	local p = panel
	if p then
		p.Visible = not p.Visible
		if p.Visible then
			refresh()
		end
	end
end

function Catalog.start(gui: ScreenGui)
	build(gui)
	player:GetAttributeChangedSignal("Descobertas"):Connect(refresh)
	-- Os modelos no catálogo rodam devagar enquanto está aberto.
	RunService.RenderStepped:Connect(function()
		local p = panel
		if not p or not p.Visible then
			return
		end
		-- Com muitos animais, só rodam os que se veem no painel (poupa o computador).
		local spin = CFrame.Angles(0, os.clock() * 0.6, 0)
		for _, card in cards do
			local view = card.model.Parent
			local frame = view and view.Parent
			local list = frame and frame.Parent
			if frame and list and frame:IsA("GuiObject") and list:IsA("GuiObject") then
				local top = frame.AbsolutePosition.Y
				if
					top + frame.AbsoluteSize.Y < list.AbsolutePosition.Y
					or top > list.AbsolutePosition.Y + list.AbsoluteSize.Y
				then
					continue
				end
			end
			card.model:PivotTo(spin)
		end
	end)
end

return Catalog
