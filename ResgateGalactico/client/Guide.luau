--!strict
-- Guide: mostra sempre o próximo passo do ciclo das criaturas, para não haver dúvidas:
--   carga → descontaminar no laboratório → esperar → pegar no tanque → soltar no zoo.
-- No topo do ecrã aparece o que fazer; por cima do sítio certo um marcador ⬇ com a distância;
-- e uma linha de luz desde os pés do jogador até lá. Só lê atributos do jogador (o servidor
-- decide tudo).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))

local Guide = {}

local player = Players.LocalPlayer
local BEAM_RANGE = 400 -- a linha só aparece até esta distância

type Step = { text: string, color: Color3, target: BasePart?, label: string, beam: boolean }

local function attr(name: string): number
	return tonumber(player:GetAttribute(name)) or 0
end

local function stationPart(name: string): BasePart?
	local world = workspace:FindFirstChild("Mundo")
	local station = world and world:FindFirstChild("Estacao")
	local p = station and station:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

-- Peça invisível no centro do zoo do jogador (alvo do marcador e da linha).
local zooTarget: Part? = nil
local function zooPart(): BasePart?
	local mine = attr("Plot")
	local offset = Config.Zoo.PlotOffsets[mine]
	if not offset then
		return nil
	end
	local p = zooTarget
	if not p then
		local made = Instance.new("Part")
		made.Name = "AlvoDoZoo"
		made.Anchored = true
		made.CanCollide = false
		made.CanQuery = false
		made.CanTouch = false
		made.Transparency = 1
		made.Size = Vector3.one
		made.Parent = workspace
		zooTarget = made
		p = made
	end
	local part = p :: Part
	part.Position = Config.World.ZooArea.Center + Vector3.new(offset.X, 3, offset.Y)
	return part
end

local function currentStep(): Step?
	if player:GetAttribute("Carrying") == true then
		return {
			text = "🦒 Leve a criatura ao SEU ZOO e carregue E para a soltar",
			color = Color3.fromRGB(150, 230, 255),
			target = zooPart(),
			label = "Seu zoo",
			beam = true,
		}
	end
	if attr("ReadyCount") > 0 then
		return {
			text = "✨ Criatura pronta! Vá ao TANQUE do laboratório e carregue E para pegar",
			color = Color3.fromRGB(120, 255, 170),
			target = stationPart("Tanque"),
			label = "Pegar criatura",
			beam = true,
		}
	end
	if attr("CargoCount") > 0 then
		return {
			text = `🧪 Leve a carga ({attr("CargoCount")}) ao LABORATÓRIO e carregue E para descontaminar`,
			color = Color3.fromRGB(120, 255, 210),
			target = stationPart("Laboratorio"),
			label = "Descontaminar",
			beam = true,
		}
	end
	if attr("LabCount") > 0 then
		return {
			text = `⏳ A descontaminar… faltam {math.ceil(attr("LabRemaining"))} s (pode ir cavar mais)`,
			color = Color3.fromRGB(255, 230, 140),
			target = stationPart("Tanque"),
			label = "A descontaminar",
			beam = false,
		}
	end
	return {
		text = "⛏️ Vá a um planeta (portal ou caminho) e cave para encontrar criaturas",
		color = Color3.fromRGB(220, 200, 160),
		target = nil,
		label = "",
		beam = false,
	}
end

function Guide.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "GuiaHUD"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local banner = Instance.new("TextLabel")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 106)
	banner.Size = UDim2.new(0.6, 0, 0, 34)
	banner.BackgroundColor3 = Color3.fromRGB(15, 22, 38)
	banner.BackgroundTransparency = 0.25
	banner.TextScaled = true
	banner.Font = Enum.Font.GothamBold
	banner.TextStrokeTransparency = 0.5
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = banner
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(720, 34)
	limit.Parent = banner
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = banner
	banner.Parent = gui

	-- Marcador por cima do alvo.
	local marker = Instance.new("BillboardGui")
	marker.Name = "MarcadorGuia"
	marker.Size = UDim2.fromOffset(170, 70)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	marker.AlwaysOnTop = true
	marker.LightInfluence = 0
	marker.Enabled = false
	local markText = Instance.new("TextLabel")
	markText.Size = UDim2.fromScale(1, 1)
	markText.BackgroundTransparency = 1
	markText.TextScaled = true
	markText.Font = Enum.Font.GothamBlack
	markText.TextStrokeTransparency = 0.2
	markText.Parent = marker
	marker.Parent = gui

	-- Linha de luz dos pés do jogador até ao alvo.
	local beam = Instance.new("Beam")
	beam.Name = "LinhaGuia"
	beam.FaceCamera = true
	beam.Width0 = 0.35
	beam.Width1 = 0.35
	beam.LightEmission = 1
	beam.Segments = 1
	beam.Transparency = NumberSequence.new(0.35)
	beam.Enabled = false
	local endAttach = Instance.new("Attachment")
	endAttach.Name = "FimGuia"
	local startAttach: Attachment? = nil

	local step: Step? = nil
	local function refresh()
		step = currentStep()
		local s = step
		banner.Visible = s ~= nil
		if s then
			banner.Text = s.text
			banner.TextColor3 = s.color
			beam.Color = ColorSequence.new(s.color)
			markText.TextColor3 = s.color
		end
	end
	for _, name in { "Carrying", "ReadyCount", "CargoCount", "LabCount", "LabRemaining", "Plot" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.15 then
			return
		end
		acc = 0
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local s = step
		local target = s and s.target
		if not s or not target or not target.Parent or not root or not root:IsA("BasePart") then
			marker.Enabled = false
			beam.Enabled = false
			return
		end
		-- Marcador: seta a pulsar e a distância.
		local distance = (target.Position - root.Position).Magnitude
		marker.Adornee = target
		marker.Enabled = distance > 6
		local bounce = math.abs(math.sin(os.clock() * 4)) * 0.8
		marker.StudsOffsetWorldSpace = Vector3.new(0, 6 + bounce, 0)
		markText.Text = `⬇ {s.label}\n{math.floor(distance)} m`
		-- Linha: dos pés do jogador ao alvo.
		if not startAttach or startAttach.Parent ~= root then
			local a = Instance.new("Attachment")
			a.Name = "InicioGuia"
			a.Position = Vector3.new(0, -2.6, 0)
			a.Parent = root
			startAttach = a
		end
		if endAttach.Parent ~= target then
			endAttach.Parent = target
		end
		beam.Attachment0 = startAttach
		beam.Attachment1 = endAttach
		beam.Parent = root
		beam.Enabled = s.beam and distance > 8 and distance < BEAM_RANGE
	end)
end

return Guide
