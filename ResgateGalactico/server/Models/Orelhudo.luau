--!strict
-- Orelhudo (inspirado nos relatos de Kelly–Hopkinsville, 1955): criatura pequena (~0,9 m,
-- 2,8 studs), prateada e brilhante, cabeça redonda grande, orelhas pontiagudas enormes, olhos
-- amarelos que brilham, boca larga e fina, pernas finas e mãos com garras levantadas no ar.

local Parts = require(script.Parent:WaitForChild("Parts"))
local Biped = require(script.Parent:WaitForChild("Biped"))

local SKIN = Color3.fromRGB(178, 184, 190)

local spec: Biped.Spec = {
	Skin = SKIN,
	Reflectance = 0.25,
	Muscle = 0.2,
	HipY = 0.95,
	HipWidth = 0.4,
	KneeForward = -0.08,
	FootY = 0.12,
	FootLength = 0.35,
	FootWidth = 0.18,
	Toes = 3,
	LegThick = 0.14,
	ShinThick = 0.1,
	TorsoLength = 0.75,
	TorsoWidth = 0.7,
	TorsoDepth = 0.6,
	ShoulderWidth = 0.75,
	UpperArm = 0.55,
	Forearm = 0.55,
	ArmThick = 0.12,
	HandLength = 0.22,
	Fingers = 3,
	FingerLength = 0.22,
	FingerThick = 0.05,
	Thumb = false,
	ClawColor = Color3.fromRGB(60, 60, 65),
	NeckLength = 0.12,
	NeckThick = 0.25,
	HeadSize = Vector3.new(1.15, 1.05, 1.05),
	HeadForward = 0,
}

local Orelhudo = {}

-- Cores de cada indivíduo (pele, sombra, olhos). Os relatos falam de prateado brilhante, mas
-- cada um tem um tom e manchas próprias.
local PALETTES = {
	{
		Skin = Color3.fromRGB(178, 184, 190),
		Shade = Color3.fromRGB(125, 132, 142),
		Eye = Color3.fromRGB(255, 210, 40),
	},
	{
		Skin = Color3.fromRGB(180, 145, 104),
		Shade = Color3.fromRGB(118, 88, 60),
		Eye = Color3.fromRGB(255, 140, 30),
	},
	{
		Skin = Color3.fromRGB(142, 168, 140),
		Shade = Color3.fromRGB(92, 114, 92),
		Eye = Color3.fromRGB(190, 255, 60),
	},
	{
		Skin = Color3.fromRGB(150, 166, 198),
		Shade = Color3.fromRGB(96, 108, 140),
		Eye = Color3.fromRGB(110, 230, 255),
	},
	{
		Skin = Color3.fromRGB(172, 150, 188),
		Shade = Color3.fromRGB(112, 96, 130),
		Eye = Color3.fromRGB(255, 225, 90),
	},
}
Orelhudo.PaletteCount = #PALETTES

-- Saltitante, quase sempre com as mãos levantadas (como nos relatos); às vezes baixa-as.
Orelhudo.Gait = {
	LegSwing = 0.5,
	KneeBend = 1.0,
	KneeRest = 0.3,
	ArmSwing = 0.15,
	ArmRest = 2.5,
	ArmDown = 0.15, -- de vez em quando baixa as mãos (mais natural)
	ArmCycle = 9,
	ElbowRest = 0.6,
	ElbowSwing = 0.2,
	StepRate = 5,
	Bob = 0.1,
	Tilt = 0.08,
}

