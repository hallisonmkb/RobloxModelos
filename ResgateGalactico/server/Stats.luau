--!strict
-- Stats: funções comuns aos módulos do jogo (níveis de melhoria, atributos para a interface,
-- notificações e o evento "dados carregados").

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services:WaitForChild("DataService")) :: any
local Creatures = require(script.Parent:WaitForChild("Creatures"))
local Players = game:GetService("Players")

type Data = { [string]: any }

local Stats = {}

local notifyRemote = Remotes.get("Notify")

-- Informação do nível atual de uma melhoria ("Nave", "Broca", "Laboratorio", "Vitrine").
function Stats.level(data: Data, system: string): (number, any)
	local levels = (Config.Upgrades :: any)[system].Levels
	local level = math.clamp(math.floor(tonumber(data.Upgrades[system]) or 1), 1, #levels)
	return level, levels[level]
end

function Stats.capacity(data: Data): number
	local _, info = Stats.level(data, "Nave")
	local extra = if data.Passes and data.Passes.CargaExtra then 1 else 0
	return info.Capacity + extra
end

function Stats.speed(data: Data): number
	local _, info = Stats.level(data, "Nave")
	return info.Speed
end

function Stats.digTime(data: Data): number
	local _, info = Stats.level(data, "Broca")
	-- Passe Broca turbo (Robux): cava em metade do tempo.
	local turbo = if data.Passes and data.Passes.BrocaTurbo then 0.5 else 1
	return info.DigTime * turbo
end

function Stats.labTime(data: Data): number
	local _, info = Stats.level(data, "Laboratorio")
	return info.LabTime
end

function Stats.slots(data: Data): number
	local _, info = Stats.level(data, "Vitrine")
	return math.min(info.Slots, Config.Zoo.MaxSlots)
end

-- Esta chave de ZooSlots conta (dentro do espaço do zoo comprado)?
function Stats.slotActive(data: Data, key: string): boolean
	local n = tonumber(key) or math.huge
	return n <= Stats.slots(data)
end

-- Experiência total do jogador (saves antigos só tinham as entregas: valem 10 XP cada).
function Stats.xp(data: Data): number
	return math.max(tonumber(data.XP) or 0, (tonumber(data.Deliveries) or 0) * Config.Nivel.XpPerDelivery)
end

-- Nível do jogador (Config.Nivel): nível, XP em que esse nível começou e XP do nível seguinte
-- (nil no nível máximo).
function Stats.playerLevel(data: Data): (number, number, number?)
	local xp = Stats.xp(data)
	local levels = Config.Nivel.Levels
	local level = 1
	for i, need in levels do
		if xp >= need then
			level = i
		end
	end
	return level, levels[level], levels[level + 1]
end

-- Nível do jogador preciso para comprar (com Créditos) o nível "upgradeLevel" de uma melhoria.
function Stats.upgradeGate(upgradeLevel: number): number
	local gate = Config.Nivel.UpgradeGate
	return gate[math.min(upgradeLevel, #gate)]
end

-- Nível de perigo do jogador (Config.Difficulty): acompanha o nível do jogador, até ao último.
function Stats.danger(data: Data): (number, any)
	local index = math.min((Stats.playerLevel(data)), #Config.Difficulty)
	return index, Config.Difficulty[index]
end

-- Planetas com todos os animais descobertos (Config.Colecao): [planeta] = true. Não contam os
-- animais dos eventos (Planet = 0) nem os caçadores.
function Stats.completedPlanets(data: Data): { [number]: boolean }
	local total: { [number]: number } = {}
	local found: { [number]: number } = {}
	for name, info in (Config.Animals.Species :: any) :: { [string]: any } do
		if not info.Hunter and info.Planet > 0 then
			total[info.Planet] = (total[info.Planet] or 0) + 1
			if data.Discovered[name] then
				found[info.Planet] = (found[info.Planet] or 0) + 1
			end
		end
	end
	local done = {}
	for planet, count in total do
		done[planet] = (found[planet] or 0) >= count
	end
	return done
end

-- Renda total do zoo por segundo (sem o multiplicador da moeda).
function Stats.zooIncome(data: Data): number
	local total = 0
	for key, c in data.ZooSlots do
		if Stats.slotActive(data, key) then
			total += Creatures.income(c)
		end
	end
	if data.Passes and data.Passes.RendaX2 then
		total *= 2
	end
	if data.Passes and data.Passes.VIP then
		total *= 1 + Config.Monetization.VipIncome
	end
	-- Coleção: cada planeta com os animais todos descobertos dá renda extra.
	local complete = 0
	for _, done in Stats.completedPlanets(data) do
		if done then
			complete += 1
		end
	end
	total *= 1 + complete * Config.Colecao.IncomeBonus
	-- Renascimentos (Config.Rebirth): bónus de renda permanente por cada um.
	total *= 1 + (tonumber((data :: any).Rebirths) or 0) * Config.Rebirth.IncomeBonus
	return total
end

-- Quantas criaturas há no zoo (dentro do espaço comprado).
function Stats.zooCount(data: Data): number
	local count = 0
	for key in data.ZooSlots do
		if Stats.slotActive(data, key) then
			count += 1
		end
	end
	return count
end

-- Atributos lidos pela interface do cliente (só leitura; o servidor decide tudo).
function Stats.publish(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	player:SetAttribute("CargoCount", #data.Cargo)
	player:SetAttribute("CargoMax", Stats.capacity(data))
	player:SetAttribute("LabCount", #data.Lab)
	player:SetAttribute("ZooCount", Stats.zooCount(data))
	player:SetAttribute("ReadyCount", #data.Ready)
	-- Próxima criatura pronta no laboratório: nome e preço de venda (botão "Vender" do tanque).
	local nextReady = data.Ready[1]
	player:SetAttribute("ReadySellName", if nextReady then Creatures.describe(nextReady) else "")
	player:SetAttribute(
		"ReadySellPrice",
		if nextReady then math.floor(Creatures.income(nextReady) * Config.Creatures.SellMultiplier) else 0
	)
	player:SetAttribute("Carrying", data.Carrying ~= false and data.Carrying ~= nil)
	player:SetAttribute("ZooMax", Stats.slots(data))
	player:SetAttribute("Income", Stats.zooIncome(data))
	local discovered = 0
	for _ in data.Discovered do
		discovered += 1
	end
	player:SetAttribute("Discovered", discovered)
	-- Lista das espécies descobertas (o cliente mostra as amostras do índice em silhueta).
	local names = {}
	for name in data.Discovered do
		table.insert(names, name)
	end
	player:SetAttribute("Descobertas", table.concat(names, "|"))
	for key, count in data.Items or {} do
		player:SetAttribute("Item_" .. key, count)
	end
	for _, pass in Config.Monetization.Passes do
		player:SetAttribute("Pass_" .. pass.Key, data.Passes ~= nil and data.Passes[pass.Key] == true)
	end
	player:SetAttribute("Danger", (Stats.danger(data)))
	player:SetAttribute("Deliveries", tonumber(data.Deliveries) or 0)
	-- Compras únicas já feitas (ex.: Pacote de Iniciante): a Loja deixa de as mostrar.
	for _, product in Config.Monetization.Products do
		if (product :: any).Once then
			local bought = (data :: any).OnceBought
			player:SetAttribute("Unico_" .. product.Key, bought ~= nil and bought[product.Key] == true)
		end
	end
	player:SetAttribute("Rebirths", tonumber((data :: any).Rebirths) or 0)
	local playerLevel, levelBase, levelNext = Stats.playerLevel(data)
	player:SetAttribute("Nivel", playerLevel)
	player:SetAttribute("XP", Stats.xp(data))
	player:SetAttribute("XPBase", levelBase)
	player:SetAttribute("XPNext", levelNext or 0) -- 0 = nível máximo
	for _, system in Config.Upgrades.Order do
		player:SetAttribute("Lvl_" .. system, (Stats.level(data, system)))
	end
end

-- Mensagem rápida no ecrã do jogador.
function Stats.notify(player: Player, text: string, color: Color3?)
	notifyRemote:FireClient(player, text, color)
end

-- Chama callback(player, data) quando os dados carregam (e já para quem carregou antes).
function Stats.onLoaded(callback: (Player, Data) -> ())
	DataService.Loaded:Connect(function(player: Player, data: Data)
		local ok, err = pcall(callback, player, data)
		if not ok then
			warn(`[Stats] erro ao preparar {player.Name}: {err}`)
		end
	end)
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			task.spawn(callback, player, data)
		end
	end
end

function Stats.data(player: Player): Data?
	return DataService.get(player)
end

-- Personagem vivo e a sua HumanoidRootPart.
function Stats.root(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

return Stats
