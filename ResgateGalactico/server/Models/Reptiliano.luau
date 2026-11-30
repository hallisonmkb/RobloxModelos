--!strict
-- Alien Reptiliano: ~2,1 m (6,6 studs), musculoso e ligeiramente curvado para a frente.
-- Pele de couro verde-oliva com riscas escuras nas costas, placas ósseas e crista dorsal,
-- ventre claro em placas, cabeça de lagarto (crânio achatado, focinho comprido, mandíbula
-- entreaberta com dentes em cima e em baixo, narinas, ouvidos, arcadas e chifres), papada,
-- dorsais largos, escamas salientes nos ombros, antebraços e coxas, pés de 3 dedos com garras
-- e cauda grossa com crista e ventre.

local Parts = require(script.Parent:WaitForChild("Parts"))
local Biped = require(script.Parent:WaitForChild("Biped"))

local SKIN = Color3.fromRGB(82, 108, 52)
local SKIN_DARK = Color3.fromRGB(60, 80, 38)
local BELLY = Color3.fromRGB(160, 165, 105)
local PLATE = Color3.fromRGB(48, 62, 32)
local CLAW = Color3.fromRGB(40, 35, 30)
local TOOTH = Color3.fromRGB(235, 230, 205)
local MOUTH = Color3.fromRGB(120, 45, 45)

local SKIN_MATERIAL = Enum.Material.Leather
local PLATE_MATERIAL = Enum.Material.Slate

local spec: Biped.Spec = {
	Skin = SKIN,
	Material = SKIN_MATERIAL,
	Reflectance = 0,
	Muscle = 1.3,
	HipY = 2.85,
	HipWidth = 1.05,
	KneeForward = -0.4,
	FootY = 0.42,
	FootLength = 1.2,
	FootWidth = 0.6,
	Toes = 3,
	LegThick = 0.62,
	ShinThick = 0.42,
	TorsoLength = 2.1,
	TorsoWidth = 1.6,
	TorsoDepth = 1.05,
	ShoulderWidth = 2.2,
	UpperArm = 1.35,
	Forearm = 1.25,
	ArmThick = 0.46,
	HandLength = 0.55,
	Fingers = 3,
	FingerLength = 0.48,
	FingerThick = 0.12,
	ClawColor = CLAW,
	NeckLength = 0.55,
	NeckThick = 0.72,
	NeckForward = -0.35,
	HeadSize = Vector3.new(0.9, 0.72, 1.0),
	HeadForward = -0.12,
}

local Reptiliano = {}

Reptiliano.Gait = {
	LegSwing = 0.5,
	KneeBend = 0.9,
	KneeRest = 0.25,
	ArmSwing = 0.35,
	ArmRest = 0.2,
	ElbowRest = 0.5,
	ElbowSwing = 0.3,
	StepRate = 1.96,
	Bob = 0.12,
	Tilt = 0.06,
	TailWave = 0.25,
}

