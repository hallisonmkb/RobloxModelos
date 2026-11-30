--!strict
-- FeedFx: quando uma criatura do zoo come ("Refeicoes") ou recebe um carinho ("Carinhos"), sobem
-- corações por cima dela, há um brilho de faíscas e uma luz rápida, ouve-se um som e aparece o
-- tamanho novo a flutuar. O pulinho de contente é feito em CreatureAnim. Tudo só no ecrã (o
-- animal passeia no cliente, por isso o efeito tem de nascer aqui, onde ele está).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Sounds = require(script.Parent:WaitForChild("Sounds"))

local FeedFx = {}

local HEARTS = { "❤️", "💖", "💕", "💗" }
local rng = Random.new()

local function floatText(
	root: BasePart,
	text: string,
	offset: Vector3,
	size: number,
	rise: number,
	time: number
)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(size * 3, size)
	gui.StudsOffsetWorldSpace = offset
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Adornee = root
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.fromRGB(255, 230, 120)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Parent = root
	local info = TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = offset + Vector3.new(0, rise, 0) }):Play()
	TweenService:Create(
		label,
		TweenInfo.new(time * 0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, time * 0.4),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
	Debris:AddItem(gui, time + 0.2)
end

-- kind: "comer" (refeição) ou "carinho" (acariciar).
local function play(model: Model, kind: string)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local box, size = model:GetBoundingBox()
	local top = box.Position.Y + size.Y / 2 - root.Position.Y
	local width = math.max(size.X, size.Z) / 2

	-- Corações a subir, cada um de um ponto e com um pequeno atraso.
	for i = 1, 6 do
		task.delay(i * 0.08, function()
			if not root.Parent then
				return
			end
			local offset = Vector3.new(
				rng:NextNumber(-width, width) * 0.6,
				top + 0.5,
				rng:NextNumber(-width, width) * 0.6
			)
			floatText(root, HEARTS[rng:NextInteger(1, #HEARTS)], offset, 34, rng:NextNumber(3, 5), 1.4)
		end)
	end

	-- Por cima: o tamanho novo (refeição) ou "Feliz!" (carinho).
	if kind == "comer" then
		local scale = tonumber(model:GetAttribute("Escala")) or 1
		floatText(root, `🍖 {string.format("%.1f", scale)}×`, Vector3.new(0, top + 1.5, 0), 40, 3, 1.8)
	else
		floatText(root, "😊 Feliz!", Vector3.new(0, top + 1.5, 0), 40, 3, 1.8)
	end

	-- Brilho: faíscas a sair do corpo e uma luz que acende e se apaga.
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 150, 200), Color3.fromRGB(255, 240, 150))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.6, 1.1)
	sparks.Speed = NumberRange.new(3, 7)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Rate = 0
	sparks.Parent = root
	sparks:Emit(30)
	Debris:AddItem(sparks, 2)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 210)
	light.Range = math.max(10, width * 4)
	light.Brightness = 5
	light.Parent = root
	TweenService:Create(light, TweenInfo.new(0.8), { Brightness = 0 }):Play()
	Debris:AddItem(light, 1)

	if kind == "comer" then
		pcall(Sounds.play, "Ready", root)
	end
end

local function watch(model: Instance)
	if not model:IsA("Model") then
		return
	end
	for attribute, kind in { Refeicoes = "comer", Carinhos = "carinho" } do
		model:GetAttributeChangedSignal(attribute):Connect(function()
			local ok, err = pcall(play, model, kind)
			if not ok then
				warn(`[FeedFx] erro no efeito: {err}`)
			end
		end)
	end
end

-- Animais felizes (acariciados há pouco, atributo "FelizAte"): de vez em quando sai-lhes um
-- coração enquanto passeiam.
local function happyHearts()
	local camera = workspace.CurrentCamera
	local now = workspace:GetServerTimeNow()
	for _, model in CollectionService:GetTagged("CriaturaAnimada") do
		local untilTime = tonumber(model:GetAttribute("FelizAte"))
		local root = model:IsA("Model") and model.PrimaryPart
		if untilTime and untilTime > now and root and model:IsDescendantOf(workspace) then
			if camera and (camera.CFrame.Position - root.Position).Magnitude > 90 then
				continue
			end
			if rng:NextNumber() < 0.6 then
				local _, size = (model :: Model):GetBoundingBox()
				local top = size.Y / 2 + 0.5
				floatText(root, HEARTS[rng:NextInteger(1, #HEARTS)], Vector3.new(0, top, 0), 26, 2.5, 1.2)
			end
		end
	end
end

function FeedFx.start()
	for _, model in CollectionService:GetTagged("CriaturaAnimada") do
		watch(model)
	end
	CollectionService:GetInstanceAddedSignal("CriaturaAnimada"):Connect(watch)
	task.spawn(function()
		while true do
			task.wait(1.6)
			local ok, err = pcall(happyHearts)
			if not ok then
				warn(`[FeedFx] erro nos corações: {err}`)
			end
		end
	end)
end

return FeedFx
