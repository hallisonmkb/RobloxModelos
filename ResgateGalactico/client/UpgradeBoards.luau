--!strict
-- UpgradeBoards: por cima de cada terminal de melhoria da estação, um holograma a rodar com o
-- símbolo da melhoria e um painel de ícones grandes com o que muda no próximo nível
-- (ex.: 📦 2 » 3, 👟 18 » 20), para se perceber mesmo sem saber ler. O preço fica verde se o
-- jogador já tiver Créditos para ele. Tudo local: cada jogador vê os seus próprios níveis.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))

local UpgradeBoards = {}

local player = Players.LocalPlayer
local HOLO = Color3.fromRGB(110, 230, 255)

local ICONS = {
	Nave = "🎒",
	Broca = "⛏️",
	Laboratorio = "🧪",
	Vitrine = "🐾",
	Tanque = "⛽",
}

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if out:sub(1, 1) == "." then
		out = out:sub(2)
	end
	return out
end

-- Planeta que o nível "level" da Nave desbloqueia (se algum).
local function planetUnlockedAt(level: number): string?
	for _, planet in Config.Planets do
		local unlock = (planet :: any).Unlock
		if unlock and unlock.Nave == level then
			return planet.Name
		end
	end
	return nil
end

-- Linhas de ícones: o que muda do nível atual para o seguinte.
local function lines(system: string, now: any, nextInfo: any, nextLevel: number): { string }
	if system == "Nave" then
		local list = {
			`📦 {now.Capacity} » {nextInfo.Capacity}`,
			`👟 {now.Speed} » {nextInfo.Speed}`,
		}
		local planet = planetUnlockedAt(nextLevel)
		if planet then
			table.insert(list, `🌍 {planet}`)
		end
		return list
	elseif system == "Broca" then
		return { `⏱️ {now.DigTime}s » {nextInfo.DigTime}s` }
	elseif system == "Laboratorio" then
		return { `⏱️ {now.LabTime}s » {nextInfo.LabTime}s` }
	elseif system == "Vitrine" then
		return { `🦒 {now.Slots} » {nextInfo.Slots}` }
	elseif system == "Tanque" then
		return { `🔥 {now.FlyTime}s » {nextInfo.FlyTime}s` }
	end
	return {}
end

