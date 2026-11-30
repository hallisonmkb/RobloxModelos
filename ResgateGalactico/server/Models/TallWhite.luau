--!strict
-- Alien Tall White (relatos de Charles Hall, deserto do Nevada): ~2,2 m (7,5 studs), muito
-- magro e frágil, pele branca como giz, cabeça alongada, olhos grandes (azul-claros ou rosados),
-- cabelo platinado tão fino que é quase transparente, dedos compridos. Fato justo prateado-claro.
-- Variante "Professora": uma Tall White curiosa, com cabelo mais comprido, faixa prateada e uma
-- placa de cristal na mão.

local Parts = require(script.Parent:WaitForChild("Parts"))
local Biped = require(script.Parent:WaitForChild("Biped"))

local SKIN = Color3.fromRGB(236, 236, 230)
local SUIT = Color3.fromRGB(205, 210, 222)
local HAIR = Color3.fromRGB(248, 246, 236)

local spec: Biped.Spec = {
	Skin = SKIN,
	Reflectance = 0.05,
	Muscle = 0.25,
	BodyColor = SUIT,
	LegColor = SUIT,
	ArmColor = SUIT,
	HandColor = SKIN,
	HipY = 3.7,
	HipWidth = 0.55,
	KneeForward = -0.2,
	FootY = 0.28,
	FootLength = 0.85,
	FootWidth = 0.3,
	LegThick = 0.3,
	ShinThick = 0.22,
	TorsoLength = 2.4,
	TorsoWidth = 0.85,
	TorsoDepth = 0.5,
	ShoulderWidth = 1.15,
	UpperArm = 1.55,
	Forearm = 1.5,
	ArmThick = 0.2,
	HandLength = 0.4,
	Fingers = 4,
	FingerLength = 0.6,
	FingerThick = 0.06,
	NeckLength = 0.6,
	NeckThick = 0.22,
	HeadSize = Vector3.new(0.95, 1.3, 1.05),
	HeadForward = 0,
}

local TallWhite = {}

-- Cores de cada indivíduo (fato, brilho do cinto e do emblema e tom de pele). Os relatos falam de
-- fatos justos claros com reflexos de cor; cada Tall White tem a sua.
local PALETTES = {
	{
		Name = "Perola",
		Suit = Color3.fromRGB(222, 216, 238),
		Accent = Color3.fromRGB(160, 120, 255),
		Skin = Color3.fromRGB(236, 236, 230),
	},
	{
		Name = "Gelo",
		Suit = Color3.fromRGB(188, 214, 236),
		Accent = Color3.fromRGB(70, 215, 255),
		Skin = Color3.fromRGB(230, 237, 242),
	},
	{
		Name = "Menta",
		Suit = Color3.fromRGB(196, 230, 212),
		Accent = Color3.fromRGB(80, 255, 170),
		Skin = Color3.fromRGB(237, 240, 230),
	},
	{
		Name = "Ambar",
		Suit = Color3.fromRGB(232, 214, 186),
		Accent = Color3.fromRGB(255, 165, 60),
		Skin = Color3.fromRGB(241, 236, 225),
	},
	{
		Name = "Rosa",
		Suit = Color3.fromRGB(236, 206, 226),
		Accent = Color3.fromRGB(255, 130, 200),
		Skin = Color3.fromRGB(240, 234, 232),
	},
}
TallWhite.PaletteCount = #PALETTES
-- Estilos (ver TallWhite.build); cada membro da família usa um diferente.
TallWhite.Styles = { "Manto", "Careca", "Franja", "Classico" }

-- Andar leve e cauteloso, em bicos de pés.
TallWhite.Gait = {
	LegSwing = 0.35,
	KneeBend = 0.75,
	KneeRest = 0.12,
	ArmSwing = 0.12,
	ArmRest = 0.08,
	ElbowRest = 0.3,
	ElbowSwing = 0.15,
	StepRate = 2.2,
	Bob = 0.05,
	Tilt = 0.03,
}

