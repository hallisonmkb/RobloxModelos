--!strict
-- Interface do Resgate Galáctico. Só mostra informação: o servidor decide tudo.
-- - Painel com carga, laboratório, zoo e renda.
-- - Avisos (Notify) enviados pelo servidor.
-- - Preços nos terminais de melhoria e tempo de escavação conforme o nível da Broca.
-- - Gravidade baixa enquanto o jogador está no planeta.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local Poses = require(script:WaitForChild("Poses"))

Poses.start()
local CreatureAnim = require(script:WaitForChild("CreatureAnim"))
CreatureAnim.start()
local Sounds = require(script:WaitForChild("Sounds"))
Sounds.start()
local Mounds = require(script:WaitForChild("Mounds"))
Mounds.start()
local Weather = require(script:WaitForChild("Weather"))
Weather.start()
local ShopUI = require(script:WaitForChild("ShopUI"))
ShopUI.start()
local UpgradeBoards = require(script:WaitForChild("UpgradeBoards"))
UpgradeBoards.start()
local Jato = require(script:WaitForChild("Jato"))
Jato.start()
local ZooBarrier = require(script:WaitForChild("ZooBarrier"))
ZooBarrier.start()
local RouteGate = require(script:WaitForChild("RouteGate"))
RouteGate.start()
local FeedFx = require(script:WaitForChild("FeedFx"))
FeedFx.start()
local Guide = require(script:WaitForChild("Guide"))
Guide.start()
local VisionCone = require(script:WaitForChild("VisionCone"))
VisionCone.start()
-- Idioma: troca os textos pelo idioma do jogador (inglês ou espanhol). Arranca antes dos
-- painéis para os apanhar logo ao nascer.
local Idioma = require(script:WaitForChild("Idioma"))
Idioma.start()
local DailyUI = require(script:WaitForChild("DailyUI"))
DailyUI.start()
-- Modo foto (tecla P): esconde textos e botões para tirar capturas limpas.
local Foto = require(script:WaitForChild("Foto"))
Foto.start()

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Depois de um teletransporte (portal, ou de volta à estação após cair no espaço): para a
-- queda e o giro e põe o personagem de pé. A física do personagem é do cliente, por isso é aqui.
player:GetAttributeChangedSignal("Teletransporte"):Connect(function()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return
	end
	local function settle()
		for _, part in (character :: Model):GetDescendants() do
			if part:IsA("BasePart") then
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
			end
		end
		-- Só o rumo (yaw) fica; inclinações do voo desaparecem.
		local look = root.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude < 0.1 then
			flatLook = Vector3.new(0, 0, -1)
		end
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
		humanoid.PlatformStand = false
		humanoid.Sit = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	settle()
	-- Mais uma vez logo a seguir, caso a física ainda traga velocidade do voo.
	task.delay(0.1, settle)
end)

local function formatNumber(n: number): string
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if formatted:sub(1, 1) == "." then
		formatted = formatted:sub(2)
	end
	return formatted
end

local function attr(name: string): number
	return tonumber(player:GetAttribute(name)) or 0
end

-- Painel -------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "ResgateHUD"
gui.ResetOnSpawn = false

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(250, 148)
panel.Position = UDim2.new(0, 16, 0.5, -74)
panel.BackgroundColor3 = Color3.fromRGB(15, 15, 30)
panel.BackgroundTransparency = 0.25
panel.Parent = gui
local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 12)
panelCorner.Parent = panel
local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 12)
padding.PaddingTop = UDim.new(0, 8)
padding.Parent = panel
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 4)
list.Parent = panel

local function line(color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -12, 0, 24)
	t.BackgroundTransparency = 1
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = color
	t.Parent = panel
	return t
end

local cargoLine = line(Color3.fromRGB(220, 190, 140))
local labLine = line(Color3.fromRGB(120, 255, 210))
local zooLine = line(Color3.fromRGB(150, 230, 255))
local animalsLine = line(Color3.fromRGB(170, 240, 190))
local incomeLine = line(Color3.fromRGB(255, 220, 80))

local currentPlanet = 0 -- planeta onde o jogador está (0 = estação ou caminhos)

