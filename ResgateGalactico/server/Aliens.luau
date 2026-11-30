--!strict
-- Aliens: discos voadores (Disco Batedor) que patrulham a rota entre o planeta e a estação.
-- Só perseguem quem carrega criaturas; quanto mais rara a carga, mais rápidos ficam.
-- Se apanharem o jogador, a carga perde-se (volta para o planeta). O dinheiro e as melhorias
-- nunca se perdem.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Carry = require(script.Parent:WaitForChild("Carry"))

type Alien = {
	Model: Model,
	Beam: BasePart,
	Spot: BasePart, -- círculo de luz no chão por baixo do disco
	Pos: Vector3,
	Target: Vector3?,
	CooldownUntil: number,
	Spin: number,
}

local Aliens = {}

local cfg = Config.Aliens
local rng = Random.new()

local aliens: { Alien } = {}
local protectedUntil: { [Player]: number } = {}

local function inRoute(pos: Vector3): boolean
	return World.routeAt(pos, 4) ~= nil
end

-- O disco voador patrulha só a primeira rota.
local function patrolPoint(): Vector3
	return World.randomRoutePoint(1, rng, 6) + Vector3.new(0, cfg.HoverHeight + rng:NextNumber(-3, 3), 0)
end

local function noCollide(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

local function buildSaucer(index: number): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "DiscoBatedor" .. index
	local origin = CFrame.new()

	local disc = World.part(
		model,
		"Disco",
		Vector3.new(1.4, 9, 9),
		origin * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(150, 155, 170),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local dome = World.part(
		model,
		"Cupula",
		Vector3.new(4.4, 4.4, 4.4),
		origin * CFrame.new(0, 0.9, 0),
		Color3.fromRGB(120, 255, 160),
		Enum.Material.Glass,
		Enum.PartType.Ball
	)
	dome.Transparency = 0.5
	-- O ET lá dentro.
	local head = World.part(
		model,
		"ET",
		Vector3.new(2, 2.3, 2),
		origin * CFrame.new(0, 1.4, 0),
		Color3.fromRGB(110, 220, 90),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	for _, side in { -1, 1 } do
		World.part(
			model,
			"OlhoET",
			Vector3.new(0.6, 0.9, 0.4),
			head.CFrame * CFrame.new(0.45 * side, 0.2, -0.85),
			Color3.new(0, 0, 0),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
	end
	-- Luzes à volta do disco.
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2
		World.part(
			model,
			"Luz",
			Vector3.one * 0.7,
			origin * CFrame.new(math.cos(a) * 4.2, -0.2, math.sin(a) * 4.2),
			Color3.fromRGB(255, 230, 80),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(120, 255, 160)
	light.Range = 18
	light.Brightness = 2
	light.Parent = disc

	-- Foco de luz sempre aceso por baixo (mais forte a perseguir): quem lá ficar é paralisado.
	local beam = World.part(
		model,
		"Raio",
		Vector3.new(cfg.HoverHeight, cfg.BeamRadius * 2, cfg.BeamRadius * 2),
		origin * CFrame.new(0, -cfg.HoverHeight / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(120, 255, 160),
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	beam.Transparency = 0.85
	beam.CastShadow = false
	local spotLight = Instance.new("SpotLight")
	spotLight.Face = Enum.NormalId.Bottom
	spotLight.Angle = 40
	spotLight.Range = cfg.HoverHeight + 8
	spotLight.Brightness = 4
	spotLight.Color = Color3.fromRGB(150, 255, 180)
	spotLight.Parent = dome

	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			noCollide(d)
		end
	end
	-- Modelo importado (ServerStorage > "DiscoVoador")? O disco feito por peças fica invisível (as
	-- luzes e o raio continuam) e o modelo vai no lugar dele, preso ao movimento do modelo.
	local imported = World.importedSaucer(10)
	if imported then
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and d.Name ~= "Raio" then
				d.Transparency = 1
			end
		end
		imported:PivotTo(origin)
		imported.Parent = model
	end
	model.PrimaryPart = disc
	-- O disco está rodado (cilindro deitado); o pivô do modelo fica na orientação normal.
	disc.PivotOffset = disc.CFrame:Inverse()
	return model, beam
end

local function maxRarity(data: { [string]: any }): number
	local best = 1
	for _, c in data.Cargo do
		best = math.max(best, c.Rarity)
	end
	return best
end

-- Zonas seguras (aura do Nórdico), atualizadas pelo Hunters a cada frame: [chave] = centro.
Aliens.safeSpots = {} :: { [any]: Vector3 }

local function isSafe(pos: Vector3): boolean
	local radius = Config.Hunters.Nordico.AuraRadius
	for _, spot in Aliens.safeSpots do
		if (pos - spot).Magnitude <= radius then
			return true
		end
	end
	return false
end

-- tier = nível de perigo do jogador (uma linha de Config.Difficulty).
export type Target = { player: Player, root: BasePart, rarity: number, tier: any, route: number }

-- Jogadores que podem ser perseguidos: na rota, fora da aura e sem proteção. Com carga é o
-- caminho de volta (mais perigoso); sem carga é a ida (os ETs atiram-no para fora da rota).
function Aliens.targets(): { Target }
	local now = os.clock()
	local list: { Target } = {}
	for _, player in Players:GetPlayers() do
		local data = Stats.data(player)
		local root = Stats.root(player)
		if
			data
			and root
			and inRoute(root.Position)
			and now >= (protectedUntil[player] or 0)
			and not isSafe(root.Position)
		then
			local _, baseTier = Stats.danger(data)
			local tier = table.clone(baseTier)
			local cargo = #data.Cargo
			if cargo > 0 then
				-- No caminho de volta, cada criatura na carga deixa os ETs mais rápidos e atentos.
				local back = cfg.Return
				tier.Speed = baseTier.Speed * (1 + math.min(back.SpeedPerCargo * cargo, back.MaxSpeedBonus))
				tier.Detect = baseTier.Detect * back.DetectMultiplier
				tier.Chasers = baseTier.Chasers + back.ExtraChasers
			end
			local routeIndex = World.routeAt(root.Position, 4) or 1
			table.insert(
				list,
				{ player = player, root = root, rarity = maxRarity(data), tier = tier, route = routeIndex }
			)
		end
	end
	return list
end

-- Velocidade de perseguição extra conforme a raridade da melhor criatura na carga.
function Aliens.rarityBonus(rarity: number): number
	return cfg.ChasePerRarity * (rarity - 1)
end

-- Como foi o ataque: de onde veio, para onde o caçador ia virado, com que força (studs de
-- empurrão) e se mata (T-Rex).
export type Attack = { from: Vector3, forward: Vector3, power: number, deadly: boolean?, damage: number? }

-- Sem carga (na ida): o caçador ataca e empurra o jogador na direção do golpe. Se o empurrão o
-- levar para lá da borda, cai no espaço e volta à estação (Travel trata da queda); senão fica
-- derrubado no caminho por um instante e pode fugir. Sem "attack" (disco voador) vai sempre
-- para fora, pela borda mais próxima.
local function knockOff(
	player: Player,
	root: BasePart,
	who: string,
	attack: Attack?,
	lostCargo: boolean?
): boolean
	local character = player.Character
	if not character then
		return false
	end
	local index = World.routeAt(root.Position, 6) or 1
	local r = Config.World.Routes[index]
	local pos = root.Position
	local out: Vector3
	local off = true
	if attack then
		local away = Vector3.new(pos.X - attack.from.X, 0, pos.Z - attack.from.Z)
		local dir = attack.forward * 0.7 + (if away.Magnitude > 0.05 then away.Unit else Vector3.zero)
		dir = if dir.Magnitude > 0.05 then dir.Unit else attack.forward
		local landing = pos + dir * attack.power
		off = not World.routeContains(index, landing, 1.5)
		out = if off
			then landing + dir * 6 + Vector3.new(0, 4, 0)
			else Vector3.new(
				math.clamp(landing.X, r.Min.X + 1.5, r.Max.X - 1.5),
				pos.Y,
				math.clamp(landing.Z, r.Min.Y + 1.5, r.Max.Y - 1.5)
			)
	elseif r.Axis == "Z" then
		local mid = (r.Min.X + r.Max.X) / 2
		local side = if pos.X >= mid then 1 else -1
		local edge = if side > 0 then r.Max.X else r.Min.X
		out = Vector3.new(edge + side * Config.Travel.KnockDistance, pos.Y + 6, pos.Z)
	else
		local mid = (r.Min.Y + r.Max.Y) / 2
		local side = if pos.Z >= mid then 1 else -1
		local edge = if side > 0 then r.Max.Y else r.Min.Y
		out = Vector3.new(pos.X, pos.Y + 6, edge + side * Config.Travel.KnockDistance)
	end
	protectedUntil[player] = os.clock() + Config.Travel.KnockProtect
	Carry.sound(root, "Knock")
	Stats.notify(
		player,
		if lostCargo and off
			then `{who} atirou você para fora da rota e a carga voltou para o planeta!`
			elseif lostCargo then `{who} atacou e você perdeu a carga! Ela voltou para o planeta.`
			elseif off then `{who} atirou você para fora da rota! De volta à estação...`
			else `{who} atacou e derrubou você! Levante-se e fuja!`,
		Color3.fromRGB(255, 120, 90)
	)
	-- Voo curto em arco; fora da borda a gravidade faz o resto, no caminho cai e levanta-se.
	local start = character:GetPivot()
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	-- O golpe tira vida (Config.Hunters.PushDamage); sem vida, morre e renasce na estação.
	if attack and attack.damage and humanoid and humanoid.Health > 0 then
		humanoid:TakeDamage(attack.damage)
	end
	task.spawn(function()
		local steps = 12
		local arc = if off then 5 else 3
		for i = 1, steps do
			if not character.Parent then
				return
			end
			local k = i / steps
			local p = start.Position:Lerp(out, k) + Vector3.new(0, math.sin(k * math.pi) * arc, 0)
			local tumble = if off then k * 2 else math.sin(k * math.pi) * 0.9
			character:PivotTo(CFrame.new(p) * start.Rotation * CFrame.Angles(tumble, 0, 0))
			task.wait(0.03)
		end
		if not off and humanoid and humanoid.Health > 0 then
			humanoid.PlatformStand = true -- fica no chão um instante
			task.wait(0.8)
			if humanoid.Parent then
				humanoid.PlatformStand = false
			end
		end
	end)
	return true
end

-- Última morte para um chefe (para o "Reviver"): carga que levava e onde estava.
local lastDeath: { [Player]: { cargo: { any }, at: CFrame, time: number } } = {}

-- Ataque mortal (T-Rex): o jogador morre e renasce na estação; a carga volta para o planeta.
local function kill(player: Player, who: string): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local data = Stats.data(player)
	if not humanoid or humanoid.Health <= 0 or not data then
		return false
	end
	protectedUntil[player] = os.clock() + Config.Travel.KnockProtect
	-- Guarda o sítio e a carga: durante uns segundos pode "Reviver" (Robux) e voltar com tudo.
	local root = Stats.root(player)
	if root then
		lastDeath[player] = { cargo = table.clone(data.Cargo), at = root.CFrame, time = os.clock() }
		for _, product in Config.Monetization.Products do
			if (product :: any).Revive and product.Id ~= 0 then
				player:SetAttribute(
					"ReviverAte",
					workspace:GetServerTimeNow() + Config.Monetization.ReviveWindow
				)
			end
		end
	end
	local hadCargo = #data.Cargo > 0
	if hadCargo then
		table.clear(data.Cargo)
		Stats.publish(player)
	end
	Stats.notify(
		player,
		if hadCargo
			then `{who} devorou você! A carga voltou para o planeta.`
			else `{who} devorou você! De volta à estação...`,
		Color3.fromRGB(255, 70, 70)
	)
	humanoid.Health = 0
	return true
end

-- Reviver (comprado com Robux, Shop): devolve a carga perdida na última morte para um chefe e
-- põe o jogador de volta no sítio, com uns segundos de proteção para fugir.
function Aliens.revive(player: Player)
	local death = lastDeath[player]
	local data = Stats.data(player)
	lastDeath[player] = nil
	player:SetAttribute("ReviverAte", 0)
	if not death or not data then
		return
	end
	if #data.Cargo == 0 then
		for _, c in death.cargo do
			table.insert(data.Cargo, c)
		end
		Stats.publish(player)
	end
	task.spawn(function()
		-- Espera pelo personagem novo (o jogador acabou de morrer).
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not humanoid or humanoid.Health <= 0 then
			character = player.CharacterAdded:Wait()
			task.wait(0.5)
		end
		if not character or not character.Parent then
			return
		end
		protectedUntil[player] = os.clock() + 8
		character:PivotTo(death.at + Vector3.new(0, 3, 0))
		player:SetAttribute("Teletransporte", os.clock())
		Stats.notify(
			player,
			"💖 Reviveu com a carga! Fuja: tem 8 segundos de proteção.",
			Color3.fromRGB(255, 200, 220)
		)
	end)
end

-- O caçador apanha o jogador: ataca-o e empurra-o (talvez para fora da rota). Se levava carga,
-- perde-a (volta para o planeta). Devolve true se apanhou. Ataque mortal: mata.
function Aliens.capture(player: Player, who: string, attack: Attack?): boolean
	local data = Stats.data(player)
	local root = Stats.root(player)
	if not data or not root or os.clock() < (protectedUntil[player] or 0) then
		return false
	end
	if isSafe(root.Position) then
		return false
	end
	if attack and attack.deadly then
		return kill(player, who)
	end
	local lostCargo = #data.Cargo > 0
	if lostCargo then
		table.clear(data.Cargo)
		Stats.publish(player)
		Carry.sound(root, "Caught")
	end
	return knockOff(player, root, who, attack, lostCargo)
end

-- Paralisia pela luz do disco ---------------------------------------------------------------
local paralyzed: { [Player]: { untilTime: number, sound: Sound?, glow: Highlight? } } = {}
local immuneUntil: { [Player]: number } = {}

local function release(player: Player)
	local state = paralyzed[player]
	paralyzed[player] = nil
	immuneUntil[player] = os.clock() + cfg.ParalyzeImmune
	player:SetAttribute("Paralisado", nil)
	if state then
		if state.sound then
			state.sound:Destroy()
		end
		if state.glow then
			state.glow:Destroy()
		end
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local data = Stats.data(player)
	if humanoid and humanoid.Health > 0 then
		humanoid.WalkSpeed = if data then Stats.speed(data) else 16
		humanoid.JumpHeight = 7.2
		humanoid.JumpPower = 50
	end
end

local function paralyze(player: Player, root: BasePart, message: string?, duration: number?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
	player:SetAttribute("Paralisado", true)
	local glow = Instance.new("Highlight")
	glow.FillColor = Color3.fromRGB(120, 255, 160)
	glow.FillTransparency = 0.55
	glow.OutlineColor = Color3.fromRGB(200, 255, 220)
	glow.Parent = character
	paralyzed[player] = {
		untilTime = os.clock() + (duration or cfg.ParalyzeTime),
		sound = Carry.sound(root, "Paralyze", true),
		glow = glow,
	}
	Stats.notify(
		player,
		message or "Paralisado pela luz do disco! Fuja da luz quando passar.",
		Color3.fromRGB(120, 255, 160)
	)
end

-- Quem está dentro do círculo de luz de um disco (e ainda não está preso nem protegido) fica
-- paralisado; quem já cumpriu o tempo é solto.
-- Paralisa um jogador por outro motivo (ex.: gelo da Dama-da-Geada). Devolve true se o prendeu.
function Aliens.freeze(player: Player, message: string, duration: number?): boolean
	if paralyzed[player] or os.clock() < (immuneUntil[player] or 0) then
		return false
	end
	local root = Stats.root(player)
	if not root then
		return false
	end
	paralyze(player, root, message, duration)
	return true
end

local function updateParalysis(now: number)
	for player, state in paralyzed do
		if now >= state.untilTime or not player.Parent then
			release(player)
		end
	end
	for _, player in Players:GetPlayers() do
		if paralyzed[player] or now < (immuneUntil[player] or 0) then
			continue
		end
		local root = Stats.root(player)
		if not root or not inRoute(root.Position) or isSafe(root.Position) then
			continue
		end
		for _, alien in aliens do
			local d = root.Position - alien.Pos
			if Vector3.new(d.X, 0, d.Z).Magnitude <= cfg.BeamRadius and d.Y < 0 then
				paralyze(player, root)
				break
			end
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	updateParalysis(now)
	local targets = Aliens.targets()

	for _, alien in aliens do
		local chasing: Target? = nil
		-- Config.Aliens.Chases = false: o disco não persegue; só passeia ao acaso e o foco de luz
		-- paralisa quem estiver debaixo dele.
		if cfg.Chases and now >= alien.CooldownUntil then
			local best = cfg.DetectRange
			for _, t in targets do
				if not t.tier.Disc or t.route ~= 1 then
					continue
				end
				local d = (t.root.Position - alien.Pos).Magnitude
				if d < best then
					best = d
					chasing = t
				end
			end
		end

		local goal: Vector3
		local speed: number
		if chasing then
			goal = chasing.root.Position + Vector3.new(0, 2, 0)
			speed = (cfg.ChaseSpeed + Aliens.rarityBonus(chasing.rarity)) * chasing.tier.Speed
		else
			if not alien.Target or (alien.Target - alien.Pos).Magnitude < 3 then
				alien.Target = patrolPoint()
			end
			goal = alien.Target :: Vector3
			speed = if now < alien.CooldownUntil then cfg.PatrolSpeed * 0.3 else cfg.PatrolSpeed
		end

		local delta = goal - alien.Pos
		local dist = delta.Magnitude
		if dist > 0.01 then
			alien.Pos += delta.Unit * math.min(dist, speed * dt)
		end
		alien.Spin += dt * (if chasing then 6 else 2)
		-- Foco sempre aceso, a pulsar; mais forte a perseguir.
		local pulse = 0.05 * math.sin(now * 5)
		alien.Beam.Transparency = (if chasing then 0.7 else 0.82) + pulse
		alien.Model:PivotTo(CFrame.new(alien.Pos) * CFrame.Angles(0, alien.Spin, 0))
		alien.Spot.CFrame = CFrame.new(alien.Pos.X, Config.World.Height + 0.08, alien.Pos.Z)
			* CFrame.Angles(0, 0, math.pi / 2)
		alien.Spot.Transparency = 0.45 + pulse

		if chasing and (chasing.root.Position - alien.Pos).Magnitude <= cfg.CatchRange then
			local ok, result = pcall(Aliens.capture, chasing.player, "O disco voador")
			if not ok then
				warn(`[Aliens] erro ao capturar {chasing.player.Name}: {result}`)
			elseif result then
				alien.CooldownUntil = os.clock() + cfg.CooldownAfterCatch
				alien.Target = nil
			end
		end
	end
end

function Aliens.start()
	local refs = World.get()
	for i = 1, cfg.Count do
		local model, beam = buildSaucer(i)
		local pos = patrolPoint()
		model:PivotTo(CFrame.new(pos))
		model.Parent = refs.Folder
		local spot = Instance.new("Part")
		spot.Name = "FocoDoDisco"
		spot.Shape = Enum.PartType.Cylinder
		spot.Size = Vector3.new(0.12, cfg.BeamRadius * 2, cfg.BeamRadius * 2)
		spot.Material = Enum.Material.Neon
		spot.Color = Color3.fromRGB(120, 255, 160)
		spot.Anchored = true
		spot.CastShadow = false
		noCollide(spot)
		spot.Parent = refs.Folder
		table.insert(aliens, {
			Model = model,
			Beam = beam,
			Spot = spot,
			Pos = pos,
			Target = nil,
			CooldownUntil = 0,
			Spin = rng:NextNumber(0, math.pi * 2),
		})
	end

	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn(`[Aliens] erro: {err}`)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		protectedUntil[player] = nil
		lastDeath[player] = nil
		paralyzed[player] = nil
		immuneUntil[player] = nil
	end)
end

return Aliens
