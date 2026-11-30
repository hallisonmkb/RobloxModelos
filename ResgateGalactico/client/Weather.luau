--!strict
-- Weather: ventania na savana (Config.Events.Wind), vista e sentida por cada jogador.
-- O servidor marca no Workspace "Ventania" (true/false), "VentoDir" e "VentoForca". Enquanto
-- o jogador está na savana (planeta ou trilho):
-- - uma força empurra o personagem na direção do vento, com rajadas (correr contra custa);
-- - poeira a voar à volta da câmara, o ar fica cor de areia e ouve-se o vento.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))

local Weather = {}

local player = Players.LocalPlayer
local windCfg = Config.Events.Wind

-- Está na savana (no planeta ou no trilho que lá vai)?
local function inZone(pos: Vector3): boolean
	local planet = Config.Planets[windCfg.Planet]
	local offset = pos - planet.Center
	if Vector3.new(offset.X, 0, offset.Z).Magnitude <= planet.Radius + 15 and math.abs(offset.Y) < 80 then
		return true
	end
	for _, route in Config.World.Routes do
		if
			route.Planet == windCfg.Planet
			and pos.X >= route.Min.X
			and pos.X <= route.Max.X
			and pos.Z >= route.Min.Y
			and pos.Z <= route.Max.Y
		then
			return true
		end
	end
	return false
end

