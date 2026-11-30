--!strict
-- Carry: o que o personagem do jogador faz e leva com ele, visível para todos.
-- - Poses: o servidor marca-as no Humanoid e cada cliente desenha-as (R6 e R15):
--   "dig" (agachado a cavar com a broca), "deposit" (braços esticados a entregar),
--   "carry" (braços à frente a segurar uma criatura).
-- - Broca na mão direita enquanto cava (com a ponta a girar).
-- - Cápsula de vidro nas costas com as criaturas sujas da carga.
-- - Criatura revelada nos braços, a caminho do zoo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))
local Stats = require(script.Parent:WaitForChild("Stats"))

local Carry = {}

local poses: { [Player]: { kind: string, untilTime: number? } } = {}
local digging: { [Player]: { drill: Model, bitWeld: Weld, dust: ParticleEmitter? } } = {}
local DIRT = Color3.fromRGB(110, 85, 60)

-- Som do jogo (Config.Sounds) dentro de uma peça: ouve-se a partir dali, mais baixo ao longe.
-- Se não for em loop, apaga-se sozinho no fim.
function Carry.sound(parent: Instance, key: string, looped: boolean?): Sound?
	local s = (Config.Sounds :: any)[key]
	if not s then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "Som" .. key
	sound.SoundId = `rbxassetid://{s.Id}`
	sound.Volume = s.Volume
	sound.Looped = looped == true
	sound.RollOffMaxDistance = 80
	sound.Parent = parent
	sound:Play()
	if not looped then
		task.delay(8, function()
			sound:Destroy()
		end)
	end
	return sound
end

