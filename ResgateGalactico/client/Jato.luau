--!strict
-- Mochila-Jato: ao saltar sai fogo por baixo da mochila; no ar, cada toque em saltar dá mais
-- um impulso e, com a tecla presa, sobe (ver "Voo") enquanto houver combustível; a cair com o
-- direcional, plana até ao chão. No chão o combustível recarrega (cheio em RechargeTime s). A barra de combustível
-- aparece ao lado do personagem quando se usa e desaparece quando volta a estar cheia.
-- A física do personagem é do cliente, por isso o impulso é dado aqui; o servidor só acende o
-- fogo para todos verem (remote "Jato").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local Jato = {}

local player = Players.LocalPlayer
local cfg = (Config :: any).Jato

local humanoid: Humanoid? = nil
local airSince = 0
local fuel = 1 -- 0 a 1
local lastUse = 0

-- Voo: com a tecla de saltar presa, a mochila faz subir até acabar o combustível; com o
-- direcional voa para esse lado, com o corpo inclinado. A cair com o direcional, plana. A inclinação mexe na
-- junta da raiz do corpo (só no próprio ecrã).
local holdStart = 0
local lastFlame = 0
local tilt = Vector2.zero -- (frente/trás, lados) em radianos
local rootJoint: Motor6D? = nil
local rootBase = CFrame.identity

local function findRootJoint(character: Model)
	rootJoint = nil
	local lower = character:FindFirstChild("LowerTorso")
	local j = lower and lower:FindFirstChild("Root")
	if not j then
		local hrp = character:FindFirstChild("HumanoidRootPart")
		j = hrp and hrp:FindFirstChild("RootJoint")
	end
	if j and j:IsA("Motor6D") then
		rootJoint = j
		rootBase = j.C0
	end
end

-- Segundos de voo com o depósito cheio (melhoria "Tanque" na estação).
local function flyTime(): number
	local levels = (Config.Upgrades :: any).Tanque.Levels
	local level = math.clamp(tonumber(player:GetAttribute("Lvl_Tanque")) or 1, 1, #levels)
	return levels[level].FlyTime
end

-- Zonas onde o jato funciona (por cima delas): estação, praça dos zoos, caminhos e planetas. Fora
-- delas (no espaço) desliga-se, para não se fazer atalhos a voar por fora dos caminhos.
-- Passe Tanque infinito (Robux): o combustível não gasta.
local function drain(): number
	return if player:GetAttribute("Pass_TanqueInfinito") == true then 0 else 1
end

local function overWorld(pos: Vector3): boolean
	local function flatDist(a: Vector3, b: Vector3): number
		return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
	end
	local st = Config.World.Station
	if flatDist(pos, st.Center) <= st.Radius + 2 then
		return true
	end
	local zoo = Config.World.ZooArea
	if
		math.abs(pos.X - zoo.Center.X) <= zoo.Size.X / 2 + 2
		and math.abs(pos.Z - zoo.Center.Z) <= zoo.Size.Y / 2 + 2
	then
		return true
	end
	for _, route in Config.World.Routes do
		if
			pos.X >= route.Min.X - 2
			and pos.X <= route.Max.X + 2
			and pos.Z >= route.Min.Y - 2
			and pos.Z <= route.Max.Y + 2
		then
			return true
		end
	end
	for _, planet in Config.Planets do
		if flatDist(pos, planet.Center) <= planet.Radius + 4 then
			return true
		end
	end
	return false
end

-- A cair no espaço: abaixo do nível do chão e sem chão nenhum por baixo (atirado para fora do
-- caminho). Nas crateras dos planetas (abaixo do nível, mas com chão) o jato funciona.
local fallParams = RaycastParams.new()
fallParams.FilterType = Enum.RaycastFilterType.Exclude
local function fallingInSpace(root: BasePart): boolean
	if root.Position.Y >= Config.World.Height - 3 then
		return false
	end
	local character = player.Character
	fallParams.FilterDescendantsInstances = if character then { character } else {}
	return workspace:Raycast(root.Position, Vector3.new(0, -30, 0), fallParams) == nil
end

-- A voar num caminho não se sai pelos lados: perto da borda o movimento para fora é travado e
-- o jato puxa de volta para dentro (andar a pé e ser atirado por um caçador ficam como antes).
local function keepOnRoute(root: BasePart)
	local p = root.Position
	for _, route in Config.World.Routes do
		local alongX = route.Axis ~= "Z"
		local along = if alongX then p.X else p.Z
		local side = if alongX then p.Z else p.X
		local aMin = if alongX then route.Min.X else route.Min.Y
		local aMax = if alongX then route.Max.X else route.Max.Y
		local sMin = if alongX then route.Min.Y else route.Min.X
		local sMax = if alongX then route.Max.Y else route.Max.X
		if along >= aMin and along <= aMax and side >= sMin - 12 and side <= sMax + 12 then
			local v = root.AssemblyLinearVelocity
			local vs = if alongX then v.Z else v.X
			local edge = 1.5
			if side > sMax - edge then
				vs = math.min(vs, -(side - (sMax - edge)) * 4)
			elseif side < sMin + edge then
				vs = math.max(vs, ((sMin + edge) - side) * 4)
			else
				return
			end
			root.AssemblyLinearVelocity = if alongX
				then Vector3.new(v.X, v.Y, vs)
				else Vector3.new(vs, v.Y, v.Z)
			return
		end
	end
end

local function jumpHeld(h: Humanoid): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.Space)
		or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA)
		or h.Jump
