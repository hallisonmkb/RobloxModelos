--!strict
-- Cold: frio do Glacius (Config.Cold). De Interval em Interval segundos, quem está no planeta sem
-- uma roupa térmica (Config.Suits[...].Thermal, a Roupa Polar) perde um pouco de vida:
-- - fora da nevasca, Damage, sem descer abaixo de MinHealth (o frio sozinho não mata);
-- - durante a nevasca (atributo do Workspace "Nevasca"), BlizzardDamage, e pode matar (perde a carga).
-- O ecrã pisca azul em vez de vermelho (atributo do jogador "DamageColor", lido pelo cliente do
-- kit) e as bordas do ecrã ficam geladas enquanto o atributo "Congelando" estiver ligado.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Stats = require(script.Parent:WaitForChild("Stats"))

local Cold = {}

local cfg = Config.Cold
local lastNotice: { [Player]: number } = {}

local function onColdPlanet(root: BasePart): boolean
	local planet = Config.Planets[cfg.Planet]
	local offset = root.Position - planet.Center
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= planet.Radius + 10 and math.abs(offset.Y) < 60
end

local function isProtected(data: any): boolean
	local suit = data.Suit and (Config.Suits :: any)[data.Suit]
	return suit ~= nil and suit.Thermal == true
end

local function tick()
	local blizzard = workspace:GetAttribute("Nevasca") == true
	for _, player in Players:GetPlayers() do
		local data = Stats.data(player)
		local root = Stats.root(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local freezing = data ~= nil
			and root ~= nil
			and humanoid ~= nil
			and humanoid.Health > 0
			and onColdPlanet(root)
			and not isProtected(data)
		if player:GetAttribute("Congelando") ~= freezing then
			player:SetAttribute("Congelando", freezing)
		end
		if not freezing or not humanoid or not data then
			continue
		end

		local now = os.clock()
		if now - (lastNotice[player] or 0) > 25 then
			lastNotice[player] = now
			local price = Config.Suits.Polar.Price
			Stats.notify(
				player,
				`Está a congelar! A Roupa Polar ({price} CR, na Loja) protege do frio.`,
				cfg.Color
			)
		end

		-- O cliente pinta o próximo flash de dano de azul.
		player:SetAttribute("DamageColor", cfg.Color)
		if blizzard then
			local health = humanoid.Health - cfg.BlizzardDamage
			if health <= 0 and #data.Cargo > 0 then
				table.clear(data.Cargo)
				Stats.publish(player)
				Stats.notify(player, "A nevasca congelou-o e a carga perdeu-se na neve!", cfg.Color)
			end
			humanoid.Health = math.max(health, 0)
		elseif humanoid.Health > cfg.MinHealth then
			humanoid.Health = math.max(humanoid.Health - cfg.Damage, cfg.MinHealth)
		end
		task.delay(0.6, function()
			if player.Parent then
				player:SetAttribute("DamageColor", nil)
			end
		end)
	end
end

function Cold.start()
	task.spawn(function()
		while true do
			task.wait(cfg.Interval)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[Cold] erro: {err}`)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastNotice[player] = nil
	end)
end

return Cold
