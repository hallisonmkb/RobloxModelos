--!strict
-- VisionCone: no chão, à frente de cada caçador perto do jogador, um leque com a sua visão:
--   verde    = não te vê;
--   amarelo  = estás dentro do cone (ou muito perto): ele está a ver-te, cuidado;
--   vermelho = está a perseguir-te.
-- O alcance é o do caçador (atributo "Visao" × "Atencao"), limitado pelo nível de perigo do
-- jogador (Config.Difficulty[].Detect), como no servidor (Hunters, função nearest). Só no ecrã.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))

local VisionCone = {}

local player = Players.LocalPlayer
local SHOW_DISTANCE = 90 -- só desenha os cones dos caçadores até esta distância
local SEGMENTS = 7
local GREEN = Color3.fromRGB(60, 150, 80)
local YELLOW = Color3.fromRGB(200, 160, 40)
local RED = Color3.fromRGB(190, 45, 40)

type Cone = { wedges: { WedgePart }, color: Color3 }
local cones: { [Model]: Cone } = {}
local folder: Folder? = nil

local function newWedge(parent: Instance): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Material = Enum.Material.SmoothPlastic -- sem brilho (com muitos caçadores o Neon ofuscava)
	w.Transparency = 0.85
	w.Size = Vector3.new(0.05, 1, 1)
	w.Parent = parent
	return w
end

-- Triângulo a, b, c (no plano do chão) com duas cunhas (o método clássico do Roblox).
local function triangle(w1: WedgePart, w2: WedgePart, a: Vector3, b: Vector3, c: Vector3)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab)
	if right.Magnitude < 1e-4 then
		w1.Transparency, w2.Transparency = 1, 1
		return
	end
	right = right.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	w1.Size = Vector3.new(0.05, height, math.abs(ab:Dot(back)))
	w1.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
	w2.Size = Vector3.new(0.05, height, math.abs(ac:Dot(back)))
	w2.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
end

local function coneFor(model: Model): Cone
	local cone = cones[model]
	if not cone then
		local list = {}
		for _ = 1, SEGMENTS * 2 do
			table.insert(list, newWedge(folder :: Folder))
		end
		cone = { wedges = list, color = GREEN }
		cones[model] = cone
	end
	return cone
end

local function hide(cone: Cone)
	for _, w in cone.wedges do
		w.Transparency = 1
	end
end

local function update()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local world = workspace:FindFirstChild("Mundo")
	local hunters = world and world:FindFirstChild("Aliens")
	if not root or not root:IsA("BasePart") or not hunters then
		for _, cone in cones do
			hide(cone)
		end
		return
	end
	local tier = Config.Difficulty[math.max(tonumber(player:GetAttribute("Danger")) or 1, 1)]
	local half = math.rad(((Config.Hunters :: any).ViewAngle or 80) / 2)
	local hear = (Config.Hunters :: any).HearRange or 6
	local seen: { [Model]: boolean } = {}
	for _, model in hunters:GetChildren() do
		if not model:IsA("Model") or not model.PrimaryPart then
			continue
		end
		local range = tonumber(model:GetAttribute("Visao"))
		if not range then
			continue
		end
		local pivot = model:GetPivot()
		local apex = Vector3.new(pivot.Position.X, pivot.Position.Y + 0.15, pivot.Position.Z)
		local toPlayer = Vector3.new(root.Position.X - apex.X, 0, root.Position.Z - apex.Z)
		local distance = toPlayer.Magnitude
		if distance > SHOW_DISTANCE then
			continue
		end
		seen[model] = true
		local reach =
			math.min(range, (tier and tier.Detect or range) * (tonumber(model:GetAttribute("Atencao")) or 1))
		local look = model.PrimaryPart.CFrame.LookVector
		local forward = Vector3.new(look.X, 0, look.Z)
		forward = if forward.Magnitude > 0.01 then forward.Unit else Vector3.new(0, 0, -1)
		-- Cor: a perseguir-me → vermelho; eu dentro do cone (ou muito perto) → amarelo; senão verde.
		local color = GREEN
		if model:GetAttribute("Alvo") == player.UserId then
			color = RED
		elseif
			distance <= hear
			or (distance <= reach and distance > 0.1 and toPlayer.Unit:Dot(forward) >= math.cos(half))
		then
			color = YELLOW
		end
		local cone = coneFor(model)
		-- Mais visível quando está perto ou quando o caçador está atento a mim.
		local fade = math.clamp(1 - distance / SHOW_DISTANCE, 0, 1)
		local transparency = if color == GREEN
			then 0.95 - 0.08 * fade
			elseif color == YELLOW then 0.86 - 0.08 * fade
			else 0.8 - 0.1 * fade
		local yaw = math.atan2(forward.X, forward.Z)
		for i = 1, SEGMENTS do
			local a0 = yaw - half + (i - 1) / SEGMENTS * half * 2
			local a1 = yaw - half + i / SEGMENTS * half * 2
			local p0 = apex + Vector3.new(math.sin(a0), 0, math.cos(a0)) * reach
			local p1 = apex + Vector3.new(math.sin(a1), 0, math.cos(a1)) * reach
			local w1, w2 = cone.wedges[i * 2 - 1], cone.wedges[i * 2]
			w1.Transparency, w2.Transparency = transparency, transparency
			w1.Color, w2.Color = color, color
			triangle(w1, w2, apex, p0, p1)
		end
	end
	for model, cone in cones do
		if not seen[model] then
			hide(cone)
		end
		if not model.Parent then
			for _, w in cone.wedges do
				w:Destroy()
			end
			cones[model] = nil
		end
	end
end

function VisionCone.start()
	local f = Instance.new("Folder")
	f.Name = "ConesDeVisao"
	f.Parent = workspace
	folder = f
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(update)
		if not ok then
			warn(`[VisionCone] erro: {err}`)
		end
	end)
end

return VisionCone