local function upperTorso(character: Model): BasePart?
	return (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
end

-- Solda uma peça ao personagem mantendo a posição atual.
local function attach(base: BasePart, part: BasePart)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	local weld = Instance.new("Weld")
	weld.Part0 = base
	weld.Part1 = part
	weld.C0 = base.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
end

-- Poses ---------------------------------------------------------------------------------------
-- O servidor só marca a pose no Humanoid (atributos "Pose" e "PoseStart"); cada cliente
-- desenha-a em todas as personagens (Poses no games/<jogo>/client), a 60 fps, em R6 ou R15.

local function setPoseAttributes(character: Model?, kind: string?)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:SetAttribute("Pose", kind)
		humanoid:SetAttribute("PoseStart", if kind then workspace:GetServerTimeNow() else nil)
	end
end

-- Começa uma pose (duration = nil: fica até Carry.stopPose ou outra pose).
function Carry.pose(player: Player, kind: string, duration: number?)
	local character = player.Character
	if not character then
		return
	end
	poses[player] = { kind = kind, untilTime = if duration then os.clock() + duration else nil }
	setPoseAttributes(character, kind)
end

function Carry.stopPose(player: Player, kind: string?)
	local state = poses[player]
	if state and (kind == nil or state.kind == kind) then
		poses[player] = nil
		setPoseAttributes(player.Character, nil)
		-- Se ainda tem uma criatura nos braços, volta à pose de carregar.
		local data = Stats.data(player)
		if data and data.Carrying and data.Carrying ~= false then
			Carry.pose(player, "carry")
		end
	end
end

-- Broca e escavação ---------------------------------------------------------------------------

local function buildDrill(): (Model, BasePart, BasePart)
	local model = Instance.new("Model")
	model.Name = "Broca"
	local function part(
		name: string,
		size: Vector3,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.Anchored = true
		p.CanCollide = false
		p.Parent = model
		return p
	end
	local body =
		part("Corpo", Vector3.new(0.7, 0.7, 1.6), Color3.fromRGB(255, 190, 40), Enum.Material.SmoothPlastic)
	local grip =
		part("Pega", Vector3.new(0.35, 1.0, 0.35), Color3.fromRGB(40, 40, 45), Enum.Material.SmoothPlastic)
	grip.CFrame = body.CFrame * CFrame.new(0, -0.6, 0.35)
	local bit = part(
		"Ponta",
		Vector3.new(1.4, 0.3, 0.3),
		Color3.fromRGB(190, 195, 205),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	-- Cilindro com o eixo (X) a apontar para a frente da broca (-Z).
	bit.CFrame = body.CFrame * CFrame.new(0, 0, -1.4) * CFrame.Angles(0, math.rad(90), 0)
	local tip = part(
		"Bico",
		Vector3.new(0.18, 0.18, 0.18),
		Color3.fromRGB(120, 255, 200),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	tip.CFrame = bit.CFrame * CFrame.new(-0.72, 0, 0)
	model.PrimaryPart = body
	return model, body, bit
end

-- Liga/desliga a escavação: pose, broca na mão, virado para o monte e poeira.
function Carry.dig(player: Player, on: boolean, moundPos: Vector3?)
	local current = digging[player]
	if current then
		current.drill:Destroy()
		if current.dust then
			current.dust.Enabled = false
			local dustPart = current.dust.Parent
			task.delay(1.5, function()
				if dustPart then
					dustPart:Destroy()
				end
			end)
		end
		digging[player] = nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not on then
		Carry.stopPose(player, "dig")
		local data = Stats.data(player)
		if humanoid and data then
			humanoid.WalkSpeed = Stats.speed(data)
		end
		if humanoid then
			humanoid.AutoRotate = true
			humanoid:SetAttribute("Cavando", nil)
		end
		return
	end
	if not character or not humanoid then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	if not root or not hand then
		return
	end

	-- Vira-se para o monte e fica parado enquanto cava.
	if moundPos then
		local flatTarget = Vector3.new(moundPos.X, root.Position.Y, moundPos.Z)
		if (flatTarget - root.Position).Magnitude > 0.5 then
			root.CFrame = CFrame.lookAt(root.Position, flatTarget)
		end
	end
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0
	humanoid:SetAttribute("Cavando", true)
	Carry.pose(player, "dig")

	-- Broca na mão direita, a apontar para baixo e para a frente.
	local drill, body, bit = buildDrill()
	drill:PivotTo(hand.CFrame * CFrame.new(0, -0.45, -0.3) * CFrame.Angles(math.rad(-60), 0, 0))
	for _, p in drill:GetDescendants() do
		if p:IsA("BasePart") and p ~= bit then
			attach(hand, p)
		end
	end
	-- A ponta fica presa ao corpo da broca com um Weld que roda (a girar).
	bit.Anchored = false
	bit.Massless = true
	bit.CanCollide = false
	local bitWeld = Instance.new("Weld")
	bitWeld.Part0 = body
	bitWeld.Part1 = bit
	bitWeld.C0 = body.CFrame:ToObjectSpace(bit.CFrame)
	bitWeld.Parent = bit
	drill.Parent = character
	-- Broca a zumbir e terra a saltar (os sons vão com a broca e param quando ela sai da mão).
	Carry.sound(body, "Drill", true)
	Carry.sound(body, "Dirt", true)

	-- Poeira a sair do monte.
	local dust: ParticleEmitter? = nil
	if moundPos then
		local holder = Instance.new("Part")
		holder.Name = "PoeiraEscavacao"
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.Transparency = 1
		holder.Size = Vector3.new(3, 0.2, 3)
		holder.Position = moundPos + Vector3.new(0, 1.5, 0)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(DIRT)
		emitter.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1.6) })
		emitter.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		emitter.Lifetime = NumberRange.new(0.6, 1.2)
		emitter.Rate = 40
		emitter.Speed = NumberRange.new(4, 8)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.Acceleration = Vector3.new(0, -12, 0)
		emitter.Parent = holder
		holder.Parent = workspace
		dust = emitter
	end
	digging[player] = { drill = drill, bitWeld = bitWeld, dust = dust }
end

-- Cápsula de carga nas costas -----------------------------------------------------------------

-- A Mochila-Jato (do fato) e a cápsula de carga não cabem as duas nas costas: com carga, a
-- mochila fica escondida (e sem jato); volta quando a carga é entregue no laboratório.
function Carry.showJetpack(character: Model, visible: boolean)
	local suit = character:FindFirstChild("FatoAstronauta")
	if not suit then
		return
	end
	for _, d in suit:GetDescendants() do
		if
			d:IsA("BasePart") and (d.Name == "MochilaJato" or d.Name == "LuzMochila" or d.Name == "BocalJato")
		then
			d.Transparency = if visible then 0 else 1
		elseif d:IsA("ParticleEmitter") and d.Name == "FogoJato" and not visible then
			d.Enabled = false
		end
	end
end

function Carry.refreshCargo(player: Player)
	local character = player.Character
	local torso = character and upperTorso(character)
	if not character or not torso then
		return
	end
	local old = character:FindFirstChild("CapsulaDeCarga")
	if old then
		old:Destroy()
	end
	local data = Stats.data(player)
	local count = if data then #data.Cargo else 0
	Carry.showJetpack(character, count == 0)
	if count == 0 then
		return
	end
	local model = Instance.new("Model")
	model.Name = "CapsulaDeCarga"
	local base = torso.CFrame * CFrame.new(0, 0.1, 0.85)
	local glass = Instance.new("Part")
	glass.Name = "Vidro"
	glass.Shape = Enum.PartType.Cylinder
	glass.Size = Vector3.new(1.9, 1.15, 1.15)
	glass.CFrame = base * CFrame.Angles(0, 0, math.rad(90))
	glass.Material = Enum.Material.Glass
	glass.Transparency = 0.55
	glass.Color = Color3.fromRGB(150, 230, 255)
	glass.Parent = model
	for _, y in { 1.0, -1.0 } do
		local cap = Instance.new("Part")
		cap.Name = "Tampa"
		cap.Shape = Enum.PartType.Cylinder
		cap.Size = Vector3.new(0.18, 1.25, 1.25)
		cap.CFrame = base * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90))
		cap.Material = Enum.Material.Metal
		cap.Color = Color3.fromRGB(90, 95, 110)
		cap.Parent = model
	end
	for i = 1, math.min(count, 4) do
		local blob = Instance.new("Part")
		blob.Name = "CriaturaSuja"
		blob.Shape = Enum.PartType.Ball
		blob.Size = Vector3.one * 0.55
		blob.CFrame = base * CFrame.new(((i % 2) - 0.5) * 0.35, -0.65 + (i - 1) * 0.4, 0)
		blob.Material = Enum.Material.Ground
		blob.Color = DIRT
		blob.Parent = model
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			attach(torso, p)
		end
	end
	model.Parent = character
