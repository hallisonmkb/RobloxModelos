--!strict
-- Alien Grey: ~1,3 m (4,3 studs), pele cinzenta lisa, corpo franzino (costelas e clavículas à
-- vista), crânio enorme com têmporas salientes, olhos pretos amendoados que envolvem a cabeça,
-- nariz quase inexistente, boca minúscula e mãos com 3 dedos compridos e polegar.

local Parts = require(script.Parent:WaitForChild("Parts"))
local Biped = require(script.Parent:WaitForChild("Biped"))

local SKIN = Color3.fromRGB(150, 156, 163)
local SHADE = Color3.fromRGB(118, 124, 131)
local EYE = Color3.fromRGB(6, 6, 9)

local spec: Biped.Spec = {
	Skin = SKIN,
	Reflectance = 0.06,
	Muscle = 0.35,
	HipY = 1.55,
	HipWidth = 0.46,
	KneeForward = -0.12,
	FootY = 0.16,
	FootLength = 0.55,
	FootWidth = 0.26,
	Toes = 3,
	LegThick = 0.24,
	ShinThick = 0.18,
	TorsoLength = 1.15,
	TorsoWidth = 0.7,
	TorsoDepth = 0.46,
	ShoulderWidth = 0.9,
	UpperArm = 0.95,
	Forearm = 0.95,
	ArmThick = 0.16,
	HandLength = 0.32,
	Fingers = 3,
	FingerLength = 0.5,
	FingerThick = 0.06,
	NeckLength = 0.38,
	NeckThick = 0.17,
	HeadSize = Vector3.new(1.3, 1.2, 1.3),
	HeadForward = 0.05,
}

local Grey = {}

Grey.Gait = {
	LegSwing = 0.4,
	KneeBend = 0.7,
	KneeRest = 0.1,
	ArmSwing = 0.25,
	ArmRest = 0.05,
	ElbowRest = 0.2,
	ElbowSwing = 0.2,
	StepRate = 3.9,
	Bob = 0.05,
	Tilt = 0.04,
}

function Grey.build(origin: CFrame): (Model, Biped.Bones)
	local b, bones = Biped.build("Grey", origin, spec)
	local function deco(boneName: string, p: BasePart, material: Enum.Material?, reflectance: number?)
		return Biped.deco(bones, boneName, p, material, reflectance or 0.06)
	end

	local shoulderY = spec.HipY + spec.TorsoLength
	local head = Vector3.new(0, shoulderY + spec.NeckLength + spec.HeadSize.Y * 0.42, 0.05)

	-- Crânio grande, têmporas, maçãs do rosto e queixo pequeno.
	deco(
		"Head",
		Parts.ellipsoid(b, "Cranio", head + Vector3.new(0, 0.3, 0.25), Vector3.new(1.6, 1.4, 1.6), SKIN)
	)
	deco(
		"Head",
		Parts.ellipsoid(b, "Testa", head + Vector3.new(0, 0.38, -0.28), Vector3.new(1.1, 0.65, 0.5), SKIN)
	)
	deco(
		"Head",
		Parts.ellipsoid(b, "Queixo", head + Vector3.new(0, -0.48, -0.28), Vector3.new(0.62, 0.72, 0.7), SKIN)
	)
	for _, side in { -1, 1 } do
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Tempora",
				head + Vector3.new(side * 0.68, 0.35, 0.05),
				Vector3.new(0.4, 0.75, 0.9),
				SKIN
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Maca",
				head + Vector3.new(side * 0.36, -0.2, -0.42),
				Vector3.new(0.35, 0.3, 0.3),
				SKIN
			)
		)
		-- Olhos amendoados enormes, inclinados e a envolver a cabeça.
		deco(
			"Head",
			Parts.ellipsoidAt(
				b,
				"Olho",
				CFrame.new(head + Vector3.new(side * 0.33, 0, -0.66))
					* CFrame.Angles(0, side * 0.55, side * 0.45),
				Vector3.new(0.72, 0.38, 0.26),
				EYE
			),
			Enum.Material.Glass,
			0.5
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Narina",
				head + Vector3.new(side * 0.05, -0.3, -0.66),
				Vector3.new(0.04, 0.07, 0.04),
				SHADE
			)
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Ouvido",
				head + Vector3.new(side * 0.78, -0.02, 0.1),
				Vector3.new(0.05, 0.12, 0.08),
				SHADE
			)
		)
		-- Costelas e linha do abdómen.
		for i = 1, 4 do
			local y = spec.HipY + spec.TorsoLength * (0.4 + i * 0.12)
			deco(
				"Torso",
				Parts.ellipsoidAt(
					b,
					"Costela",
					CFrame.new(Vector3.new(side * 0.24, y, -0.19)) * CFrame.Angles(0, side * 0.3, side * 0.35),
					Vector3.new(0.38, 0.05, 0.1),
					SHADE
				)
			)
		end
	end
	deco(
		"Head",
		Parts.ellipsoid(b, "Boca", head + Vector3.new(0, -0.55, -0.6), Vector3.new(0.22, 0.03, 0.04), SHADE)
	)
	deco(
		"Torso",
		Parts.ellipsoid(
			b,
			"Esterno",
			Vector3.new(0, shoulderY - 0.45, -0.22),
			Vector3.new(0.06, 0.55, 0.05),
			SHADE
		)
	)
	deco(
		"Torso",
		Parts.ellipsoid(
			b,
			"Umbigo",
			Vector3.new(0, spec.HipY + 0.3, -0.2),
			Vector3.new(0.05, 0.08, 0.03),
			SHADE
		)
	)

	return b.model, bones
end

return Grey
