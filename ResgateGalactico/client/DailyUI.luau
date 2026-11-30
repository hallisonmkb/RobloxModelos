--!strict
-- DailyUI: painel da recompensa diária. Aparece sozinho quando há um prémio por receber (atributo
-- "DiarioDia" do jogador, 1 a 7; 0 = já recebeu hoje), com os 7 dias da sequência e o botão
-- "Receber". O servidor (server/Daily) decide e entrega; aqui só se mostra e se pede.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local DailyUI = {}

local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 225, 120)

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function short(n: number): string
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.0fk", n / 1e3)
	elseif n >= 1e3 then
		return string.format("%.1fk", n / 1e3)
	end
	return tostring(math.floor(n))
end

function DailyUI.start()
	local rewards = Config.Daily.Rewards
	local remote = Remotes.get("Diario")

	local gui = Instance.new("ScreenGui")
	gui.Name = "DiarioUI"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(560, 250)
	panel.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	corner(panel, 14)
	panel.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2
	stroke.Parent = panel

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -20, 0, 34)
	title.Position = UDim2.fromOffset(10, 8)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = GOLD
	title.Text = "🎁 Recompensa diária"
	title.Parent = panel
	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(1, -20, 0, 20)
	hint.Position = UDim2.fromOffset(10, 44)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.Gotham
	hint.TextScaled = true
	hint.TextColor3 = Color3.fromRGB(190, 200, 220)
	hint.Text = "Entre todos os dias: o prémio cresce. Se falhar um dia, volta ao dia 1."
	hint.Parent = panel

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -20, 0, 104)
	row.Position = UDim2.fromOffset(10, 72)
	row.BackgroundTransparency = 1
	row.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = row

	local boxes: { { frame: Frame, text: TextLabel, stroke: UIStroke } } = {}
	for day = 1, #rewards do
		local box = Instance.new("Frame")
		box.Size = UDim2.fromOffset(70, 104)
		box.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
		corner(box, 8)
		box.Parent = row
		local boxStroke = Instance.new("UIStroke")
		boxStroke.Color = GOLD
		boxStroke.Thickness = 0
		boxStroke.Parent = box
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -6, 0, 20)
		label.Position = UDim2.fromOffset(3, 4)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(190, 200, 220)
		label.Text = `Dia {day}`
		label.Parent = box
		local text = Instance.new("TextLabel")
		text.Size = UDim2.new(1, -6, 1, -30)
		text.Position = UDim2.fromOffset(3, 26)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBold
		text.TextScaled = true
		text.TextWrapped = true
		text.TextColor3 = Color3.new(1, 1, 1)
		text.Parent = box
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 16
		limit.Parent = text
		boxes[day] = { frame = box, text = text, stroke = boxStroke }
	end

	local claim = Instance.new("TextButton")
	claim.AnchorPoint = Vector2.new(0.5, 1)
	claim.Position = UDim2.new(0.5, 0, 1, -12)
	claim.Size = UDim2.fromOffset(220, 46)
	claim.BackgroundColor3 = Color3.fromRGB(60, 160, 90)
	claim.Font = Enum.Font.GothamBlack
	claim.TextScaled = true
	claim.TextColor3 = Color3.new(1, 1, 1)
	claim.Text = "Receber"
	corner(claim, 10)
	claim.Parent = panel

	local function refresh()
		local day = tonumber(player:GetAttribute("DiarioDia")) or 0
		local credits = string.split(tostring(player:GetAttribute("DiarioCreditos") or ""), "|")
		for i, box in boxes do
			local reward = rewards[i] :: any
			local lines = {}
			local amount = tonumber(credits[i]) or reward.Credits or 0
			if amount > 0 then
				table.insert(lines, `💰 {short(amount)}`)
			end
			if reward.Comida then
				table.insert(lines, `🍖 {reward.Comida}`)
			end
			if reward.XP then
				table.insert(lines, `⭐ {reward.XP} XP`)
			end
			box.text.Text = table.concat(lines, "\n")
			local isToday = i == day
			local done = day > 0 and i < day
			box.stroke.Thickness = if isToday then 3 else 0
			box.frame.BackgroundColor3 = if isToday
				then Color3.fromRGB(70, 60, 30)
				elseif done then Color3.fromRGB(30, 60, 42)
				else Color3.fromRGB(32, 38, 56)
		end
		panel.Visible = day > 0
		-- Ecrãs pequenos (telemóvel): o painel encolhe para caber.
		local camera = workspace.CurrentCamera
		if camera then
			scale.Scale = math.clamp(camera.ViewportSize.X / 620, 0.55, 1)
		end
	end
	claim.Activated:Connect(function()
		remote:FireServer()
	end)
	for _, name in { "DiarioDia", "DiarioCreditos" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
end

return DailyUI