end

-- Sons da Mochila-Jato (só no ecrã deste jogador): impulso, jato contínuo a voar e "acabou o
-- combustível". Ficam na raiz do personagem e são refeitos a cada personagem novo.
local jetSounds: { burst: Sound?, loop: Sound?, empty: Sound? } = {}
local lastEmptySound = 0

local function makeSound(key: string, parent: Instance, looped: boolean): Sound?
	local s = (Config.Sounds :: any)[key]
	if not s then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "Som" .. key
	sound.SoundId = `rbxassetid://{s.Id}`
	sound.Volume = if looped then 0 else s.Volume
	sound.Looped = looped
	sound:SetAttribute("Volume", s.Volume)
	sound.Parent = parent
	return sound
end

local function playEmpty()
	local now = os.clock()
	local s = jetSounds.empty
	if s and now - lastEmptySound > 0.8 then
		lastEmptySound = now
		s:Play()
	end
end

-- Jato contínuo: sobe o volume enquanto voa e desce devagar quando pára.
local function updateLoop(flying: boolean, dt: number)
	local s = jetSounds.loop
	if not s then
		return
	end
	local full = tonumber(s:GetAttribute("Volume")) or 0.35
	local target = if flying then full else 0
	s.Volume += (target - s.Volume) * math.min(1, dt * (if flying then 10 else 5))
	if flying and not s.IsPlaying then
		s:Play()
	elseif not flying and s.IsPlaying and s.Volume < 0.01 then
		s:Stop()
	end
end

