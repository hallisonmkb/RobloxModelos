--!strict
-- Rebirth: renascer. Com todas as melhorias no máximo, o jogador pode pagar (Config.Rebirth) para
-- recomeçar as melhorias do nível 1 em troca de um bónus de renda permanente, que soma a cada
-- renascimento. É o gasto "sem fim" do jogo: o preço sobe de cada vez.
-- Volta ao início: as melhorias (e com elas os planetas desbloqueados e o espaço do zoo) e os
-- Créditos. Fica: os animais (os que não cabem no espaço ficam guardados, sem render, e voltam
-- quando o espaço for comprado de novo), o nível e o XP, os fatos, os animais descobertos e o
-- que foi comprado com Robux. O botão está na Loja (client/ShopUI); tudo é decidido aqui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Zoo = require(script.Parent:WaitForChild("Zoo"))
local Travel = require(script.Parent:WaitForChild("Travel"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local CurrencyService = require(Services:WaitForChild("CurrencyService")) :: any

local Rebirth = {}

local cfg = Config.Rebirth

-- Preço do próximo renascimento (sobe de cada vez).
function Rebirth.cost(count: number): number
	return math.floor(cfg.BaseCost * cfg.CostGrowth ^ count)
end

-- Todas as melhorias estão no nível máximo?
local function maxed(data: any): boolean
	for _, system in Config.Upgrades.Order do
		local level = Stats.level(data, system)
		if level < #(Config.Upgrades :: any)[system].Levels then
			return false
		end
	end
	return true
end

local function rebirth(player: Player)
	local data = Stats.data(player)
	if not data then
		return
	end
	local d = data :: any
	local count = tonumber(d.Rebirths) or 0
	if not maxed(data) then
		Stats.notify(
			player,
			"Para renascer, ponha primeiro todas as melhorias no nível máximo.",
			Color3.fromRGB(255, 180, 60)
		)
		return
	end
	local cost = Rebirth.cost(count)
	if not CurrencyService.spend(player, cost) then
		local missing = cost - CurrencyService.get(player)
		Stats.notify(
			player,
			`Faltam {Zoo.formatNumber(missing)} CR para renascer.`,
			Color3.fromRGB(255, 180, 60)
		)
		return
	end
	-- Recomeça: Créditos a zero e melhorias no nível 1.
	local left = CurrencyService.get(player)
	if left > 0 then
		CurrencyService.spend(player, left)
	end
	for _, system in Config.Upgrades.Order do
		d.Upgrades[system] = 1
	end
	d.Rebirths = count + 1
	Stats.publish(player)
	Travel.applySpeed(player)
	Zoo.render(player)
	local bonus = math.floor(d.Rebirths * cfg.IncomeBonus * 100)
	Stats.notify(
		player,
		`♻️ Renasceu! Renascimento {d.Rebirths}: o zoo rende +{bonus}% para sempre. As melhorias recomeçam.`,
		Color3.fromRGB(255, 225, 120)
	)
end

function Rebirth.start()
	Remotes.onServer("Renascer", 1, function(player)
		local ok, err = pcall(rebirth, player)
		if not ok then
			warn(`[Rebirth] erro ao renascer ({player.Name}): {err}`)
		end
	end)
end

return Rebirth
