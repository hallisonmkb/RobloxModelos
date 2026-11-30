--!strict
-- Idioma: mostra o jogo no idioma do jogador. O jogo está todo escrito em português; este módulo
-- vigia os textos que aparecem (painéis, letreiros do mundo, botões de ação, avisos) e troca cada
-- um pelo da tabela shared/Traducoes. Não é preciso mexer no resto do código: quem escreve um
-- texto escreve-o em português, como sempre.
--
-- Idioma do jogador = o da conta Roblox: português fica como está, espanhol vê espanhol e todos
-- os outros veem inglês. Para experimentar no Studio, na Command Bar (com o jogo a correr):
--   game.Players.LocalPlayer:SetAttribute("IdiomaTeste", "en")   -- ou "es", ou "pt"
-- O que não estiver na tabela fica em português.

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Traducoes = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Traducoes"))

local Idioma = {}

local player = Players.LocalPlayer

-- Coluna de cada idioma em Traducoes (1 = português).
local COLUMN: { [string]: number } = { en = 2, es = 3 }

type Pattern = {
	match: string, -- padrão Lua feito do texto em português
	size: number, -- letras fixas (os mais específicos são tentados primeiro)
	specs: { [string]: string }, -- parte ({1}, {2}…) → "", "t" ou "d"
	order: { string }, -- a que parte corresponde cada captura, pela ordem
	target: string, -- texto no idioma do jogador
}

local lang = "pt"
local exact: { [string]: string } = {}
local patterns: { Pattern } = {}
local cache: { [string]: string } = {}
local cacheSize = 0

-- Para repor os textos ao trocar de idioma: o que cada objeto tinha em português e o que
-- lá pusemos (para não confundir a nossa escrita com um texto novo do jogo).
local sources: { [Instance]: { [string]: string } } = {}
local outputs: { [Instance]: { [string]: string } } = {}

local function escape(text: string): string
	return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

local lookup: (text: string) -> string?

-- Nome de criatura: "Lizard Comum (Dourada)" → traduz a raridade e a variante, mantém a espécie.
local function describe(value: string): string
	local name, rarity, variant = value:match("^(.-) (%S+) %((.-)%)$")
	if name and exact[rarity] then
		return `{name} {exact[rarity]} ({exact[variant] or variant})`
	end
	name, rarity = value:match("^(.-) (%S+)$")
	if name and exact[rarity] then
		return `{name} {exact[rarity]}`
	end
	return value
end

local function part(value: string, spec: string): string
	if spec == "t" then
		return lookup(value) or value
	elseif spec == "d" then
		return describe(value)
	end
	return value
end

function lookup(text: string): string?
	local direct = exact[text]
	if direct then
		return direct
	end
	for _, p in patterns do
		local caps = table.pack(string.match(text, p.match))
		if caps[1] ~= nil then
			local values: { [string]: string } = {}
			for i, id in p.order do
				values[id] = tostring(caps[i])
			end
			return (
				p.target:gsub("{(%d+):?(%a*)}", function(id: string, _spec: string)
					return part(values[id] or "", p.specs[id] or "")
				end)
			)
		end
	end
	return nil
end

local function translate(text: string): string
	if lang == "pt" then
		return text
	end
	local known = cache[text]
	if known then
		return known
	end
	local out = lookup(text)
	if not out and text:find("\n", 1, true) then
		-- Texto em várias linhas: traduz linha a linha.
		local lines = text:split("\n")
		for i, line in lines do
			lines[i] = lookup(line) or line
		end
		out = table.concat(lines, "\n")
	end
	local result = out or text
	-- Os textos com números mudam sempre: a memória é limpa de vez em quando para não crescer.
	if cacheSize > 3000 then
		table.clear(cache)
		cacheSize = 0
	end
	cache[text] = result
	cacheSize += 1
	return result
end

