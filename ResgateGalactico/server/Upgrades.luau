--!strict
-- Upgrades: terminais de melhoria na estação (Nave, Broca, Laboratório, Vitrine).
-- O preço vem sempre da Config e é cobrado no servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Zoo = require(script.Parent:WaitForChild("Zoo"))
local Travel = require(script.Parent:WaitForChild("Travel"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local CurrencyService = require(Services:WaitForChild("CurrencyService")) :: any

local MAX_DISTANCE = 16

local Upgrades = {}

local function onUpgrade(player: Player, system: string, console: BasePart)
	local data = Stats.data(player)
	local root = Stats.root(player)
	if not data or not root or (root.Position - console.Position).Magnitude > MAX_DISTANCE then
		return
	end
	local def = (Config.Upgrades :: any)[system]
	local level = Stats.level(data, system)
	local nextInfo = def.Levels[level + 1]
	if not nextInfo then
		Stats.notify(player, `{def.Label} já está no nível máximo!`, Color3.fromRGB(200, 200, 220))
		return
	end
	-- As melhorias compram-se por níveis: cada uma pede um nível do jogador (Config.Nivel).
	local need = Stats.upgradeGate(level + 1)
	if (Stats.playerLevel(data)) < need then
		Stats.notify(
			player,
			`{def.Label} nível {level + 1} pede o nível {need}. Entregue criaturas ou suba de nível na Loja.`,
			Color3.fromRGB(255, 180, 60)
		)
		return
	end
	if not CurrencyService.spend(player, nextInfo.Price) then
		local missing = nextInfo.Price - CurrencyService.get(player)
		Stats.notify(
			player,
			`Faltam {Zoo.formatNumber(missing)} CR para melhorar: {def.Label}.`,
			Color3.fromRGB(255, 180, 60)
		)
		return
	end
	data.Upgrades[system] = level + 1
	Stats.publish(player)
	if system == "Nave" then
		Travel.applySpeed(player)
	elseif system == "Vitrine" then
		Zoo.addMissing(player)
	end
	Stats.notify(player, `{def.Label}: nível {level + 1}!`, Color3.fromRGB(120, 255, 160))
end

function Upgrades.start()
	for system, prompt in World.get().UpgradePrompts do
		local console = prompt.Parent :: BasePart
		prompt.Triggered:Connect(function(player)
			local ok, err = pcall(onUpgrade, player, system, console)
			if not ok then
				warn(`[Upgrades] erro ao melhorar {system} ({player.Name}): {err}`)
			end
		end)
	end
end

return Upgrades
