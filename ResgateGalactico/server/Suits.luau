--!strict
-- Suits: fatos de astronauta (Config.Suits). Compram-se com Créditos e ficam para sempre;
-- vestem-se ou tiram-se pelo painel da Loja (remote "Fato": "comprar"/"vestir", key).
-- Vestir: tira a camisola e as calças do avatar (guardadas para voltar a pôr), pinta o corpo
-- da cor do fato e solda por cima gola, cinto, arnês, luvas, botas, emblemas e (no prateado)
-- um capacete de vidro. Funciona em avatares R15 e R6. Visível para todos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Game"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local Stats = require(script.Parent:WaitForChild("Stats"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local CurrencyService = require(Services:WaitForChild("CurrencyService")) :: any

local Suits = {}

-- Roupa original de cada personagem (para a repor ao tirar o fato).
type Saved = { clothes: { Instance }, colors: { [string]: Color3 }, materials: { [BasePart]: Enum.Material } }
local saved: { [Model]: Saved } = {}

local COLOR_FIELDS =
	{ "HeadColor3", "TorsoColor3", "LeftArmColor3", "RightArmColor3", "LeftLegColor3", "RightLegColor3" }

-- Peças do corpo por zona (R15 e R6).
local TORSO = { "UpperTorso", "LowerTorso", "Torso" }
local ARMS = { "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm", "Left Arm", "Right Arm" }
local HANDS = { "LeftHand", "RightHand" }
local LEGS = { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg", "Left Leg", "Right Leg" }
local FEET = { "LeftFoot", "RightFoot" }

local function bodyPart(character: Model, name: string): BasePart?
	local p = character:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

-- Peça decorativa soldada a uma parte do corpo, com posição relativa a essa parte.
local function deco(
	folder: Folder,
	base: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = base.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = base
	weld.Part1 = p
	weld.C0 = offset
	weld.Parent = p
	p.Parent = folder
	return p
end

local function restore(character: Model)
	local old = character:FindFirstChild("FatoAstronauta")
	if old then
		old:Destroy()
	end
	local s = saved[character]
	if not s then
		return
	end
	saved[character] = nil
	for _, c in s.clothes do
		c.Parent = character
	end
	local bodyColors = character:FindFirstChildOfClass("BodyColors")
	if bodyColors then
		for field, color in s.colors do
			(bodyColors :: any)[field] = color
		end
	end
	for part, material in s.materials do
		if part.Parent then
			part.Material = material
		end
	end
end

-- Mochila-Jato nas costas do fato: caixa metálica com dois bocais por baixo. Cada bocal tem um
-- fogo ("FogoJato") desligado, que acende ao saltar (o cliente pede pelo remote "Jato").
local function addJetpack(folder: Folder, upper: BasePart)
	local sz = upper.Size
	local back = sz.Z / 2 + 0.3
	local metal = Color3.fromRGB(70, 74, 84)
	deco(
		folder,
		upper,
		"MochilaJato",
		Vector3.new(sz.X * 0.62, sz.Y * 0.8, 0.55),
		CFrame.new(0, 0, back),
		metal,
		Enum.Material.DiamondPlate
	)
	deco(
		folder,
		upper,
		"LuzMochila",
		Vector3.new(sz.X * 0.3, 0.12, 0.05),
		CFrame.new(0, sz.Y * 0.22, back + 0.29),
		Color3.fromRGB(90, 220, 255),
		Enum.Material.Neon
	)
	for _, side in { -1, 1 } do
		-- Cilindro: o eixo é o X da peça, por isso roda-se para ficar a apontar para baixo.
		local nozzle = deco(
			folder,
			upper,
			"BocalJato",
			Vector3.new(0.45, 0.38, 0.38),
			CFrame.new(side * sz.X * 0.18, -sz.Y * 0.4 - 0.15, back) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(40, 40, 46),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		local at = Instance.new("Attachment")
		at.Name = "SaidaJato"
		at.Position = Vector3.new(-0.25, 0, 0) -- ponta de baixo do bocal (X local aponta para cima)
		at.Parent = nozzle
		local fire = Instance.new("ParticleEmitter")
		fire.Name = "FogoJato"
		fire.Texture = "rbxasset://textures/particles/fire_main.dds"
		fire.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 200)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 160, 40)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 50, 20)),
		})
		fire.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.05) })
		fire.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		fire.LightEmission = 1
		fire.Lifetime = NumberRange.new(0.2, 0.35)
		fire.Speed = NumberRange.new(14, 20)
		fire.SpreadAngle = Vector2.new(10, 10)
		fire.EmissionDirection = Enum.NormalId.Left -- -X local = para baixo
		fire.Rate = 90
		fire.Enabled = false
		fire.Parent = at
		local light = Instance.new("PointLight")
		light.Name = "LuzJato"
		light.Color = Color3.fromRGB(255, 150, 60)
		light.Range = 8
		light.Brightness = 2
		light.Enabled = false
		light.Parent = at
	end
