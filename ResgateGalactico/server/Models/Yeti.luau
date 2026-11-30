--!strict
-- Yeti: criatura mítica das neves, guardiã do Caminho Arco-íris para o Glacius. Grande (~9
-- studs), corpo largo coberto de pelo branco desgrenhado, cara, mãos e pés azulados, chifres
-- curvos, barriga azul-clara, olhos pequenos, boca larga com dois dentinhos. Desenho próprio do
-- jogo, inspirado nas ilustrações de yetis que o utilizador enviou.

local Parts = require(script.Parent:WaitForChild("Parts"))
local Biped = require(script.Parent:WaitForChild("Biped"))

-- Paletas: pelo, pele (cara/mãos/pés), barriga, chifres.
local PALETTES = {
	{
		Fur = Color3.fromRGB(246, 249, 252),
		Skin = Color3.fromRGB(140, 190, 210),
		Belly = Color3.fromRGB(200, 232, 245),
		Horn = Color3.fromRGB(222, 200, 150),
	},
	{
		Fur = Color3.fromRGB(205, 240, 244),
		Skin = Color3.fromRGB(70, 175, 185),
		Belly = Color3.fromRGB(95, 200, 205),
		Horn = Color3.fromRGB(80, 130, 200),
	},
	{
		Fur = Color3.fromRGB(240, 248, 255),
		Skin = Color3.fromRGB(120, 175, 235),
		Belly = Color3.fromRGB(150, 205, 250),
		Horn = Color3.fromRGB(240, 185, 60),
	},
}

local spec: Biped.Spec = {
	Skin = PALETTES[1].Fur,
	Material = Enum.Material.Fabric,
	Muscle = 0.3,
	HipY = 2.6,
	HipWidth = 1.3,
	KneeForward = -0.1,
	FootY = 0.3,
	FootLength = 1.4,
	FootWidth = 0.8,
	Toes = 3,
	LegThick = 0.62,
	ShinThick = 0.52,
	TorsoLength = 3.0,
	TorsoWidth = 2.7,
	TorsoDepth = 2.1,
	ShoulderWidth = 2.9,
	UpperArm = 2.2,
	Forearm = 2.0,
	ArmThick = 0.5,
	HandLength = 0.7,
	Fingers = 3,
	FingerLength = 0.45,
	FingerThick = 0.16,
	Thumb = true,
	NeckLength = 0.15,
	NeckThick = 0.9,
	HeadSize = Vector3.new(1.9, 1.75, 1.75),
	HeadForward = -0.15,
}

local Yeti = {}
Yeti.PaletteCount = #PALETTES

-- Passo pesado e bamboleante: passada curta, braços a balançar, corpo a oscilar de lado.
Yeti.Gait = {
	LegSwing = 0.45,
	KneeBend = 0.7,
	KneeRest = 0.15,
	ArmSwing = 0.45,
	ArmRest = 0.25,
	ElbowRest = 0.35,
	ElbowSwing = 0.25,
	StepRate = 1.1,
	Bob = 0.25,
	Tilt = 0.09,
}

