--!strict
-- Foto: "modo foto" para tirar capturas limpas (capas e ícones do jogo). A tecla P esconde tudo o
-- que é texto por cima da imagem: os painéis e botões do jogo, os letreiros do mundo ("SALTE!",
-- "LABORATÓRIO", nomes das criaturas…), o nome por cima dos personagens, o chat e a lista de
-- jogadores. Carregar em P outra vez repõe tudo como estava. É só visual e só neste cliente.

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Foto = {}

local KEY = Enum.KeyCode.P
local player = Players.LocalPlayer

local active = false
-- O que foi escondido (para repor só o que estava visível antes).
local hidden: { [Instance]: boolean } = {}
local names: { [Humanoid]: Enum.HumanoidDisplayDistanceType } = {}
local watching: { RBXScriptConnection } = {}

local function hide(inst: Instance)
	if inst:IsA("ScreenGui") or inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
		-- Os SurfaceGui ficam: são ecrãs e placas do cenário, fazem parte da imagem.
		if inst:IsA("SurfaceGui") then
			return
		end
		if inst.Enabled then
			hidden[inst] = true
			inst.Enabled = false
		end
	elseif inst:IsA("Humanoid") then
		names[inst] = inst.DisplayDistanceType
		inst.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

local function setCore(enabled: boolean)
	-- No arranque o Roblox pode ainda não aceitar o pedido: não é grave, tenta-se e segue.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, enabled)
	end)
end

local function turnOn()
	active = true
	local playerGui = player:WaitForChild("PlayerGui")
	for _, root in { playerGui :: Instance, workspace :: Instance } do
		for _, d in root:GetDescendants() do
			hide(d)
		end
		-- Letreiros que apareçam depois (uma criatura que nasce, um aviso) também ficam escondidos.
		table.insert(watching, root.DescendantAdded:Connect(hide))
	end
	setCore(false)
end

local function turnOff()
	active = false
	for _, c in watching do
		c:Disconnect()
	end
	table.clear(watching)
	for inst in hidden do
		if inst.Parent then
			(inst :: any).Enabled = true
		end
	end
	table.clear(hidden)
	for humanoid, mode in names do
		if humanoid.Parent then
			humanoid.DisplayDistanceType = mode
		end
	end
	table.clear(names)
	setCore(true)
end

function Foto.start()
	UserInputService.InputBegan:Connect(function(input, typing)
		-- A escrever no chat, o P é uma letra.
		if typing or input.KeyCode ~= KEY then
			return
		end
		local ok, err = pcall(if active then turnOff else turnOn)
		if not ok then
			warn(`[Foto] erro ao trocar o modo foto: {err}`)
		end
	end)
end

return Foto
