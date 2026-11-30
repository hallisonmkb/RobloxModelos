--!strict
-- Biped: corpo bípede genérico com anatomia (membros em cápsula + músculos por cima),
-- pronto para animar com Motor6D. Cada espécie passa as proporções e acrescenta os detalhes
-- próprios (cabeça, olhos, cauda, espinhos, roupa...) presos aos ossos.
-- Com Muscle = 0 os membros ficam finos e lisos (estilo inseto, como a Mantis).
--
-- Ossos (nome da peça = nome da junta): Pelvis (raiz), Torso, Neck, Head,
-- Left/Right + Thigh, Shin, Foot, UpperArm, Forearm, Hand.
-- Coordenadas do modelo: pés em Y = 0, virado para -Z, +X à direita.

local Parts = require(script.Parent:WaitForChild("Parts"))

export type Spec = {
	Skin: Color3,
	Material: Enum.Material?,
	Reflectance: number?,
	BodyColor: Color3?, -- tronco (roupa), se for diferente da pele
	LegColor: Color3?,
	ArmColor: Color3?,
	HandColor: Color3?,
	Muscle: number?, -- 0 (sem músculos), 1 (normal), 1.3 (musculoso)
	HipY: number,
	HipWidth: number,
	KneeForward: number, -- deslocamento Z do joelho (negativo = para a frente)
	FootY: number, -- altura do tornozelo
	FootLength: number,
	FootWidth: number,
	Toes: number?, -- dedos dos pés à vista (0 = pé calçado/liso)
	LegThick: number,
	ShinThick: number,
	TorsoLength: number,
	TorsoWidth: number,
	TorsoDepth: number,
	ShoulderWidth: number,
	UpperArm: number,
	Forearm: number,
	ArmThick: number,
	HandLength: number,
	Fingers: number,
	FingerLength: number,
	FingerThick: number,
	Thumb: boolean?,
	ClawColor: Color3?, -- garras nas pontas dos dedos (nil = sem garras)
	NeckLength: number,
	NeckThick: number,
	NeckForward: number?,
	HeadSize: Vector3,
	HeadForward: number?,
}

export type Bones = { [string]: BasePart }

local Biped = {}