local function refreshPanel()
	local held = player:GetAttribute("CarryingName")
	if type(held) == "string" then
		cargoLine.Text = `Nos braços: {held}`
	else
		cargoLine.Text = `Carga: {attr("CargoCount")}/{attr("CargoMax")}`
	end
	local labCount = attr("LabCount")
	local ready = attr("ReadyCount")
	local readyText = if ready > 0 then ` · {ready} pronta{if ready == 1 then "" else "s"}` else ""
	if labCount > 0 then
		labLine.Text = `Laboratório: {labCount} ({attr("LabRemaining")} s){readyText}`
	elseif ready > 0 then
		labLine.Text = `Laboratório:{readyText}`
	else
		labLine.Text = "Laboratório: vazio"
	end
	zooLine.Text = `Zoo: {attr("ZooCount")}/{attr("ZooMax")}`
	-- Animais descobertos: os do planeta onde o jogador está (ou os dos três planetas juntos, na
	-- estação e nos caminhos). Os lendários dos eventos contam à parte, sem total.
	local known = {}
	local raw = player:GetAttribute("Descobertas")
	if type(raw) == "string" then
		for name in string.gmatch(raw, "[^|]+") do
			known[name] = true
		end
	end
	local found: { [number]: number } = {}
	local total: { [number]: number } = {}
	for name, info in (Config.Animals.Species :: any) :: { [string]: any } do
		if not info.Hunter then
			local p = info.Planet
			total[p] = (total[p] or 0) + 1
			if known[name] then
				found[p] = (found[p] or 0) + 1
			end
		end
	end
	local here = currentPlanet
	local legends = if (found[0] or 0) > 0 then ` · ⭐ {found[0]}` else ""
	if here > 0 then
		local shortName = string.match(Config.Planets[here].Name, "^%S+") or Config.Planets[here].Name
		animalsLine.Text = `🐾 Animais {shortName}: {found[here] or 0}/{total[here] or 0}{legends}`
	else
		local f, t = 0, 0
		for i in Config.Planets do
			f += found[i] or 0
			t += total[i] or 0
		end
		animalsLine.Text = `🐾 Animais: {f}/{t}{legends}`
	end
	incomeLine.Text = `Renda: +{formatNumber(attr("Income"))} CR/s`
end

for _, name in
	{
		"CargoCount",
		"CargoMax",
		"LabCount",
		"LabRemaining",
		"ZooCount",
		"ZooMax",
		"Discovered",
		"Income",
		"ReadyCount",
		"CarryingName",
		"Descobertas",
	}
do
	player:GetAttributeChangedSignal(name):Connect(refreshPanel)
end
refreshPanel()

-- Em que planeta está o jogador (para a linha dos Animais): vê-se de segundo a segundo.
task.spawn(function()
	while true do
		task.wait(1)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local where = 0
		if root and root:IsA("BasePart") then
			for i, planet in Config.Planets do
				local offset = (root.Position - planet.Center) * Vector3.new(1, 0, 1)
				if offset.Magnitude <= planet.Radius + 15 then
					where = i
				end
			end
		end
		if where ~= currentPlanet then
			currentPlanet = where
			refreshPanel()
		end
	end
end)

-- Barra de nível (topo, ao centro, por baixo dos Créditos): nível do jogador, experiência até
-- ao nível seguinte e quão perigosos estão os caçadores (sobem com o nível).
local levelBar = Instance.new("Frame")
levelBar.Name = "BarraNivel"
levelBar.AnchorPoint = Vector2.new(0.5, 0)
levelBar.Position = UDim2.new(0.5, 0, 0, 74)
levelBar.Size = UDim2.fromOffset(320, 26)
levelBar.BackgroundColor3 = Color3.fromRGB(15, 15, 30)
levelBar.BackgroundTransparency = 0.25
levelBar.Parent = gui
local levelCorner = Instance.new("UICorner")
levelCorner.CornerRadius = UDim.new(0, 10)
levelCorner.Parent = levelBar
local levelFill = Instance.new("Frame")
levelFill.Size = UDim2.fromScale(0, 1)
levelFill.BackgroundColor3 = Color3.fromRGB(120, 230, 140)
levelFill.BackgroundTransparency = 0.35
levelFill.BorderSizePixel = 0
levelFill.Parent = levelBar
local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(0, 10)
fillCorner.Parent = levelFill
local levelText = Instance.new("TextLabel")
levelText.Size = UDim2.new(1, -16, 1, -6)
levelText.Position = UDim2.fromOffset(8, 3)
levelText.BackgroundTransparency = 1
levelText.TextScaled = true
levelText.Font = Enum.Font.GothamBold
levelText.TextColor3 = Color3.new(1, 1, 1)
levelText.TextStrokeTransparency = 0.4
levelText.ZIndex = 2
levelText.Parent = levelBar