-- palette = cores do indivíduo (1..Orelhudo.PaletteCount); seed = manchas próprias.
function Orelhudo.build(origin: CFrame, palette: number?, seed: number?): (Model, Biped.Bones)
	local pal = PALETTES[palette or 1] or PALETTES[1]
	local skin, shade, eyeColor = pal.Skin, pal.Shade, pal.Eye
	local mySpec = table.clone(spec)
	mySpec.Skin = skin
	local b, bones = Biped.build("Orelhudo", origin, mySpec)
	local spots = Random.new(seed or 1)
	local function deco(boneName: string, p: BasePart, material: Enum.Material?, reflectance: number?)
		return Biped.deco(bones, boneName, p, material, reflectance)
	end

	local shoulderY = spec.HipY + spec.TorsoLength
	local head = Vector3.new(0, shoulderY + spec.NeckLength + spec.HeadSize.Y * 0.42, 0)

	for _, side in { -1, 1 } do
		-- Orelhas pontiagudas enormes, a sair dos lados e para cima (osso próprio: mexem).
		local base = head + Vector3.new(side * 0.5, 0.15, 0.05)
		local tip = head + Vector3.new(side * 1.35, 0.95, 0.15)
		local ear =
			Parts.longEllipsoid(b, (if side < 0 then "Left" else "Right") .. "Ear", base, tip, 0.5, 0.1, skin)
		ear.Reflectance = 0.25
		bones[ear.Name] = ear
		Parts.joint(b, bones.Head, ear, base)
		deco(
			ear.Name,
			Parts.longEllipsoid(
				b,
				"Interior",
				base:Lerp(tip, 0.1) + Vector3.new(0, 0, -0.03),
				base:Lerp(tip, 0.85) + Vector3.new(0, 0, -0.03),
				0.3,
				0.05,
				Color3.fromRGB(200, 150, 160)
			)
		)

		-- Olhos amarelos a brilhar, grandes e de lado.
		local eye = head + Vector3.new(side * 0.3, 0.05, -0.4)
		deco(
			"Head",
			Parts.ellipsoid(b, "Olho", eye, Vector3.new(0.36, 0.34, 0.18), eyeColor),
			Enum.Material.Neon
		)
		deco(
			"Head",
			Parts.ellipsoid(
				b,
				"Pupila",
				eye + Vector3.new(0, 0, -0.08),
				Vector3.new(0.06, 0.2, 0.04),
				Color3.new(0, 0, 0)
			),
			Enum.Material.SmoothPlastic
		)
		deco(
			"Head",
			Parts.ellipsoid(b, "Arcada", eye + Vector3.new(0, 0.17, 0.02), Vector3.new(0.38, 0.1, 0.2), shade)
		)
	end
	-- Boca larga e fina.
	deco(
		"Head",
		Parts.ellipsoid(
			b,
			"Boca",
			head + Vector3.new(0, -0.3, -0.44),
			Vector3.new(0.6, 0.04, 0.06),
			Color3.fromRGB(40, 30, 35)
		),
		Enum.Material.SmoothPlastic
	)
	-- Barriga redonda.
	deco(
		"Torso",
		Parts.ellipsoid(
			b,
			"Barriga",
			Vector3.new(0, spec.HipY + 0.3, -0.12),
			Vector3.new(0.65, 0.6, 0.5),
			skin:Lerp(Color3.new(1, 1, 1), 0.25)
		),
		nil,
		0.25
	)
	-- Manchas próprias na cabeça e nas costas, e riscas escuras nas orelhas.
	for i = 1, spots:NextInteger(3, 6) do
		local a = spots:NextNumber(-2.4, 2.4)
		local up = spots:NextNumber(0.1, 0.45)
		local size = spots:NextNumber(0.14, 0.3)
		local onHead = i % 2 == 1
		local at = if onHead
			then head + Vector3.new(math.sin(a) * 0.5, up, math.cos(a) * 0.5)
			else Vector3.new(math.sin(a) * 0.3, spec.HipY + 0.2 + up, spec.TorsoDepth * 0.42)
		deco(
			if onHead then "Head" else "Torso",
			Parts.ellipsoid(b, "Mancha", at, Vector3.new(size, size * 0.7, size * 0.5), shade)
		)
	end
	for _, earName in { "LeftEar", "RightEar" } do
		local ear = bones[earName]
		for k = 1, 2 do
			local stripe = Parts.basePart(b, "Risca", shade)
			stripe.Size = Vector3.new(0.4, 0.11, 0.07)
			stripe.CFrame = ear.CFrame * CFrame.new(0, 0, (k - 1.5) * 0.45)
			deco(earName, stripe)
		end
	end
	-- Brilho próprio (os relatos falam de criaturas que brilhavam no escuro).
	local light = Instance.new("PointLight")
	light.Color = eyeColor
	light.Range = 7
	light.Brightness = 1.2
	light.Parent = bones.Head

	return b.model, bones
end

return Orelhudo