-- Holograma simples de cada melhoria (peças locais a brilhar, a rodar devagar).
local function buildHologram(system: string, at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Holograma_" .. system
	local function part(size: Vector3, offset: CFrame, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = HOLO
		p.Transparency = 0.35
		p.Shape = shape or Enum.PartType.Block
		p.Size = size
		p.CFrame = at * offset
		p.Parent = model
		return p
	end
	if system == "Nave" then
		part(Vector3.new(0.4, 3.2, 3.2), CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		part(Vector3.one * 1.4, CFrame.new(0, 0.5, 0), Enum.PartType.Ball)
	elseif system == "Broca" then
		part(Vector3.new(0.6, 2.4, 0.6), CFrame.new(0, 0.3, 0))
		for i = 0, 2 do
			part(
				Vector3.new(1.4 - i * 0.4, 0.3, 1.4 - i * 0.4),
				CFrame.new(0, -0.9 - i * 0.35, 0) * CFrame.Angles(0, i, 0)
			)
		end
	elseif system == "Laboratorio" then
		part(Vector3.new(2.2, 1.4, 1.4), CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		part(Vector3.one * 0.5, CFrame.new(0.2, 0.2, 0), Enum.PartType.Ball)
		part(Vector3.one * 0.35, CFrame.new(-0.3, 0.6, 0.2), Enum.PartType.Ball)
	elseif system == "Tanque" then
		part(Vector3.new(2.4, 1.2, 1.2), CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		part(Vector3.new(0.4, 0.6, 0.4), CFrame.new(0, 1.4, 0))
	elseif system == "Vitrine" then
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			part(Vector3.new(0.25, 1.4, 0.25), CFrame.new(math.cos(a) * 1.4, 0, math.sin(a) * 1.4))
		end
		part(Vector3.one * 0.8, CFrame.new(0, -0.2, 0), Enum.PartType.Ball)
	end
	model.WorldPivot = at
	return model
end

function UpgradeBoards.start()
	local boards: { [string]: { model: Model, base: CFrame, title: TextLabel, body: TextLabel, price: TextLabel } } =
		{}

	local function refresh()
		local coins = tonumber(player:GetAttribute("Coins")) or 0
		for system, board in boards do
			local def = (Config.Upgrades :: any)[system]
			local level = math.max(tonumber(player:GetAttribute("Lvl_" .. system)) or 1, 1)
			local now = def.Levels[level]
			local nextInfo = def.Levels[level + 1]
			board.title.Text = `{ICONS[system] or "⬆️"} {def.Label}`
			if not nextInfo then
				board.body.Text = "⭐ MÁX ⭐"
				board.price.Text = ""
			else
				board.body.Text = table.concat(lines(system, now, nextInfo, level + 1), "\n")
				board.price.Text = `💰 {fmt(nextInfo.Price)}`
				board.price.TextColor3 = if coins >= nextInfo.Price
					then Color3.fromRGB(120, 255, 140)
					else Color3.fromRGB(255, 120, 110)
				-- Cada nível de melhoria pede um nível do jogador (Config.Nivel.UpgradeGate).
				local gate = Config.Nivel.UpgradeGate
				local need = gate[math.min(level + 1, #gate)]
				if (tonumber(player:GetAttribute("Nivel")) or 1) < need then
					board.price.Text = `🔒 Nível {need}`
					board.price.TextColor3 = Color3.fromRGB(255, 170, 80)
				end
			end
		end
	end

	-- Espera pelos terminais (o mapa é feito pelo servidor) e monta os painéis.
	task.spawn(function()
		for _, system in Config.Upgrades.Order do
			-- Com streaming o terminal pode chegar um pouco depois: tenta durante uns segundos.
			local world = workspace:WaitForChild("Mundo")
			local console = world:FindFirstChild("Terminal_" .. system, true)
			for _ = 1, 30 do
				if console then
					break
				end
				task.wait(1)
				console = world:FindFirstChild("Terminal_" .. system, true)
			end
			if not console or not console:IsA("BasePart") then
				continue
			end
			local base = console.CFrame * CFrame.new(0, 5, 0)
			local model = buildHologram(system, base)
			model.Parent = workspace
			local gui = Instance.new("BillboardGui")
			gui.Name = "PainelMelhoria"
			gui.Adornee = console
			-- Tamanho em studs (não em píxeis): ao longe os painéis encolhem com os terminais, em vez
			-- de ficarem do mesmo tamanho no ecrã e se sobreporem uns aos outros.
			gui.Size = UDim2.fromScale(8.6, 6.8)
			gui.StudsOffsetWorldSpace = Vector3.new(0, 9.5, 0)
			gui.MaxDistance = 150 -- (com 60 só apareciam os mais próximos, uns sim e outros não)
			gui.AlwaysOnTop = false
			local frame = Instance.new("Frame")
			frame.Size = UDim2.fromScale(1, 1)
			frame.BackgroundColor3 = Color3.fromRGB(15, 25, 45)
			frame.BackgroundTransparency = 0.25
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 12)
			corner.Parent = frame
			local stroke = Instance.new("UIStroke")
			stroke.Color = HOLO
			stroke.Thickness = 2
			stroke.Parent = frame
			frame.Parent = gui
			local function label(y: number, h: number, color: Color3): TextLabel
				local t = Instance.new("TextLabel")
				t.BackgroundTransparency = 1
				t.Position = UDim2.fromScale(0.05, y)
				t.Size = UDim2.fromScale(0.9, h)
				t.Font = Enum.Font.GothamBlack
				t.TextScaled = true
				t.TextColor3 = color
				t.Parent = frame
				return t
			end
			boards[system] = {
				model = model,
				base = base,
				title = label(0.03, 0.22, Color3.fromRGB(255, 225, 120)),
				body = label(0.27, 0.48, Color3.new(1, 1, 1)),
				price = label(0.77, 0.2, Color3.fromRGB(120, 255, 140)),
			}
			gui.Parent = console
		end
		refresh()
	end)

	player:GetAttributeChangedSignal("Coins"):Connect(refresh)
	player:GetAttributeChangedSignal("Nivel"):Connect(refresh)
	for _, system in Config.Upgrades.Order do
		player:GetAttributeChangedSignal("Lvl_" .. system):Connect(refresh)
	end

	-- Hologramas a rodar e a flutuar devagar.
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for _, board in boards do
			local pivot = board.base
				* CFrame.new(0, math.sin(t * 1.5) * 0.25, 0)
				* CFrame.Angles(0, t * 0.8, 0)
			board.model:PivotTo(pivot)
		end
	end)
end

return UpgradeBoards