function Reptiliano.build(origin: CFrame): (Model, Biped.Bones)
	local b, bones = Biped.build("Reptiliano", origin, spec)
	local function deco(boneName: string, p: BasePart, material: Enum.Material?)
		return Biped.deco(bones, boneName, p, material or SKIN_MATERIAL, 0)
	end
	local function scale(boneName: string, at: Vector3, size: Vector3)
		deco(boneName, Parts.ellipsoid(b, "Escama", at, size, PLATE), PLATE_MATERIAL)
	end

	local hipY = spec.HipY
	local shoulderY = hipY + spec.TorsoLength
	local neckTop = Vector3.new(0, shoulderY + spec.NeckLength, -0.35)
	local head = neckTop + Vector3.new(0, spec.HeadSize.Y * 0.42, -0.12)

	-- Cabeça: crânio achatado, focinho em dois troços, mandíbula entreaberta.
	local snoutTip = head + Vector3.new(0, -0.12, -1.45)
	deco(
		"Head",
		Parts.longEllipsoid(
			b,
			"Focinho",
			head + Vector3.new(0, 0.02, -0.25),
			head + Vector3.new(0, -0.05, -0.95),
			0.78,
			0.58,
			SKIN
		)
	)
	deco(
		"Head",
		Parts.longEllipsoid(b, "Focinho", head + Vector3.new(0, -0.03, -0.75), snoutTip, 0.55, 0.42, SKIN)
	)
	local jawBack = head + Vector3.new(0, -0.38, -0.1)
	local jawTip = head + Vector3.new(0, -0.55, -1.3)
	deco("Head", Parts.longEllipsoid(b, "Mandibula", jawBack, jawTip, 0.62, 0.26, BELLY))
	deco(
		"Head",
		Parts.longEllipsoid(
			b,
			"Boca",
			head + Vector3.new(0, -0.3, -0.3),
			head + Vector3.new(0, -0.35, -1.2),
			0.45,
			0.12,
			MOUTH
		),
		Enum.Material.SmoothPlastic
	)
	for _, side in { -1, 1 } do
		-- Dentes em cima (a apontar para baixo) e em baixo (a apontar para cima).
		for i = 0, 5 do
			local t = i / 5
			local upper = head + Vector3.new(side * (0.28 - t * 0.12), -0.22, -0.3 - t * 0.95)
			deco(
				"Head",
				Parts.segment(b, "Dente", upper, upper + Vector3.new(0, -0.12, 0), 0.05, TOOTH),
				Enum.Material.SmoothPlastic
			)
			local lower = head + Vector3.new(side * (0.26 - t * 0.12), -0.45, -0.35 - t * 0.85)
			deco(
				"Head",
				Parts.segment(b, "Dente", lower, lower + Vector3.new(0, 0.1, 0), 0.04, TOOTH),
				Enum.Material.SmoothPlastic
			)
		end
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Narina",
				snoutTip + Vector3.new(side * 0.12, 0.14, 0.12),
				Vector3.new(0.08, 0.06, 0.1),
				Color3.new(0, 0, 0)
			),
			Enum.Material.SmoothPlastic
		)

		-- Olhos em fenda com arcada saliente; ouvido; bochechas e escamas da face.
		local eye = head + Vector3.new(side * 0.36, 0.12, -0.38)
		deco(
			"Head",
			Parts.ellipsoid(b, "Olho", eye, Vector3.new(0.24, 0.22, 0.2), Color3.fromRGB(230, 195, 40)),
			Enum.Material.Neon
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Pupila",
				eye + Vector3.new(side * 0.05, 0, -0.07),
				Vector3.new(0.04, 0.19, 0.06),
				Color3.new(0, 0, 0)
			),
			Enum.Material.SmoothPlastic
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Arcada",
				eye + Vector3.new(side * 0.02, 0.14, 0.02),
				Vector3.new(0.36, 0.13, 0.36),
				PLATE
			),
			PLATE_MATERIAL
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Ouvido",
				head + Vector3.new(side * 0.43, -0.05, 0.2),
				Vector3.new(0.05, 0.14, 0.12),
				Color3.new(0.05, 0.05, 0.05)
			),
			Enum.Material.SmoothPlastic
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Bochecha",
				head + Vector3.new(side * 0.4, -0.22, -0.05),
				Vector3.new(0.3, 0.38, 0.5),
				SKIN
			)
		)
		for i = 0, 2 do
			scale(
				"Head",
				head + Vector3.new(side * 0.42, -0.1 - i * 0.12, 0.25 + i * 0.05),
				Vector3.new(0.1, 0.12, 0.18)
			)
		end
		-- Chifres que descem para trás.
		for i = 0, 2 do
			local base = head + Vector3.new(side * (0.28 + i * 0.06), 0.28 - i * 0.08, 0.15 + i * 0.2)
			deco(
				"Head",
				Parts.segment(
					b,
					"Chifre",
					base,
					base + Vector3.new(side * 0.12, 0.14, 0.3),
					0.11 - i * 0.02,
					PLATE
				),
				PLATE_MATERIAL
			)
		end

		-- Dorsais (costas em V) e escamas salientes nos ombros, antebraços e coxas.
		deco(
			"Torso",
			Parts.longEllipsoid(
				b,
				"Dorsal",
				Vector3.new(side * 0.55, shoulderY - 0.35, 0.2),
				Vector3.new(side * 0.4, hipY + 0.4, 0.15),
				0.6,
				0.45,
				SKIN
			)
		)
		local prefix = if side < 0 then "Left" else "Right"
		local shoulder = Vector3.new(side * spec.ShoulderWidth / 2, shoulderY - 0.25, 0)
		for i = 0, 4 do
			scale(
				prefix .. "UpperArm",
				shoulder + Vector3.new(side * 0.3, 0.25 - i * 0.16, -0.25 + i * 0.13),
				Vector3.new(0.16, 0.12, 0.2)
			)
		end
		local elbow = shoulder + Vector3.new(side * 0.12, -spec.UpperArm, 0.1)
		for i = 1, 4 do
			scale(
				prefix .. "Forearm",
				elbow + Vector3.new(side * 0.03, -i * 0.25, 0.22),
				Vector3.new(0.14, 0.11, 0.13)
			)
		end
		local hip = Vector3.new(side * spec.HipWidth / 2, hipY - 0.1, 0)
		local knee = Vector3.new(side * spec.HipWidth / 2 * 1.02, (hipY + spec.FootY) / 2, spec.KneeForward)
		for i = 1, 4 do
			local p = hip:Lerp(knee, i / 5) + Vector3.new(side * 0.33, 0, 0.05)
			scale(prefix .. "Thigh", p, Vector3.new(0.12, 0.14, 0.18))
		end
		-- Esporão no calcanhar.
		local ankle = Vector3.new(side * spec.HipWidth / 2 * 0.95, spec.FootY, 0.1)
		deco(
			prefix .. "Foot",
			Parts.segment(
				b,
				"Esporao",
				ankle + Vector3.new(0, -0.1, 0.2),
				ankle + Vector3.new(0, -0.2, 0.45),
				0.09,
				CLAW
			),
			Enum.Material.SmoothPlastic
		)
	end

	-- Papada e garganta claras.
	deco(
		"Neck",
		Parts.longEllipsoid(
			b,
			"Papada",
			Vector3.new(0, shoulderY + 0.05, -0.38),
			neckTop + Vector3.new(0, -0.1, -0.2),
			0.5,
			0.35,
			BELLY
		)
	)

	-- Ventre em placas claras e abdominais.
	for i = 1, 5 do
		local y = hipY + 0.1 + i * 0.29
		deco(
			"Torso",
			Parts.ellipsoid(b, "Ventre", Vector3.new(0, y, -0.46), Vector3.new(0.8, 0.23, 0.3), BELLY),
			Enum.Material.SmoothPlastic
		)
	end
	for row = 0, 2 do
		for _, side in { -1, 1 } do
			deco(
				"Torso",
				Parts.ellipsoid(
					b,
					"Abdominal",
					Vector3.new(side * 0.2, hipY + 0.45 + row * 0.38, -0.5),
					Vector3.new(0.3, 0.28, 0.2),
					BELLY
				),
				Enum.Material.SmoothPlastic
			)
		end
	end

	-- Costas: crista central, duas filas de placas ósseas e riscas escuras.
	for i = 0, 3 do
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Crista",
				head + Vector3.new(0, 0.36 - i * 0.03, -0.25 + i * 0.22),
				Vector3.new(0.12, 0.24, 0.22),
				PLATE
			),
			PLATE_MATERIAL
		)
	end
	for i = 1, 7 do
		local y = shoulderY + 0.1 - i * 0.3
		deco(
			"Torso",
			Parts.ellipsoid(b, "Crista", Vector3.new(0, y, 0.56), Vector3.new(0.14, 0.28, 0.22), PLATE),
			PLATE_MATERIAL
		)
		for _, side in { -1, 1 } do
			scale("Torso", Vector3.new(side * 0.28, y + 0.12, 0.52), Vector3.new(0.2, 0.16, 0.14))
		end
		if i % 2 == 0 then
			local stripe =
				Parts.ellipsoid(b, "Risca", Vector3.new(0, y, 0.45), Vector3.new(1.2, 0.08, 0.3), SKIN_DARK)
			deco("Torso", stripe)
		end
	end

	-- Cauda em 4 segmentos com juntas (Tail1..Tail4), do quadril até ao chão.
	local points = {
		Vector3.new(0, hipY - 0.2, 0.45),
		Vector3.new(0, hipY - 0.65, 1.6),
		Vector3.new(0, hipY - 1.25, 2.65),
		Vector3.new(0, hipY - 1.85, 3.6),
		Vector3.new(0, 0.4, 4.5),
	}
	local widths = { 0.9, 0.68, 0.46, 0.28 }
	local parent: BasePart = bones.Pelvis
	for i = 1, 4 do
		local seg =
			Parts.longEllipsoid(b, "Tail" .. i, points[i], points[i + 1], widths[i], widths[i] * 0.9, SKIN)
		seg.Material = SKIN_MATERIAL
		seg.Reflectance = 0
		bones[seg.Name] = seg
		Parts.joint(b, parent, seg, points[i])
		for k = 0, 1 do
			local p = points[i]:Lerp(points[i + 1], 0.3 + k * 0.4)
			deco(
				seg.Name,
				Parts.ellipsoid(
					b,
					"Crista",
					p + Vector3.new(0, widths[i] * 0.46, 0),
					Vector3.new(0.1, 0.22, 0.22),
					PLATE
				),
				PLATE_MATERIAL
			)
		end
		deco(
			seg.Name,
			Parts.longEllipsoid(
				b,
				"Ventre",
				points[i] + Vector3.new(0, -widths[i] * 0.22, 0),
				points[i + 1] + Vector3.new(0, -widths[i] * 0.22, 0),
				widths[i] * 0.7,
				widths[i] * 0.6,
				BELLY
			),
			Enum.Material.SmoothPlastic
		)
		if i % 2 == 1 then
			deco(
				seg.Name,
				Parts.longEllipsoid(
					b,
					"Risca",
					points[i]:Lerp(points[i + 1], 0.45),
					points[i]:Lerp(points[i + 1], 0.55),
					widths[i] * 1.02,
					widths[i] * 0.92,
					SKIN_DARK
				)
			)
		end
		parent = seg
	end

	return b.model, bones
end

return Reptiliano
