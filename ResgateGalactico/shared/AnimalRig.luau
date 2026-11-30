--!strict
-- AnimalRig: lê o esqueleto de um animal importado (ossos de uma malha ou juntas Motor6D entre
-- peças) e descobre, pela forma, o que é cada parte: pernas (correntes que descem), cabeça (a
-- ponta mais funda à frente), cauda, asas e barbatanas. Os nomes dos ossos dos modelos não
-- ajudam ("joint1", "joint2"...), por isso usa-se só a geometria.
-- Usado no servidor (para virar o modelo com a cabeça para a frente, -Z) e no cliente (para o
-- animar a andar, client/CreatureAnim).

export type Link = {
	bone: Bone?,
	motor: Motor6D?,
	c0: CFrame, -- C0 de base da junta (motor)
	axisRight: Vector3, -- eixo lateral do modelo no espaço do osso/junta (dobrar para a frente)
	axisUp: Vector3, -- eixo vertical do modelo no espaço do osso/junta (virar para os lados)
	axisFwd: Vector3, -- eixo da frente do modelo no espaço do osso/junta (rodar de lado)
}

export type Chain = {
	kind: string, -- "leg", "head", "tail", "wing", "body"
	links: { Link },
	side: number, -- -1 esquerda, 1 direita, 0 ao meio
	front: boolean,
	phase: number, -- desfasamento do passo (pernas)
	flapSign: number, -- sinal da rotação que levanta esta asa (para fora, nunca para dentro)
}

export type Rig = {
	chains: { Chain },
	legs: number,
	swimmer: boolean, -- sem pernas: nada/flutua
	forward: Vector3, -- direção da cabeça (no mundo, horizontal)
}

local AnimalRig = {}

type Node = {
	pos: Vector3,
	children: { Node },
	bone: Bone?,
	motor: Motor6D?,
	part: BasePart?,
	depth: number,
	name: string,
	joint: Vector3, -- onde esta parte se liga ao pai (articulação)
	tipY: number, -- altura do ponto mais baixo desta parte (peça: o fundo dela; osso: o próprio osso)
}

-- Árvore de nós: ossos (Bone dentro de Bone) ou juntas (Motor6D de Part0 para Part1).
local function buildTree(model: Model): { Node }
	local roots: { Node } = {}
	local function fromBone(b: Bone, depth: number, joint: Vector3): Node
		local node: Node = {
			pos = b.WorldPosition,
			children = {},
			bone = b,
			depth = depth,
			name = b.Name,
			joint = joint,
			tipY = b.WorldPosition.Y,
		}
		for _, c in b:GetChildren() do
			if c:IsA("Bone") then
				table.insert(node.children, fromBone(c, depth + 1, b.WorldPosition))
			end
		end
		return node
	end
	-- Modelos feitos de várias peças com juntas (Motor6D) usam as juntas: os ossos dentro de cada
	-- peça (às vezes em dobro, ex.: a peça e a sua cópia "_Neon") mexiam cada um à sua maneira.
	local motors = 0
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			motors += 1
		end
	end
	-- Atributo "Esqueleto" (Config.Animals.Species[].Rig): "Bones" força os ossos, "Joints" as juntas.
	local prefer = model:GetAttribute("Esqueleto")
	if prefer == "Bones" or (prefer ~= "Joints" and motors < 3) then
		local anyBone = false
		for _, d in model:GetDescendants() do
			if d:IsA("Bone") and d.Parent and d.Parent:IsA("BasePart") then
				anyBone = true
				table.insert(roots, fromBone(d, 1, (d.Parent :: BasePart).Position))
			end
		end
		if anyBone then
			return roots
		end
	end
	-- Juntas: liga as peças pelo Motor6D.
	local childrenOf: { [BasePart]: { Motor6D } } = {}
	local isChild: { [BasePart]: boolean } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			local p0 = d.Part0 :: BasePart
			childrenOf[p0] = childrenOf[p0] or {}
			table.insert(childrenOf[p0], d)
			isChild[d.Part1 :: BasePart] = true
		end
	end
	local function fromPart(p: BasePart, motor: Motor6D?, depth: number, seen: { [BasePart]: boolean }): Node
		seen[p] = true
		-- Ponto mais baixo da peça (cantos da caixa já rodada) e a articulação com o pai.
		local h = p.Size / 2
		local low = math.huge
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					low = math.min(low, (p.CFrame * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)).Y)
				end
			end
		end
		local joint = if motor and motor.Part0
			then ((motor.Part0 :: BasePart).CFrame * motor.C0).Position
			else p.Position
		local node: Node = {
			pos = p.Position,
			children = {},
			motor = motor,
			part = p,
			depth = depth,
			name = p.Name,
			joint = joint,
			tipY = low,
		}
		for _, m in childrenOf[p] or {} do
			local p1 = m.Part1 :: BasePart
			if not seen[p1] then
				table.insert(node.children, fromPart(p1, m, depth + 1, seen))
			end
		end
		return node
	end
	for p in childrenOf do
		if not isChild[p] then
			table.insert(roots, fromPart(p, nil, 0, {}))
		end
	end
	return roots