local function build(newLang: string)
	lang = newLang
	table.clear(exact)
	table.clear(patterns)
	table.clear(cache)
	cacheSize = 0
	local column = COLUMN[newLang]
	if not column then
		return
	end
	for _, row in Traducoes do
		local source = row[1]
		local target = row[column] or source
		if not source:find("{%d", 1) then
			exact[source] = target
			continue
		end
		local order: { string } = {}
		local specs: { [string]: string } = {}
		local size = 0
		local match = "^"
		local at = 1
		while true do
			local from, to, id, spec = source:find("{(%d+):?(%a*)}", at)
			if not from or not to then
				break
			end
			local fixed = source:sub(at, from - 1)
			size += #fixed
			match ..= escape(fixed) .. "(.-)"
			table.insert(order, id :: string)
			specs[id :: string] = spec :: string
			at = to + 1
		end
		local tail = source:sub(at)
		size += #tail
		match ..= escape(tail) .. "$"
		table.insert(patterns, { match = match, size = size, specs = specs, order = order, target = target })
	end
	-- Os mais específicos primeiro ("⭐ Nível {1} · máximo" antes de "⭐ Nível {1}").
	table.sort(patterns, function(a, b)
		return a.size > b.size
	end)
end

-- Propriedades de texto de cada tipo de objeto.
local function propsOf(obj: Instance): { string }?
	if obj:IsA("TextLabel") or obj:IsA("TextButton") then
		return { "Text" }
	elseif obj:IsA("TextBox") then
		return { "PlaceholderText" }
	elseif obj:IsA("ProximityPrompt") then
		return { "ActionText", "ObjectText" }
	end
	return nil
end

local function apply(obj: Instance, prop: string)
	local value = (obj :: any)[prop]
	if type(value) ~= "string" or value == "" then
		return
	end
	local mine = outputs[obj]
	if mine and mine[prop] == value then
		return -- fomos nós que escrevemos isto
	end
	-- Texto com formatação (cores dentro do texto): fica como está.
	if
		(obj:IsA("TextLabel") or obj:IsA("TextButton"))
		and (obj :: any).RichText
		and value:find("<", 1, true)
	then
		return
	end
	local src = sources[obj] or {}
	sources[obj] = src
	src[prop] = value
	local out = translate(value)
	local outs = outputs[obj] or {}
	outputs[obj] = outs
	outs[prop] = out
	if out ~= value then
		if obj:IsA("GuiObject") then
			-- Já está traduzido por nós: o Roblox não deve tentar traduzir por cima.
			obj.AutoLocalize = false
		end
		(obj :: any)[prop] = out
	end
end

local function watch(obj: Instance)
	local props = propsOf(obj)
	if not props or sources[obj] then
		return
	end
	sources[obj] = {}
	for _, prop in props do
		apply(obj, prop)
		obj:GetPropertyChangedSignal(prop):Connect(function()
			local ok, err = pcall(apply, obj, prop)
			if not ok then
				warn(`[Idioma] erro ao traduzir {obj:GetFullName()}: {err}`)
			end
		end)
	end
	obj.Destroying:Connect(function()
		sources[obj] = nil
		outputs[obj] = nil
	end)
end

-- Idioma da conta: português fica como está, espanhol vê espanhol, os outros veem inglês.
local function wanted(): string
	local test = player:GetAttribute("IdiomaTeste")
	local id = if type(test) == "string" and test ~= "" then test else LocalizationService.RobloxLocaleId
	local code = id:lower():sub(1, 2)
	if code == "pt" or code == "es" then
		return code
	end
	return "en"
end

-- Troca de idioma com o jogo a correr: repõe o português e traduz tudo de novo.
local function refresh()
	local newLang = wanted()
	if newLang == lang then
		return
	end
	build(newLang)
	for obj, props in sources do
		for prop, value in props do
			local outs = outputs[obj] or {}
			outputs[obj] = outs
			local out = translate(value)
			outs[prop] = out
			pcall(function()
				(obj :: any)[prop] = out
			end)
		end
	end
end

function Idioma.start()
	build(wanted())
	local playerGui = player:WaitForChild("PlayerGui")
	for _, root in { playerGui :: Instance, workspace :: Instance } do
		for _, d in root:GetDescendants() do
			watch(d)
		end
		root.DescendantAdded:Connect(watch)
	end
	LocalizationService:GetPropertyChangedSignal("RobloxLocaleId"):Connect(refresh)
	player:GetAttributeChangedSignal("IdiomaTeste"):Connect(refresh)
end

return Idioma
