--!strict
-- DevTools: ajudas para testar no Studio. Só funciona dentro do Roblox Studio
-- (RunService:IsStudio()); num servidor do jogo publicado não faz nada.
-- - Config.Dev.StudioCredits: completa os Créditos do jogador até este valor ao entrar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local CurrencyService = require(Services:WaitForChild("CurrencyService")) :: any

local DevTools = {}

function DevTools.start()
	if not RunService:IsStudio() then
		return
	end
	local target = tonumber((Config :: any).Dev and (Config :: any).Dev.StudioCredits) or 0
	if target <= 0 then
		return
	end
	Stats.onLoaded(function(player, _data)
		local have = CurrencyService.get(player)
		if have < target then
			CurrencyService.add(player, target - have, true)
			print(`[DevTools] Studio: {player.Name} recebeu {target - have} Créditos de teste`)
			task.delay(3, function()
				Stats.notify(
					player,
					"Modo de teste (Studio): Créditos para experimentar tudo.",
					Color3.fromRGB(255, 220, 90)
				)
			end)
		end
	end)
end

return DevTools