end

-- Correntes: sequências de nós sem ramos. Cada filho de um nó com ramos (ou de uma raiz)
-- começa uma corrente nova.
local function collectChains(roots: { Node }): { { Node } }
	local chains: { { Node } } = {}
	local function walk(start: Node)
		local chain = { start }
		local node = start
		while #node.children == 1 do
			node = node.children[1]
			table.insert(chain, node)
		end
		table.insert(chains, chain)
		for _, c in node.children do
			walk(c)
		end
	end
	for _, r in roots do
		if r.motor or r.bone then
			walk(r)
		else
			for _, c in r.children do
				walk(c)
			end
		end
	end
	return chains
end

local function nameHas(nodes: { Node }, words: { string }): boolean
	for _, n in nodes do
		local lower = n.name:lower()
		for _, w in words do
			if lower:find(w, 1, true) then
				return true
			end
		end
	end
	return false
end

-- Direção da cabeça (horizontal, no mundo). Peças com nome Head/Neck mandam; senão, o ponto
-- mais fundo do esqueleto fora das pernas é a cabeça (nos animais com pernas) ou a ponta da cauda
-- (nos peixes, sem pernas).
local function findForward(
	model: Model,
	roots: { Node },
	legNodes: { [Node]: boolean },
	legs: number
): Vector3
	local center = model:GetBoundingBox().Position
	local headPos: Vector3? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local lower = d.Name:lower()
			if lower:find("head", 1, true) and not lower:find("neon", 1, true) then
				headPos = d.Position
				break
			end
		end
	end
	if headPos then
		local f = Vector3.new(headPos.X - center.X, 0, headPos.Z - center.Z)
		if f.Magnitude > 0.05 then
			return f.Unit
		end
	end
	local deepest: Node? = nil
	local rootPos = center
	local function visit(n: Node)
		if not legNodes[n] and (not deepest or n.depth > (deepest :: Node).depth) then
			deepest = n
		end
		for _, c in n.children do
			visit(c)
		end
	end
	for _, r in roots do
		rootPos = r.pos
		visit(r)
	end
	local tip = deepest
	if tip then
		local f = Vector3.new(tip.pos.X - rootPos.X, 0, tip.pos.Z - rootPos.Z)
		if f.Magnitude > 0.05 then
			return if legs > 0 then f.Unit else -f.Unit
		end
	end
	return Vector3.new(0, 0, -1)
end

-- Uma perna acaba perto do chão (no quarto de baixo do modelo); uma cauda pendurada não.
local function nearGround(model: Model, tip: Vector3): boolean
	local box, size = model:GetBoundingBox()
	local bottom = box.Position.Y - size.Y / 2
	return tip.Y <= bottom + size.Y * 0.3
end

