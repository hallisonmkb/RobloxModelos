--!strict
-- Alien Nórdico: ~2 m (6,6 studs), humanoide alto e sereno, pele muito clara, rosto de traços
-- finos (arcadas, maçãs do rosto altas, nariz fino, lábios, maxilar e queixo marcados), olhos
-- azuis, cabelo platinado comprido em madeixas. Túnica branca comprida de tecido com pregas,
-- manto até aos tornozelos, mangas largas, gola alta, cinto e bordados prateados, botas claras.
-- Rodeado por uma aura de proteção.

local Parts = require(script.Parent:WaitForChild("Parts"))
local Biped = require(script.Parent:WaitForChild("Biped"))

local SKIN = Color3.fromRGB(240, 226, 216)
local SKIN_SHADE = Color3.fromRGB(225, 205, 195)
local ROBE = Color3.fromRGB(238, 238, 244)
local FOLD = Color3.fromRGB(222, 224, 234)
local SILVER = Color3.fromRGB(200, 205, 215)
local HAIR = Color3.fromRGB(245, 235, 200)
local HAIR_SHADE = Color3.fromRGB(225, 212, 170)
local BOOT = Color3.fromRGB(215, 218, 226)

local spec: Biped.Spec = {
	Skin = SKIN,
	Reflectance = 0.02,
	Muscle = 0.6,
	BodyColor = ROBE,
	LegColor = ROBE,
	ArmColor = ROBE,
	HandColor = SKIN,
	HipY = 3.0,
	HipWidth = 0.7,
	KneeForward = -0.15,
	FootY = 0.3,
	FootLength = 0.9,
	FootWidth = 0.36,
	LegThick = 0.46,
	ShinThick = 0.36,
	TorsoLength = 2.3,
	TorsoWidth = 1.2,
	TorsoDepth = 0.72,
	ShoulderWidth = 1.6,
	UpperArm = 1.3,
	Forearm = 1.2,
	ArmThick = 0.36,
	HandLength = 0.42,
	Fingers = 4,
	FingerLength = 0.34,
	FingerThick = 0.075,
	NeckLength = 0.42,
	NeckThick = 0.36,
	HeadSize = Vector3.new(0.8, 1.02, 0.92),
	HeadForward = -0.05,
}

local Nordico = {}

Nordico.Gait = {
	LegSwing = 0.3,
	KneeBend = 0.5,
	KneeRest = 0.05,
	ArmSwing = 0.15,
	ArmRest = 0.05,
	ElbowRest = 0.25,
	ElbowSwing = 0.1,
	StepRate = 2.4,
	Bob = 0.04,
	Tilt = 0.02,
	RobeSway = 0.06,
}