function Biped.build(name: string, origin: CFrame, spec: Spec): (Parts.Builder, Bones)
	local b = Parts.newBuilder(name, origin)
	local bones: Bones = {}
	local m = spec.Muscle or 1

	local function finish(p: BasePart): BasePart
		p.Material = spec.Material or Enum.Material.SmoothPlastic
		p.Reflectance = spec.Reflectance or 0.05
		return p
	end
	local function bone(p: BasePart): BasePart
		bones[p.Name] = finish(p)
		return p
	end
	local function deco(boneName: string, p: BasePart): BasePart
		finish(p)
		Parts.weld(bones[boneName], p)
		return p
	end
	-- Osso em cápsula: o cilindro é o osso, as bolas das pontas ficam soldadas a ele.
	local function limb(
		boneName: string,
		a: Vector3,
		c: Vector3,
		radius: number,
		color: Color3,
		caps: string?
	): BasePart
		local main, extras = Parts.capsule(b, boneName, a, c, radius, color, caps)
		bone(main)
		for _, e in extras do
			deco(boneName, e)
		end
		return main
	end
	local function decoLimb(
		boneName: string,
		a: Vector3,
		c: Vector3,
		radius: number,
		color: Color3,
		caps: string?
	)
		local main, extras = Parts.capsule(b, "Detalhe", a, c, radius, color, caps)
		deco(boneName, main)
		for _, e in extras do
			deco(boneName, e)
		end
	end
	local function muscle(
		boneName: string,
		a: Vector3,
		c: Vector3,
		width: number,
		height: number,
		color: Color3
	)
		if m > 0 then
			deco(boneName, Parts.longEllipsoid(b, "Musculo", a, c, width * m, height * m, color))
		end
	end

	local skin = spec.Skin
	local body = spec.BodyColor or skin
	local legColor = spec.LegColor or skin
	local armColor = spec.ArmColor or skin
	local handColor = spec.HandColor or skin
	local hipY = spec.HipY
	local TL = spec.TorsoLength
	local SW = spec.ShoulderWidth
	local depth = spec.TorsoDepth
	local shoulderY = hipY + TL

	-- Bacia e glúteos.
	local pelvis = bone(
		Parts.ellipsoid(
			b,
			"Pelvis",
			Vector3.new(0, hipY, 0),
			Vector3.new(spec.HipWidth + spec.LegThick * 1.3, spec.LegThick * 1.8, depth * 0.9),
			legColor
		)
	)
	b.model.PrimaryPart = pelvis
	if m > 0 then
		for _, s in { -1, 1 } do
			deco(
				"Pelvis",
				Parts.ellipsoid(
					b,
					"Gluteo",
					Vector3.new(s * spec.HipWidth * 0.3, hipY + 0.02, depth * 0.22),
					Vector3.new(spec.LegThick * 1.15, spec.LegThick * 1.3, spec.LegThick) * m,
					legColor
				)
			)
		end
	end

	-- Tronco: abdómen (osso), caixa torácica, costas, peitorais, trapézio e clavículas.
	local torso = bone(
		Parts.ellipsoid(
			b,
			"Torso",
			Vector3.new(0, hipY + TL * 0.32, 0),
			Vector3.new(spec.TorsoWidth * 0.85, TL * 0.7, depth * 0.85),
			body
		)
	)
	Parts.joint(b, pelvis, torso, Vector3.new(0, hipY + 0.1, 0))
	deco(
		"Torso",
		Parts.ellipsoid(
			b,
			"Torax",
			Vector3.new(0, shoulderY - TL * 0.35, 0),
			Vector3.new(SW * 0.85, TL * 0.68, depth * 1.05),
			body
		)
	)
	deco(
		"Torso",
		Parts.ellipsoid(
			b,
			"Costas",
			Vector3.new(0, shoulderY - TL * 0.3, depth * 0.22),
			Vector3.new(SW * 0.82, TL * 0.45, depth * 0.55),
			body
		)
	)
	for _, s in { -1, 1 } do
		local shoulder = Vector3.new(s * SW / 2, shoulderY - 0.25, 0)
		if m > 0 then
			deco(
				"Torso",
				Parts.ellipsoid(
					b,
					"Peitoral",
					Vector3.new(s * SW * 0.19, shoulderY - TL * 0.3, -depth * 0.36),
					Vector3.new(SW * 0.4, TL * 0.24, depth * 0.38) * m,
					body
				)
			)
			muscle(
				"Torso",
				Vector3.new(0, shoulderY + spec.NeckLength * 0.35, 0.05),
				shoulder + Vector3.new(-s * 0.1, 0.05, 0.05),
				spec.NeckThick * 0.9,
				spec.NeckThick * 0.55,
				body
			)
		end
		decoLimb(
			"Torso",
			Vector3.new(s * 0.08, shoulderY - 0.08, -depth * 0.4),
			shoulder + Vector3.new(-s * 0.12, 0.08, -depth * 0.2),
			math.max(spec.ArmThick * 0.12, 0.03),
			body
		)
	end

	-- Pescoço e cabeça.
	local neckTop = Vector3.new(0, shoulderY + spec.NeckLength, spec.NeckForward or 0)
	local neck = limb("Neck", Vector3.new(0, shoulderY - 0.3, 0), neckTop, spec.NeckThick / 2, skin, "start")
	Parts.joint(b, torso, neck, Vector3.new(0, shoulderY - 0.15, 0))
	local head = bone(
		Parts.ellipsoid(
			b,
			"Head",
			neckTop + Vector3.new(0, spec.HeadSize.Y * 0.42, spec.HeadForward or 0),
			spec.HeadSize,
			skin
		)
	)
	Parts.joint(b, neck, head, neckTop)

	for _, side in { -1, 1 } do
		local prefix = if side < 0 then "Left" else "Right"

		-- Perna: coxa e canela em cápsula, quadríceps, posteriores e gémeos.
		local hip = Vector3.new(side * spec.HipWidth / 2, hipY - 0.1, 0)
		local ankle = Vector3.new(side * spec.HipWidth / 2 * 0.95, spec.FootY, 0.1)
		local knee = Vector3.new(side * spec.HipWidth / 2 * 1.02, (hipY + spec.FootY) / 2, spec.KneeForward)
		local rT = spec.LegThick / 2
		local rS = spec.ShinThick / 2
		local thigh = limb(prefix .. "Thigh", hip, knee, rT, legColor, "start")
		Parts.joint(b, pelvis, thigh, hip)
		muscle(
			prefix .. "Thigh",
			hip:Lerp(knee, 0.12) + Vector3.new(0, 0, -rT * 0.25),
			hip:Lerp(knee, 0.88) + Vector3.new(0, 0, -rT * 0.3),
			spec.LegThick * 1.1,
			spec.LegThick * 1.15,
			legColor
		)
		muscle(
			prefix .. "Thigh",
			hip:Lerp(knee, 0.15) + Vector3.new(0, 0, rT * 0.3),
			hip:Lerp(knee, 0.75) + Vector3.new(0, 0, rT * 0.3),
			spec.LegThick * 0.95,
			spec.LegThick * 0.95,
			legColor
		)
		local shin = limb(prefix .. "Shin", knee, ankle, rS, legColor, "both")
		Parts.joint(b, thigh, shin, knee)
		muscle(
			prefix .. "Shin",
			knee:Lerp(ankle, 0.08) + Vector3.new(0, 0, rS * 0.45),
			knee:Lerp(ankle, 0.6) + Vector3.new(0, 0, rS * 0.35),
			spec.ShinThick * 1.2,
			spec.ShinThick * 1.3,
			legColor
		)
		if m > 0 then
			deco(
				prefix .. "Shin",
				Parts.ellipsoid(
					b,
					"Rotula",
					knee + Vector3.new(0, 0, -rS * 0.8),
					Vector3.new(rS * 1.4, rS * 1.5, rS * 0.8),
					legColor
				)
			)
		end

		local heel = Vector3.new(ankle.X, spec.FootY * 0.45, ankle.Z + 0.15)
		local toe = heel + Vector3.new(0, -spec.FootY * 0.15, -spec.FootLength)
		local foot = bone(
			Parts.longEllipsoid(b, prefix .. "Foot", heel, toe, spec.FootWidth, spec.FootY * 0.9, legColor)
		)
		Parts.joint(b, shin, foot, ankle)
		local toes = spec.Toes or 0
		for t = 1, toes do
			local tx = (t - (toes + 1) / 2) * spec.FootWidth / toes * 0.9
			local base = toe + Vector3.new(tx, 0, spec.FootLength * 0.18)
			local tip = base + Vector3.new(tx * 0.3, -0.02, -spec.FootLength * 0.3)
			decoLimb(prefix .. "Foot", base, tip, spec.FootWidth * 0.11, legColor)
			if spec.ClawColor then
				deco(
					prefix .. "Foot",
					Parts.segment(
						b,
						"Garra",
						tip,
						tip + Vector3.new(0, -0.08, -spec.FootLength * 0.15),
						spec.FootWidth * 0.12,
						spec.ClawColor
					)
				)
			end
		end

		-- Braço: deltóide, bíceps, tríceps e antebraço.
		local shoulder = Vector3.new(side * SW / 2, shoulderY - 0.25, 0)
		local elbow = shoulder + Vector3.new(side * 0.12, -spec.UpperArm, 0.1)
		local wrist = elbow + Vector3.new(side * 0.04, -spec.Forearm, -0.1)
		local rA = spec.ArmThick / 2
		local upper = limb(prefix .. "UpperArm", shoulder, elbow, rA, armColor, "start")
		Parts.joint(b, torso, upper, shoulder)
		if m > 0 then
			deco(
				prefix .. "UpperArm",
				Parts.ellipsoid(
					b,
					"Deltoide",
					shoulder + Vector3.new(side * 0.06, -0.08, 0),
					Vector3.new(spec.ArmThick * 1.4, spec.ArmThick * 1.6, spec.ArmThick * 1.45) * m,
					armColor
				)
			)
		end
		muscle(
			prefix .. "UpperArm",
			shoulder:Lerp(elbow, 0.25) + Vector3.new(0, 0, -rA * 0.25),
			shoulder:Lerp(elbow, 0.85) + Vector3.new(0, 0, -rA * 0.25),
			spec.ArmThick * 1.05,
			spec.ArmThick * 1.1,
			armColor
		)
		muscle(
			prefix .. "UpperArm",
			shoulder:Lerp(elbow, 0.2) + Vector3.new(0, 0, rA * 0.3),
			shoulder:Lerp(elbow, 0.8) + Vector3.new(0, 0, rA * 0.3),
			spec.ArmThick,
			spec.ArmThick,
			armColor
		)
		local fore = limb(prefix .. "Forearm", elbow, wrist, rA * 0.82, armColor, "start")
		Parts.joint(b, upper, fore, elbow)
		muscle(
			prefix .. "Forearm",
			elbow:Lerp(wrist, 0.05),
			elbow:Lerp(wrist, 0.62),
			spec.ArmThick * 1.02,
			spec.ArmThick * 0.95,
			armColor
		)

		-- Mão: palma, dedos de 2 falanges e polegar.
		local hand = bone(
			Parts.ellipsoid(
				b,
				prefix .. "Hand",
				wrist + Vector3.new(0, -spec.HandLength * 0.28, 0),
				Vector3.new(spec.ArmThick * 0.42, spec.HandLength * 0.6, spec.ArmThick * 1.05),
				handColor
			)
		)
		Parts.joint(b, fore, hand, wrist)
		local rF = spec.FingerThick / 2
		local function finger(base: Vector3, dir: Vector3, length: number)
			local mid = base + dir * length * 0.55
			local tip = mid + (dir + Vector3.new(0, 0, -0.15)).Unit * length * 0.45
			decoLimb(prefix .. "Hand", base, mid, rF, handColor, "both")
			decoLimb(prefix .. "Hand", mid, tip, rF * 0.85, handColor, "end")
			if spec.ClawColor then
				deco(
					prefix .. "Hand",
					Parts.segment(
						b,
						"Garra",
						tip,
						tip + (dir + Vector3.new(0, 0, -0.5)).Unit * length * 0.3,
						rF * 1.4,
						spec.ClawColor
					)
				)
			end
		end
		for f = 1, spec.Fingers do
			local fz = (f - (spec.Fingers + 1) / 2) * spec.ArmThick * 0.3
			local base = wrist + Vector3.new(0, -spec.HandLength * 0.52, fz)
			finger(base, Vector3.new(side * 0.08, -1, fz * 0.25).Unit, spec.FingerLength)
		end
		if spec.Thumb ~= false then
			local base = wrist + Vector3.new(side * 0.02, -spec.HandLength * 0.18, -spec.ArmThick * 0.42)
			finger(base, Vector3.new(-side * 0.15, -0.7, -0.7).Unit, spec.FingerLength * 0.75)
		end
	end

	Parts.setPivot(b, Vector3.zero)
	return b, bones
