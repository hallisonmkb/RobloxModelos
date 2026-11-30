--!strict
-- Travel: portais da estação para os planetas (pagos, com desbloqueio), teleporte de volta (grátis, só sem carga),
-- velocidade de andar (nível da Nave) e quedas no espaço.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Carry = require(script.Parent:WaitForChild("Carry"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local CurrencyService = require(Services:WaitForChild("CurrencyService")) :: any

local PORTAL_DISTANCE = 20

local Travel = {}

local function teleport(player: Player, cf: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cf)
		-- O cliente (dono da física do personagem) para a queda e o giro e põe-no de pé.
		player:SetAttribute("Teletransporte", os.clock())
	end
end

-- O jogador já pode ir a este planeta? (Config.Planets[i].Unlock, ex.: { Nave = 2 })
function Travel.unlocked(player: Player, planetIndex: number): boolean
	local unlock = (Config.Planets[planetIndex] :: any).Unlock
	if not unlock then
		return true
	end
	local data = Stats.data(player)
	if not data then
		return false
	end
	for system, level in unlock do
		if (Stats.level(data, system)) < level then
			return false
		end
	end
	return true
end

function Travel.lockedNotice(player: Player, planetIndex: number)
	local planet = Config.Planets[planetIndex] :: any
	local need = planet.Unlock and planet.Unlock.Nave or 2
	Stats.notify(
		player,
		`{planet.Name} está bloqueada: melhore a Mochila-Jato para o nível {need} na estação.`,
		Color3.fromRGB(255, 180, 60)
	)
end

-- Aplica a velocidade da Nave ao personagem.
function Travel.applySpeed(player: Player)
	local data = Stats.data(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if data and humanoid then
		humanoid.WalkSpeed = Stats.speed(data)
	end
end

local function onFall(player: Player)
	local data = Stats.data(player)
	if data and #data.Cargo > 0 then
		table.clear(data.Cargo)
		Stats.publish(player)
		Stats.notify(
			player,
			"Você caiu no espaço e a carga voltou para o planeta!",
			Color3.fromRGB(255, 90, 90)
		)
	end
	teleport(player, World.get().StationSpawn)
end

function Travel.start()
	local refs = World.get()

	for index, prompt in refs.PortalPrompts do
		prompt.Triggered:Connect(function(player)
			local ok, err = pcall(function()
				local root = Stats.root(player)
				local ring = prompt.Parent :: BasePart
				if not root or (root.Position - ring.Position).Magnitude > PORTAL_DISTANCE then
					return
				end
				if not Travel.unlocked(player, index) then
					Travel.lockedNotice(player, index)
					return
				end
				-- O portal é pago; a pé pela rota é de graça (mas com ETs).
				local price = Config.Travel.PortalPrice[index] or 0
				if price > 0 and not CurrencyService.spend(player, price) then
					local missing = price - CurrencyService.get(player)
					Stats.notify(
						player,
						`Faltam {missing} CR para o portal. Ou vá a pé pela rota (cuidado com os ETs)!`,
						Color3.fromRGB(255, 180, 60)
					)
					return
				end
				Carry.sound(ring, "Teleport")
				teleport(player, refs.PlanetSpawns[index])
				Carry.sound(root, "Teleport")
			end)
			if not ok then
				warn(`[Travel] erro no portal ({player.Name}): {err}`)
			end
		end)
	end

	for _, prompt in refs.ReturnPrompts do
		prompt.Triggered:Connect(function(player)
			local data = Stats.data(player)
			if not data or not Stats.root(player) then
				return
			end
			if #data.Cargo > 0 then
				Stats.notify(
					player,
					"Com carga, só dá para voltar pela rota. Cuidado com os ETs!",
					Color3.fromRGB(255, 180, 60)
				)
				return
			end
			local root = Stats.root(player) :: BasePart
			Carry.sound(prompt.Parent :: Instance, "Teleport")
			teleport(player, refs.StationSpawn)
			Carry.sound(root, "Teleport")
		end)
	end

	-- Quem ainda não desbloqueou um planeta e entra a pé na rota dele volta para a estação.
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				local root = Stats.root(player)
				if root then
					-- Folga de 6 studs: a ponta da rota encosta à borda da estação.
					local routeIndex = World.routeAt(root.Position, -6)
					local planet = if routeIndex then Config.World.Routes[routeIndex].Planet else nil
					if planet and not Travel.unlocked(player, planet) then
						Travel.lockedNotice(player, planet)
						teleport(player, refs.StationSpawn)
					end
				end
			end
		end
	end)

	Stats.onLoaded(function(player, _data)
		Stats.publish(player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 10)
			Travel.applySpeed(player)
		end)
		Travel.applySpeed(player)
	end)

	-- Quedas: quem cai muito abaixo do chão volta para a estação (e perde a carga).
	local limit = Config.World.Height - Config.World.FallLimit
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				local root = Stats.root(player)
				if root and root.Position.Y < limit then
					local ok, err = pcall(onFall, player)
					if not ok then
						warn(`[Travel] erro na queda de {player.Name}: {err}`)
					end
				end
			end
		end
	end)
end

return Travel