function Yeti.build(origin: CFrame, palette: number?, seed: number?): (Model, Biped.Bones)
	local pal = PALETTES[palette or 1] or PALETTES[1]
	local mySpec = table.clone(spec)
	mySpec.Skin = pal.Fur
	mySpec.HandColor = pal.Skin
	local b, bones = Biped.build("Yeti", origin, mySpec)
	local function deco(boneName: string, p: BasePart, material: Enum.Material?)
		return Biped.deco(bones, boneName, p, material or Enum.Material.Fabric)
	end
	local rng = Random.new(seed or 1)
	local fur = pal.Fur
	local furShade = fur:Lerp(pal.Skin, 0.18)

	local hipY = spec.HipY
	local shoulderY = hipY + spec.TorsoLength
	local head = Vector3.new(0, shoulderY + spec.NeckLength + spec.HeadSize.Y * 0.42, spec.HeadForward or 0)

	-- Corpo esculpido em forma de pera: anca larga, barriga redonda, ombros descaídos e pescoço
	-- curto metido no pelo. Barriga azul-clara à frente.
	Biped.sculpt(b, bones, "Torso", "PeloCorpo", {
		{ hipY - 0.7, 1.25, 1.0, 0.1 },
		{ hipY - 0.1, 1.65, 1.3, 0.05 },
		{ hipY + 0.6, 1.82, 1.42, 0 },
		{ hipY + 1.4, 1.78, 1.38, 0 },
		{ hipY + 2.2, 1.62, 1.28, 0.05 },
		{ hipY + 2.9, 1.45, 1.12, 0.1 },
		{ hipY + 3.4, 1.0, 0.85, 0.15 },
	}, fur)
	deco(
		"Torso",
		Parts.ellipsoid(b, "Barriga", Vector3.new(0, hipY + 1.2, -1.2), Vector3.new(2.0, 2.4, 0.6), pal.Belly),
		Enum.Material.SmoothPlastic
	)
	-- Pelo desgrenhado: madeixas compridas a cair, coladas ao corpo (só as pontas saem), em
	-- várias camadas, em vez de bolas soltas.
	for layer = 0, 3 do
		local y = hipY + 3.1 - layer * 0.9
		local count = 12
		for k = 1, count do
			local a = (k + layer * 0.5) / count * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			local r = 1.45 + layer * 0.05
			local top = Vector3.new(math.cos(a) * r * 0.95, y, math.sin(a) * r * 0.78 + 0.05)
			if top.Z < -0.95 and math.abs(top.X) < 1.0 and layer >= 1 then
				continue -- deixa a barriga à vista
			end
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local tip = top + out * 0.35 + Vector3.new(0, -rng:NextNumber(1.0, 1.4), 0)
			local color = if rng:NextNumber() < 0.3 then furShade else fur
			deco("Torso", Parts.longEllipsoid(b, "Madeixa", top, tip, 0.75, 0.5, color))
		end
	end
	-- Mangas de pelo grossas em braços e pernas (antes eram finos).
	Biped.furSleeves(b, bones, { "LeftUpperArm", "RightUpperArm", "LeftForearm", "RightForearm" }, 2.6, fur)
	Biped.furSleeves(b, bones, { "LeftThigh", "RightThigh", "LeftShin", "RightShin" }, 2.4, fur)
	for _, side in { -1, 1 } do
		local prefix = if side < 0 then "Left" else "Right"
		-- Madeixas a cair dos braços e franja de pelo por cima dos pés.
		for _, boneName in { prefix .. "UpperArm", prefix .. "Forearm" } do
			local bone = bones[boneName]
			if bone then
				local p = (b.origin:Inverse() * bone.CFrame).Position
				for k = -1, 1 do
					local top = p + Vector3.new(side * 0.35, k * 0.5, 0.15)
					deco(
						boneName,
						Parts.longEllipsoid(
							b,
							"Madeixa",
							top,
							top + Vector3.new(side * 0.25, -1.0, 0.1),
							0.5,
							0.4,
							fur
						)
					)
				end
			end
		end
		local footX = side * spec.HipWidth / 2
		for k = 1, 6 do
			local a = k / 6 * math.pi * 2
			local top = Vector3.new(footX + math.cos(a) * 0.5, spec.FootY + 1.1, math.sin(a) * 0.5)
			deco(
				prefix .. "Shin",
				Parts.longEllipsoid(
					b,
					"Franja",
					top,
					top + Vector3.new(math.cos(a) * 0.2, -0.75, math.sin(a) * 0.2),
					0.45,
					0.35,
					fur
				)
			)
		end
		-- Pé grande azulado.
		deco(
			prefix .. "Foot",
			Parts.ellipsoid(
				b,
				"Planta",
				Vector3.new(footX, spec.FootY * 0.6, -0.35),
				Vector3.new(1.0, 0.45, 1.8),
				pal.Skin
			),
			Enum.Material.SmoothPlastic
		)
	end

	-- Cabeça: capa de pelo, máscara azulada na cara, olhos, sobrolho, nariz, boca com dentes.
	deco(
		"Head",
		Parts.ellipsoid(b, "PeloCabeca", head + Vector3.new(0, 0.15, 0.1), Vector3.new(2.2, 2.1, 2.1), fur)
	)
	-- Franja desgrenhada à volta da cara (madeixas a cair).
	for k = 1, 9 do
		local a = math.pi * (k - 1) / 8
		local top = head + Vector3.new(math.cos(a) * 0.95, 0.55 + math.sin(a) * 0.45, -0.55)
		local tip = top + Vector3.new(math.cos(a) * 0.2, -0.55, -0.15)
		deco("Head", Parts.longEllipsoid(b, "Franja", top, tip, 0.45, 0.3, fur))
	end
	local face = head + Vector3.new(0, -0.1, -0.85)
	deco(
		"Head",
		Parts.ellipsoid(b, "Cara", face, Vector3.new(1.45, 1.3, 0.5), pal.Skin),
		Enum.Material.SmoothPlastic
	)
	for _, side in { -1, 1 } do
		local eye = face + Vector3.new(side * 0.33, 0.25, -0.22)
		deco(
			"Head",
			Parts.ellipsoid(b, "Olho", eye, Vector3.new(0.2, 0.26, 0.12), Color3.fromRGB(20, 24, 34)),
			Enum.Material.SmoothPlastic
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Brilho",
				eye + Vector3.new(0.05, 0.06, -0.05),
				Vector3.one * 0.07,
				Color3.new(1, 1, 1)
			),
			Enum.Material.Neon
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Sobrolho",
				eye + Vector3.new(0, 0.22, 0.02),
				Vector3.new(0.38, 0.1, 0.12),
				pal.Skin:Lerp(Color3.new(0, 0, 0), 0.25)
			),
			Enum.Material.SmoothPlastic
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Bochecha",
				face + Vector3.new(side * 0.5, -0.2, -0.15),
				Vector3.new(0.35, 0.25, 0.1),
				pal.Skin:Lerp(Color3.fromRGB(255, 150, 170), 0.35)
			),
			Enum.Material.SmoothPlastic
		)
		-- Dentinho.
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Dente",
				face + Vector3.new(side * 0.22, -0.42, -0.25),
				Vector3.new(0.12, 0.18, 0.06),
				Color3.fromRGB(250, 250, 245)
			),
			Enum.Material.SmoothPlastic
		)
		-- Chifre curvo: três troços a subir para fora e a curvar para trás.
		local hornColor = pal.Horn
		local p0 = head + Vector3.new(side * 0.8, 0.75, 0.1)
		local p1 = p0 + Vector3.new(side * 0.55, 0.35, 0.05)
		local p2 = p1 + Vector3.new(side * 0.25, 0.45, 0.2)
		local p3 = p2 + Vector3.new(-side * 0.05, 0.3, 0.3)
		deco(
			"Head",
			Parts.longEllipsoid(b, "Chifre", p0, p1, 0.38, 0.38, hornColor),
			Enum.Material.SmoothPlastic
		)
		deco(
			"Head",
			Parts.longEllipsoid(b, "Chifre", p1, p2, 0.3, 0.3, hornColor),
			Enum.Material.SmoothPlastic
		)
		deco(
			"Head",
			Parts.longEllipsoid(b, "Chifre", p2, p3, 0.2, 0.2, hornColor:Lerp(Color3.new(1, 1, 1), 0.2)),
			Enum.Material.SmoothPlastic
		)
	end
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"Nariz",
			face + Vector3.new(0, -0.05, -0.27),
			Vector3.new(0.3, 0.2, 0.18),
			pal.Skin:Lerp(Color3.new(0, 0, 0), 0.35)
		),
		Enum.Material.SmoothPlastic
	)
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"Boca",
			face + Vector3.new(0, -0.35, -0.23),
			Vector3.new(0.75, 0.12, 0.08),
			Color3.fromRGB(40, 50, 70)
		),
		Enum.Material.SmoothPlastic
	)

	return b.model, bones
end

return Yeti