local function refreshLevel()
	local level = math.max(attr("Nivel"), 1)
	local xp, base, nextXp = attr("XP"), attr("XPBase"), attr("XPNext")
	local tier = Config.Difficulty[math.max(attr("Danger"), 1)]
	local danger = if tier then ` · 🐾 {tier.Name}` else ""
	if nextXp > 0 then
		local k = math.clamp((xp - base) / math.max(nextXp - base, 1), 0, 1)
		levelFill.Size = UDim2.fromScale(k, 1)
		levelText.Text = `⭐ Nível {level} · {xp - base}/{nextXp - base} XP{danger}`
	else
		levelFill.Size = UDim2.fromScale(1, 1)
		levelText.Text = `⭐ Nível {level} · máximo{danger}`
	end
	if tier then
		levelFill.BackgroundColor3 = tier.Color
	end
end
for _, name in { "Nivel", "XP", "XPBase", "XPNext", "Danger" } do
	player:GetAttributeChangedSignal(name):Connect(refreshLevel)
end
refreshLevel()

-- Barra de vida (em baixo, ao centro): aparece quando o jogador perde vida (ataque, fogo, frio)
-- e fica até a vida recuperar toda.
local healthBar = Instance.new("Frame")
healthBar.Name = "BarraVida"
healthBar.AnchorPoint = Vector2.new(0.5, 1)
healthBar.Position = UDim2.new(0.5, 0, 1, -96)
healthBar.Size = UDim2.fromOffset(300, 24)
healthBar.BackgroundColor3 = Color3.fromRGB(15, 15, 30)
healthBar.BackgroundTransparency = 0.25
healthBar.Visible = false
healthBar.Parent = gui
local healthCorner = Instance.new("UICorner")
healthCorner.CornerRadius = UDim.new(0, 10)
healthCorner.Parent = healthBar
local healthFill = Instance.new("Frame")
healthFill.Size = UDim2.fromScale(1, 1)
healthFill.BorderSizePixel = 0
healthFill.BackgroundColor3 = Color3.fromRGB(90, 220, 110)
healthFill.Parent = healthBar
local healthFillCorner = Instance.new("UICorner")
healthFillCorner.CornerRadius = UDim.new(0, 10)
healthFillCorner.Parent = healthFill
local healthText = Instance.new("TextLabel")
healthText.Size = UDim2.new(1, -16, 1, -6)
healthText.Position = UDim2.fromOffset(8, 3)
healthText.BackgroundTransparency = 1
healthText.TextScaled = true
healthText.Font = Enum.Font.GothamBold
healthText.TextColor3 = Color3.new(1, 1, 1)
healthText.TextStrokeTransparency = 0.4
healthText.ZIndex = 2
healthText.Parent = healthBar