local function flyStep(dt: number)
	local h = humanoid
	local now = os.clock()
	local wantTilt = Vector2.zero
	local flying = false
	if h and h.Health > 0 and airSince ~= 0 then
		local held = jumpHeld(h)
		if not held then
			holdStart = 0
		elseif holdStart == 0 then
			holdStart = now
		end
		local root = h.RootPart
		local cargo = (tonumber(player:GetAttribute("CargoCount")) or 0) > 0
		-- Abaixo do nível do chão (atirado para fora do caminho, a cair no espaço) o jato não
		-- funciona: senão dava para voar por baixo do caminho.
		local below = root ~= nil and (fallingInSpace(root) or not overWorld(root.Position))
		local free = not cargo and root ~= nil and not root.Anchored and not below
		local move = h.MoveDirection
		if root and free and held and now - holdStart >= cfg.HoldDelay and fuel > 0 then
			-- Tecla presa: o jato empurra para cima até acabar o combustível.
			fuel = math.max(0, fuel - dt / flyTime() * drain())
			flying = true
			if fuel <= 0 then
				playEmpty()
			end
			lastUse = now
			-- A gravidade deste frame é anulada primeiro (senão o jato só travava a queda).
			local v = root.AssemblyLinearVelocity
			local vy = v.Y + workspace.Gravity * dt
			local k = math.min(1, dt * cfg.RiseAccel)
			-- Para a frente: com o direcional voa FlyForward vezes mais depressa do que a andar.
			local flat = Vector3.new(v.X, 0, v.Z)
			if move.Magnitude > 0.05 then
				local target = move.Unit * h.WalkSpeed * cfg.FlyForward
				flat += (target - flat) * math.min(1, dt * 4)
			end
			-- Altura máxima (Config.Jato.MaxHeight acima do chão do mundo): perto do teto a subida
			-- abranda até parar, e fica a pairar. Sem isto, com muito combustível subia sem fim.
			local ceiling = Config.World.Height + cfg.MaxHeight
			local rise = cfg.RiseSpeed * math.clamp((ceiling - root.Position.Y) / 6, -1, 1)
			root.AssemblyLinearVelocity = Vector3.new(flat.X, vy + (rise - vy) * k, flat.Z)
			keepOnRoute(root)
			-- Inclina-se para onde vai (no espaço do próprio corpo).
			if move.Magnitude > 0.05 then
				local loc = root.CFrame:VectorToObjectSpace(move)
				wantTilt = Vector2.new(loc.Z, -loc.X) * cfg.Tilt
			end
			if now - lastFlame > 0.45 then
				lastFlame = now
				Remotes.get("Jato"):FireServer("jato")
			end
		elseif root and free and fuel > 0 and move.Magnitude > 0.05 and root.AssemblyLinearVelocity.Y < 0 then
			-- A cair com o direcional: plana (desce mais devagar e avança), a gastar combustível
			-- (mais devagar do que a subir). Sem combustível cai a direito.
			fuel = math.max(0, fuel - dt / (flyTime() * cfg.GlideDrain) * drain())
			lastUse = now
			local v = root.AssemblyLinearVelocity
			local k = math.min(1, dt * 4)
			-- Cai normalmente até chegar a GlideFall; daí para baixo a mochila trava a queda (anula a
			-- gravidade deste frame e aproxima-se de GlideFall aos poucos).
			local vy = v.Y
			if v.Y < -cfg.GlideFall then
				vy = v.Y + (-cfg.GlideFall - v.Y) * math.min(1, dt * 4) + workspace.Gravity * dt
			end
			local flat = Vector3.new(v.X, 0, v.Z)
			local target = move.Unit * cfg.GlideSpeed
			flat += (target - flat) * k
			root.AssemblyLinearVelocity = Vector3.new(flat.X, vy, flat.Z)
			keepOnRoute(root)
			local loc = root.CFrame:VectorToObjectSpace(move)
			wantTilt = Vector2.new(loc.Z, -loc.X) * cfg.GlideTilt
		end
	else
		holdStart = 0
	end
	-- Logo a seguir a um impulso do jato também não se sai pelos lados do caminho.
	local hum = humanoid
	local hroot = hum and hum.RootPart
	if hroot and airSince ~= 0 and now - lastUse < 0.6 and not fallingInSpace(hroot) then
		keepOnRoute(hroot)
	end
	updateLoop(flying, dt)
	tilt = tilt:Lerp(wantTilt, math.min(1, dt * 8))
	local j = rootJoint
	if j and j.Parent then
		j.C0 = rootBase * CFrame.Angles(tilt.X, 0, tilt.Y)
	end
end

-- Barra de combustível ------------------------------------------------------------------------

local gui: BillboardGui? = nil
local fill: Frame? = nil
local shown = false

local function fuelColor(f: number): Color3
	if f > 0.5 then
		return Color3.fromRGB(255, 200, 60):Lerp(Color3.fromRGB(90, 230, 255), (f - 0.5) * 2)
	end
	return Color3.fromRGB(255, 70, 50):Lerp(Color3.fromRGB(255, 200, 60), f * 2)
end

local function buildBar(root: BasePart)
	if gui then
		gui:Destroy()
	end
	local b = Instance.new("BillboardGui")
	b.Name = "BarraJato"
	b.Size = UDim2.fromScale(0.45, 2.6)
	b.StudsOffset = Vector3.new(2.1, 0.4, 0)
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.Adornee = root
	b.Enabled = false

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 0.82)
	frame.Position = UDim2.fromScale(0, 0.18)
	frame.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	frame.Parent = b
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(230, 240, 255)
	stroke.Thickness = 1.5
	stroke.Parent = frame

	local f = Instance.new("Frame")
	f.Name = "Combustivel"
	f.AnchorPoint = Vector2.new(0, 1)
	f.Position = UDim2.fromScale(0.15, 0.95)
	f.Size = UDim2.fromScale(0.7, 0.9)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = fuelColor(1)
	f.Parent = frame
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0.3, 0)
	fc.Parent = f

	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 0.16)
	icon.BackgroundTransparency = 1
	icon.Text = "🔥"
	icon.TextScaled = true
	icon.Parent = b

	b.Parent = player:WaitForChild("PlayerGui")
	gui = b
	fill = f
end