-- eyeColor: azul-claro ou rosado (os relatos falam dos dois). teacher = variante Professora.
-- palette = cores do indivíduo (1..TallWhite.PaletteCount).
function TallWhite.build(
	origin: CFrame,
	eyeColor: Color3?,
	teacher: boolean?,
	palette: number?,
	style: string?
): (Model, Biped.Bones)
	-- Estilo (TallWhite.Styles): Classico (cabelo fino transparente), Manto (careca, manto comprido
	-- de gola alta com botões), Careca (tronco e braços nus, orelhas pontiagudas) ou Franja
	-- (cabelo platinado curto com franja e olheiras escuras).
	local st = if teacher then "Classico" else (style or "Classico")
	local pal = PALETTES[palette or (if teacher then 5 else 1)] or PALETTES[1]
	local skin = pal.Skin
	local skinShade = skin:Lerp(Color3.new(0.3, 0.3, 0.35), 0.12)
	local suit = pal.Suit
	local accent = pal.Accent
	local mySpec = table.clone(spec)
	mySpec.Skin = skin
	mySpec.HandColor = skin
	mySpec.BodyColor = suit
	mySpec.LegColor = suit
	mySpec.ArmColor = suit
	if st == "Careca" then
		mySpec.BodyColor = skin
		mySpec.ArmColor = skin
	end
	local b, bones = Biped.build(if teacher then "Professora" else "TallWhite", origin, mySpec)
	local function deco(boneName: string, p: BasePart, material: Enum.Material?, reflectance: number?)
		return Biped.deco(bones, boneName, p, material, reflectance)
	end

	local shoulderY = spec.HipY + spec.TorsoLength
	local head = Vector3.new(0, shoulderY + spec.NeckLength + spec.HeadSize.Y * 0.42, 0)
	local eyes = eyeColor or Color3.fromRGB(170, 215, 255)

	-- Crânio alto e alongado, maçãs fundas, queixo fino.
	deco(
		"Head",
		Parts.ellipsoid(b, "Cranio", head + Vector3.new(0, 0.35, 0.1), Vector3.new(1.0, 1.3, 1.1), skin)
	)
	deco(
		"Head",
		Parts.ellipsoid(b, "Queixo", head + Vector3.new(0, -0.5, -0.2), Vector3.new(0.5, 0.55, 0.55), skin)
	)
	for _, side in { -1, 1 } do
		-- Olhos grandes e brilhantes, um pouco inclinados.
		local eye = head + Vector3.new(side * 0.25, 0.02, -0.46)
		deco(
			"Head",
			Parts.ellipsoidAt(
				b,
				"Olho",
				CFrame.new(eye) * CFrame.Angles(0, side * 0.3, side * 0.25),
				Vector3.new(0.4, 0.27, 0.16),
				eyes
			),
			Enum.Material.Glass,
			0.35
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Pupila",
				eye + Vector3.new(0, 0, -0.07),
				Vector3.new(0.1, 0.12, 0.04),
				Color3.fromRGB(30, 30, 45)
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Olheira",
				eye + Vector3.new(0, -0.15, 0.03),
				Vector3.new(0.36, 0.08, 0.1),
				skinShade
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Maca",
				head + Vector3.new(side * 0.3, -0.25, -0.3),
				Vector3.new(0.18, 0.28, 0.22),
				skinShade
			)
		)
		if st == "Classico" then
			-- Cabelo quase transparente, fino, a cair dos lados.
			local strand = Parts.longEllipsoid(
				b,
				"Cabelo",
				head + Vector3.new(side * 0.4, 0.5, 0.15),
				head + Vector3.new(side * 0.48, if teacher then -1.4 else -0.5, 0.3),
				0.2,
				0.12,
				HAIR
			)
			strand.Transparency = 0.45
			deco("Head", strand, Enum.Material.Glass, 0.1)
		end
	end
	deco(
		"Head",
		Parts.ellipsoid(b, "Nariz", head + Vector3.new(0, -0.2, -0.5), Vector3.new(0.08, 0.2, 0.08), skin)
	)
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"Boca",
			head + Vector3.new(0, -0.42, -0.42),
			Vector3.new(0.16, 0.025, 0.04),
			skinShade
		)
	)
	if st == "Classico" then
		local cap = Parts.ellipsoid(
			b,
			"Cabelo",
			head + Vector3.new(0, 0.55, 0.12),
			Vector3.new(1.04, 0.9, 1.14),
			HAIR
		)
		cap.Transparency = 0.55
		deco("Head", cap, Enum.Material.Glass, 0.1)
	end
	if st == "Manto" then
		-- Manto comprido cor de neve até aos tornozelos, capa nos ombros, gola alta enrolada e uma
		-- fila de botões prateados à frente.
		local cloak = suit:Lerp(Color3.fromRGB(240, 238, 232), 0.7)
		deco(
			"Torso",
			Parts.longEllipsoid(
				b,
				"Manto",
				Vector3.new(0, shoulderY - 0.3, 0.05),
				Vector3.new(0, 0.35, 0.15),
				1.7,
				1.2,
				cloak
			),
			Enum.Material.Fabric
		)
		deco(
			"Torso",
			Parts.ellipsoid(
				b,
				"Capa",
				Vector3.new(0, shoulderY - 0.35, 0.02),
				Vector3.new(1.95, 1.3, 1.2),
				cloak
			),
			Enum.Material.Fabric
		)
		deco(
			"Torso",
			Parts.ellipsoid(
				b,
				"GolaAlta",
				Vector3.new(0, shoulderY + 0.35, 0.05),
				Vector3.new(1.0, 0.75, 0.88),
				cloak
			),
			Enum.Material.Fabric
		)
		for i = 0, 7 do
			local y = shoulderY - 0.5 - i * 0.42
			deco(
				"Torso",
				Parts.ellipsoid(
					b,
					"Botao",
					Vector3.new(0, y, -0.6 + i * 0.01),
					Vector3.one * 0.09,
					Color3.fromRGB(205, 208, 218)
				),
				Enum.Material.Metal,
				0.4
			)
		end
	elseif st == "Careca" then
		-- Orelhas pontiagudas, clavículas e tendões do pescoço marcados (pele fina).
		for _, side in { -1, 1 } do
			deco(
				"Head",
				Parts.longEllipsoid(
					b,
					"Orelha",
					head + Vector3.new(side * 0.47, -0.05, 0.05),
					head + Vector3.new(side * 0.64, 0.38, 0.32),
					0.08,
					0.32,
					skin
				)
			)
			deco(
				"Torso",
				Parts.longEllipsoid(
					b,
					"Clavicula",
					Vector3.new(side * 0.06, shoulderY - 0.12, -0.24),
					Vector3.new(side * 0.52, shoulderY - 0.02, -0.14),
					0.07,
					0.07,
					skinShade
				)
			)
			deco(
				"Torso",
				Parts.longEllipsoid(
					b,
					"Tendao",
					Vector3.new(side * 0.1, shoulderY + 0.5, -0.12),
					Vector3.new(side * 0.03, shoulderY + 0.02, -0.2),
					0.05,
					0.05,
					skinShade
				)
			)
		end
	elseif st == "Franja" then
		-- Cabelo platinado opaco, corte reto pelo queixo com franja; olheiras muito escuras.
		local hair = Color3.fromRGB(242, 234, 210)
		deco(
			"Head",
			Parts.ellipsoid(b, "Cabelo", head + Vector3.new(0, 0.45, 0.1), Vector3.new(1.08, 1.0, 1.18), hair),
			Enum.Material.SmoothPlastic,
			0.05
		)
		deco(
			"Head",
			Parts.ellipsoid(b, "Franja", head + Vector3.new(0, 0.3, -0.44), Vector3.new(0.98, 0.3, 0.2), hair),
			Enum.Material.SmoothPlastic
		)
		deco(
			"Head",
			Parts.longEllipsoid(
				b,
				"Cabelo",
				head + Vector3.new(0, 0.4, 0.5),
				head + Vector3.new(0, -0.5, 0.55),
				1.05,
				0.28,
				hair
			),
			Enum.Material.SmoothPlastic
		)
		for _, side in { -1, 1 } do
			deco(
				"Head",
				Parts.longEllipsoid(
					b,
					"Cabelo",
					head + Vector3.new(side * 0.5, 0.4, 0),
					head + Vector3.new(side * 0.53, -0.5, -0.12),
					0.22,
					0.75,
					hair
				),
				Enum.Material.SmoothPlastic
			)
			deco(
				"Head",
				Parts.ellipsoid(
					b,
					"OlheiraEscura",
					head + Vector3.new(side * 0.25, 0.02, -0.42),
					Vector3.new(0.5, 0.4, 0.12),
					Color3.fromRGB(70, 72, 92)
				)
			)
		end
	end
	if teacher then
		local back = Parts.longEllipsoid(
			b,
			"Cabelo",
			head + Vector3.new(0, 0.3, 0.45),
			head + Vector3.new(0, -1.8, 0.6),
			0.8,
			0.25,
			HAIR
		)
		back.Transparency = 0.4
		deco("Head", back, Enum.Material.Glass, 0.1)
		-- Faixa prateada em diagonal e placa de cristal na mão esquerda.
		deco(
			"Torso",
			Parts.ellipsoidAt(
				b,
				"Faixa",
				CFrame.new(Vector3.new(0, shoulderY - 1.0, -0.05)) * CFrame.Angles(0, 0, 0.6),
				Vector3.new(0.18, 2.4, 0.6),
				Color3.fromRGB(190, 200, 220)
			),
			Enum.Material.Metal,
			0.3
		)
		local wrist =
			Vector3.new(-(spec.ShoulderWidth / 2 + 0.16), shoulderY - 0.25 - spec.UpperArm - spec.Forearm, 0)
		local slate = Parts.basePart(b, "Placa", Color3.fromRGB(150, 220, 255))
		slate.Size = Vector3.new(0.08, 0.7, 0.5)
		slate.CFrame = b.origin * CFrame.new(wrist + Vector3.new(0.12, -0.45, -0.1))
		slate.Material = Enum.Material.Glass
		slate.Transparency = 0.25
		deco("LeftHand", slate, Enum.Material.Glass, 0.3)
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(150, 220, 255)
		glow.Range = 6
		glow.Brightness = 1
		glow.Parent = slate
	end

	-- Detalhes do fato: cinto com fivela a brilhar, gola e ombreiras metálicas, emblema no peito,
	-- pulseiras de luz e botas mais escuras. A cor de destaque é a deste indivíduo.
	local metal = suit:Lerp(Color3.new(1, 1, 1), 0.35)
	local dark = suit:Lerp(Color3.fromRGB(60, 62, 75), 0.45)
	local hipY = spec.HipY
	deco(
		"Torso",
		Parts.ellipsoid(
			b,
			"Cinto",
			Vector3.new(0, hipY + 0.22, 0),
			Vector3.new(spec.TorsoWidth * 1.04, 0.22, spec.TorsoDepth * 1.08),
			dark
		),
		Enum.Material.Metal,
		0.2
	)
	deco(
		"Torso",
		Parts.ellipsoid(
			b,
			"Fivela",
			Vector3.new(0, hipY + 0.22, -spec.TorsoDepth * 0.54),
			Vector3.new(0.26, 0.17, 0.06),
			accent
		),
		Enum.Material.Neon
	)
	deco(
		"Torso",
		Parts.ellipsoid(b, "Gola", Vector3.new(0, shoulderY + 0.02, 0), Vector3.new(0.6, 0.18, 0.48), metal),
		Enum.Material.Metal,
		0.3
	)
	deco(
		"Torso",
		Parts.ellipsoidAt(
			b,
			"Emblema",
			CFrame.new(0, shoulderY - 0.6, -spec.TorsoDepth * 0.5) * CFrame.Angles(0, 0, math.rad(45)),
			Vector3.new(0.2, 0.2, 0.05),
			accent
		),
		Enum.Material.Neon
	)
	for _, side in { -1, 1 } do
		local prefix = if side < 0 then "Left" else "Right"
		deco(
			"Torso",
			Parts.ellipsoid(
				b,
				"Ombreira",
				Vector3.new(side * spec.ShoulderWidth * 0.48, shoulderY - 0.08, 0),
				Vector3.new(0.42, 0.18, 0.42),
				metal
			),
			Enum.Material.Metal,
			0.3
		)
		local armX = side * (spec.ShoulderWidth / 2 + 0.16)
		local wristY = shoulderY - 0.25 - spec.UpperArm - spec.Forearm
		deco(
			prefix .. "Forearm",
			Parts.ellipsoid(
				b,
				"Pulseira",
				Vector3.new(armX, wristY + 0.25, 0),
				Vector3.new(0.27, 0.1, 0.27),
				accent
			),
			Enum.Material.Neon
		)
		deco(
			prefix .. "Foot",
			Parts.ellipsoid(
				b,
				"Bota",
				Vector3.new(side * spec.HipWidth / 2, spec.FootY + 0.12, -0.12),
				Vector3.new(spec.FootWidth * 1.25, 0.32, spec.FootLength * 1.05),
				dark
			),
			Enum.Material.SmoothPlastic,
			0.1
		)
		-- Veias azuladas nas têmporas, muito ténues (pele fina e translúcida).
		local vein = Parts.longEllipsoid(
			b,
			"Veia",
			head + Vector3.new(side * 0.47, 0.55, 0),
			head + Vector3.new(side * 0.44, 0.1, -0.2),
			0.03,
			0.03,
			skin:Lerp(Color3.fromRGB(120, 150, 220), 0.35)
		)
		deco("Head", vein)
	end

	-- Costuras finas do fato.
	for _, side in { -1, 1 } do
		deco(
			"Torso",
			Parts.longEllipsoid(
				b,
				"Costura",
				Vector3.new(side * 0.36, shoulderY - 0.3, -0.18),
				Vector3.new(side * 0.3, spec.HipY + 0.3, -0.2),
				0.04,
				0.04,
				accent:Lerp(Color3.new(1, 1, 1), 0.5)
			),
			Enum.Material.Neon
		)
	end

	if st == "Careca" then
		-- Sem camisola: tira os enfeites do fato do tronco e dos braços (fica o cinto e as botas).
		local bare = { Gola = true, Emblema = true, Ombreira = true, Pulseira = true, Costura = true }
		for _, p in b.model:GetDescendants() do
			if bare[p.Name] then
				p:Destroy()
			end
		end
	end

	return b.model, bones
end

return TallWhite
