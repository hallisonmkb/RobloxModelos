--!strict
-- Rig: anima os modelos bípedes feitos em Models/Biped.luau.
-- A pélvis (raiz) fica ancorada e é movida pelo servidor; o resto pende dela por Motor6D
-- e WeldConstraint. Animar = rodar o C0 das juntas. Como as juntas foram criadas alinhadas
-- com os eixos do modelo, rodar à volta do X (eixo lateral) leva um membro para a frente
-- (ângulo positivo) ou para trás (negativo).

export type Rig = {
	model: Model,
	root: BasePart,
	rootOffset: CFrame,
	motors: { [string]: { motor: Motor6D, base: CFrame } },
	parts: { BasePart },
	seed: number, -- número próprio de cada boneco (para os gestos não ficarem sincronizados)
}

export type Gait = {
	LegSwing: number,
	KneeBend: number,
	KneeRest: number,
	ArmSwing: number,
	ArmRest: number,
	ElbowRest: number,
	ElbowSwing: number,
	StepRate: number, -- radianos do ciclo de passo por stud andado
	Bob: number,
	Tilt: number?, -- balanço lateral do corpo a cada passo (radianos), como os insetos
	TailWave: number?,
	RobeSway: number?,
	-- Se existir: de vez em quando os braços baixam de ArmRest para ArmDown (e voltam a subir).
	-- ArmCycle = segundos de um ciclo completo (sobe → baixa → sobe).
	ArmDown: number?,
	ArmCycle: number?,
}

local Rig = {}

function Rig.new(model: Model): Rig
	local root = model.PrimaryPart :: BasePart
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			if d ~= root then
				d.Anchored = false
				d.Massless = true
			end
			table.insert(parts, d)
		end
	end
	root.Anchored = true

	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part1 then
			motors[(d.Part1 :: BasePart).Name] = { motor = d, base = d.C0 }
		end
	end

	return {
		model = model,
		seed = math.random() * 1000,
		root = root,
		rootOffset = model:GetPivot():ToObjectSpace(root.CFrame),
		motors = motors,
		parts = parts,
	}
end

-- Põe o modelo no mundo: "cf" é o ponto entre os pés, virado para a frente.
function Rig.place(rig: Rig, cf: CFrame)
	rig.root.CFrame = cf * rig.rootOffset
end

function Rig.set(rig: Rig, name: string, rotation: CFrame)
	local m = rig.motors[name]
	if m then
		m.motor.C0 = m.base * rotation
	end
end

-- Transparência de todo o modelo (camuflagem, teletransporte). "except" mantém peças pelo nome.
function Rig.setTransparency(rig: Rig, value: number, except: string?)
	for _, p in rig.parts do
		if p.Name ~= except then
			local original = p:GetAttribute("BaseTransparency")
			if original == nil then
				original = p.Transparency
				p:SetAttribute("BaseTransparency", original)
			end
			p.Transparency = math.max(value, original :: number)
		end
	end
end

-- Pose de andar. phase: ciclo do passo (radianos); amount: 0 (parado) a 1 (a andar).
-- Devolve quanto o corpo deve subir neste instante (balanço).
function Rig.biped(rig: Rig, g: Gait, phase: number, amount: number, now: number): number
	-- Braços que às vezes baixam (Gait.ArmDown): fica um tempo em cima, outro em baixo, com
	-- uma passagem suave entre os dois.
	local armRest = g.ArmRest
	if g.ArmDown then
		local cycle = (now + rig.seed) * math.pi * 2 / (g.ArmCycle or 8)
		local wave = math.sin(cycle + math.sin(now * 0.37 + rig.seed) * 1.5)
		local t = math.clamp(wave * 1.6 + 0.5, 0, 1)
		t = t * t * (3 - 2 * t)
		armRest = g.ArmDown + (g.ArmRest - g.ArmDown) * t
	end
	for _, item in { { "Left", 0 }, { "Right", math.pi } } do
		local prefix, offset = item[1] :: string, item[2] :: number
		local p = phase + offset
		local swing = math.sin(p)
		local thigh = swing * g.LegSwing * amount
		Rig.set(rig, prefix .. "Thigh", CFrame.Angles(thigh, 0, 0))
		-- O joelho dobra quando a perna vai para a frente (no ar).
		local bend = g.KneeRest + math.max(0, math.cos(p)) * g.KneeBend * amount
		Rig.set(rig, prefix .. "Shin", CFrame.Angles(-bend, 0, 0))
		-- O pé compensa a coxa e o joelho para ficar quase paralelo ao chão.
		Rig.set(rig, prefix .. "Foot", CFrame.Angles((bend - thigh) * 0.85, 0, 0))
		-- Braço ao contrário da perna do mesmo lado, com uma respiração leve quando parado.
		local breathe = math.sin(now * 1.4) * 0.03 * (1 - amount)
		Rig.set(
			rig,
			prefix .. "UpperArm",
			CFrame.Angles(armRest - swing * g.ArmSwing * amount + breathe, 0, 0)
		)
		local elbow = g.ElbowRest + math.max(0, -swing) * g.ElbowSwing * amount
		Rig.set(rig, prefix .. "Forearm", CFrame.Angles(elbow, 0, 0))
	end
	-- Ancas e ombros torcem um pouco a cada passo.
	Rig.set(rig, "Torso", CFrame.Angles(0, math.sin(phase) * 0.08 * amount, 0))

	if g.TailWave then
		for i = 1, 4 do
			local wave = math.sin(now * 2 + phase * 0.5 - i * 0.7) * g.TailWave * (0.4 + amount * 0.6)
			Rig.set(rig, "Tail" .. i, CFrame.Angles(0, wave, 0))
		end
	end
	if g.RobeSway then
		Rig.set(
			rig,
			"Robe",
			CFrame.Angles(math.sin(phase * 2) * g.RobeSway * amount, 0, math.sin(phase) * g.RobeSway * amount)
		)
	end
	return math.abs(math.cos(phase)) * g.Bob * amount
end

-- Inclina o tronco para a frente (corrida, bote). Usar depois de Rig.biped.
function Rig.lean(rig: Rig, angle: number, twist: number?)
	Rig.set(rig, "Torso", CFrame.Angles(-angle, twist or 0, 0))
end

-- CFrame do corpo no mundo: posição no chão, direção, balanço do passo e inclinação lateral.
function Rig.bodyFrame(g: Gait, pos: Vector3, yaw: number, phase: number, amount: number, bob: number): CFrame
	local roll = math.sin(phase) * (g.Tilt or 0) * math.min(amount, 1)
	return CFrame.new(pos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, roll)
end

-- Vira a cabeça (yaw: esquerda/direita; pitch: cima/baixo).
function Rig.look(rig: Rig, yaw: number, pitch: number)
	Rig.set(rig, "Head", CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0))
end

return Rig
