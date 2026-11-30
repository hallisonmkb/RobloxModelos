--!strict
-- Shop: loja de consumíveis (Créditos) e compras com Robux.
-- - Comprar (remote "Comprar", key): consumíveis pagos com Créditos (Config.Shop; hoje nenhum).
-- - Robux: produtos (Config.Monetization.Products) entregues em ProcessReceipt, uma só vez por
--   recibo (data.Purchases); passes (Config.Monetization.Passes) confirmados ao entrar e ao comprar.
-- Tudo é decidido aqui no servidor; o cliente só pede.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Zoo = require(script.Parent:WaitForChild("Zoo"))
local Animals = require(script.Parent:WaitForChild("Animals"))
local Aliens = require(script.Parent:WaitForChild("Aliens"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local CurrencyService = require(Services:WaitForChild("CurrencyService")) :: any

local Shop = {}

local function items(data: any): { [string]: number }
	data.Items = data.Items or {}
	return data.Items
end

local function buy(player: Player, key: any)
	local data = Stats.data(player)
	local item = if type(key) == "string" then (Config.Shop :: any)[key] else nil
	if not data or not item or not table.find(Config.Shop.Order, key) then
		return
	end
	if not CurrencyService.spend(player, item.Price) then
		Stats.notify(
			player,
			`Faltam {item.Price - CurrencyService.get(player)} CR para comprar: {item.Label}.`,
			Color3.fromRGB(255, 180, 60)
		)
		return
	end
	local bag = items(data)
	bag[key] = (bag[key] or 0) + 1
	Stats.publish(player)
	Stats.notify(player, `Comprou: {item.Label} (tem {bag[key]}).`, Color3.fromRGB(120, 230, 160))
end

-- Robux ---------------------------------------------------------------------------------------

local function productById(id: number): any
	for _, p in Config.Monetization.Products do
		if p.Id ~= 0 and p.Id == id then
			return p
		end
	end
	-- Criaturas do catálogo: uma compra = uma criatura dessa espécie.
	for species, productId in Config.Catalogo.Products do
		if productId ~= 0 and productId == id then
			-- Animal (pasta Animals): o seu planeta e a sua raridade.
			local animal = Animals.info(species)
			if animal then
				return {
					Key = "Catalogo_" .. species,
					Label = species,
					Species = species,
					Planet = math.max(animal.Planet, 1),
					Rarity = animal.Rarity,
				}
			end
		end
	end
	return nil
end

local function grant(player: Player, data: any, product: any)
	if product.Credits then
		-- Seconds: o saco acompanha a renda do zoo, para valer a pena em qualquer altura do jogo.
		local byIncome = math.floor(Stats.zooIncome(data) * (product.Seconds or 0))
		CurrencyService.add(player, math.max(product.Credits, byIncome))
	end
	if product.Items then
		local bag = items(data)
		for key, n in product.Items do
			bag[key] = (bag[key] or 0) + n
		end
	end
	if product.Species then
		-- Criatura do catálogo: é revelada já limpa e fica à espera no laboratório.
		Zoo.reveal(player, {
			Species = product.Species,
			Rarity = product.Rarity or Config.Catalogo.Rarity,
			Variant = 1,
			Planet = product.Planet,
		})
	end
	if product.LevelUp then
		-- Sobe já para o nível seguinte (fica com o XP exato desse nível).
		local _, _, nextXp = Stats.playerLevel(data)
		if nextXp then
			data.XP = nextXp
		end
	end
	if product.XP then
		data.XP = Stats.xp(data) + product.XP
	end
	if product.Once then
		data.OnceBought = data.OnceBought or {}
		data.OnceBought[product.Key] = true
	end
	if product.Revive then
		Aliens.revive(player)
	end
	if product.FinishLab then
		for _, entry in data.Lab do
			entry.ReadyAt = os.time()
		end
	end
	Stats.publish(player)
	Stats.notify(player, `Obrigado pela compra: {product.Label}!`, Color3.fromRGB(255, 220, 90))
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and Stats.data(player)
	local product = productById(receipt.ProductId)
	if not player or not data or not product then
		-- O jogador saiu ou os dados não carregaram: o Roblox tenta outra vez mais tarde.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.Purchases = data.Purchases or {}
	if data.Purchases[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local ok, err = pcall(grant, player, data, product)
	if not ok then
		warn(`[Shop] erro ao entregar {product.Key} a {player.Name}: {err}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.Purchases[receipt.PurchaseId] = true
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function refreshPasses(player: Player)
	local data = Stats.data(player)
	if not data then
		return
	end
	data.Passes = data.Passes or {}
	for _, pass in Config.Monetization.Passes do
		if pass.Id ~= 0 then
			local ok, owns =
				pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.Id)
			if ok then
				data.Passes[pass.Key] = owns == true
			else
				warn(`[Shop] não consegui confirmar o passe {pass.Key} de {player.Name}: {owns}`)
			end
		end
	end
	Stats.publish(player)
end

function Shop.start()
	Remotes.onServer("Comprar", 4, function(player, key)
		local ok, err = pcall(buy, player, key)
		if not ok then
			warn(`[Shop] erro na compra ({player.Name}): {err}`)
		end
	end)

	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased then
			for _, pass in Config.Monetization.Passes do
				if pass.Id == passId then
					local data = Stats.data(player)
					if data then
						data.Passes = data.Passes or {}
						data.Passes[pass.Key] = true
						Stats.publish(player)
						Stats.notify(player, `Passe ativado: {pass.Label}!`, Color3.fromRGB(255, 220, 90))
					end
				end
			end
		end
	end)

	Stats.onLoaded(function(player, _data)
		task.spawn(refreshPasses, player)
	end)
end

return Shop
