--!strict
-- Pé-Grande (folclore norte-americano): primata enorme (~10 studs), curvado, braços compridos até
-- aos joelhos, pelo cinzento-acastanhado desgrenhado e coberto de neve, cara escura de couro,
-- sobrolho pesado, barba de pelo. Versão realista, diferente do Yeti (que é fofo e azulado).

local Parts = require(script.Parent:WaitForChild("Parts"))
local Biped = require(script.Parent:WaitForChild("Biped"))

local FUR = Color3.fromRGB(140, 132, 124)
local FUR_DARK = Color3.fromRGB(98, 90, 84)
local SNOW = Color3.fromRGB(235, 240, 246)
local FACE = Color3.fromRGB(58, 48, 44)

local spec: Biped.Spec = {
	Skin = FUR,
	Material = Enum.Material.Fabric,
	HandColor = FACE,
	Muscle = 1.2,
	HipY = 3.3,
	HipWidth = 1.2,
	KneeForward = -0.2,
	FootY = 0.35,
	FootLength = 1.8, -- pés enormes
	FootWidth = 0.75,
	Toes = 5,
	LegThick = 0.6,
	ShinThick = 0.5,
	TorsoLength = 3.2,
	TorsoWidth = 2.3,
	TorsoDepth = 1.7,
	ShoulderWidth = 2.7,
	UpperArm = 2.5,
	Forearm = 2.4, -- braços compridos
	ArmThick = 0.48,
	HandLength = 0.8,
	Fingers = 4,
	FingerLength = 0.5,
	FingerThick = 0.13,
	Thumb = true,
	ClawColor = Color3.fromRGB(40, 34, 30),
	NeckLength = 0.2,
	NeckThick = 0.8,
	NeckForward = -0.3,
	HeadSize = Vector3.new(1.45, 1.7, 1.5),
	HeadForward = -0.45,
}

local PeGrande = {}

-- Passos largos e pesados, corpo curvado, braços a balançar muito.
PeGrande.Gait = {
	LegSwing = 0.6,
	KneeBend = 0.8,
	KneeRest = 0.2,
	ArmSwing = 0.55,
	ArmRest = 0.15,
	ElbowRest = 0.3,
	ElbowSwing = 0.3,
	StepRate = 0.9,
	Bob = 0.2,
	Tilt = 0.06,
}

