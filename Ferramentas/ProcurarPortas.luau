--!strict
-- ProcurarPortas: ajuda a achar as peças da porta num modelo com muitas peças. Só lê e escreve no
-- Output: não muda nada no jogo.
--
-- Como usar (Command Bar do Studio, menu View > Command Bar):
--   1. Mudar NOME (abaixo) para o nome do modelo em ServerStorage > Cenario.
--   2. Copiar este ficheiro todo para a Command Bar e carregar em Enter.
--   3. Opcional: arrastar uma cópia do modelo para o Workspace, Alt + clique no vidro da porta (seleciona
--      a peça e não o modelo todo) e correr outra vez: aparece o caminho exato das peças selecionadas.

local NOME = "OfficeBuilding"
local PALAVRAS = { "door", "porta", "entr", "gate", "glass", "vidro", "lobby" }

local Selection = game:GetService("Selection")
local ServerStorage = game:GetService("ServerStorage")

local function hasWord(text: string): boolean
	local lower = string.lower(text)
	for _, w in PALAVRAS do
		if string.find(lower, w, 1, true) then
			return true
		end
	end
	return false
end

local function count(inst: Instance): number
	local n = if inst:IsA("BasePart") then 1 else 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

print("========== ProcurarPortas ==========")

-- 1. Peças selecionadas (Alt + clique no vidro).
local picked = Selection:Get()
if #picked > 0 then
	print("Selecionado:")
	for _, inst in picked do
		local parent = inst.Parent
		print(`   {inst:GetFullName()}  ({inst.ClassName}; grupo: {parent and parent.Name or "-"})`)
	end
end

-- 2. Nomes que parecem de porta dentro do modelo.
-- Procura primeiro em ServerStorage > Cenario e, se não estiver lá, no Workspace.
local folder = ServerStorage:FindFirstChild("Cenario")
local model = folder and folder:FindFirstChild(NOME)
if not model or not model:IsA("Model") then
	model = workspace:FindFirstChild(NOME)
	if model and model:IsA("Model") then
		print(`{NOME} não está em ServerStorage > Cenario: uso o do Workspace`)
	else
		print(`Não achei {NOME} em ServerStorage > Cenario nem no Workspace`)
		return
	end
end
assert(model and model:IsA("Model"), "modelo em falta")
local shown = 0
print(`Nomes parecidos com porta em {NOME}:`)
for _, d in model:GetDescendants() do
	if hasWord(d.Name) and shown < 40 then
		shown += 1
		local size = if d:IsA("BasePart")
			then `tamanho {math.floor(d.Size.X)} x {math.floor(d.Size.Y)} x {math.floor(d.Size.Z)}`
			else `{count(d)} peças`
		print(`   {d:GetFullName()}  ({d.ClassName}, {size})`)
	end
end
if shown == 0 then
	print("   nenhum")
end

-- 3. Tamanho do modelo e os nomes de peças mais usados.
local cf, ext = model:GetBoundingBox()
local bottom = cf.Position.Y - ext.Y / 2
print(`Tamanho do modelo: {math.floor(ext.X)} x {math.floor(ext.Y)} x {math.floor(ext.Z)} studs`)
local names: { [string]: number } = {}
for _, d in model:GetDescendants() do
	if d:IsA("BasePart") then
		names[d.Name] = (names[d.Name] or 0) + 1
	end
end
local list = {}
for n, c in names do
	table.insert(list, { n = n, c = c })
end
table.sort(list, function(a, b)
	return a.c > b.c
end)
local top = {}
for i = 1, math.min(25, #list) do
	table.insert(top, `{list[i].n} ({list[i].c})`)
end
print(`Nomes das peças (quantas): {table.concat(top, ", ")}`)

-- 4. Vidros (material Glass ou meio transparentes) na parte de baixo do modelo, por grupo.
local band = math.max(ext.Y * 0.3, 15)
local groups: { [Instance]: { n: number, lo: number, hi: number, name: string } } = {}
for _, d in model:GetDescendants() do
	if
		d:IsA("BasePart")
		and (d.Material == Enum.Material.Glass or (d.Transparency > 0.05 and d.Transparency < 0.98))
		and d.Position.Y - bottom < band
	then
		local parent = d.Parent :: Instance
		local g = groups[parent] or { n = 0, lo = math.huge, hi = -math.huge, name = d.Name }
		groups[parent] = g
		g.n += 1
		local y = d.Position.Y - bottom
		g.lo, g.hi = math.min(g.lo, y), math.max(g.hi, y)
	end
end
print(`Vidros até {math.floor(band)} studs do fundo, por grupo:`)
shown = 0
for parent, g in groups do
	if shown < 25 then
		shown += 1
		print(
			`   {parent:GetFullName()}: {g.n} vidro(s) "{g.name}", de {math.floor(g.lo)} a {math.floor(g.hi)} studs de altura`
		)
	end
end
if shown == 0 then
	print("   nenhum")
end
print("====================================")
