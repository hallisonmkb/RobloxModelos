--!strict
-- Alien Mantis: ~2,4 m (7,5 studs). Feito no estilo dos insetos aprovados (formiga, gafanhoto):
-- membros finos de quitina com anéis nas articulações, placas com faixas semitransparentes,
-- cabeça triangular com olhos compostos enormes, ocelos, palpos, antenas compridas,
-- braços raptoriais com espinhos e gancho, abdómen de inseto atrás e asas dobradas por cima.

local Parts = require(script.Parent:WaitForChild("Parts"))
local Biped = require(script.Parent:WaitForChild("Biped"))

local SKIN = Color3.fromRGB(95, 135, 65)
local DARK = Color3.fromRGB(55, 80, 40)
local LIGHT = Color3.fromRGB(150, 180, 95)
local EYE = Color3.fromRGB(14, 24, 14)

local spec: Biped.Spec = {
	Skin = SKIN,
	Reflectance = 0.15,
	Muscle = 0,
	HipY = 3.5,
	HipWidth = 0.75,
	KneeForward = -0.5,
	FootY = 0.3,
	FootLength = 1.0,
	FootWidth = 0.28,
	LegThick = 0.3,
	ShinThick = 0.2,
	TorsoLength = 2.1,
	TorsoWidth = 0.85,
	TorsoDepth = 0.65,
	ShoulderWidth = 1.2,
	UpperArm = 1.5,
	Forearm = 1.6,
	ArmThick = 0.26,
	HandLength = 0.4,
	Fingers = 0,
	FingerLength = 0.4,
	FingerThick = 0.08,
	Thumb = false,
	NeckLength = 1.1,
	NeckThick = 0.26,
	NeckForward = -0.25,
	HeadSize = Vector3.new(1.45, 1.0, 1.0),
	HeadForward = -0.15,
}

local Mantis = {}

-- Parâmetros da animação (ver Rig.biped). Braços dobrados "em oração".
Mantis.Gait = {
	LegSwing = 0.45,
	KneeBend = 0.9,
	KneeRest = 0.15,
	ArmSwing = 0.05,
	ArmRest = 0.7,
	ElbowRest = 2.2,
	ElbowSwing = 0,
	StepRate = 2.1,
	Bob = 0.08,
	Tilt = 0.05,
}