function PeGrande.build(origin: CFrame, seed: number?): (Model, Biped.Bones)
	local b, bones = Biped.build("PeGrande", origin, spec)
	local function deco(boneName: string, p: BasePart, material: Enum.Material?)
		return Biped.deco(bones, boneName, p, material or Enum.Material.Fabric)
	end
	local rng = Random.new(seed or 1)
	local hipY = spec.HipY
	local shoulderY = hipY + spec.TorsoLength
	local head = Vector3.new(0, shoulderY + spec.NeckLength + spec.HeadSize.Y * 0.42, spec.HeadForward or 0)

	-- Corpo esculpido de primata: cintura mais estreita, peito largo, ombros enormes em V e costas
	-- curvadas com bossa por trás do pescoço (corre curvado). Peito mais escuro.
	Biped.sculpt(b, bones, "Torso", "Pelo", {
		{ hipY - 0.5, 1.0, 0.85, 0.1 },
		{ hipY + 0.2, 1.25, 0.95, 0.15 },
		{ hipY + 1.0, 1.2, 0.95, 0.1 },
		{ hipY + 1.8, 1.45, 1.05, 0.15 },
		{ hipY + 2.5, 1.72, 1.15, 0.25 },
		{ hipY + 3.2, 1.62, 1.1, 0.35 },
		{ hipY + 3.7, 1.0, 0.9, 0.2 },
	}, FUR)
	deco(
		"Torso",
		Parts.ellipsoid(b, "Bossa", Vector3.new(0, hipY + 3.3, 0.6), Vector3.new(1.9, 1.3, 1.2), FUR)
	)
	for _, side in { -1, 1 } do
		-- Músculo do ombro (deltoide) bem marcado.
		deco(
			"Torso",
			Parts.ellipsoid(
				b,
				"Ombro",
				Vector3.new(side * 1.45, hipY + 3.05, 0.1),
				Vector3.new(1.2, 1.1, 1.2),
				FUR
			)
		)
	end
	deco(
		"Torso",
		Parts.ellipsoid(b, "Peito", Vector3.new(0, hipY + 2.2, -0.85), Vector3.new(1.8, 1.6, 0.4), FUR_DARK)
	)
	-- Pelo desgrenhado em camadas: madeixas compridas coladas ao corpo, a cair (só as pontas
	-- saem do contorno), algumas mais escuras e outras com neve agarrada.
	for layer = 0, 4 do
		local y = hipY + 3.4 - layer * 0.85
		local count = 11
		for k = 1, count do
			local a = (k + layer * 0.5) / count * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			local top = Vector3.new(math.cos(a) * 1.3, y, math.sin(a) * 1.0 + 0.1)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local tip = top + out * 0.3 + Vector3.new(0, -rng:NextNumber(0.9, 1.3), 0)
			local roll = rng:NextNumber()
			local color = if roll < 0.2 then SNOW elseif roll < 0.55 then FUR_DARK else FUR
			deco("Torso", Parts.longEllipsoid(b, "Madeixa", top, tip, 0.7, 0.5, color))
		end
	end
	-- Mangas de pelo grossas nos braços e nas pernas (os membros eram finos).
	Biped.furSleeves(b, bones, { "LeftUpperArm", "RightUpperArm", "LeftForearm", "RightForearm" }, 2.5, FUR)
	Biped.furSleeves(b, bones, { "LeftThigh", "RightThigh", "LeftShin", "RightShin" }, 2.3, FUR)
	for _, side in { -1, 1 } do
		local prefix = if side < 0 then "Left" else "Right"
		for _, boneName in { prefix .. "UpperArm", prefix .. "Forearm", prefix .. "Thigh", prefix .. "Shin" } do
			local bone = bones[boneName]
			if bone then
				local p = (b.origin:Inverse() * bone.CFrame).Position
				for k = -1, 1 do
					local top = p + Vector3.new(side * 0.32, k * 0.55, 0.1)
					local tip = top + Vector3.new(side * 0.2, -0.9, 0.1)
					local color = if k == 1 and boneName:find("Arm") then SNOW else FUR_DARK
					deco(boneName, Parts.longEllipsoid(b, "Madeixa", top, tip, 0.45, 0.35, color))
				end
			end
		end
	end

	-- Cabeça: crista de pelo, cara escura, sobrolho pesado, olhos pequenos, nariz achatado, barba.
	deco(
		"Head",
		Parts.ellipsoid(b, "PeloCabeca", head + Vector3.new(0, 0.25, 0.15), Vector3.new(1.65, 1.9, 1.6), FUR)
	)
	local face = head + Vector3.new(0, -0.05, -0.62)
	deco(
		"Head",
		Parts.ellipsoid(b, "Cara", face, Vector3.new(0.95, 1.05, 0.45), FACE),
		Enum.Material.SmoothPlastic
	)
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"Sobrolho",
			face + Vector3.new(0, 0.32, -0.12),
			Vector3.new(1.0, 0.25, 0.3),
			FUR_DARK
		)
	)
	for _, side in { -1, 1 } do
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Olho",
				face + Vector3.new(side * 0.2, 0.15, -0.2),
				Vector3.new(0.14, 0.1, 0.08),
				Color3.fromRGB(30, 20, 15)
			),
			Enum.Material.SmoothPlastic
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Brilho",
				face + Vector3.new(side * 0.21, 0.17, -0.24),
				Vector3.one * 0.04,
				Color3.fromRGB(255, 220, 160)
			),
			Enum.Material.Neon
		)
	end
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"Nariz",
			face + Vector3.new(0, -0.08, -0.24),
			Vector3.new(0.35, 0.22, 0.2),
			FACE:Lerp(Color3.new(0, 0, 0), 0.3)
		),
		Enum.Material.SmoothPlastic
	)
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"Boca",
			face + Vector3.new(0, -0.32, -0.2),
			Vector3.new(0.4, 0.06, 0.08),
			Color3.fromRGB(25, 18, 16)
		),
		Enum.Material.SmoothPlastic
	)
	deco(
		"Head",
		Parts.longEllipsoid(
			b,
			"Barba",
			face + Vector3.new(0, -0.35, -0.12),
			face + Vector3.new(0, -1.05, -0.05),
			0.85,
			0.4,
			FUR:Lerp(SNOW, 0.35)
		)
	)
	-- Neve nos ombros e na cabeça.
	for _, side in { -1, 1 } do
		deco(
			"Torso",
			Parts.ellipsoid(
				b,
				"Neve",
				Vector3.new(side * 0.9, shoulderY + 0.05, 0.1),
				Vector3.new(0.9, 0.25, 0.8),
				SNOW
			),
			Enum.Material.Snow
		)
	end
	deco(
		"Head",
		Parts.ellipsoid(b, "Neve", head + Vector3.new(0, 1.05, 0.15), Vector3.new(0.9, 0.25, 0.8), SNOW),
		Enum.Material.Snow
	)

	return b.model, bones
end

return PeGrande
