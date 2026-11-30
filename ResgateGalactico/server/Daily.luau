--!strict
-- Daily: recompensa diária. Cada dia em que o jogador entra pode receber um prémio; em dias
-- seguidos o prémio cresce (Config.Daily.Rewards, 7 dias, e depois recomeça). Falhar um dia volta
-- ao dia 1. Os Créditos acompanham a renda do zoo, para o prémio valer a pena em qualquer altura
-- do jogo. O cliente (client/DailyUI) só mostra o painel e pede: tudo é decidido aqui.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local CurrencyService = require(Services:WaitForChild("CurrencyService")) :: any

local Daily = {}

local cfg = Config.Daily

-- Número do dia (UTC): muda à meia-noite UTC para todos.
local function today(): number
	return math.floor(os.time() / 86400)
end

-- Que dia da sequência (1 a #Rewards) o jogador pode receber agora; 0 = já recebeu hoje.
local function pending(data: any): number
	local last = tonumber(data.DailyDay) or 0
	local now = today()
	if last >= now then
		return 0
	end
	local streak = tonumber(data.DailyStreak) or 0
	-- Ontem recebeu: continua a sequência; senão recomeça.
	local nextDay = if last == now - 1 then streak + 1 else 1
	return (nextDay - 1) % #cfg.Rewards + 1
end

local function publish(player: Player, data: any)
	player:SetAttribute("DiarioDia", pending(data))
	player:SetAttribute("DiarioSeq", tonumber(data.DailyStreak) or 0)
	-- Créditos de cada dia com a renda atual (para o painel mostrar os valores certos).
	local income = Stats.zooIncome(data)
	local values = {}
	for _, reward in cfg.Rewards do
		table.insert(
			values,
			tostring(math.max(reward.Credits or 0, math.floor(income * (reward.Seconds or 0))))
		)
	end
	player:SetAttribute("DiarioCreditos", table.concat(values, "|"))
end

local function claim(player: Player)
	local data = Stats.data(player)
	if not data then
		return
	end
	local day = pending(data)
	if day == 0 then
		return
	end
	local reward = cfg.Rewards[day]
	local d = data :: any
	local last = tonumber(d.DailyDay) or 0
	d.DailyStreak = if last == today() - 1 then (tonumber(d.DailyStreak) or 0) + 1 else 1
	d.DailyDay = today()

	local parts = {}
	local credits = math.max(reward.Credits or 0, math.floor(Stats.zooIncome(data) * (reward.Seconds or 0)))
	if credits > 0 then
		CurrencyService.add(player, credits, true)
		table.insert(parts, `{credits} CR`)
	end
	if reward.Comida then
		d.Items = d.Items or {}
		d.Items.Comida = (d.Items.Comida or 0) + reward.Comida
		table.insert(parts, `{reward.Comida} refeições`)
	end
	if reward.XP then
		d.XP = Stats.xp(data) + reward.XP
		table.insert(parts, `{reward.XP} XP`)
	end
	Stats.publish(player)
	publish(player, data)
	Stats.notify(
		player,
		`🎁 Dia {day}: {table.concat(parts, " + ")}! Volte amanhã para o dia {day % #cfg.Rewards + 1}.`,
		Color3.fromRGB(255, 225, 120)
	)
end

function Daily.start()
	Remotes.onServer("Diario", 2, function(player)
		local ok, err = pcall(claim, player)
		if not ok then
			warn(`[Daily] erro ao dar a recompensa a {player.Name}: {err}`)
		end
	end)
	Stats.onLoaded(function(player, data)
		publish(player, data)
	end)
	-- A renda muda (os valores do painel também) e o dia pode virar com o jogador dentro do jogo.
	task.spawn(function()
		while true do
			task.wait(30)
			for _, player in Players:GetPlayers() do
				local data = Stats.data(player)
				if data then
					publish(player, data)
				end
			end
		end
	end)
end

return Daily