function Mantis.build(origin: CFrame): (Model, Biped.Bones)
	local b, bones = Biped.build("Mantis", origin, spec)
	local function deco(boneName: string, p: BasePart, material: Enum.Material?, reflectance: number?)
		return Biped.deco(bones, boneName, p, material, reflectance or 0.15)
	end
	local function ring(boneName: string, at: Vector3, radius: number)
		deco(
			boneName,
			Parts.ellipsoid(b, "Anel", at, Vector3.new(radius * 2.4, radius * 1.2, radius * 2.4), DARK)
		)
	end

	local hipY = spec.HipY
	local shoulderY = hipY + spec.TorsoLength
	local neckTop = Vector3.new(0, shoulderY + spec.NeckLength, -0.25)
	local head = neckTop + Vector3.new(0, spec.HeadSize.Y * 0.42, -0.15)

	-- Cabeça triangular: dois "V" do olho até à boca, testa (clípeo), mandíbulas e palpos.
	local mouth = head + Vector3.new(0, -0.95, -0.45)
	for _, side in { -1, 1 } do
		deco(
			"Head",
			Parts.longEllipsoid(b, "Face", head + Vector3.new(side * 0.5, 0, -0.15), mouth, 0.4, 0.45, SKIN)
		)
		deco(
			"Head",
			Parts.ellipsoidAt(
				b,
				"Olho",
				CFrame.new(head + Vector3.new(side * 0.62, 0.12, -0.15))
					* CFrame.Angles(0, side * 0.45, side * 0.3),
				Vector3.new(0.72, 0.95, 0.62),
				EYE
			),
			Enum.Material.Glass,
			0.35
		)
		-- Mandíbulas e palpos que pendem da boca.
		deco(
			"Head",
			Parts.segment(
				b,
				"Mandibula",
				mouth + Vector3.new(side * 0.12, 0.05, 0),
				mouth + Vector3.new(side * 0.02, -0.12, -0.12),
				0.08,
				DARK
			)
		)
		Biped.decoCapsule(
			b,
			bones,
			"Head",
			mouth + Vector3.new(side * 0.15, 0.1, 0.05),
			mouth + Vector3.new(side * 0.22, -0.3, -0.05),
			0.035,
			DARK
		)

		-- Antenas em dois segmentos (a primeira mexe: osso "LeftAntenna"/"RightAntenna").
		local base = head + Vector3.new(side * 0.22, 0.42, -0.25)
		local mid = head + Vector3.new(side * 0.55, 2.1, 0.2)
		local antenna =
			Parts.segment(b, (if side < 0 then "Left" else "Right") .. "Antenna", base, mid, 0.06, DARK)
		antenna.Reflectance = 0.15
		bones[antenna.Name] = antenna
		Parts.joint(b, bones.Head, antenna, base)
		deco(
			antenna.Name,
			Parts.segment(b, "Ponta", mid, mid + Vector3.new(side * 0.4, 0.5, 0.9), 0.045, DARK)
		)

		local prefix = if side < 0 then "Left" else "Right"
		local shoulder = Vector3.new(side * spec.ShoulderWidth / 2, shoulderY - 0.25, 0)
		local elbow = shoulder + Vector3.new(side * 0.12, -spec.UpperArm, 0.1)
		local wrist = elbow + Vector3.new(side * 0.04, -spec.Forearm, -0.1)

		-- Braço raptorial: fêmur com espinhos, tíbia com fila de espinhos e gancho na ponta.
		for i = 1, 4 do
			local p = shoulder:Lerp(elbow, i / 5)
			deco(
				prefix .. "UpperArm",
				Parts.segment(b, "Espinho", p, p + Vector3.new(-side * 0.22, 0.02, -0.16), 0.055, DARK)
			)
		end
		for i = 1, 6 do
			local p = elbow:Lerp(wrist, i / 7)
			local len = if i % 2 == 0 then 0.28 else 0.18
			deco(
				prefix .. "Forearm",
				Parts.segment(b, "Espinho", p, p + Vector3.new(-side * len, 0.04, -len * 0.6), 0.05, DARK)
			)
		end
		deco(
			prefix .. "Hand",
			Parts.segment(b, "Gancho", wrist, wrist + Vector3.new(-side * 0.15, -0.45, -0.25), 0.09, DARK)
		)
		ring(prefix .. "Forearm", elbow, spec.ArmThick / 2)
		ring(prefix .. "UpperArm", shoulder, spec.ArmThick / 2)

		-- Pernas finas: anéis nas articulações e espinhos na canela.
		local ankle = Vector3.new(side * spec.HipWidth / 2 * 0.95, spec.FootY, 0.1)
		local knee = Vector3.new(side * spec.HipWidth / 2 * 1.02, (hipY + spec.FootY) / 2, spec.KneeForward)
		ring(prefix .. "Shin", knee, spec.ShinThick / 2)
		ring(prefix .. "Foot", ankle, spec.ShinThick / 2)
		for i = 1, 3 do
			local p = knee:Lerp(ankle, i / 4)
			deco(
				prefix .. "Shin",
				Parts.segment(b, "Espinho", p, p + Vector3.new(side * 0.08, 0.05, 0.2), 0.04, DARK)
			)
		end
		-- Garras do pé (tarso).
		local toe = Vector3.new(ankle.X, spec.FootY * 0.38, ankle.Z + 0.15 - spec.FootLength)
		for t = -1, 1, 2 do
			deco(
				prefix .. "Foot",
				Parts.segment(b, "Garra", toe, toe + Vector3.new(t * 0.12, -0.08, -0.25), 0.05, DARK)
			)
		end

		-- Asas dobradas (por cima do abdómen), translúcidas, com nervura.
		local wing = Parts.ellipsoidAt(
			b,
			"Asa",
			CFrame.new(Vector3.new(side * 0.22, hipY + 0.3, 0.75)) * CFrame.Angles(0.45, 0, side * 0.1),
			Vector3.new(0.55, 3.0, 0.1),
			Color3.fromRGB(150, 200, 120)
		)
		wing.Transparency = 0.4
		deco("Torso", wing, Enum.Material.Glass, 0.25)
		deco(
			"Torso",
			Parts.segment(
				b,
				"Nervura",
				Vector3.new(side * 0.22, hipY + 1.75, 0.15),
				Vector3.new(side * 0.2, hipY - 1.15, 1.4),
				0.04,
				DARK
			)
		)
	end

	-- Ocelos (três olhos simples na testa) e clípeo.
	for i = -1, 1 do
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Ocelo",
				head + Vector3.new(i * 0.13, 0.32 - math.abs(i) * 0.06, -0.42),
				Vector3.one * 0.08,
				Color3.fromRGB(210, 230, 120)
			),
			Enum.Material.Neon
		)
	end
	deco(
		"Head",
		Parts.ellipsoid(b, "Clipeo", head + Vector3.new(0, -0.25, -0.42), Vector3.new(0.4, 0.35, 0.25), LIGHT)
	)

	-- Pescoço (protórax) com anéis.
	for i = 1, 4 do
		ring("Neck", Vector3.new(0, shoulderY - 0.1 + i * 0.25, -0.06 * i), spec.NeckThick / 2 * 1.05)
	end

	-- Placas do peito e do ventre, com faixas claras semitransparentes (como o gáster da formiga).
	for i = 1, 5 do
		local y = hipY + 0.15 + i * 0.36
		local w = 0.7 - math.abs(i - 3) * 0.06
		deco("Torso", Parts.ellipsoid(b, "Placa", Vector3.new(0, y, -0.27), Vector3.new(w, 0.24, 0.24), DARK))
		local band = Parts.ellipsoid(
			b,
			"Faixa",
			Vector3.new(0, y + 0.14, -0.29),
			Vector3.new(w * 0.95, 0.05, 0.22),
			LIGHT
		)
		band.Transparency = 0.3
		deco("Torso", band)
	end
	-- Ombreiras de quitina.
	for _, side in { -1, 1 } do
		deco(
			"Torso",
			Parts.ellipsoidAt(
				b,
				"Ombreira",
				CFrame.new(Vector3.new(side * 0.45, shoulderY - 0.1, 0)) * CFrame.Angles(0, 0, side * 0.5),
				Vector3.new(0.55, 0.25, 0.6),
				LIGHT
			)
		)
	end

	-- Abdómen de inseto atrás da bacia, segmentado e a descair.
	local a0 = Vector3.new(0, hipY + 0.1, 0.3)
	local a1 = Vector3.new(0, hipY - 1.5, 1.35)
	local abdomen = Parts.longEllipsoid(b, "Abdomen", a0, a1, 0.85, 0.7, SKIN)
	deco("Pelvis", abdomen)
	for i = 1, 5 do
		local t = i / 6
		local shrink = 1 - math.abs(t - 0.45) * 0.9
		local band = Parts.longEllipsoid(
			b,
			"Segmento",
			a0:Lerp(a1, t - 0.02),
			a0:Lerp(a1, t + 0.02),
			0.87 * shrink,
			0.72 * shrink,
			DARK
		)
		band.Transparency = 0.25
		deco("Pelvis", band)
	end

	return b.model, bones
end

return Mantis