end

-- Atalho para as espécies prenderem detalhes a um osso com o mesmo acabamento.
function Biped.deco(
	bones: Bones,
	boneName: string,
	p: BasePart,
	material: Enum.Material?,
	reflectance: number?
): BasePart
	if material then
		p.Material = material
	end
	if reflectance then
		p.Reflectance = reflectance
	end
	Parts.weld(bones[boneName], p)
	return p
end

-- Cápsula de detalhe (espinhos, chifres, segmentos) soldada a um osso.
-- Manga de pelo (elipsoide largo) à volta de cada osso indicado: dá volume aos membros de
-- criaturas peludas. thick = largura em relação à espessura do osso; long = comprimento.
function Biped.furSleeves(
	b: Parts.Builder,
	bones: Bones,
	names: { string },
	thick: number,
	color: Color3,
	material: Enum.Material?,
	long: number?
)
	for _, name in names do
		local bone = bones[name]
		if bone then
			-- Afunilada: metade de cima mais grossa, metade de baixo mais fina (o eixo X do osso
			-- aponta da articulação de cima para a de baixo).
			local length = bone.Size.X * (long or 1.15)
			local at = b.origin:Inverse() * bone.CFrame
			for _, half in { { -0.22, 1.12 }, { 0.22, 0.86 } } do
				local size =
					Vector3.new(length * 0.68, bone.Size.Y * thick * half[2], bone.Size.Z * thick * half[2])
				local sleeve =
					Parts.ellipsoidAt(b, "Manga", at * CFrame.new(length * half[1], 0, 0), size, color)
				Biped.deco(bones, name, sleeve, material or Enum.Material.Fabric)
			end
		end
	end