local function watchHealth(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local function refreshHealth()
		local k = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
		healthBar.Visible = k < 0.999 and humanoid.Health > 0
		healthFill.Size = UDim2.fromScale(k, 1)
		-- Verde com a vida cheia, amarelo a meio, vermelho quase sem vida.
		healthFill.BackgroundColor3 = if k > 0.5
			then Color3.fromRGB(240, 210, 70):Lerp(Color3.fromRGB(90, 220, 110), (k - 0.5) * 2)
			else Color3.fromRGB(230, 60, 60):Lerp(Color3.fromRGB(240, 210, 70), k * 2)
		healthText.Text = `❤ {math.ceil(humanoid.Health)}/{math.floor(humanoid.MaxHealth)}`
	end
	humanoid.HealthChanged:Connect(refreshHealth)
	refreshHealth()
end
player.CharacterAdded:Connect(watchHealth)
if player.Character then
	task.spawn(watchHealth, player.Character)
end

-- Reviver (Robux): depois de um chefe devorar o jogador, durante uns segundos aparece um botão
-- para voltar ao sítio com a carga (atributo "ReviverAte" = até quando; o servidor entrega).
local reviveProduct = 0
for _, product in Config.Monetization.Products do
	if (product :: any).Revive then
		reviveProduct = product.Id
	end
end
local reviveButton = Instance.new("TextButton")
reviveButton.Name = "Reviver"
reviveButton.AnchorPoint = Vector2.new(0.5, 0.5)
reviveButton.Position = UDim2.fromScale(0.5, 0.62)
reviveButton.Size = UDim2.fromOffset(300, 56)
reviveButton.BackgroundColor3 = Color3.fromRGB(200, 60, 110)
reviveButton.Font = Enum.Font.GothamBlack
reviveButton.TextScaled = true
reviveButton.TextColor3 = Color3.new(1, 1, 1)
reviveButton.Visible = false
reviveButton.Parent = gui
local reviveCorner = Instance.new("UICorner")
reviveCorner.CornerRadius = UDim.new(0, 12)
reviveCorner.Parent = reviveButton
reviveButton.Activated:Connect(function()
	if reviveProduct ~= 0 then
		game:GetService("MarketplaceService"):PromptProductPurchase(player, reviveProduct)
	end
end)
task.spawn(function()
	while true do
		task.wait(0.5)
		local left = attr("ReviverAte") - workspace:GetServerTimeNow()
		reviveButton.Visible = reviveProduct ~= 0 and left > 0
		if left > 0 then
			reviveButton.Text = `💖 Reviver com a carga ({math.ceil(left)} s)`
		end
	end
end)

-- Avisos -------------------------------------------------------------------------------------

local toastHolder = Instance.new("Frame")
toastHolder.Size = UDim2.fromOffset(520, 300)
toastHolder.Position = UDim2.new(0.5, -260, 0, 146)
toastHolder.BackgroundTransparency = 1
toastHolder.Parent = gui
local toastList = Instance.new("UIListLayout")
toastList.Padding = UDim.new(0, 6)
toastList.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastList.Parent = toastHolder

local function toast(text: string, color: Color3?)
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 0, 34)
	t.BackgroundColor3 = Color3.fromRGB(15, 15, 30)
	t.BackgroundTransparency = 0.2
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.Text = text
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = t
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, 10)
	p.PaddingRight = UDim.new(0, 10)
	p.Parent = t
	t.Parent = toastHolder
	-- No máximo 5 avisos ao mesmo tempo.
	local labels = {}
	for _, child in toastHolder:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
	if #labels > 5 then
		labels[1]:Destroy()
	end
	task.delay(4, function()
		if t.Parent then
			local info = TweenInfo.new(0.6)
			TweenService:Create(t, info, { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			task.wait(0.6)
			t:Destroy()
		end
	end)
end

Remotes.get("Notify").OnClientEvent:Connect(function(text: unknown, color: unknown)
	if type(text) == "string" then
		toast(text, if typeof(color) == "Color3" then color else nil)
	end
end)

gui.Parent = playerGui

-- Terminais e montes ---------------------------------------------------------------------------
-- Alterar um ProximityPrompt no cliente só muda o que este jogador vê.

local world = workspace:WaitForChild("Mundo")

local function updatePrompt(prompt: ProximityPrompt)
	local carrying = player:GetAttribute("Carrying") == true
	if prompt.Name == "Cavar" then
		local level = math.max(attr("Lvl_Broca"), 1)
		local info = Config.Upgrades.Broca.Levels[level]
		if info then
			prompt.HoldDuration = info.DigTime
		end
		-- Com uma criatura nos braços não se pode cavar.
		prompt.Enabled = not carrying
		return
	end
	if prompt.Name == "Descontaminar" then
		prompt.Enabled = attr("CargoCount") > 0
		prompt.ActionText = `Descontaminar ({attr("CargoCount")})`
		return
	elseif prompt.Name == "Recolher" then
		local ready = attr("ReadyCount")
		prompt.Enabled = ready > 0 and not carrying
		prompt.ActionText = `Pegar criatura ({ready} pronta{if ready == 1 then "" else "s"})`
		return
	elseif prompt.Name == "VenderPronta" then
		-- Tanque do laboratório: vender já a próxima criatura pronta.
		prompt.Enabled = attr("ReadyCount") > 0
		prompt.ActionText = `Vender ({formatNumber(attr("ReadySellPrice"))} CR)`
		local name = player:GetAttribute("ReadySellName")
		prompt.ObjectText = if type(name) == "string" and name ~= "" then name else "Laboratório"
		return
	elseif prompt.Name == "Soltar" then
		-- Entrada do próprio zoo, com uma criatura nos braços.
		prompt.Enabled = carrying and prompt:GetAttribute("Plot") == player:GetAttribute("Plot")
		return
	elseif prompt.Name == "Alimentar" or prompt.Name == "Vender" or prompt.Name == "Acariciar" then
		-- Criaturas do zoo: só o dono as alimenta ou vende.
		prompt.MaxActivationDistance = 10 -- no ecrã; o servidor aceita mais (a criatura anda só aqui)
		local mine = prompt:GetAttribute("Plot") == player:GetAttribute("Plot")
		if prompt.Name == "Vender" or prompt.Name == "Acariciar" then
			prompt.Enabled = mine and not carrying
			return
		end
		local full = prompt:GetAttribute("Maximo") == true
		prompt.Enabled = mine and not carrying and not full
		if attr("Item_Comida") > 0 then
			prompt.ActionText = `Alimentar (🍖 refeição · tem {attr("Item_Comida")})`
		else
			prompt.ActionText = `Alimentar ({formatNumber(tonumber(prompt:GetAttribute("Preco")) or 0)} CR)`
		end
		return
	end
	local system = prompt.Name:match("^Upgrade_(.+)$")
	if not system then
		return
	end
	local def = (Config.Upgrades :: any)[system]
	local level = math.max(attr("Lvl_" .. system), 1)
	local nextInfo = def.Levels[level + 1]
	if nextInfo then
		prompt.ActionText = `Melhorar ({formatNumber(nextInfo.Price)} CR)`
		prompt.ObjectText = `{def.Label} nível {level} → {level + 1}`
	else
		prompt.ActionText = "Nível máximo"
		prompt.ObjectText = def.Label
	end
end

local function updateAllPrompts()
	for _, d in world:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			updatePrompt(d)
		end
	end
end

world.DescendantAdded:Connect(function(d)
	if d:IsA("ProximityPrompt") then
		updatePrompt(d)
	end
end)
for _, system in Config.Upgrades.Order do
	player:GetAttributeChangedSignal("Lvl_" .. system):Connect(updateAllPrompts)
end
for _, name in { "CargoCount", "ReadyCount", "Carrying", "Plot", "ZooMax", "Item_Comida", "ReadySellPrice" } do
	player:GetAttributeChangedSignal(name):Connect(updateAllPrompts)
end
-- Preço da refeição muda quando a criatura cresce.
local function watchFeed(d: Instance)
	if d:IsA("ProximityPrompt") and d.Name == "Alimentar" then
		local prompt = d
		for _, name in { "Preco", "Maximo" } do
			prompt:GetAttributeChangedSignal(name):Connect(function()
				updatePrompt(prompt)
			end)
		end
	end
end
world.DescendantAdded:Connect(watchFeed)
for _, d in world:GetDescendants() do
	watchFeed(d)
end
updateAllPrompts()

-- Gravidade do planeta -------------------------------------------------------------------------
-- A gravidade alterada no cliente afeta só o personagem deste jogador (que é simulado aqui).

local defaultGravity = workspace.Gravity
local Lighting = game:GetService("Lighting")
local defaultClock = Lighting.ClockTime

-- Em que planeta (ou rota para um planeta) está o jogador; nil = estação/espaço.
local function zonePlanet(pos: Vector3): (number?, boolean)
	for i, planet in Config.Planets do
		local offset = pos - planet.Center
		local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
		if flat <= planet.Radius + 15 and math.abs(offset.Y) < 80 then
			return i, true
		end
	end
	for _, route in Config.World.Routes do
		if
			pos.X >= route.Min.X
			and pos.X <= route.Max.X
			and pos.Z >= route.Min.Y
			and pos.Z <= route.Max.Y
		then
			return route.Planet, false
		end
	end
	return nil, false
end

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local gravity = defaultGravity
	local clock = defaultClock
	if root then
		local index, onPlanet = zonePlanet(root.Position)
		local planet = if index then Config.Planets[index] :: any else nil
		if planet then
			if onPlanet then
				gravity = planet.Gravity
			end
			-- Anomalias gravitacionais (algumas crateras da lua): gravidade ainda mais baixa.
			for _, zone in CollectionService:GetTagged("ZonaGravidade") do
				if zone:IsA("BasePart") and (zone.Position - root.Position).Magnitude < zone.Size.X / 2 then
					gravity = tonumber(zone:GetAttribute("Gravity")) or gravity
				end
			end
			-- Cada planeta pode ter a sua hora do dia (a savana tem fim de tarde).
			clock = planet.ClockTime or defaultClock
		end
	end
	if workspace.Gravity ~= gravity then
		workspace.Gravity = gravity
	end
	-- Muda a luz devagar (transição de ~2 s), pelo caminho mais curto à volta das 24 h.
	local diff = (clock - Lighting.ClockTime + 12) % 24 - 12
	if math.abs(diff) > 0.01 then
		Lighting.ClockTime = (Lighting.ClockTime + diff * math.min(1, dt * 1.5)) % 24
	end
end)
