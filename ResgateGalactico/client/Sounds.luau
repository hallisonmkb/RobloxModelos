--!strict
-- Sounds: sons que só o próprio jogador ouve.
-- - Perseguição: quando há ETs atrás dele (atributo "Perseguido", marcado pelo servidor) entra a
--   música de urgência e o batimento cardíaco, mais rápido quanto mais ETs o perseguem.
--   Desaparecem devagar uns segundos depois de os despistar.
-- - Laboratório: bipe de análise no tanque enquanto há criaturas a descontaminar (LabCount) e
--   um toque brilhante quando uma fica pronta (ReadyCount sobe).
-- Os outros sons (broca, terra, alerta dos ETs, jaula, zumbido do laboratório) são do servidor
-- e ouvem-se no sítio onde acontecem.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))

local Sounds = {}

local player = Players.LocalPlayer
local CHASE_FADE_IN = 1.2 -- segundos até ao volume máximo
local CHASE_FADE_OUT = 3
local CHASE_HOLD = 3 -- segundos sem perseguidores antes de começar a baixar
local SCAN_EVERY = 2.5
local SCAN_DISTANCE = 45

local function make(key: string, parent: Instance, looped: boolean): (Sound, number)
	local s = (Config.Sounds :: any)[key]
	local sound = Instance.new("Sound")
	sound.Name = "Som" .. key
	sound.SoundId = `rbxassetid://{s.Id}`
	sound.Volume = 0
	sound.Looped = looped
	sound.Parent = parent
	return sound, s.Volume
end

local function playOnce(key: string, parent: Instance)
	local sound, volume = make(key, parent, false)
	sound.Volume = volume
	sound.RollOffMaxDistance = SCAN_DISTANCE
	sound:Play()
	task.delay(6, function()
		sound:Destroy()
	end)
end

local function findTank(): BasePart?
	local folder = workspace:FindFirstChild("TanqueDoLaboratorio", true)
	local part = folder and folder:FindFirstChild("Bolhas")
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

-- Som curto num sítio (para outros módulos do cliente, ex.: FeedFx).
Sounds.play = playOnce

function Sounds.start()
	local music, musicMax = make("Chase", SoundService, true)
	local heart, heartMax = make("Heartbeat", SoundService, true)
	local level = 0 -- 0 = silêncio, 1 = volume máximo
	local lastChased = -math.huge

	local lastReady = tonumber(player:GetAttribute("ReadyCount")) or 0
	player:GetAttributeChangedSignal("ReadyCount"):Connect(function()
		local ready = tonumber(player:GetAttribute("ReadyCount")) or 0
		if ready > lastReady then
			playOnce("Ready", SoundService)
		end
		lastReady = ready
	end)

	local nextScan = 0
	local tank: BasePart? = nil

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()

		-- Perseguição
		local chasers = tonumber(player:GetAttribute("Perseguido")) or 0
		if chasers > 0 then
			lastChased = now
		end
		local wanted = if now - lastChased < CHASE_HOLD then 1 else 0
		if wanted > level then
			level = math.min(level + dt / CHASE_FADE_IN, 1)
		elseif wanted < level then
			level = math.max(level - dt / CHASE_FADE_OUT, 0)
		end
		if level > 0 then
			if not music.IsPlaying then
				music:Play()
				heart:Play()
			end
			music.Volume = musicMax * level
			heart.Volume = heartMax * level
			heart.PlaybackSpeed = 1 + 0.15 * math.clamp(chasers - 1, 0, 3)
		elseif music.IsPlaying then
			music:Stop()
			heart:Stop()
		end

		-- Bipe de análise no laboratório
		local labCount = tonumber(player:GetAttribute("LabCount")) or 0
		if labCount > 0 and now >= nextScan then
			nextScan = now + SCAN_EVERY
			if not tank or not tank.Parent then
				tank = findTank()
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tank and root and (root.Position - tank.Position).Magnitude < SCAN_DISTANCE then
				playOnce("LabScan", tank)
			end
		end
	end)
end

return Sounds
