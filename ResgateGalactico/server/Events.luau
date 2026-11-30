--!strict
-- Events: acontecimentos nos planetas (Config.Events).
-- - Chuva de meteoros: de tempos a tempos, num planeta de cada vez. Cada meteoro marca primeiro
--   uma sombra no chão (que cresce) e só depois cai: dá tempo de fugir. Quem estiver no sítio
--   do impacto morre e perde a carga. Alguns meteoritos deixam uma cova com criaturas mais raras.
-- - Ventania na savana: o servidor só marca no Workspace se há vento, a direção e a força;
--   cada cliente empurra o próprio personagem e mostra a poeira (client/Weather.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Carry = require(script.Parent:WaitForChild("Carry"))
local Dig = require(script.Parent:WaitForChild("Dig"))

local Events = {}

local rng = Random.new()
local meteorCfg = Config.Events.Meteor
local windCfg = Config.Events.Wind

-- Jogadores que estão num planeta (pela distância ao centro).
local function playersOn(index: number): { Player }
	local planet = Config.Planets[index]
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = Stats.root(player)
		if root then
			local offset = root.Position - planet.Center
			if
				Vector3.new(offset.X, 0, offset.Z).Magnitude <= planet.Radius + 10
				and math.abs(offset.Y) < 60
			then
				table.insert(list, player)
			end
		end
	end
	return list
end

local function notifyAll(text: string, color: Color3)
	for _, player in Players:GetPlayers() do
		Stats.notify(player, text, color)
	end
end

-- Onde cai o próximo meteoro: às vezes perto de um jogador (para dar emoção), senão ao acaso
-- no planeta. Nunca no ponto de chegada.
local function meteorTarget(index: number): Vector3
	local planet = Config.Planets[index]
	local pad = World.landing(index)
	local here = playersOn(index)
	for _ = 1, 10 do
		local pos: Vector3
		if #here > 0 and rng:NextNumber() < meteorCfg.AimAtPlayers then
			local root = Stats.root(here[rng:NextInteger(1, #here)])
			local a = rng:NextNumber(0, math.pi * 2)
			local d = rng:NextNumber(2, 9)
			pos = (if root then root.Position else planet.Center)
				+ Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		else
			local a = rng:NextNumber(0, math.pi * 2)
			local d = math.sqrt(rng:NextNumber()) * (planet.Radius - 10)
			pos = planet.Center + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		end
		local flatToCenter = Vector3.new(pos.X - planet.Center.X, 0, pos.Z - planet.Center.Z)
		if (pos - pad).Magnitude > 24 and flatToCenter.Magnitude < planet.Radius - 6 then
			return World.groundAt(pos)
		end
	end
	return World.groundAt(planet.Center)
end

local function flatDisc(parent: Instance, name: string, pos: Vector3, diameter: number, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.new(0.15, diameter, diameter)
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	p.Color = color
	p.Parent = parent
	return p
end

local function impact(index: number, at: Vector3)
	local effects = World.get().Effects
	-- Explosão só visual (não parte nada) + estrondo + poeira.
	local boom = Instance.new("Explosion")
	boom.BlastPressure = 0
	boom.DestroyJointRadiusPercent = 0
	boom.BlastRadius = meteorCfg.KillRadius
	boom.Position = at + Vector3.new(0, 1, 0)
	boom.Parent = effects
	local dust = Instance.new("Part")
	dust.Anchored = true
	dust.CanCollide = false
	dust.CanQuery = false
	dust.Transparency = 1
	dust.Size = Vector3.one
	dust.Position = at + Vector3.new(0, 1, 0)
	dust.Parent = effects
	Carry.sound(dust, "MeteorHit")
	local cloud = Instance.new("ParticleEmitter")
	cloud.Color = ColorSequence.new(Config.Planets[index].Color)
	cloud.Size = NumberSequence.new(2, 4)
	cloud.Transparency = NumberSequence.new(0.3, 1)
	cloud.Lifetime = NumberRange.new(1, 2)
	cloud.Speed = NumberRange.new(10, 18)
	cloud.SpreadAngle = Vector2.new(80, 80)
	cloud.Rate = 0
	cloud.Parent = dust
	cloud:Emit(40)
	task.delay(4, function()
		dust:Destroy()
	end)

	-- Quem estava em baixo morre e perde a carga.
	for _, player in Players:GetPlayers() do
		local root = Stats.root(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local d = root.Position - at
			if Vector3.new(d.X, 0, d.Z).Magnitude <= meteorCfg.KillRadius and math.abs(d.Y) < 10 then
				local data = Stats.data(player)
				if data and #data.Cargo > 0 then
					table.clear(data.Cargo)
					Stats.publish(player)
				end
				humanoid.Health = 0
				Stats.notify(player, "Um meteoro caiu em cima de você!", Color3.fromRGB(255, 110, 60))
			end
		end
	end

	if rng:NextNumber() < meteorCfg.SiteChance then
		Dig.spawnMeteorite(index, at)
	end
end

local function dropMeteor(index: number)
	local at = meteorTarget(index)
	local effects = World.get().Effects
	local warnTime = meteorCfg.WarnTime
	local size = meteorCfg.KillRadius * 2

	-- Sombra que escurece e cresce, com um anel vermelho a piscar.
	local shadow = flatDisc(effects, "SombraMeteoro", at + Vector3.new(0, 0.12, 0), 2, Color3.new(0, 0, 0))
	shadow.Transparency = 0.85
	shadow.Material = Enum.Material.SmoothPlastic
	local ring = flatDisc(
		effects,
		"AvisoMeteoro",
		at + Vector3.new(0, 0.1, 0),
		size + 0.6,
		Color3.fromRGB(255, 60, 40)
	)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.7
	local grow = TweenInfo.new(warnTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(shadow, grow, { Size = Vector3.new(0.15, size, size), Transparency = 0.25 }):Play()
	TweenService
		:Create(ring, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Transparency = 0.25,
		})
		:Play()

	-- O meteoro: rocha em brasa que desce em diagonal no último segundo.
	local fall = math.min(1.1, warnTime)
	task.delay(warnTime - fall, function()
		local a = rng:NextNumber(0, math.pi * 2)
		local from = at + Vector3.new(math.cos(a) * 50, 130, math.sin(a) * 50)
		local rock = Instance.new("Part")
		rock.Name = "Meteoro"
		rock.Shape = Enum.PartType.Ball
		rock.Size = Vector3.one * 4.5
		rock.Material = Enum.Material.CrackedLava
		rock.Color = Color3.fromRGB(90, 55, 35)
		rock.Anchored = true
		rock.CanCollide = false
		rock.CanQuery = false
		rock.Position = from
		local fire = Instance.new("Fire")
		fire.Size = 9
		fire.Heat = 15
		fire.Color = Color3.fromRGB(255, 140, 40)
		fire.SecondaryColor = Color3.fromRGB(255, 220, 120)
		fire.Parent = rock
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 140, 50)
		light.Range = 30
		light.Brightness = 3
		light.Parent = rock
		rock.Parent = effects
		Carry.sound(rock, "MeteorFall")
		local tween = TweenService:Create(
			rock,
			TweenInfo.new(fall, Enum.EasingStyle.Linear),
			{ Position = at + Vector3.new(0, 1, 0) }
		)
		tween:Play()
		tween.Completed:Wait()
		shadow:Destroy()
		ring:Destroy()
		local ok, err = pcall(impact, index, at)
		if not ok then
			warn(`[Events] erro no impacto do meteoro: {err}`)
		end
		-- A rocha fica a fumegar uns segundos e desaparece.
		fire.Enabled = false
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(70, 65, 60)
		smoke.Opacity = 0.2
		smoke.Parent = rock
		task.delay(6, function()
			rock:Destroy()
		end)
	end)
end

local function meteorShower(index: number)
	local planet = Config.Planets[index]
	notifyAll(
		`☄ Chuva de meteoros na {planet.Name} daqui a {meteorCfg.NoticeBefore} s! Fuja das sombras: os meteoritos trazem criaturas raras.`,
		Color3.fromRGB(255, 150, 60)
	)
	task.wait(meteorCfg.NoticeBefore)
	workspace:SetAttribute("ChuvaDeMeteoros", planet.Name)
	local stop = os.clock() + meteorCfg.Duration
	while os.clock() < stop do
		local ok, err = pcall(dropMeteor, index)
		if not ok then
			warn(`[Events] erro ao lançar meteoro: {err}`)
		end
		task.wait(rng:NextNumber(meteorCfg.Interval[1], meteorCfg.Interval[2]))
	end
	workspace:SetAttribute("ChuvaDeMeteoros", nil)
	notifyAll(`A chuva de meteoros na {planet.Name} acabou.`, Color3.fromRGB(200, 200, 220))
end

local blizzardCfg = (Config.Events :: any).Blizzard

-- Espera "total" segundos e, a "warn" segundos do fim (ex.: { 120, 30 }), avisa todos os jogadores
-- de que o evento vem aí (para se prepararem ou evitarem esse planeta).
local function waitWithWarnings(
	total: number,
	warn: { number }?,
	text: (secondsLeft: number) -> string,
	color: Color3
)
	local waited = 0
	local marks = table.clone(warn or {})
	table.sort(marks, function(a, b)
		return a > b
	end)
	for _, left in marks do
		if left < total then
			task.wait(total - left - waited)
			waited = total - left
			notifyAll(text(left), color)
		end
	end
	task.wait(total - waited)
end

local function minutesText(seconds: number): string
	if seconds >= 60 then
		local m = math.floor(seconds / 60 + 0.5)
		return `{m} minuto{if m == 1 then "" else "s"}`
	end
	return `{seconds} segundos`
end

local function blizzard()
	local a = rng:NextNumber(0, math.pi * 2)
	for _, player in playersOn(blizzardCfg.Planet) do
		Stats.notify(
			player,
			"❄ Nevasca no Glacius! Frio a dobrar e pouca visibilidade, mas cavar agora dá criaturas mais raras. Use a Roupa Polar!",
			Color3.fromRGB(170, 220, 255)
		)
	end
	workspace:SetAttribute("NevascaDir", Vector3.new(math.cos(a), 0, math.sin(a)))
	workspace:SetAttribute("NevascaForca", blizzardCfg.Push)
	workspace:SetAttribute("Nevasca", true)
	task.wait(blizzardCfg.Duration)
	workspace:SetAttribute("Nevasca", false)
	for _, player in playersOn(blizzardCfg.Planet) do
		Stats.notify(player, "A nevasca passou.", Color3.fromRGB(200, 220, 240))
	end
end

local function windStorm()
	local a = rng:NextNumber(0, math.pi * 2)
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	for _, player in playersOn(windCfg.Planet) do
		Stats.notify(
			player,
			"🌪 Ventania na savana! O vento empurra e a poeira tapa a vista.",
			Color3.fromRGB(230, 190, 120)
		)
	end
	workspace:SetAttribute("VentoDir", dir)
	workspace:SetAttribute("VentoForca", windCfg.Push)
	workspace:SetAttribute("Ventania", true)
	task.wait(windCfg.Duration)
	workspace:SetAttribute("Ventania", false)
	workspace:SetAttribute("Nevasca", false)
	if blizzardCfg then
		task.spawn(function()
			local planetName = Config.Planets[blizzardCfg.Planet].Name
			local function warnText(left: number): string
				return `❄ Nevasca no {planetName} daqui a {minutesText(left)}! Leve a Roupa Polar.`
			end
			local warnColor = Color3.fromRGB(170, 220, 255)
			waitWithWarnings(blizzardCfg.FirstAfter, blizzardCfg.WarnBefore, warnText, warnColor)
			while true do
				local ok, err = pcall(blizzard)
				if not ok then
					warn(`[Events] erro na nevasca: {err}`)
				end
				waitWithWarnings(blizzardCfg.Every, blizzardCfg.WarnBefore, warnText, warnColor)
			end
		end)
	end
end

function Events.start()
	workspace:SetAttribute("Ventania", false)
	task.spawn(function()
		local index = 1
		-- Avisos uns minutos antes (Config.Events.Meteor.WarnBefore), a dizer em que planeta vai cair.
		local function warnText(left: number): string
			return `☄ Chuva de meteoros na {Config.Planets[index].Name} daqui a {minutesText(left)}! Os meteoritos trazem criaturas raras.`
		end
		local warnColor = Color3.fromRGB(255, 150, 60)
		waitWithWarnings(meteorCfg.FirstAfter, meteorCfg.WarnBefore, warnText, warnColor)
		while true do
			local ok, err = pcall(meteorShower, index)
			if not ok then
				warn(`[Events] erro na chuva de meteoros: {err}`)
			end
			index = index % #Config.Planets + 1
			waitWithWarnings(meteorCfg.Every, meteorCfg.WarnBefore, warnText, warnColor)
		end
	end)
	task.spawn(function()
		local planetName = Config.Planets[windCfg.Planet].Name
		local function warnText(left: number): string
			return `🌪 Ventania na {planetName} daqui a {minutesText(left)}! O vento vai empurrar e tapar a vista.`
		end
		local warnColor = Color3.fromRGB(230, 190, 120)
		waitWithWarnings(windCfg.FirstAfter, windCfg.WarnBefore, warnText, warnColor)
		while true do
			local ok, err = pcall(windStorm)
			if not ok then
				warn(`[Events] erro na ventania: {err}`)
			end
			waitWithWarnings(windCfg.Every, windCfg.WarnBefore, warnText, warnColor)
		end
	end)
end

return Events