-- Pernas: correntes que descem e acabam perto do chão; no máximo 4, as de ponta mais baixa (os
-- cascos). Uma cauda comprida pendurada fica um pouco mais acima e não conta como perna.
local function findLegs(model: Model, chains: { { Node } }): ({ [Node]: boolean }, number)
	local candidates: { { Node } } = {}
	for _, chain in chains do
		local last = chain[#chain]
		local tip = Vector3.new(last.pos.X, last.tipY, last.pos.Z)
		local d = tip - chain[1].joint
		if d.Magnitude > 0.2 and d.Y < -0.55 * d.Magnitude and nearGround(model, tip) then
			table.insert(candidates, chain)
		end
	end
	table.sort(candidates, function(a, b)
		return a[#a].tipY < b[#b].tipY
	end)
	local legNodes: { [Node]: boolean } = {}
	local legs = 0
	for i, chain in candidates do
		if i > 4 then
			break
		end
		legs += 1
		for _, n in chain do
			legNodes[n] = true
		end
	end
	return legNodes, legs
end

-- Só a direção da cabeça (o servidor usa para virar o modelo).
function AnimalRig.forward(model: Model): Vector3
	local roots = buildTree(model)
	local chains = collectChains(roots)
	local legNodes, legs = findLegs(model, chains)
	return findForward(model, roots, legNodes, legs)
end

-- Analisa o esqueleto do modelo na pose em que está (de pé, cabeça para a frente).
function AnimalRig.analyze(model: Model): Rig?
	local roots = buildTree(model)
	if #roots == 0 then
		return nil
	end
	local pivot = model:GetPivot()
	local center = pivot:PointToObjectSpace(model:GetBoundingBox().Position)
	local nodeChains = collectChains(roots)
	local legNodes, legs = findLegs(model, nodeChains)
	-- A frente é a do pivô do modelo (o servidor já o virou com a cabeça para -Z e o Yaw da
	-- Config): pernas, cabeça e cauda mexem sempre no sentido em que o animal anda.
	local look = pivot.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	forward = if forward.Magnitude > 0.05 then forward.Unit else findForward(model, roots, legNodes, legs)
	local right = forward:Cross(Vector3.yAxis).Unit
	local chains: { Chain } = {}
	for _, nodes in nodeChains do
		local links: { Link } = {}
		for _, n in nodes do
			local frame: CFrame
			if n.bone then
				frame = (n.bone :: Bone).WorldCFrame
			elseif n.motor then
				local m = n.motor :: Motor6D
				frame = (m.Part0 :: BasePart).CFrame * m.C0
			else
				continue
			end
			table.insert(links, {
				bone = n.bone,
				motor = n.motor,
				c0 = if n.motor then (n.motor :: Motor6D).C0 else CFrame.identity,
				axisRight = frame:VectorToObjectSpace(right),
				axisUp = frame:VectorToObjectSpace(Vector3.yAxis),
				axisFwd = frame:VectorToObjectSpace(forward),
			})
		end
		if #links == 0 then
			continue
		end
		local p0 = pivot:PointToObjectSpace(nodes[1].pos)
		local d = nodes[#nodes].pos - nodes[1].pos
		local along = d:Dot(forward)
		local sideways = d:Dot(right)
		local kind = "body"
		if legNodes[nodes[1]] then
			kind = "leg"
		elseif
			nameHas(nodes, { "wing", "fin" })
			or math.abs(sideways) > math.max(math.abs(along), math.abs(d.Y)) * 1.2
		then
			kind = "wing"
		elseif nameHas(nodes, { "tail" }) or along < -0.3 * d.Magnitude then
			kind = "tail"
		elseif nameHas(nodes, { "head", "neck", "jaw" }) or along > 0.3 * d.Magnitude then
			kind = "head"
		end
		local sideValue = (p0 - center):Dot(pivot:VectorToObjectSpace(right))
		local side = if math.abs(sideValue) < 0.05 then 0 elseif sideValue > 0 then 1 else -1
		local frontValue = (p0 - center):Dot(pivot:VectorToObjectSpace(forward))
		local front = frontValue > 0
		-- Trote: frente-direita com trás-esquerda, e o contrário.
		-- Quatro patas: trote (frente-direita com trás-esquerda). Duas pernas (T-Rex, aves): cada uma
		-- ao contrário da outra, pelo lado (senão saltitavam as duas juntas).
		local phase = if legs == 2
			then (if side > 0 then 0 else math.pi)
			elseif (front and side > 0) or (not front and side < 0) then 0
			else math.pi
		-- Asas: rodar à volta da frente no sentido que levanta a ponta (frente × asa, para cima).
		local lift = forward:Cross(d).Y
		local flapSign = if math.abs(lift) > 0.01
			then (if lift > 0 then 1 else -1)
			elseif side >= 0 then 1
			else -1
		table.insert(
			chains,
			{ kind = kind, links = links, side = side, front = front, phase = phase, flapSign = flapSign }
		)
	end
	return { chains = chains, legs = legs, swimmer = legs == 0, forward = forward }
end

local function turn(link: Link, rotation: CFrame)
	if link.bone then
		(link.bone :: Bone).Transform = rotation
	elseif link.motor then
		(link.motor :: Motor6D).C0 = link.c0 * rotation
	end
end

-- Volta tudo à pose de base (antes de mudar o tamanho do modelo).
function AnimalRig.reset(rig: Rig)
	for _, chain in rig.chains do
		for _, link in chain.links do
			turn(link, CFrame.identity)
		end
	end
end

-- Uma pose: phase = ciclo do passo (radianos), amount = 0 parado a 1 a andar, t = tempo.
function AnimalRig.pose(
	rig: Rig,
	phase: number,
	amount: number,
	t: number,
	sniff: number?,
	calm: boolean?,
	pace: number?,
	stillTail: boolean?, -- Config StillTail: a cauda não abana
	fly: number? -- 0 a 1: a voar (asas a bater sempre, mesmo nos calmos)
)
	-- pace (Config.Animals.Species[].Pace): abranda tudo neste animal (passos, cauda, cabeça).
	local slow = pace or 1
	phase *= slow
	t *= slow
	local soft = if calm then 0.5 else 1 -- cabeça e cauda com menos movimento
	local down = sniff or 0 -- 0 a 1: cabeça baixa a farejar o chão
	local idle = 1 - amount
	for _, chain in rig.chains do
		local links = chain.links
		if chain.kind == "leg" then
			-- Calmos: passos mais lentos e mais curtos (modelos de peças com muitas "pernas").
			local legPhase = phase * (if calm then 0.75 else 1) + chain.phase
			local stride = if calm then 0.8 else 1
			local s = math.sin(legPhase)
			-- Anca para a frente e para trás; o joelho dobra quando a perna vai à frente (no ar).
			turn(links[1], CFrame.fromAxisAngle(links[1].axisRight, s * 0.55 * amount * stride))
			if links[2] then
				local bend = math.max(0, math.cos(legPhase)) * 0.6 * amount * stride
				turn(links[2], CFrame.fromAxisAngle(links[2].axisRight, -bend))
			end
		elseif chain.kind == "tail" and stillTail then
			continue -- cauda quieta (Config: StillTail)
		elseif chain.kind == "tail" then
			for i, link in links do
				local speed = (1.8 + amount * 1) * (if calm then 0.5 else 1)
				local wag = math.sin(t * speed - i * 0.6) * (0.16 + 0.08 * amount)
				turn(link, CFrame.fromAxisAngle(link.axisUp, wag * soft))
			end
		elseif chain.kind == "head" then
			local look = math.sin(t * 0.6) * 0.3 * idle + math.sin(phase * 2) * 0.04 * amount
			local nod = math.sin(t * 1.1) * 0.06 + math.sin(phase * 2) * 0.05 * amount
			-- A farejar: cabeça para baixo e pequenos acenos rápidos (a cheirar o chão).
			if down >= 0 then
				nod -= down * (0.55 + math.sin(t * 9) * 0.08)
			else
				nod -= down * 0.6 -- a caçar: cabeça erguida, a olhar para a presa
			end
			look *= 1 - down * 0.7
			local first = links[1]
			turn(
				first,
				CFrame.fromAxisAngle(first.axisUp, look * soft)
					* CFrame.fromAxisAngle(first.axisRight, nod * soft)
			)
		elseif chain.kind == "wing" and ((fly or 0) > 0.02 or (calm and fly ~= nil)) then
			-- A voar: batidas largas e lentas, sempre abertas. No chão (caçadores calmos): as asas
			-- só abrem e fecham um pouco, devagar, como quem respira.
			local air = fly :: number
			local lift = (0.12 + 0.6 * (0.5 + 0.5 * math.sin(t * 5))) * air
				+ 0.07 * (0.5 + 0.5 * math.sin(t * 1.4)) * (1 - air)
			for i, link in links do
				local share = if i == 1 then 1 else 0.25
				turn(link, CFrame.fromAxisAngle(link.axisFwd, lift * share * chain.flapSign))
			end
		elseif chain.kind == "wing" and calm then
			-- Calmos: sem bater "asas" (nos modelos de peças, a cauda às vezes parecia uma asa).
			continue
		elseif chain.kind == "wing" then
			local lift: number
			if rig.swimmer then
				-- Barbatanas: ondulam devagar.
				lift = (math.sin(t * 2.5) * 0.5 + 0.5) * 0.25
			else
				-- Aves a andar: asas fechadas; de 7 em 7 s um bater curto (só a abrir, nunca para dentro).
				local c = t % 7
				local envelope = if c < 1.4 then math.sin(c / 1.4 * math.pi) else 0
				lift = math.max(0, math.sin(c * 9)) * 0.45 * envelope + 0.02 * math.sin(t * 1.5)
			end
			-- A raiz da asa roda tudo; os ossos seguintes só acompanham um pouco.
			for i, link in links do
				local share = if i == 1 then 1 else 0.2
				turn(link, CFrame.fromAxisAngle(link.axisFwd, lift * share * chain.flapSign))
			end
		elseif rig.swimmer then
			-- Peixes: o corpo ondula, cada osso um pouco atrasado.
			for i, link in links do
				local wave = math.sin(t * 3 - i * 0.7) * 0.12
				turn(link, CFrame.fromAxisAngle(link.axisUp, wave))
			end
		end
	end
end

return AnimalRig
