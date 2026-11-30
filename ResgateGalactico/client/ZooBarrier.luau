--!strict
-- ZooBarrier: cada jogador só entra no seu próprio zoo. Nos terrenos dos outros (e nos livres)
-- há um bloco invisível, só neste cliente, da cerca até bem alto: não se entra a pé nem se passa
-- por cima com a Mochila-Jato. Como a física do personagem é do cliente, o bloco local chega.
-- Quando o jogador recebe o seu terreno (atributo "Plot"), os blocos são refeitos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))

local ZooBarrier = {}

local player = Players.LocalPlayer
local HEIGHT = 600 -- altura do bloco acima do chão (mais do que a Mochila-Jato consegue subir)

local folder: Folder? = nil

local function rebuild()
	if folder then
		folder:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "BarreirasDosZoos"
	local mine = tonumber(player:GetAttribute("Plot"))
	local area = Config.World.ZooArea
	local size = Config.Zoo.PlotSize
	for index, offset in Config.Zoo.PlotOffsets do
		if index > Config.Zoo.Plots or index == mine then
			continue
		end
		local wall = Instance.new("Part")
		wall.Name = "BarreiraZoo" .. index
		wall.Anchored = true
		wall.CanCollide = true
		wall.CanQuery = false -- a câmara e os raios não batem nela
		wall.CanTouch = false
		wall.CastShadow = false
		wall.Transparency = 1
		wall.Size = Vector3.new(size, HEIGHT, size)
		wall.CFrame = CFrame.new(area.Center + Vector3.new(offset.X, HEIGHT / 2, offset.Y))
		wall.Parent = f
	end
	f.Parent = workspace
	folder = f
end

-- Ponto de soltar do próprio lote: com uma criatura nos braços, dentro do lote, fica à frente do
-- jogador (o botão "Soltar aqui" aparece em qualquer sítio); fora disso volta ao centro do lote.
local cachedSpot: BasePart? = nil
local cachedPlot: number? = nil

local function followRelease()
	local mine = tonumber(player:GetAttribute("Plot"))
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not mine or not root or not root:IsA("BasePart") then
		return
	end
	local spot = cachedSpot
	if not spot or not spot.Parent or cachedPlot ~= mine then
		local world = workspace:FindFirstChild("Mundo")
		local plaza = world and world:FindFirstChild("PracaDosZoos", true)
		local plot = plaza and plaza:FindFirstChild("Zoo" .. mine)
		local found = plot and plot:FindFirstChild("PontoSoltar")
		spot = if found and found:IsA("BasePart") then found else nil
		cachedSpot = spot
		cachedPlot = mine
	end
	if not spot or not spot:IsA("BasePart") then
		return
	end
	local offset = Config.Zoo.PlotOffsets[mine]
	if not offset then
		return
	end
	local center = Config.World.ZooArea.Center + Vector3.new(offset.X, 0, offset.Y)
	local half = Config.Zoo.PlotSize / 2
	local d = root.Position - center
	local inside = math.abs(d.X) <= half and math.abs(d.Z) <= half and math.abs(d.Y) < 30
	local prompt = spot:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.MaxActivationDistance = 8 -- só no ecrã deste jogador (o servidor aceita até 60)
	end
	if inside and player:GetAttribute("Carrying") == true then
		spot.CFrame = root.CFrame * CFrame.new(0, 0, -3)
	else
		spot.CFrame = CFrame.new(center + Vector3.new(0, 2, 0))
	end
end

function ZooBarrier.start()
	rebuild()
	player:GetAttributeChangedSignal("Plot"):Connect(rebuild)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(followRelease)
		if not ok then
			warn(`[ZooBarrier] erro no ponto de soltar: {err}`)
		end
	end)
end

return ZooBarrier
