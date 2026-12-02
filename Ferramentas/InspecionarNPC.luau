--!strict
-- InspecionarNPC: diz como são feitos os bonecos (NPC) de uma pasta, para se saber como os pôr a
-- andar. Só lê e escreve no Output: não muda nada no jogo.
--
-- Como usar (Command Bar do Studio, menu View > Command Bar, com o Play parado):
--   1. Mudar PASTA (abaixo) se os bonecos não estiverem em ServerStorage > NPC.
--   2. Copiar este ficheiro todo para a Command Bar e carregar em Enter.
--   3. Copiar do Output as linhas entre "===== InspecionarNPC =====" e o fim.
-- Os bonecos que ainda estiverem soltos no Workspace também aparecem (marcados "no Workspace").

local PASTA = "NPC"

local ServerStorage = game:GetService("ServerStorage")

local function inspect(model: Model, where: string)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local parts, meshParts, anchored, motors, welds, bones = 0, 0, 0, 0, 0, 0
	local accessories, scripts, sounds = 0, {}, 0
	local hasAnimator, hasAnimController = false, false
	local clothes = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d:IsA("MeshPart") then
				meshParts += 1
			end
			if d.Anchored then
				anchored += 1
			end
		elseif d:IsA("Motor6D") then
			motors += 1
		elseif d:IsA("Weld") or d:IsA("WeldConstraint") then
			welds += 1
		elseif d:IsA("Bone") then
			bones += 1
		elseif d:IsA("Accessory") then
			accessories += 1
		elseif d:IsA("LuaSourceContainer") then
			table.insert(scripts, `{d.Name} ({d.ClassName})`)
		elseif d:IsA("Sound") then
			sounds += 1
		elseif d:IsA("Animator") then
			hasAnimator = true
		elseif d:IsA("AnimationController") then
			hasAnimController = true
		elseif d:IsA("Shirt") or d:IsA("Pants") or d:IsA("BodyColors") or d:IsA("HumanoidDescription") then
			table.insert(clothes, d.ClassName)
		end
	end
	local _, size = model:GetBoundingBox()
	local rig = "sem Humanoid"
	if humanoid then
		rig =
			`{humanoid.RigType.Name}, HipHeight {string.format("%.2f", humanoid.HipHeight)}, WalkSpeed {humanoid.WalkSpeed}`
	end
	local body = if model:FindFirstChild("UpperTorso")
		then "tem UpperTorso (corpo R15)"
		elseif model:FindFirstChild("Torso") then "tem Torso (corpo R6)"
		else "sem Torso nem UpperTorso"
	local root = model:FindFirstChild("HumanoidRootPart")
	local primary = model.PrimaryPart
	print(`--- {model.Name} ({where})`)
	print(`    Humanoid: {rig}; {body}`)
	print(
		`    HumanoidRootPart: {if root then "sim" else "NÃO"}; PrimaryPart: {if primary
			then primary.Name
			else "nenhuma"}`
	)
	print(
		`    Peças: {parts} ({meshParts} MeshPart, {anchored} ancoradas); Motor6D: {motors}; soldas: {welds}; ossos: {bones}`
	)
	print(
		`    Acessórios: {accessories}; roupa: {if #clothes > 0
			then table.concat(clothes, ", ")
			else "nenhuma"}; sons: {sounds}`
	)
	print(
		`    Animator: {if hasAnimator then "sim" else "não"}; AnimationController: {if hasAnimController
			then "sim"
			else "não"}`
	)
	print(`    Scripts: {if #scripts > 0 then table.concat(scripts, ", ") else "nenhum"}`)
	print(`    Tamanho: {string.format("%.1f x %.1f x %.1f", size.X, size.Y, size.Z)} studs`)
end

print("===== InspecionarNPC =====")
local count = 0
local folder = ServerStorage:FindFirstChild(PASTA)
if folder then
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			inspect(child, `ServerStorage > {PASTA}`)
			count += 1
		end
	end
else
	print(`Não achei ServerStorage > {PASTA}`)
end
for _, child in workspace:GetChildren() do
	if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
		inspect(child, "no Workspace")
		count += 1
	end
end
print(`===== fim: {count} modelos =====`)