end

-- Entrega no laboratório: bolas de terra voam do jogador para o tanque.
function Carry.deposit(player: Player, tankPos: Vector3, count: number)
	local character = player.Character
	local torso = character and upperTorso(character)
	Carry.pose(player, "deposit", 0.9)
	if not torso then
		return
	end
	Carry.sound(torso, "Deposit")
	for i = 1, math.min(count, 4) do
		task.delay((i - 1) * 0.15, function()
			local blob = Instance.new("Part")
			blob.Shape = Enum.PartType.Ball
			blob.Size = Vector3.one * 0.6
			blob.Material = Enum.Material.Ground
			blob.Color = DIRT
			blob.Anchored = true
			blob.CanCollide = false
			blob.CanQuery = false
			blob.Position = torso.Position + torso.CFrame.LookVector * 1.2
			blob.Parent = workspace
			local tween =
				TweenService:Create(blob, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Position = tankPos })
			tween:Play()
			tween.Completed:Connect(function()
				blob:Destroy()
			end)
		end)
	end
end

-- Criatura revelada nos braços ----------------------------------------------------------------

function Carry.setHeld(player: Player, creature: Creatures.Creature?)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("CriaturaNosBracos")
	if old then
		old:Destroy()
	end
	if not creature then
		Carry.stopPose(player, "carry")
		player:SetAttribute("CarryingName", nil)
		return
	end
	local torso = upperTorso(character)
	if not torso then
		return
	end
	local model = Creatures.build(creature, CFrame.new())
	model.Name = "CriaturaNosBracos"
	model:ScaleTo(model:GetScale() * 0.5)
	-- Nos braços sem brilho nem luz (só o modelo).
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("Sparkles") then
			d:Destroy()
		end
	end
	-- À frente do peito, virada para a frente do jogador e encostada (sem atravessar o corpo):
	-- a caixa da criatura começa logo à frente da caixa do tronco.
	model:PivotTo(torso.CFrame)
	local box, size = model:GetBoundingBox()
	local target = torso.CFrame * CFrame.new(0, -0.15, -(torso.Size.Z / 2 + size.Z / 2 + 0.25))
	model:PivotTo(model:GetPivot() + (target.Position - box.Position))
	-- Só a raiz se prende ao tronco; o resto já pende dela pelas juntas (e continua a mexer).
	local root = model.PrimaryPart
	if root then
		attach(torso, root)
	end
	model.Parent = character
	player:SetAttribute("CarryingName", Creatures.describe(creature))
	Carry.pose(player, "carry")
end

-- Arranque ------------------------------------------------------------------------------------

function Carry.start()
	RunService.Heartbeat:Connect(function(dt)
		-- A broca gira; as poses temporárias (entregar) acabam sozinhas.
		for _, d in digging do
			d.bitWeld.C0 *= CFrame.Angles(dt * 25, 0, 0)
		end
		local now = os.clock()
		for player, state in poses do
			if state.untilTime and now >= state.untilTime then
				Carry.stopPose(player, state.kind)
			end
		end
	end)

	local function watch(player: Player)
		player:GetAttributeChangedSignal("CargoCount"):Connect(function()
			Carry.refreshCargo(player)
		end)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.5)
			poses[player] = nil
			Carry.refreshCargo(player)
			local data = Stats.data(player)
			if data and data.Carrying and data.Carrying ~= false then
				Carry.setHeld(player, data.Carrying)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		poses[player] = nil
		local d = digging[player]
		if d and d.dust and d.dust.Parent then
			(d.dust.Parent :: Instance):Destroy()
		end
		digging[player] = nil
	end)
end

return Carry
