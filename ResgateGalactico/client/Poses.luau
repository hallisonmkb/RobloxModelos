--!strict
-- Poses: desenha no cliente as poses que o servidor marca no Humanoid de cada personagem
-- (atributos "Pose" e "PoseStart"): "dig" (agachado a cavar com a broca), "deposit" (braços
-- esticados a entregar) e "carry" (braços à frente a segurar uma criatura).
-- Corre a cada frame para todas as personagens, por isso todos veem as poses de todos.
-- Funciona com os dois tipos de articulação do Roblox:
-- Motor6D (rigs clássicos) e AnimationConstraint (o sistema novo de articulações dos avatares):
-- a pose é escrita no Transform, no Stepped (depois do Animator e antes da física).
-- Em R6 só há ombros e ancas.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Poses = {}

-- Articulações encontradas (Motor6D ou AnimationConstraint; false = não existe neste avatar)
-- e as que a pose está a mexer agora.
type State = { joints: { [string]: Instance | false }, touched: { [Instance]: boolean }, warned: boolean }

local states: { [Humanoid]: State } = {}

-- Juntas R6 equivalentes. No R6 o membro roda à volta do Z da junta e o lado esquerdo tem
-- o sentido trocado.
local R6 = {
	RightShoulder = { part = "Right Arm", sign = 1 },
	LeftShoulder = { part = "Left Arm", sign = -1 },
	RightHip = { part = "Right Leg", sign = 1 },
	LeftHip = { part = "Left Leg", sign = -1 },
}

-- Em R15, a peça que cada junta mexe (o "filho" da articulação).
local R15_PART = {
	Waist = "UpperTorso",
	Neck = "Head",
	RightShoulder = "RightUpperArm",
	LeftShoulder = "LeftUpperArm",
	RightElbow = "RightLowerArm",
	LeftElbow = "LeftLowerArm",
	RightHip = "RightUpperLeg",
	LeftHip = "LeftUpperLeg",
	RightKnee = "RightLowerLeg",
	LeftKnee = "LeftLowerLeg",
}

-- Ângulos de cada pose: { junta R15, para a frente (x), para o lado (z) }.
local function poseFor(kind: string, t: number): { { any } }
	if kind == "dig" then
		-- Os braços sobem e empurram a broca para baixo, num ritmo forte.
		local s = math.sin(t * math.pi * 2 * 1.8)
		return {
			{ "Waist", -0.45 - 0.12 * s, 0 },
			{ "RightShoulder", 0.9 + 0.45 * s, 0.1 },
			{ "LeftShoulder", 1.0 + 0.45 * s, -0.35 },
			{ "RightElbow", 0.45 - 0.2 * s, 0 },
			{ "LeftElbow", 0.7 - 0.2 * s, 0 },
			{ "RightHip", 0.35, 0 },
			{ "LeftHip", 0.35, 0 },
			{ "RightKnee", -0.6, 0 },
			{ "LeftKnee", -0.6, 0 },
			{ "Neck", -0.25, 0 },
		}
	elseif kind == "deposit" then
		local k = math.clamp(t / 0.25, 0, 1)
		return {
			{ "RightShoulder", 1.35 * k, -0.15 * k },
			{ "LeftShoulder", 1.35 * k, 0.15 * k },
			{ "Waist", -0.12 * k, 0 },
		}
	elseif kind == "carry" then
		local k = math.clamp(t / 0.3, 0, 1)
		return {
			{ "RightShoulder", 1.05 * k, -0.35 * k },
			{ "LeftShoulder", 1.05 * k, 0.35 * k },
			{ "RightElbow", 0.85 * k, 0 },
			{ "LeftElbow", 0.85 * k, 0 },
			{ "Waist", 0.08 * k, 0 },
		}
	end
	return {}
end

-- Procura a articulação que mexe a peça "partName": um Motor6D ativo ou uma AnimationConstraint
-- (o sistema novo de articulações). Os dois têm a propriedade Transform.
local function findJoint(character: Model, partName: string): Instance?
	local part = character:FindFirstChild(partName)
	if not part then
		return nil
	end
	for _, d in character:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			if (a1 and a1.Parent == part) or (a0 and a0.Parent == part) then
				return d
			end
		end
	end
	for _, d in character:GetDescendants() do
		if d:IsA("Motor6D") and d.Part1 == part and d.Enabled then
			return d
		end
	end
	return nil
end

local function setTransform(joint: Instance, cf: CFrame)
	if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
		(joint :: any).Transform = cf
	end
end

-- Escreve a pose no Transform de cada articulação. Corre no Stepped, depois de o Animator
-- aplicar as animações e antes da física, por isso a pose ganha às animações normais.
local function update(humanoid: Humanoid, character: Model, kind: string, t: number)
	local state = states[humanoid]
	if not state then
		state = { joints = {}, touched = {}, warned = false }
		states[humanoid] = state
	end
	local isR6 = humanoid.RigType == Enum.HumanoidRigType.R6
	local touched: { [Instance]: boolean } = {}
	for _, entry in poseFor(kind, t) do
		local name, x, z = entry[1] :: string, entry[2] :: number, entry[3] :: number
		local partName: string?
		local rotation: CFrame
		if isR6 then
			local map = R6[name]
			if not map then
				continue
			end
			partName = map.part
			rotation = CFrame.Angles(0, 0, map.sign * x)
		else
			partName = R15_PART[name]
			rotation = CFrame.Angles(x, 0, z)
		end
		if not partName then
			continue
		end
		local cached = state.joints[name]
		if cached == nil then
			cached = findJoint(character, partName) or false
			state.joints[name] = cached
			if cached == false and not state.warned then
				state.warned = true
				warn(`[Poses] {character.Name}: não encontrei a articulação de "{partName}"`)
			end
		end
		if cached then
			local joint = cached :: Instance
			setTransform(joint, rotation)
			touched[joint] = true
		end
	end
	-- Articulações da pose anterior que esta não usa voltam ao normal.
	for joint in state.touched do
		if not touched[joint] then
			setTransform(joint, CFrame.identity)
		end
	end
	state.touched = touched
end

local function clear(humanoid: Humanoid)
	local state = states[humanoid]
	if state then
		for joint in state.touched do
			if joint.Parent then
				setTransform(joint, CFrame.identity)
			end
		end
		states[humanoid] = nil
	end
end

function Poses.start()
	RunService.Stepped:Connect(function()
		local now = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if character and humanoid then
				local kind = humanoid:GetAttribute("Pose")
				if type(kind) == "string" then
					local start = tonumber(humanoid:GetAttribute("PoseStart")) or now
					update(humanoid, character, kind, now - start)
				elseif states[humanoid] then
					clear(humanoid)
				end
			end
		end
		-- Esquece personagens que já não existem.
		for humanoid in states do
			if not humanoid.Parent then
				states[humanoid] = nil
			end
		end
	end)
end

return Poses