local function updateBar()
	local f = fill
	if f then
		f.Size = UDim2.fromScale(0.7, 0.9 * fuel)
		f.BackgroundColor3 = fuelColor(fuel)
	end
	local b = gui
	if b then
		-- Aparece ao usar; desaparece quando volta a estar cheia.
		-- Onde o jato não funciona (a cair no espaço, fora do mundo) a barra esconde-se.
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local blocked = root ~= nil
			and root:IsA("BasePart")
			and (fallingInSpace(root) or not overWorld(root.Position))
		local want = fuel < 0.999 and not blocked
		if want ~= shown then
			shown = want
			b.Enabled = want
		end
	end
end

-- Jato -----------------------------------------------------------------------------------------

local function bind(character: Model)
	local h = character:WaitForChild("Humanoid", 10)
	if not (h and h:IsA("Humanoid")) then
		return
	end
	humanoid = h
	fuel = 1
	shown = false
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root and root:IsA("BasePart") then
		buildBar(root)
		jetSounds = {
			burst = makeSound("JetBurst", root, false),
			loop = makeSound("JetLoop", root, true),
			empty = makeSound("JetEmpty", root, false),
		}
	end
	task.delay(0.5, findRootJoint, character)
	h.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			airSince = os.clock()
			if (tonumber(player:GetAttribute("CargoCount")) or 0) == 0 then
				Remotes.get("Jato"):FireServer("salto")
			end
		elseif new == Enum.HumanoidStateType.Freefall then
			if airSince == 0 then
				airSince = os.clock() -- caiu de uma beira sem saltar
			end
		elseif
			new == Enum.HumanoidStateType.Landed
			or new == Enum.HumanoidStateType.Running
			or new == Enum.HumanoidStateType.Swimming
		then
			airSince = 0
		end
	end)
end

local function tryJet()
	local h = humanoid
	if not h or h.Health <= 0 or airSince == 0 then
		return
	end
	if (tonumber(player:GetAttribute("CargoCount")) or 0) > 0 then
		return -- a levar carga: a cápsula ocupa as costas, sem Mochila-Jato
	end
	local state = h:GetState()
	if state ~= Enum.HumanoidStateType.Freefall and state ~= Enum.HumanoidStateType.Jumping then
		return
	end
	local now = os.clock()
	if now - airSince < cfg.MinAirTime or now - lastUse < cfg.Cooldown then
		return
	end
	if fuel < cfg.Cost then
		playEmpty()
		-- Sem combustível: a barra pisca a vermelho.
		local f = fill
		if f then
			f.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
			TweenService:Create(f, TweenInfo.new(0.4), { BackgroundColor3 = fuelColor(fuel) }):Play()
		end
		return
	end
	local root = h.RootPart
	if not root or root.Anchored then
		return -- paralisado (ex.: luz da nave alien)
	end
	if fallingInSpace(root) or not overWorld(root.Position) then
		return -- no espaço (fora do mapa ou a cair): sem jato
	end
	fuel -= cfg.Cost * drain()
	local burst = jetSounds.burst
	if burst then
		burst:Play()
	end
	lastUse = now
	local level = math.clamp(tonumber(player:GetAttribute("Lvl_Nave")) or 1, 1, #cfg.Boost)
	local v = root.AssemblyLinearVelocity
	-- Cada impulso empurra para cima; se ainda estiver a subir, soma só um pouco (não dispara).
	root.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 0) * 0.4 + cfg.Boost[level], v.Z)
	Remotes.get("Jato"):FireServer("jato")
	updateBar()
end

function Jato.start()
	if not cfg then
		return
	end
	if player.Character then
		task.spawn(bind, player.Character)
	end
	player.CharacterAdded:Connect(bind)
	-- Com a tecla presa o JumpRequest repete-se a cada frame: só conta um toque novo (pausa antes).
	local lastRequest = 0
	UserInputService.JumpRequest:Connect(function()
		local now = os.clock()
		local fresh = now - lastRequest > 0.12
		lastRequest = now
		if not fresh then
			return
		end
		local ok, err = pcall(tryJet)
		if not ok then
			warn(`[Jato] erro: {err}`)
		end
	end)
	-- Recarga: sem usar o jato, enche aos poucos (vazio → cheio em RechargeTime segundos).
	RunService.Heartbeat:Connect(function(dt)
		local okFly, errFly = pcall(flyStep, dt)
		if not okFly then
			warn(`[Jato] erro no voo: {errFly}`)
		end
		-- Só recarrega no chão (a planar não enche, senão voava-se sem fim).
		if fuel < 1 and airSince == 0 and os.clock() - lastUse >= cfg.RechargeDelay then
			fuel = math.min(1, fuel + dt / cfg.RechargeTime)
		end
		updateBar()
	end)
end

return Jato