function Weather.start()
	-- Poeira: uma caixa invisível à volta da câmara que solta grãos na direção do vento.
	local dustBox = Instance.new("Part")
	dustBox.Name = "PoeiraDoVento"
	dustBox.Anchored = true
	dustBox.CanCollide = false
	dustBox.CanQuery = false
	dustBox.CanTouch = false
	dustBox.Transparency = 1
	dustBox.Size = Vector3.new(70, 25, 70)
	local dust = Instance.new("ParticleEmitter")
	dust.Shape = Enum.ParticleEmitterShape.Box
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	dust.EmissionDirection = Enum.NormalId.Front
	dust.Color = ColorSequence.new(Color3.fromRGB(205, 160, 105))
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 1.6),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(1.5, 2.5)
	dust.Speed = NumberRange.new(30, 45)
	dust.SpreadAngle = Vector2.new(8, 8)
	dust.Rate = 0
	dust.Parent = dustBox
	dustBox.Parent = workspace

	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "AreiaNoAr"
	tint.TintColor = Color3.new(1, 1, 1)
	tint.Parent = Lighting

	local s = Config.Sounds.Wind
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{s.Id}`
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = workspace

	-- Neve a cair nos planetas com Snow = true (Glacius).
	local snowBox = Instance.new("Part")
	snowBox.Name = "Neve"
	snowBox.Anchored = true
	snowBox.CanCollide = false
	snowBox.CanQuery = false
	snowBox.CanTouch = false
	snowBox.Transparency = 1
	snowBox.Size = Vector3.new(80, 1, 80)
	local snow = Instance.new("ParticleEmitter")
	snow.Shape = Enum.ParticleEmitterShape.Box
	snow.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
	snow.LightEmission = 0.3
	snow.Size = NumberSequence.new(0.25, 0.35)
	snow.Lifetime = NumberRange.new(5, 7)
	snow.Speed = NumberRange.new(5, 8)
	snow.SpreadAngle = Vector2.new(15, 15)
	snow.Acceleration = Vector3.new(1.5, 0, 0.8)
	snow.Rate = 0
	snow.Parent = snowBox
	snowBox.Parent = workspace
	local snowLevel = 0
	local blizzLevel = 0 -- 0 sem nevasca, 1 nevasca no máximo
	local fogEnd, fogColor = Lighting.FogEnd, Lighting.FogColor

	-- Bordas do ecrã geladas enquanto o jogador está a congelar (atributo "Congelando").
	local frostGui = Instance.new("ScreenGui")
	frostGui.Name = "Geada"
	frostGui.IgnoreGuiInset = true
	frostGui.ResetOnSpawn = false
	frostGui.DisplayOrder = -2
	local frostEdges: { Frame } = {}
	for i, spec in
		{
			{ UDim2.fromScale(1, 0.18), UDim2.fromScale(0, 0), 90 },
			{ UDim2.fromScale(1, 0.18), UDim2.fromScale(0, 0.82), -90 },
			{ UDim2.fromScale(0.12, 1), UDim2.fromScale(0, 0), 0 },
			{ UDim2.fromScale(0.12, 1), UDim2.fromScale(0.88, 0), 180 },
		}
	do
		local edge = Instance.new("Frame")
		edge.Name = "Borda" .. i
		edge.Size = spec[1]
		edge.Position = spec[2]
		edge.BorderSizePixel = 0
		edge.BackgroundColor3 = Color3.fromRGB(200, 235, 255)
		edge.BackgroundTransparency = 1
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = spec[3]
		gradient.Transparency = NumberSequence.new(0.15, 1)
		gradient.Parent = edge
		edge.Parent = frostGui
		table.insert(frostEdges, edge)
	end
	frostGui.Parent = player:WaitForChild("PlayerGui")
	local frostLevel = 0

	local force: VectorForce? = nil
	local level = 0 -- 0 sem vento, 1 vento no máximo (transição suave)

	RunService.Heartbeat:Connect(function(dt)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local active = workspace:GetAttribute("Ventania") == true and root ~= nil and inZone(root.Position)
		level = math.clamp(level + (if active then dt / 2 else -dt / 2), 0, 1)

		local dir = workspace:GetAttribute("VentoDir")
		local windDir = if typeof(dir) == "Vector3" and dir.Magnitude > 0.1 then dir.Unit else Vector3.xAxis
		local push = tonumber(workspace:GetAttribute("VentoForca")) or windCfg.Push
		local t = os.clock()
		local gust = 0.7 + 0.25 * math.sin(t * 1.7) + 0.2 * math.sin(t * 4.3)

		-- Empurrão no personagem (só o próprio: a física dele corre neste cliente).
		if root then
			if not force or force.Parent == nil or (force.Parent :: Instance).Parent ~= root then
				local attachment = Instance.new("Attachment")
				attachment.Name = "AnexoVento"
				attachment.Parent = root
				local newForce = Instance.new("VectorForce")
				newForce.Name = "Vento"
				newForce.Attachment0 = attachment
				newForce.RelativeTo = Enum.ActuatorRelativeTo.World
				newForce.ApplyAtCenterOfMass = true
				newForce.Force = Vector3.zero
				newForce.Parent = attachment
				force = newForce
			end
			local f = force :: VectorForce
			local bDir = workspace:GetAttribute("NevascaDir")
			local blizzDir = if typeof(bDir) == "Vector3" and bDir.Magnitude > 0.1
				then bDir.Unit
				else Vector3.zAxis
			local blizzPush = tonumber(workspace:GetAttribute("NevascaForca")) or 0
			f.Force = (windDir * push * level + blizzDir * blizzPush * blizzLevel) * gust * root.AssemblyMass
		end

		-- Neve: só no planeta com neve.
		local snowy = false
		if root then
			for _, planet in Config.Planets do
				local offset = root.Position - planet.Center
				if
					(planet :: any).Snow
					and Vector3.new(offset.X, 0, offset.Z).Magnitude <= planet.Radius + 20
					and math.abs(offset.Y) < 80
				then
					snowy = true
				end
			end
		end
		snowLevel = math.clamp(snowLevel + (if snowy then dt else -dt), 0, 1)
		local cam = workspace.CurrentCamera
		if cam and snowLevel > 0 then
			snowBox.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 30, 0))
		end
		-- Nevasca: só no Glacius (planeta com neve) e enquanto o servidor a marcar.
		local blizzOn = workspace:GetAttribute("Nevasca") == true and snowy
		blizzLevel = math.clamp(blizzLevel + (if blizzOn then dt / 2 else -dt / 2), 0, 1)
		local bd = workspace:GetAttribute("NevascaDir")
		local sideways = if typeof(bd) == "Vector3" then bd * 40 else Vector3.zero
		snow.Rate = 150 * snowLevel + 800 * blizzLevel
		snow.Acceleration = Vector3.new(1.5, 0, 0.8):Lerp(sideways, blizzLevel)
		snow.Speed = NumberRange.new(5 + 10 * blizzLevel, 8 + 14 * blizzLevel)
		Lighting.FogEnd = if blizzLevel > 0 then fogEnd + (90 - fogEnd) * blizzLevel else fogEnd
		Lighting.FogColor = fogColor:Lerp(Color3.fromRGB(225, 236, 250), blizzLevel)

		-- Geada nas bordas do ecrã enquanto está a congelar.
		local freezing = player:GetAttribute("Congelando") == true
		frostLevel = math.clamp(frostLevel + (if freezing then dt / 1.5 else -dt), 0, 1)
		for _, edge in frostEdges do
			edge.BackgroundTransparency = 1 - 0.75 * frostLevel
		end

		-- Poeira, cor do ar e som.
		local camera = workspace.CurrentCamera
		if camera and level > 0 then
			local at = camera.CFrame.Position - windDir * 25
			dustBox.CFrame = CFrame.lookAt(at, at + windDir)
		end
		dust.Rate = 90 * level
		tint.TintColor = Color3.new(1, 1, 1)
			:Lerp(Color3.fromRGB(255, 225, 180), level)
			:Lerp(Color3.fromRGB(225, 238, 255), blizzLevel)
		tint.Brightness = 0.05 * level + 0.12 * blizzLevel
		tint.Contrast = -0.15 * level - 0.25 * blizzLevel
		local windy = math.max(level, blizzLevel)
		sound.Volume = s.Volume * windy
		if windy > 0 and not sound.IsPlaying then
			sound:Play()
		elseif windy <= 0 and sound.IsPlaying then
			sound:Stop()
		end
	end)
end

return Weather