end

-- colorIndex: cor escolhida do Fato Básico (Config.Suits.Basico.Colors).
local function apply(character: Model, key: string, colorIndex: number?)
	restore(character)
	local suit = (Config.Suits :: any)[key]
	if suit and suit.Colors and colorIndex and suit.Colors[colorIndex] then
		suit = table.clone(suit)
		suit.Color = suit.Colors[colorIndex]
	end
	if not suit then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	-- Guarda a roupa e as cores originais.
	local s: Saved = { clothes = {}, colors = {}, materials = {} }
	for _, d in character:GetChildren() do
		if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
			table.insert(s.clothes, d)
			d.Parent = nil
		end
	end
	local bodyColors = character:FindFirstChildOfClass("BodyColors")
	if bodyColors then
		for _, field in COLOR_FIELDS do
			s.colors[field] = (bodyColors :: any)[field]
			if field ~= "HeadColor3" then
				(bodyColors :: any)[field] = suit.Color
			end
		end
	end
	saved[character] = s

	local function paint(names: { string }, color: Color3, material: Enum.Material)
		for _, name in names do
			local p = bodyPart(character, name)
			if p then
				s.materials[p] = s.materials[p] or p.Material
				p.Color = color
				p.Material = material
			end
		end
	end
	paint(TORSO, suit.Color, suit.Material)
	paint(ARMS, suit.Color, suit.Material)
	paint(LEGS, suit.Color, suit.Material)
	paint(HANDS, suit.Trim, Enum.Material.SmoothPlastic) -- luvas
	paint(FEET, Color3.fromRGB(28, 28, 32), Enum.Material.SmoothPlastic) -- botas

	local folder = Instance.new("Folder")
	folder.Name = "FatoAstronauta"
	folder.Parent = character
	local upper = bodyPart(character, "UpperTorso") or bodyPart(character, "Torso")
	local lower = bodyPart(character, "LowerTorso") or bodyPart(character, "Torso")
	local head = bodyPart(character, "Head")
	if upper then
		addJetpack(folder, upper)
		-- Já leva carga (cápsula nas costas)? Então a mochila começa escondida (ver Carry.showJetpack).
		local owner = Players:GetPlayerFromCharacter(character)
		if owner and (tonumber(owner:GetAttribute("CargoCount")) or 0) > 0 then
			for _, d in folder:GetDescendants() do
				if
					d:IsA("BasePart")
					and (d.Name == "MochilaJato" or d.Name == "LuzMochila" or d.Name == "BocalJato")
				then
					d.Transparency = 1
				end
			end
		end
	end
	if upper then
		local sz = upper.Size
		-- Gola e fecho no meio.
		deco(
			folder,
			upper,
			"Gola",
			Vector3.new(sz.X * 0.55, 0.25, sz.Z * 1.05),
			CFrame.new(0, sz.Y / 2 - 0.05, 0),
			suit.Trim,
			Enum.Material.Fabric
		)
		deco(
			folder,
			upper,
			"Fecho",
			Vector3.new(0.06, sz.Y * 0.9, 0.05),
			CFrame.new(0, 0, -sz.Z / 2 - 0.02),
			suit.Trim:Lerp(Color3.new(1, 1, 1), 0.5),
			Enum.Material.Metal
		)
		-- Arnês: duas alças do ombro à cintura.
		if suit.Trim.R < 0.3 then
			for _, side in { -1, 1 } do
				deco(
					folder,
					upper,
					"Alca",
					Vector3.new(0.22, sz.Y * 1.02, 0.06),
					CFrame.new(side * sz.X * 0.25, 0, -sz.Z / 2 - 0.03),
					suit.Trim,
					Enum.Material.Fabric
				)
			end
		end
		-- Emblemas genéricos: círculo com faixas de cor (missão) e retângulo amarelo.
		local badge = deco(
			folder,
			upper,
			"EmblemaMissao",
			Vector3.new(0.05, 0.42, 0.42),
			CFrame.new(-sz.X * 0.28, sz.Y * 0.18, -sz.Z / 2 - 0.05) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(40, 60, 140),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		badge.Name = "EmblemaMissao"
		deco(
			folder,
			upper,
			"FaixaEmblema",
			Vector3.new(0.36, 0.08, 0.05),
			CFrame.new(-sz.X * 0.28, sz.Y * 0.16, -sz.Z / 2 - 0.08),
			Color3.fromRGB(255, 120, 60),
			Enum.Material.Neon
		)
		deco(
			folder,
			upper,
			"EmblemaAmarelo",
			Vector3.new(0.45, 0.28, 0.05),
			CFrame.new(sz.X * 0.28, sz.Y * 0.18, -sz.Z / 2 - 0.05),
			Color3.fromRGB(255, 215, 40),
			Enum.Material.SmoothPlastic
		)
	end
	if lower then
		local sz = lower.Size
		local beltY = if lower.Name == "Torso" then -sz.Y / 2 + 0.2 else 0
		deco(
			folder,
			lower,
			"Cinto",
			Vector3.new(sz.X * 1.04, 0.28, sz.Z * 1.06),
			CFrame.new(0, beltY, 0),
			suit.Trim,
			Enum.Material.Fabric
		)
		deco(
			folder,
			lower,
			"Fivela",
			Vector3.new(0.4, 0.24, 0.06),
			CFrame.new(0, beltY, -sz.Z * 0.53),
			Color3.fromRGB(70, 70, 78),
			Enum.Material.Metal
		)
	end
	-- Riscas vermelhas nas coxas (fato branco).
	if suit.Stripes then
		for _, name in { "LeftUpperLeg", "RightUpperLeg", "Left Leg", "Right Leg" } do
			local leg = bodyPart(character, name)
			if leg then
				for k = 0, 2 do
					deco(
						folder,
						leg,
						"Risca",
						Vector3.new(leg.Size.X * 0.7, 0.07, 0.04),
						CFrame.new(0, -0.05 - k * 0.18, -leg.Size.Z / 2 - 0.02),
						suit.Stripes,
						Enum.Material.SmoothPlastic
					)
				end
			end
		end
	end
	-- Punhos escuros nos pulsos.
	for _, name in { "LeftLowerArm", "RightLowerArm", "Left Arm", "Right Arm" } do
		local arm = bodyPart(character, name)
		if arm then
			deco(
				folder,
				arm,
				"Punho",
				Vector3.new(arm.Size.X * 1.08, 0.2, arm.Size.Z * 1.08),
				CFrame.new(0, -arm.Size.Y / 2 + 0.12, 0),
				suit.Trim,
				Enum.Material.Fabric
			)
		end
	end
	-- Roupa polar: casaco acolchoado (faixas), gola de pelo e capuz caído nas costas.
	if suit.Thermal then
		local fur = Color3.fromRGB(250, 248, 242)
		if upper then
			local sz = upper.Size
			for k = -1, 1 do
				deco(
					folder,
					upper,
					"Acolchoado",
					Vector3.new(sz.X * 1.08, 0.22, sz.Z * 1.12),
					CFrame.new(0, k * sz.Y * 0.3, 0),
					suit.Color:Lerp(suit.Trim, 0.15),
					Enum.Material.Fabric,
					Enum.PartType.Ball
				)
			end
			deco(
				folder,
				upper,
				"GolaPelo",
				Vector3.new(sz.X * 0.9, 0.5, sz.Z * 1.25),
				CFrame.new(0, sz.Y / 2 + 0.05, 0),
				fur,
				Enum.Material.Fabric,
				Enum.PartType.Ball
			)
			deco(
				folder,
				upper,
				"Capuz",
				Vector3.new(sz.X * 0.65, 0.9, 0.6),
				CFrame.new(0, sz.Y / 2 - 0.1, sz.Z / 2 + 0.2),
				suit.Trim,
				Enum.Material.Fabric,
				Enum.PartType.Ball
			)
		end
		for _, name in
			{ "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "Left Arm", "Right Arm" }
		do
			local arm = bodyPart(character, name)
			if arm then
				deco(
					folder,
					arm,
					"Acolchoado",
					Vector3.new(arm.Size.X * 1.15, 0.2, arm.Size.Z * 1.15),
					CFrame.new(0, 0, 0),
					suit.Color:Lerp(suit.Trim, 0.15),
					Enum.Material.Fabric,
					Enum.PartType.Ball
				)
			end
		end
	end
	-- Capacete de vidro com anel prateado (fato prateado).
	if suit.Helmet and head then
		local d = math.max(head.Size.X, head.Size.Y) * 1.75
		local bubble = deco(
			folder,
			head,
			"Capacete",
			Vector3.one * d,
			CFrame.new(0, 0.1, 0),
			Color3.fromRGB(200, 230, 255),
			Enum.Material.Glass,
			Enum.PartType.Ball
		)
		bubble.Transparency = 0.75
		bubble.Reflectance = 0.3
		deco(
			folder,
			head,
			"AnelCapacete",
			Vector3.new(0.3, d * 0.8, d * 0.8),
			CFrame.new(0, -head.Size.Y * 0.62, 0) * CFrame.Angles(0, 0, math.rad(90)),
			suit.Color,
			Enum.Material.Foil,
			Enum.PartType.Cylinder
		)
	end
end

local function publish(player: Player, data: any)
	local owned = {}
	for key in data.Suits or {} do
		table.insert(owned, key)
	end
	player:SetAttribute("FatosTem", table.concat(owned, "|"))
	player:SetAttribute("Fato", data.Suit or "")
end

local function onRequest(player: Player, action: any, key: any)
	local data = Stats.data(player)
	if not data or type(action) ~= "string" or type(key) ~= "string" then
		return
	end
	data.Suits = data.Suits or {}
	local suit = (Config.Suits :: any)[key]
	if action == "comprar" and suit and table.find(Config.Suits.Order, key) then
		if data.Suits[key] then
			return
		end
		if not CurrencyService.spend(player, suit.Price) then
			Stats.notify(
				player,
				`Faltam {suit.Price - CurrencyService.get(player)} CR para o {suit.Label}.`,
				Color3.fromRGB(255, 180, 60)
			)
			return
		end
		data.Suits[key] = true
		Stats.notify(player, `Comprou o {suit.Label}! Já o tem vestido.`, Color3.fromRGB(120, 230, 160))
		action = "vestir"
	end
	if action == "cor" then
		-- Troca a cor do Fato Básico (grátis) e veste-o.
		local colors = Config.Suits.Basico.Colors
		data.SuitColor = (tonumber(data.SuitColor) or 0) % #colors + 1
		action, key = "vestir", "Basico"
	end
	if action == "vestir" then
		if key ~= "" and not data.Suits[key] then
			return
		end
		data.Suit = key
		data.SuitOff = key == ""
		local character = player.Character
		if character then
			apply(character, key, data.SuitColor)
		end
		publish(player, data)
	end
end

function Suits.start()
	-- Fogo da Mochila-Jato: o cliente avisa quando salta ("salto") ou usa o jato no ar ("jato");
	-- o servidor acende os fogos por um instante para todos verem (é só efeito visual).
	local flameToken: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player)
		flameToken[player] = nil
	end)
	Remotes.onServer("Jato", 6, function(player, kind)
		if (tonumber(player:GetAttribute("CargoCount")) or 0) > 0 then
			return -- com carga a mochila está escondida
		end
		local character = player.Character
		local folder = character and character:FindFirstChild("FatoAstronauta")
		if not folder then
			return
		end
		local duration = if kind == "jato" then Config.Jato.FlameJet else Config.Jato.FlameJump
		local token = (flameToken[player] or 0) + 1
		flameToken[player] = token
		local function set(on: boolean)
			for _, d in folder:GetDescendants() do
				local isFlame = d.Name == "FogoJato" and d:IsA("ParticleEmitter")
				if isFlame or (d.Name == "LuzJato" and d:IsA("PointLight")) then
					(d :: any).Enabled = on
				end
			end
		end
		set(true)
		task.delay(duration, function()
			if flameToken[player] == token and folder.Parent then
				set(false)
			end
		end)
	end)
	Remotes.onServer("Fato", 4, function(player, action, key)
		local ok, err = pcall(onRequest, player, action, key)
		if not ok then
			warn(`[Suits] erro ({player.Name}): {err}`)
		end
	end)
	Stats.onLoaded(function(player, data)
		-- Todos têm o Fato Básico; quem nunca o tirou começa com ele vestido.
		data.Suits = data.Suits or {}
		data.Suits.Basico = true
		-- Cor do Fato Básico sorteada na primeira vez (para não ficarem todos iguais).
		local colors = Config.Suits.Basico.Colors
		if not data.SuitColor or data.SuitColor < 1 or data.SuitColor > #colors then
			data.SuitColor = math.random(1, #colors)
		end
		if (data.Suit == nil or data.Suit == "") and not data.SuitOff then
			data.Suit = "Basico"
		end
		publish(player, data)
		local function dress(character: Model)
			if data.Suit and data.Suit ~= "" then
				local ok, err = pcall(apply, character, data.Suit, data.SuitColor)
				if not ok then
					warn(`[Suits] erro ao vestir {player.Name}: {err}`)
				end
			end
		end
		player.CharacterAppearanceLoaded:Connect(dress)
		if player.Character and player:HasAppearanceLoaded() then
			dress(player.Character)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if player.Character then
			saved[player.Character] = nil
		end
	end)
end

return Suits
