--!strict
-- Dama-da-Geada: espírito gelado do Caminho Arco-íris (criação original do jogo). Figura alta e
-- esguia de pele branco-azulada translúcida, cabelo comprido de gelo a cair pelas costas, tiara
-- de cristais, vestido longo de gelo que se desfaz em neve, padrões de flocos a brilhar no corpo
-- e flocos de neve a sair dela à volta. Flutua um pouco acima do chão.

local Parts = require(script.Parent:WaitForChild("Parts"))
local Biped = require(script.Parent:WaitForChild("Biped"))

local SKIN = Color3.fromRGB(222, 236, 248)
local ICE = Color3.fromRGB(170, 215, 255)
local GLOW = Color3.fromRGB(150, 220, 255)

local spec: Biped.Spec = {
	Skin = SKIN,
	Material = Enum.Material.SmoothPlastic,
	Reflectance = 0.15,
	Muscle = 0.2,
	HipY = 3.6,
	HipWidth = 0.5,
	KneeForward = -0.1,
	FootY = 0.25,
	FootLength = 0.7,
	FootWidth = 0.28,
	Toes = 0,
	LegThick = 0.3,
	ShinThick = 0.22,
	TorsoLength = 2.3,
	TorsoWidth = 0.85,
	TorsoDepth = 0.55,
	ShoulderWidth = 1.2,
	UpperArm = 1.5,
	Forearm = 1.4,
	ArmThick = 0.18,
	HandLength = 0.42,
	Fingers = 4,
	FingerLength = 0.45,
	FingerThick = 0.06,
	Thumb = true,
	NeckLength = 0.55,
	NeckThick = 0.22,
	HeadSize = Vector3.new(0.85, 1.05, 0.9),
	HeadForward = 0,
}

local DamaGeada = {}

-- Desliza mais do que anda: passada curta, braços quase parados, quase sem balanço.
DamaGeada.Gait = {
	LegSwing = 0.15,
	KneeBend = 0.2,
	KneeRest = 0.05,
	ArmSwing = 0.06,
	ArmRest = 0.25,
	ElbowRest = 0.4,
	ElbowSwing = 0.05,
	StepRate = 1.6,
	Bob = 0.02,
	Tilt = 0.01,
}

-- Floco de neve de 6 braços (peças finas a brilhar) preso a um osso.
local function flake(
	deco: (string, BasePart, Enum.Material?) -> BasePart,
	b: Parts.Builder,
	bone: string,
	at: Vector3,
	size: number,
	facing: CFrame
)
	for k = 0, 2 do
		local arm = Parts.basePart(b, "Floco", GLOW)
		arm.Size = Vector3.new(0.04, size, 0.04)
		arm.CFrame = b.origin * CFrame.new(at) * facing * CFrame.Angles(0, 0, k * math.pi / 3)
		arm.Transparency = 0.2
		deco(bone, arm, Enum.Material.Neon)
	end
end

function DamaGeada.build(origin: CFrame): (Model, Biped.Bones)
	local b, bones = Biped.build("DamaGeada", origin, spec)
	local function deco(boneName: string, p: BasePart, material: Enum.Material?): BasePart
		return Biped.deco(bones, boneName, p, material)
	end
	local hipY = spec.HipY
	local shoulderY = hipY + spec.TorsoLength
	local head = Vector3.new(0, shoulderY + spec.NeckLength + spec.HeadSize.Y * 0.42, 0)

	-- Vestido longo de gelo (sino que se alarga até ao chão) e corpete.
	local gown = Parts.longEllipsoid(
		b,
		"Vestido",
		Vector3.new(0, hipY + 0.6, 0),
		Vector3.new(0, 0.2, 0.05),
		2.3,
		1.9,
		ICE
	)
	gown.Transparency = 0.25
	deco("Pelvis", gown, Enum.Material.Ice)
	deco(
		"Torso",
		Parts.ellipsoid(
			b,
			"Corpete",
			Vector3.new(0, hipY + 1.2, -0.02),
			Vector3.new(0.95, 1.6, 0.62),
			ICE:Lerp(SKIN, 0.4)
		),
		Enum.Material.Ice
	)
	-- Padrões de flocos no corpete e no vestido.
	flake(deco, b, "Torso", Vector3.new(0, hipY + 1.4, -0.33), 0.5, CFrame.new())
	flake(deco, b, "Pelvis", Vector3.new(-0.45, hipY - 0.8, -0.85), 0.6, CFrame.Angles(0.35, 0, 0))
	flake(deco, b, "Pelvis", Vector3.new(0.5, hipY - 1.8, -0.95), 0.5, CFrame.Angles(0.35, 0, 0))

	-- Cabelo comprido de gelo pelas costas e tiara de cristais.
	local hair = Color3.fromRGB(235, 245, 255)
	local back = Parts.longEllipsoid(
		b,
		"Cabelo",
		head + Vector3.new(0, 0.3, 0.3),
		head + Vector3.new(0, -2.4, 0.55),
		1.0,
		0.35,
		hair
	)
	back.Transparency = 0.15
	deco("Head", back, Enum.Material.Glass)
	deco(
		"Head",
		Parts.ellipsoid(b, "Cabelo", head + Vector3.new(0, 0.28, 0.08), Vector3.new(0.95, 0.85, 1.0), hair),
		Enum.Material.Glass
	)
	for i = -2, 2 do
		local base = head + Vector3.new(i * 0.16, 0.6, -0.15 + math.abs(i) * 0.06)
		local tip = base + Vector3.new(i * 0.05, 0.35 - math.abs(i) * 0.08, 0)
		local crystal = Parts.longEllipsoid(b, "Tiara", base, tip, 0.1, 0.1, GLOW)
		deco("Head", crystal, Enum.Material.Neon)
	end
	-- Rosto: olhos de gelo a brilhar e lábios azulados.
	for _, side in { -1, 1 } do
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Olho",
				head + Vector3.new(side * 0.18, 0.05, -0.42),
				Vector3.new(0.18, 0.1, 0.06),
				Color3.fromRGB(180, 240, 255)
			),
			Enum.Material.Neon
		)
	end
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"Boca",
			head + Vector3.new(0, -0.3, -0.42),
			Vector3.new(0.16, 0.04, 0.04),
			Color3.fromRGB(110, 140, 200)
		)
	)

	-- Flocos de neve a sair dela (partículas) e luz fria.
	local snow = Instance.new("ParticleEmitter")
	snow.Name = "Flocos"
	snow.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255))
	snow.LightEmission = 0.6
	snow.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	snow.Lifetime = NumberRange.new(1.5, 2.5)
	snow.Rate = 25
	snow.Speed = NumberRange.new(1, 3)
	snow.SpreadAngle = Vector2.new(180, 180)
	snow.RotSpeed = NumberRange.new(-90, 90)
	snow.Parent = bones.Torso
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 14
	light.Brightness = 1.5
	light.Parent = bones.Torso

	return b.model, bones
end

return DamaGeada