-- style: "Tunica" (túnica comprida e manto, como nas imagens de referência) ou "Traje" (fato
-- justo ao corpo, branco com linhas prateadas, como nos relatos de contactados).
function Nordico.build(origin: CFrame, auraRadius: number, style: string?): (Model, Biped.Bones)
	local tunic = style ~= "Traje"
	local b, bones = Biped.build("Nordico", origin, spec)
	local function deco(boneName: string, p: BasePart, material: Enum.Material?, reflectance: number?)
		return Biped.deco(bones, boneName, p, material, reflectance)
	end
	local function cloth(boneName: string, p: BasePart)
		return Biped.deco(bones, boneName, p, Enum.Material.Fabric, 0)
	end
	local function silver(boneName: string, p: BasePart)
		return Biped.deco(bones, boneName, p, Enum.Material.Metal, 0.25)
	end
	local function hair(p: BasePart)
		return Biped.deco(bones, "Head", p, Enum.Material.SmoothPlastic, 0.12)
	end

	-- Túnica: textura de tecido. Traje justo: liso e com um leve brilho.
	for _, p in b.model:GetDescendants() do
		if p:IsA("BasePart") and p.Color == ROBE then
			p.Material = if tunic then Enum.Material.Fabric else Enum.Material.SmoothPlastic
			p.Reflectance = if tunic then 0 else 0.12
		end
	end

	local hipY = spec.HipY
	local shoulderY = hipY + spec.TorsoLength
	local head = Vector3.new(0, shoulderY + spec.NeckLength + spec.HeadSize.Y * 0.42, -0.05)

	-- Emblema das Plêiades no peito: sete estrelas a brilhar.
	local stars = {
		Vector3.new(-0.12, 0.1, 0),
		Vector3.new(0, 0.16, 0),
		Vector3.new(0.1, 0.08, 0),
		Vector3.new(-0.04, 0.02, 0),
		Vector3.new(0.14, -0.04, 0),
		Vector3.new(-0.16, -0.06, 0),
		Vector3.new(0.02, -0.1, 0),
	}
	local emblem = Vector3.new(0.3, shoulderY - 0.55, -0.42)
	for _, s in stars do
		deco(
			"Torso",
			Parts.ellipsoid(b, "Estrela", emblem + s, Vector3.one * 0.06, Color3.fromRGB(170, 220, 255)),
			Enum.Material.Neon
		)
	end
	silver(
		"Torso",
		Parts.ellipsoid(
			b,
			"Emblema",
			emblem + Vector3.new(0, 0.03, 0.02),
			Vector3.new(0.45, 0.4, 0.04),
			SILVER
		)
	)

	if not tunic then
		-- Traje justo: linhas prateadas nos braços, pernas e laterais do tronco, cinto e botas.
		for _, side in { -1, 1 } do
			local prefix = if side < 0 then "Left" else "Right"
			local shoulder = Vector3.new(side * spec.ShoulderWidth / 2, shoulderY - 0.25, 0)
			local elbow = shoulder + Vector3.new(side * 0.12, -spec.UpperArm, 0.1)
			local wrist = elbow + Vector3.new(side * 0.04, -spec.Forearm, -0.1)
			local out = Vector3.new(side * spec.ArmThick * 0.48, 0, 0)
			silver(
				prefix .. "UpperArm",
				Parts.longEllipsoid(b, "Linha", shoulder + out, elbow + out, 0.05, 0.05, SILVER)
			)
			silver(
				prefix .. "Forearm",
				Parts.longEllipsoid(b, "Linha", elbow + out * 0.85, wrist + out * 0.8, 0.05, 0.05, SILVER)
			)
			local hip = Vector3.new(side * spec.HipWidth / 2, hipY - 0.1, 0)
			local knee =
				Vector3.new(side * spec.HipWidth / 2 * 1.02, (hipY + spec.FootY) / 2, spec.KneeForward)
			local ankle = Vector3.new(side * spec.HipWidth / 2 * 0.95, spec.FootY, 0.1)
			local legOut = Vector3.new(side * spec.LegThick * 0.5, 0, 0)
			silver(
				prefix .. "Thigh",
				Parts.longEllipsoid(b, "Linha", hip + legOut, knee + legOut, 0.05, 0.05, SILVER)
			)
			silver(
				prefix .. "Shin",
				Parts.longEllipsoid(
					b,
					"Linha",
					knee + legOut * 0.8,
					ankle + legOut * 0.75,
					0.05,
					0.05,
					SILVER
				)
			)
			silver(
				"Torso",
				Parts.longEllipsoid(
					b,
					"Linha",
					Vector3.new(side * 0.55, shoulderY - 0.3, 0),
					Vector3.new(side * 0.45, hipY + 0.3, 0),
					0.05,
					0.05,
					SILVER
				)
			)
			silver(
				prefix .. "Forearm",
				Parts.ellipsoid(
					b,
					"Punho",
					wrist + Vector3.new(0, 0.08, 0.03),
					Vector3.new(0.36, 0.1, 0.36),
					SILVER
				)
			)
			deco(
				prefix .. "Foot",
				Parts.ellipsoid(
					b,
					"Bota",
					Vector3.new(side * spec.HipWidth / 2 * 0.95, 0.25, -0.2),
					Vector3.new(0.42, 0.5, 1.0),
					BOOT
				),
				Enum.Material.SmoothPlastic,
				0.15
			)
		end
		silver(
			"Torso",
			Parts.ellipsoid(b, "Cinto", Vector3.new(0, hipY + 0.35, 0), Vector3.new(1.1, 0.16, 0.76), SILVER)
		)
		deco(
			"Torso",
			Parts.ellipsoid(
				b,
				"Gola",
				Vector3.new(0, shoulderY + 0.1, 0.02),
				Vector3.new(0.62, 0.32, 0.6),
				ROBE
			),
			Enum.Material.SmoothPlastic,
			0.12
		)
	end

	if tunic then
		-- Saia da túnica (osso "Robe", balança ao andar): três camadas que alargam e pregas à volta.
		local robe = Parts.longEllipsoid(
			b,
			"Robe",
			Vector3.new(0, hipY + 0.3, 0),
			Vector3.new(0, 1.4, 0.02),
			1.5,
			1.05,
			ROBE
		)
		robe.Material = Enum.Material.Fabric
		bones.Robe = robe
		Parts.joint(b, bones.Pelvis, robe, Vector3.new(0, hipY + 0.2, 0))
		cloth("Robe", Parts.ellipsoid(b, "Saia", Vector3.new(0, 1.3, 0.03), Vector3.new(1.7, 1.6, 1.2), ROBE))
		cloth(
			"Robe",
			Parts.ellipsoid(b, "Barra", Vector3.new(0, 0.62, 0.04), Vector3.new(1.85, 0.9, 1.35), ROBE)
		)
		silver(
			"Robe",
			Parts.ellipsoid(b, "Debrum", Vector3.new(0, 0.3, 0.04), Vector3.new(1.88, 0.1, 1.38), SILVER)
		)
		for i = 0, 9 do
			local a = (i / 10) * math.pi * 2
			local dir = Vector3.new(math.sin(a), 0, -math.cos(a))
			local top = Vector3.new(0, hipY - 0.2, 0.02) + dir * Vector3.new(0.62, 0, 0.45)
			local bottom = Vector3.new(0, 0.35, 0.04) + dir * Vector3.new(0.9, 0, 0.66)
			cloth("Robe", Parts.longEllipsoid(b, "Prega", top, bottom, 0.16, 0.12, FOLD))
		end
		silver(
			"Robe",
			Parts.ellipsoid(b, "Bordado", Vector3.new(0, 1.6, -0.62), Vector3.new(0.1, 2.4, 0.06), SILVER)
		)

		-- Manto: dos ombros até aos tornozelos, com pregas.
		local capeTop = Vector3.new(0, shoulderY - 0.1, 0.4)
		local capeBottom = Vector3.new(0, 0.45, 0.85)
		cloth("Torso", Parts.longEllipsoid(b, "Manto", capeTop, capeBottom, 1.65, 0.22, ROBE))
		for i = -2, 2 do
			cloth(
				"Torso",
				Parts.longEllipsoid(
					b,
					"Prega",
					capeTop + Vector3.new(i * 0.3, -0.2, 0.08),
					capeBottom + Vector3.new(i * 0.32, 0.1, 0.08),
					0.14,
					0.1,
					FOLD
				)
			)
		end
		silver(
			"Torso",
			Parts.ellipsoid(
				b,
				"Broche",
				Vector3.new(0, shoulderY - 0.05, -0.35),
				Vector3.new(0.18, 0.18, 0.06),
				SILVER
			)
		)

		-- Cinto com fivela, gola alta, bordados no peito e ombreiras de prata.
		silver(
			"Torso",
			Parts.ellipsoid(b, "Cinto", Vector3.new(0, hipY + 0.35, 0), Vector3.new(1.28, 0.2, 0.82), SILVER)
		)
		silver(
			"Torso",
			Parts.ellipsoid(
				b,
				"Fivela",
				Vector3.new(0, hipY + 0.35, -0.42),
				Vector3.new(0.26, 0.24, 0.06),
				SILVER
			)
		)
		cloth(
			"Torso",
			Parts.ellipsoid(
				b,
				"Gola",
				Vector3.new(0, shoulderY + 0.12, 0.02),
				Vector3.new(0.8, 0.5, 0.74),
				ROBE
			)
		)
		silver(
			"Torso",
			Parts.ellipsoid(
				b,
				"Bordado",
				Vector3.new(0, shoulderY - 1.0, -0.38),
				Vector3.new(0.1, 1.4, 0.05),
				SILVER
			)
		)
	end
	for _, side in { -1, 1 } do
		if tunic then
			silver(
				"Torso",
				Parts.ellipsoidAt(
					b,
					"Bordado",
					CFrame.new(Vector3.new(side * 0.25, shoulderY - 0.45, -0.38))
						* CFrame.Angles(0, 0, side * 0.6),
					Vector3.new(0.06, 0.6, 0.05),
					SILVER
				)
			)
			local prefix = if side < 0 then "Left" else "Right"
			local shoulder = Vector3.new(side * spec.ShoulderWidth / 2, shoulderY - 0.25, 0)
			local elbow = shoulder + Vector3.new(side * 0.12, -spec.UpperArm, 0.1)
			local wrist = elbow + Vector3.new(side * 0.04, -spec.Forearm, -0.1)
			silver(
				prefix .. "UpperArm",
				Parts.ellipsoid(
					b,
					"Ombreira",
					shoulder + Vector3.new(side * 0.08, 0.05, 0),
					Vector3.new(0.62, 0.28, 0.6),
					SILVER
				)
			)
			-- Mangas largas com prega e punho de prata.
			cloth(
				prefix .. "Forearm",
				Parts.longEllipsoid(
					b,
					"Manga",
					elbow:Lerp(wrist, 0.35),
					wrist + Vector3.new(0, 0.05, 0.03),
					0.62,
					0.62,
					ROBE
				)
			)
			cloth(
				prefix .. "Forearm",
				Parts.longEllipsoid(
					b,
					"Prega",
					elbow:Lerp(wrist, 0.4) + Vector3.new(0, 0, 0.26),
					wrist + Vector3.new(0, 0.1, 0.3),
					0.12,
					0.1,
					FOLD
				)
			)
			silver(
				prefix .. "Forearm",
				Parts.ellipsoid(
					b,
					"Punho",
					wrist + Vector3.new(0, 0.1, 0.03),
					Vector3.new(0.64, 0.08, 0.64),
					SILVER
				)
			)
			-- Botas.
			deco(
				prefix .. "Foot",
				Parts.ellipsoid(
					b,
					"Bota",
					Vector3.new(side * spec.HipWidth / 2 * 0.95, 0.25, -0.2),
					Vector3.new(0.42, 0.5, 1.0),
					BOOT
				),
				Enum.Material.SmoothPlastic,
				0.1
			)
		end
		-- Rosto: órbitas, olhos com íris azul, pálpebras, sobrancelhas, maçãs, orelhas.
		local eye = head + Vector3.new(side * 0.18, 0.1, -0.44)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Orbita",
				eye + Vector3.new(0, 0.01, 0.03),
				Vector3.new(0.24, 0.15, 0.08),
				SKIN_SHADE
			)
		)
		deco("Head", Parts.ellipsoid(b, "Olho", eye, Vector3.new(0.16, 0.085, 0.06), Color3.new(1, 1, 1)))
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Iris",
				eye + Vector3.new(0, 0, -0.03),
				Vector3.new(0.075, 0.075, 0.03),
				Color3.fromRGB(90, 160, 230)
			),
			Enum.Material.Neon
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Pupila",
				eye + Vector3.new(0, 0, -0.04),
				Vector3.new(0.03, 0.03, 0.02),
				Color3.new(0.05, 0.05, 0.1)
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Palpebra",
				eye + Vector3.new(0, 0.05, 0.005),
				Vector3.new(0.19, 0.04, 0.07),
				SKIN
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(b, "Arcada", eye + Vector3.new(0, 0.11, 0.03), Vector3.new(0.24, 0.06, 0.1), SKIN)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Sobrancelha",
				eye + Vector3.new(side * 0.01, 0.13, 0),
				Vector3.new(0.21, 0.035, 0.05),
				HAIR_SHADE
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Maca",
				head + Vector3.new(side * 0.25, -0.06, -0.33),
				Vector3.new(0.2, 0.15, 0.2),
				SKIN
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Orelha",
				head + Vector3.new(side * 0.4, 0.02, 0.05),
				Vector3.new(0.07, 0.25, 0.14),
				SKIN
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Lobulo",
				head + Vector3.new(side * 0.41, -0.1, 0.08),
				Vector3.new(0.06, 0.08, 0.08),
				SKIN_SHADE
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Narina",
				head + Vector3.new(side * 0.04, -0.19, -0.5),
				Vector3.new(0.035, 0.025, 0.03),
				SKIN_SHADE
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Angulo",
				head + Vector3.new(side * 0.3, -0.32, -0.02),
				Vector3.new(0.14, 0.22, 0.22),
				SKIN
			)
		)
	end

	-- Nariz fino (cana e ponta), lábios, queixo, maxilar e pomo de Adão.
	deco(
		"Head",
		Parts.longEllipsoid(
			b,
			"Nariz",
			head + Vector3.new(0, 0.05, -0.44),
			head + Vector3.new(0, -0.15, -0.52),
			0.09,
			0.11,
			SKIN
		)
	)
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"PontaNariz",
			head + Vector3.new(0, -0.16, -0.5),
			Vector3.new(0.12, 0.08, 0.09),
			SKIN
		)
	)
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"LabioCima",
			head + Vector3.new(0, -0.27, -0.44),
			Vector3.new(0.2, 0.04, 0.06),
			Color3.fromRGB(215, 175, 170)
		)
	)
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"LabioBaixo",
			head + Vector3.new(0, -0.31, -0.43),
			Vector3.new(0.17, 0.045, 0.06),
			Color3.fromRGB(220, 182, 176)
		)
	)
	deco(
		"Head",
		Parts.ellipsoid(b, "Queixo", head + Vector3.new(0, -0.43, -0.25), Vector3.new(0.34, 0.24, 0.34), SKIN)
	)
	deco(
		"Head",
		Parts.ellipsoid(b, "Maxilar", head + Vector3.new(0, -0.3, -0.05), Vector3.new(0.66, 0.38, 0.66), SKIN)
	)
	deco(
		"Neck",
		Parts.ellipsoid(
			b,
			"Pomo",
			Vector3.new(0, shoulderY + 0.25, -0.17),
			Vector3.new(0.08, 0.1, 0.06),
			SKIN
		)
	)

	-- Cabelo platinado: calote, risca ao meio e madeixas compridas à volta.
	hair(Parts.ellipsoid(b, "Cabelo", head + Vector3.new(0, 0.33, 0.12), Vector3.new(0.9, 0.68, 0.98), HAIR))
	hair(
		Parts.ellipsoid(
			b,
			"Risca",
			head + Vector3.new(0, 0.66, 0.02),
			Vector3.new(0.03, 0.03, 0.6),
			HAIR_SHADE
		)
	)
	for i = 0, 10 do
		local a = math.rad(-110 + i * 22) -- de um lado ao outro, por trás
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		local top = head + Vector3.new(0, 0.28, 0.1) + dir * 0.4
		local length = 1.5 + (1 - math.abs(i - 5) / 5) * 0.4
		local bottom = top + Vector3.new(dir.X * 0.12, -length, dir.Z * 0.15 + 0.12)
		hair(
			Parts.longEllipsoid(
				b,
				"Madeixa",
				top,
				bottom,
				0.22,
				0.16,
				if i % 2 == 0 then HAIR else HAIR_SHADE
			)
		)
	end
	for _, side in { -1, 1 } do
		-- Madeixas da frente atrás das orelhas, a cair sobre os ombros.
		local top = head + Vector3.new(side * 0.36, 0.25, -0.05)
		hair(
			Parts.longEllipsoid(
				b,
				"Madeixa",
				top,
				top + Vector3.new(side * 0.12, -1.25, 0.12),
				0.2,
				0.14,
				HAIR
			)
		)
	end

	-- Aura de proteção (presa à pélvis).
	local aura = Parts.ellipsoid(
		b,
		"Aura",
		Vector3.new(0, hipY, 0),
		Vector3.one * auraRadius * 2,
		Color3.fromRGB(150, 220, 255)
	)
	aura.Material = Enum.Material.ForceField
	aura.Transparency = 0.2
	deco("Pelvis", aura)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(170, 225, 255)
	light.Range = auraRadius
	light.Brightness = 1.5
	light.Parent = bones.Torso

	return b.model, bones
end

return Nordico
