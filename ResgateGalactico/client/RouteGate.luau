--!strict
-- RouteGate: à entrada do caminho de um planeta ainda bloqueado (Mochila-Jato com nível baixo)
-- há uma parede de luz com um cadeado e o nível que falta, só neste cliente. Assim o jogador vê
-- porque não pode passar, em vez de ser mandado de volta para a estação sem perceber. Quando
-- melhora a Mochila-Jato, a parede desaparece. (O servidor continua a mandar de volta quem
-- conseguir passar, em Travel.luau.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))

local RouteGate = {}

local player = Players.LocalPlayer
local HEIGHT = 60 -- mais alto do que a Mochila-Jato consegue subir

local folder: Folder? = nil

local function rebuild()
	if folder then
		folder:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "BarreirasDosCaminhos"
	local level = tonumber(player:GetAttribute("Lvl_Nave")) or 1
	for _, route in Config.World.Routes do
		local planet = Config.Planets[route.Planet] :: any
		local need = planet and planet.Unlock and planet.Unlock.Nave
		if not need or level >= need then
			continue
		end
		-- Lado do caminho mais perto da estação (a entrada).
		local y = Config.World.Height
		local cf: CFrame
		local width: number
		if route.Axis == "Z" then
			local z = if math.abs(route.Min.Y) < math.abs(route.Max.Y) then route.Min.Y else route.Max.Y
			width = route.Max.X - route.Min.X
			cf = CFrame.new((route.Min.X + route.Max.X) / 2, y + HEIGHT / 2, z)
		else
			local x = if math.abs(route.Min.X) < math.abs(route.Max.X) then route.Min.X else route.Max.X
			width = route.Max.Y - route.Min.Y
			cf = CFrame.new(x, y + HEIGHT / 2, (route.Min.Y + route.Max.Y) / 2)
				* CFrame.Angles(0, math.pi / 2, 0)
		end
		local wall = Instance.new("Part")
		wall.Name = "Barreira_" .. planet.Name
		wall.Anchored = true
		wall.CanCollide = true
		wall.CanQuery = false
		wall.CanTouch = false
		wall.CastShadow = false
		wall.Material = Enum.Material.ForceField
		wall.Color = Color3.fromRGB(255, 170, 60)
		wall.Transparency = 0.3
		wall.Size = Vector3.new(width + 4, HEIGHT, 1)
		wall.CFrame = cf
		wall.Parent = f
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(300, 70)
		gui.StudsOffsetWorldSpace = Vector3.new(0, -HEIGHT / 2 + 7, 0)
		gui.MaxDistance = 120
		gui.Adornee = wall
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = Color3.fromRGB(255, 210, 110)
		label.TextStrokeTransparency = 0.3
		label.Text = `🔒 {planet.Name}\nMochila-Jato nível {need} (terminal na estação)`
		label.Parent = gui
		gui.Parent = wall
	end
	f.Parent = workspace
	folder = f
end

function RouteGate.start()
	rebuild()
	player:GetAttributeChangedSignal("Lvl_Nave"):Connect(rebuild)
end

return RouteGate