end

-- Corpo esculpido: fatias elípticas sobrepostas seguindo um perfil { y, raioX, raioZ, z? } (de
-- baixo para cima), presas ao osso indicado. Dá silhuetas orgânicas (barriga, cintura, ombros,
-- corcunda) em vez de uma bola só.
function Biped.sculpt(
	b: Parts.Builder,
	bones: Bones,
	boneName: string,
	name: string,
	profile: { { number } },
	color: Color3,
	material: Enum.Material?
)
	for i = 1, #profile - 1 do
		local p0, p1 = profile[i], profile[i + 1]
		local y = (p0[1] + p1[1]) / 2
		local h = math.abs(p1[1] - p0[1])
		local rx = math.max(p0[2], p1[2])
		local rz = math.max(p0[3], p1[3])
		local z = ((p0[4] or 0) + (p1[4] or 0)) / 2
		local slice =
			Parts.ellipsoid(b, name, Vector3.new(0, y, z), Vector3.new(rx * 2, h * 1.9, rz * 2), color)
		Biped.deco(bones, boneName, slice, material or Enum.Material.Fabric)
	end
end

function Biped.decoCapsule(
	b: Parts.Builder,
	bones: Bones,
	boneName: string,
	a: Vector3,
	c: Vector3,
	radius: number,
	color: Color3,
	material: Enum.Material?,
	caps: string?
)
	local main, extras = Parts.capsule(b, "Detalhe", a, c, radius, color, caps)
	Biped.deco(bones, boneName, main, material)
	for _, e in extras do
		Biped.deco(bones, boneName, e, material)
	end
end

return Biped
