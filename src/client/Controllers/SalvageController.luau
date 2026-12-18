--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)
local DeviceController = require(script.Parent.DeviceController)
local AudioController = require(script.Parent.AudioController)
local StateController = require(script.Parent.StateController)
local FeedbackController = require(script.Parent.FeedbackController)

local localPlayer = Players.LocalPlayer

local SalvageController = {}

local castButton: TextButton? = nil
local minigameFrame: Frame? = nil
local greenZoneFrame: Frame? = nil
local markerFrame: Frame? = nil
local progressFill: Frame? = nil
local statusLabel: TextLabel? = nil
local toastFrame: Frame? = nil
local toastLabel: TextLabel? = nil
local toastStroke: UIStroke? = nil

local ftueBeam: Beam? = nil
local ftueTargetPart: Part? = nil
local guidePopupFrame: Frame? = nil
local guidePopupTitle: TextLabel? = nil
local guidePopupDesc: TextLabel? = nil
local guideDismissedStep: number = 0
local lastBeamProximityCheck = 0

local GUIDE_STEPS: { [number]: { Title: string, Desc: string, TargetPos: Vector3? } } = {
	[1] = {
		Title = "🎯 1/5 · Pesque no Píer",
		Desc = "Vá até a borda do Cais e clique em LANÇAR SONDA na água.",
		TargetPos = Vector3.new(0, 5.4, -50),
	},
	[2] = {
		Title = "🎯 2/5 · Venda no Mercador",
		Desc = "Sua mochila leva 6 relíquias. Venda no Mercador à esquerda!",
		TargetPos = Vector3.new(-25, 7.6, 10),
	},
	[3] = {
		Title = "🎯 3/5 · Compre seu 1º Barco",
		Desc = "Junte 150💰 e compre o Bote em '⛵ Barcos' p/ ir a outros mares.",
		TargetPos = nil,
	},
	[4] = {
		Title = "🎯 4/5 · Use o Baú do Barco",
		Desc = "Clique em ⛵ Barco, pesque e guarde carga extra no Baú do barco!",
		TargetPos = Vector3.new(18, 3.2, -24),
	},
	[5] = {
		Title = "🎯 5/5 · Desbloqueie o Portão",
		Desc = "Navegue ao Sul até o Portão de Coral para abrir o próximo mar!",
		TargetPos = Vector3.new(0, 8.0, -206),
	},
}

local activeToken: string? = nil
local isCastingAnim = false
local isHoldingInput = false
local barPos = 0.5
local barVelocity = 0
local barSize = 0.36
local targetPos = 0.5
local targetGoal = 0.5
local targetSpeed = 0.16
local targetPauseTime = 1.2
local targetPauseRemaining = 0.6
local progressGainRate = 0.36
local progressDrainRate = 0.06
local progress = 0.32
local elapsedMinigame = 0
local minDuration = 2.8

local function showToast(text: string, colorHex: string?): ()
	if not toastFrame or not toastLabel then
		return
	end
	local col = if colorHex then Color3.fromHex(colorHex) else Color3.fromRGB(224, 242, 254)
	toastLabel.Text = text
	toastLabel.TextColor3 = col
	if toastStroke then
		toastStroke.Color = col
	end
	toastFrame.Visible = true
	task.delay(3.4, function()
		if toastLabel and toastLabel.Text == text and toastFrame then
			toastFrame.Visible = false
		end
	end)
end

local function updateFtueBeam(): ()
	local profile = StateController.GetProfile()
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not profile then
		return
	end

	local step = profile.Progression.TutorialStep
	local guideInfo = GUIDE_STEPS[step]

	-- Atualiza pop-up lateral não-invasivo de progressão inicial
	if guidePopupFrame and guidePopupTitle and guidePopupDesc then
		if guideInfo and guideDismissedStep ~= step then
			guidePopupTitle.Text = guideInfo.Title
			guidePopupDesc.Text = guideInfo.Desc
			guidePopupFrame.Visible = true
		else
			guidePopupFrame.Visible = false
		end
	end

	if not root or not root:IsA("BasePart") then
		return
	end

	if not guideInfo or not guideInfo.TargetPos then
		if ftueBeam then
			ftueBeam.Enabled = false
		end
		return
	end

	local targetPosition = guideInfo.TargetPos

	if not ftueTargetPart then
		local part = Instance.new("Part")
		part.Name = "FTUEGuideTarget"
		part.Size = Vector3.new(1, 1, 1)
		part.Anchored = true
		part.CanCollide = false
		part.Transparency = 1
		part.Parent = workspace
		local att1 = Instance.new("Attachment")
		att1.Name = "TargetAtt"
		att1.Parent = part
		ftueTargetPart = part
	end

	(ftueTargetPart :: Part).Position = targetPosition

	local rootAtt = root:FindFirstChild("FTUERootAtt")
	if not rootAtt then
		local created = Instance.new("Attachment")
		created.Name = "FTUERootAtt"
		created.Position = Vector3.new(0, 2.2, 0)
		created.Parent = root
		rootAtt = created
	elseif rootAtt:IsA("Attachment") then
		rootAtt.Position = Vector3.new(0, 2.2, 0)
	end

	if not ftueBeam then
		local beam = Instance.new("Beam")
		beam.Name = "FTUEGuideBeam"
		beam.Width0 = 0.45
		beam.Width1 = 0.45
		beam.Color = ColorSequence.new(Color3.fromRGB(56, 189, 248))
		beam.Transparency = NumberSequence.new(0.28)
		beam.LightEmission = 0.9
		beam.FaceCamera = true
		beam.Parent = workspace
		ftueBeam = beam
	end

	local beam = ftueBeam :: Beam
	beam.Attachment0 = rootAtt :: Attachment
	beam.Attachment1 = (ftueTargetPart :: Part):FindFirstChild("TargetAtt") :: Attachment
	-- Some automaticamente quando o jogador chega perto do objetivo (<= 16 studs)!
	local dist = (root.Position - targetPosition).Magnitude
	beam.Enabled = dist > 16
end

local function buildMobileFriendlyUI(): ()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SalvageMinigameUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false -- Nunca invade a barra nativa do Roblox
	screenGui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(screenGui)

	-- Botão principal com gradiente em camada separada para manter o texto 100% BRANCO NÍTIDO!
	local castBtn = Instance.new("TextButton")
	castBtn.Name = "CastButton"
	castBtn.Size = UDim2.fromOffset(214, 54)
	castBtn.Position = UDim2.new(0.5, -107, 1, -76)
	castBtn.BackgroundTransparency = 1
	castBtn.Text = ""
	castBtn.AutoButtonColor = false
	castBtn.Parent = screenGui

	local castBg = Instance.new("Frame")
	castBg.Name = "GradientBg"
	castBg.Size = UDim2.fromScale(1, 1)
	castBg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	castBg.BorderSizePixel = 0
	castBg.ZIndex = 1
	castBg.Parent = castBtn

	local castGrad = Instance.new("UIGradient")
	castGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(2, 132, 199)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(79, 70, 229)),
	})
	castGrad.Rotation = 25
	castGrad.Parent = castBg

	local castCorner = Instance.new("UICorner")
	castCorner.CornerRadius = UDim.new(1, 0)
	castCorner.Parent = castBg

	local castStroke = Instance.new("UIStroke")
	castStroke.Color = Color3.fromRGB(186, 230, 253)
	castStroke.Transparency = 0.15
	castStroke.Thickness = 2
	castStroke.Parent = castBg

	local castText = Instance.new("TextLabel")
	castText.Size = UDim2.fromScale(1, 1)
	castText.BackgroundTransparency = 1
	castText.Font = Enum.Font.GothamBold
	castText.TextSize = 16
	castText.TextColor3 = Color3.fromRGB(255, 255, 255)
	castText.TextStrokeColor3 = Color3.fromRGB(15, 23, 42)
	castText.TextStrokeTransparency = 0.45
	castText.Text = "⚓  LANÇAR SONDA"
	castText.ZIndex = 2
	castText.Parent = castBtn
	castButton = castBtn

	castBtn.MouseEnter:Connect(function()
		TweenService:Create(castBtn, TweenInfo.new(0.15), {
			Size = UDim2.fromOffset(222, 56),
			Position = UDim2.new(0.5, -111, 1, -77),
		}):Play()
	end)
	castBtn.MouseLeave:Connect(function()
		TweenService:Create(castBtn, TweenInfo.new(0.15), {
			Size = UDim2.fromOffset(214, 54),
			Position = UDim2.new(0.5, -107, 1, -76),
		}):Play()
	end)

	castBtn.Activated:Connect(function()
		if activeToken or isCastingAnim then
			return
		end
		Remotes.Get("SalvageCast"):FireServer()
	end)

	-- Toast refinado abaixo do banner de clima
	local tFrame = Instance.new("Frame")
	tFrame.Name = "CatchToast"
	tFrame.Size = UDim2.fromOffset(420, 42)
	tFrame.Position = UDim2.new(0.5, -210, 0, 48)
	tFrame.BackgroundColor3 = Color3.fromRGB(11, 18, 32)
	tFrame.BackgroundTransparency = 0.12
	tFrame.Visible = false
	tFrame.Parent = screenGui
	local tCorner = Instance.new("UICorner")
	tCorner.CornerRadius = UDim.new(0, 12)
	tCorner.Parent = tFrame
	local tStroke = Instance.new("UIStroke")
	tStroke.Color = Color3.fromRGB(56, 189, 248)
	tStroke.Thickness = 1.6
	tStroke.Parent = tFrame
	toastFrame = tFrame
	toastStroke = tStroke

	local toast = Instance.new("TextLabel")
	toast.Size = UDim2.new(1, -20, 1, 0)
	toast.Position = UDim2.fromOffset(10, 0)
	toast.BackgroundTransparency = 1
	toast.Font = Enum.Font.GothamBold
	toast.TextSize = 14
	toast.TextColor3 = Color3.fromRGB(248, 250, 252)
	toast.Parent = tFrame
	toastLabel = toast

	-- Container Dark-Glass do Minigame 60fps
	local frame = Instance.new("Frame")
	frame.Name = "MinigameContainer"
	frame.Size = UDim2.fromOffset(370, 118)
	frame.Position = UDim2.new(0.5, -185, 1, -180)
	frame.BackgroundColor3 = Color3.fromRGB(11, 18, 32)
	frame.BackgroundTransparency = 0.08
	frame.Visible = false
	frame.Parent = screenGui
	local frameCorner = Instance.new("UICorner")
	frameCorner.CornerRadius = UDim.new(0, 16)
	frameCorner.Parent = frame
	local frameStroke = Instance.new("UIStroke")
	frameStroke.Color = Color3.fromRGB(56, 189, 248)
	frameStroke.Transparency = 0.25
	frameStroke.Thickness = 1.8
	frameStroke.Parent = frame
	minigameFrame = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -24, 0, 24)
	title.Position = UDim2.fromOffset(12, 8)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 13
	title.TextColor3 = Color3.fromRGB(224, 242, 254)
	title.Text = "SEGURE A TELA / ESPAÇO PARA PUXAR!"
	title.Parent = frame
	statusLabel = title

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -28, 0, 32)
	track.Position = UDim2.fromOffset(14, 38)
	track.BackgroundColor3 = Color3.fromRGB(22, 33, 54)
	track.Parent = frame
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 10)
	trackCorner.Parent = track

	local green = Instance.new("Frame")
	green.Size = UDim2.new(0.30, 0, 1, 0)
	green.Position = UDim2.new(0.35, 0, 0, 0)
	green.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
	green.BackgroundTransparency = 0.2
	green.Parent = track
	local greenCorner = Instance.new("UICorner")
	greenCorner.CornerRadius = UDim.new(0, 10)
	greenCorner.Parent = green
	greenZoneFrame = green

	local marker = Instance.new("Frame")
	marker.Size = UDim2.new(0, 10, 1, 8)
	marker.Position = UDim2.new(0.5, -5, 0, -4)
	marker.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
	marker.Parent = track
	local markerCorner = Instance.new("UICorner")
	markerCorner.CornerRadius = UDim.new(1, 0)
	markerCorner.Parent = marker
	markerFrame = marker

	local progBg = Instance.new("Frame")
	progBg.Size = UDim2.new(1, -28, 0, 14)
	progBg.Position = UDim2.fromOffset(14, 84)
	progBg.BackgroundColor3 = Color3.fromRGB(22, 33, 54)
	progBg.Parent = frame
	local progBgCorner = Instance.new("UICorner")
	progBgCorner.CornerRadius = UDim.new(1, 0)
	progBgCorner.Parent = progBg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0.25, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
	fill.Parent = progBg
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill
	progressFill = fill

	-- Pop-up lateral discreto de Progressão Inicial (canto superior direito, não invasivo)
	local gFrame = Instance.new("Frame")
	gFrame.Name = "OnboardingPopup"
	gFrame.Size = UDim2.fromOffset(238, 78)
	gFrame.Position = UDim2.new(1, -252, 0, 126)
	gFrame.BackgroundColor3 = Color3.fromRGB(11, 18, 32)
	gFrame.BackgroundTransparency = 0.14
	gFrame.Visible = false
	gFrame.Parent = screenGui

	local gCorner = Instance.new("UICorner")
	gCorner.CornerRadius = UDim.new(0, 12)
	gCorner.Parent = gFrame
	local gStroke = Instance.new("UIStroke")
	gStroke.Color = Color3.fromRGB(56, 189, 248)
	gStroke.Transparency = 0.35
	gStroke.Thickness = 1.4
	gStroke.Parent = gFrame

	local gAccent = Instance.new("Frame")
	gAccent.Size = UDim2.new(0, 4, 0.68, 0)
	gAccent.Position = UDim2.new(0, 6, 0.16, 0)
	gAccent.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
	gAccent.BorderSizePixel = 0
	gAccent.Parent = gFrame
	local gaCorner = Instance.new("UICorner")
	gaCorner.CornerRadius = UDim.new(1, 0)
	gaCorner.Parent = gAccent

	local gTitle = Instance.new("TextLabel")
	gTitle.Size = UDim2.new(1, -44, 0, 22)
	gTitle.Position = UDim2.fromOffset(16, 8)
	gTitle.BackgroundTransparency = 1
	gTitle.TextXAlignment = Enum.TextXAlignment.Left
	gTitle.Font = Enum.Font.GothamBold
	gTitle.TextSize = 12
	gTitle.TextColor3 = Color3.fromRGB(125, 211, 252)
	gTitle.Text = ""
	gTitle.Parent = gFrame

	local gDesc = Instance.new("TextLabel")
	gDesc.Size = UDim2.new(1, -24, 0, 40)
	gDesc.Position = UDim2.fromOffset(16, 30)
	gDesc.BackgroundTransparency = 1
	gDesc.TextXAlignment = Enum.TextXAlignment.Left
	gDesc.TextYAlignment = Enum.TextYAlignment.Top
	gDesc.TextWrapped = true
	gDesc.Font = Enum.Font.Gotham
	gDesc.TextSize = 11
	gDesc.TextColor3 = Color3.fromRGB(226, 232, 240)
	gDesc.Text = ""
	gDesc.Parent = gFrame

	local gClose = Instance.new("TextButton")
	gClose.Size = UDim2.fromOffset(22, 22)
	gClose.Position = UDim2.new(1, -28, 0, 6)
	gClose.BackgroundTransparency = 1
	gClose.Font = Enum.Font.GothamBold
	gClose.TextSize = 12
	gClose.TextColor3 = Color3.fromRGB(148, 163, 184)
	gClose.Text = "✕"
	gClose.Parent = gFrame
	gClose.Activated:Connect(function()
		local prof = StateController.GetProfile()
		if prof then
			guideDismissedStep = prof.Progression.TutorialStep
		end
		gFrame.Visible = false
	end)

	guidePopupFrame = gFrame
	guidePopupTitle = gTitle
	guidePopupDesc = gDesc
end

local function spawnWaterSplashVFX(impactPos: Vector3, accentColor: Color3): ()
	local splashAnchor = Instance.new("Part")
	splashAnchor.Name = "CastSplashVFX"
	splashAnchor.Size = Vector3.new(1, 1, 1)
	splashAnchor.Position = Vector3.new(impactPos.X, 0.15, impactPos.Z)
	splashAnchor.Anchored = true
	splashAnchor.CanCollide = false
	splashAnchor.Transparency = 1
	splashAnchor.Parent = workspace

	-- Gotículas reais de água subindo em arco com gravidade
	local droplets = Instance.new("ParticleEmitter")
	droplets.Color = ColorSequence.new(Color3.fromRGB(240, 249, 255), Color3.fromRGB(125, 211, 252))
	droplets.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.6, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	droplets.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	droplets.Lifetime = NumberRange.new(0.45, 0.78)
	droplets.Speed = NumberRange.new(11, 20)
	droplets.SpreadAngle = Vector2.new(38, 38)
	droplets.EmissionDirection = Enum.NormalId.Top
	droplets.Acceleration = Vector3.new(0, -42, 0)
	droplets.Rate = 0
	droplets.Parent = splashAnchor
	droplets:Emit(28)

	-- 2 anéis concêntricos de espuma se expandindo na superfície da água
	for ringIdx = 1, 2 do
		task.delay((ringIdx - 1) * 0.14, function()
			local ring = Instance.new("Part")
			ring.Name = "SplashRing"
			ring.Shape = Enum.PartType.Cylinder
			ring.Size = Vector3.new(0.12, 1.4, 1.4)
			ring.CFrame = CFrame.new(impactPos.X, 0.08, impactPos.Z)
				* CFrame.Angles(0, 0, math.rad(90))
			ring.Color = if ringIdx == 1 then Color3.fromRGB(224, 242, 254) else accentColor
			ring.Material = Enum.Material.Neon
			ring.Transparency = 0.25
			ring.Anchored = true
			ring.CanCollide = false
			ring.Parent = workspace

			local targetDiam = if ringIdx == 1 then 8.5 else 11.5
			local dur = if ringIdx == 1 then 0.55 else 0.75
			local tw = TweenService:Create(
				ring,
				TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{
					Size = Vector3.new(0.06, targetDiam, targetDiam),
					Transparency = 1,
				}
			)
			tw:Play()
			tw.Completed:Connect(function()
				if ring.Parent then
					ring:Destroy()
				end
			end)
		end)
	end

	task.delay(1.1, function()
		if splashAnchor.Parent then
			splashAnchor:Destroy()
		end
	end)
end

local function playParabolicCastAndOpenMinigame(payload: any): ()
	isCastingAnim = true
	if castButton then
		castButton.Visible = false
	end

	local bobberPos: Vector3 = if typeof(payload.BobberPos) == "Vector3"
		then payload.BobberPos
		else Vector3.new(0, 0.2, -30)
	local accentColor = if type(payload.RodColorHex) == "string"
		then Color3.fromHex(payload.RodColorHex)
		else Color3.fromRGB(56, 189, 248)

	local character = localPlayer.Character
	local hand = if character
		then (
			character:FindFirstChild("RightHand")
			or character:FindFirstChild("Right Arm")
			or character:FindFirstChild("HumanoidRootPart")
		)
		else nil
	local startPos = if hand and hand:IsA("BasePart")
		then hand.Position + Vector3.new(0, 1.4, 0)
		else bobberPos + Vector3.new(0, 6, 12)

	-- Boia temporária de voo parabólico + linha curva durante o lançamento (0.55s)
	local flyBobber = Instance.new("Part")
	flyBobber.Name = "LocalCastBobber"
	flyBobber.Shape = Enum.PartType.Ball
	flyBobber.Size = Vector3.new(0.95, 0.95, 0.95)
	flyBobber.Position = startPos
	flyBobber.Color = accentColor
	flyBobber.Material = Enum.Material.Neon
	flyBobber.Anchored = true
	flyBobber.CanCollide = false
	flyBobber.Parent = workspace

	local flyAtt = Instance.new("Attachment")
	flyAtt.Parent = flyBobber

	local startAtt: Attachment? = nil
	if hand and hand:IsA("BasePart") then
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, 0.8, -1.2)
		a.Parent = hand
		startAtt = a

		local flyLine = Instance.new("Beam")
		flyLine.Attachment0 = a
		flyLine.Attachment1 = flyAtt
		flyLine.Width0 = 0.12
		flyLine.Width1 = 0.08
		flyLine.CurveSize0 = -1.8
		flyLine.Segments = 12
		flyLine.FaceCamera = true
		flyLine.LightEmission = 0.85
		flyLine.Color = ColorSequence.new(accentColor, Color3.fromRGB(224, 242, 254))
		flyLine.Parent = flyBobber
	end

	-- Fase 1: Voo parabólico (0.55s) com assobio da sonda no ar
	AudioController.PlaySFX("CastWhoosh")
	local flightDuration = 0.55
	local arcHeight = math.clamp((bobberPos - startPos).Magnitude * 0.34, 5.5, 11.5)
	local tElapsed = 0
	while tElapsed < flightDuration and flyBobber.Parent do
		local dt = RunService.RenderStepped:Wait()
		tElapsed += dt
		local alpha = math.clamp(tElapsed / flightDuration, 0, 1)
		local p = startPos:Lerp(bobberPos, alpha)
		local arcY = 4 * arcHeight * alpha * (1 - alpha)
		flyBobber.Position = Vector3.new(p.X, p.Y + arcY, p.Z)
	end

	-- Fase 2: Impacto na água + SPLASH visual e sonoro real!
	spawnWaterSplashVFX(bobberPos, accentColor)
	AudioController.PlaySFX("WaterSplash")

	-- Fase 3: Boia flutuando nas ondas (0.45s) e mergulho com alerta "!"
	local bobTime = 0
	while bobTime < 0.45 and flyBobber.Parent do
		local dt = RunService.RenderStepped:Wait()
		bobTime += dt
		flyBobber.Position =
			Vector3.new(bobberPos.X, bobberPos.Y + math.sin(bobTime * 14) * 0.22, bobberPos.Z)
	end

	-- Alerta visual "!" + som de fisgada sobre a boia
	if flyBobber.Parent then
		AudioController.PlaySFX("BiteAlert")
		flyBobber.Position = bobberPos - Vector3.new(0, 0.9, 0)
		local biteGui = Instance.new("BillboardGui")
		biteGui.Size = UDim2.fromOffset(42, 42)
		biteGui.StudsOffset = Vector3.new(0, 2.4, 0)
		biteGui.AlwaysOnTop = true
		biteGui.Parent = flyBobber
		local excl = Instance.new("TextLabel")
		excl.Size = UDim2.fromScale(1, 1)
		excl.BackgroundTransparency = 1
		excl.Font = Enum.Font.GothamBold
		excl.TextScaled = true
		excl.TextColor3 = Color3.fromRGB(250, 204, 21)
		excl.TextStrokeTransparency = 0.2
		excl.Text = "!"
		excl.Parent = biteGui
		task.wait(0.22)
		flyBobber:Destroy()
	end
	if startAtt and startAtt.Parent then
		startAtt:Destroy()
	end

	-- Fase 4: Abre o Minigame calibrado por raridade!
	local prof = if type(payload.DifficultyProfile) == "table"
		then payload.DifficultyProfile
		else nil
	activeToken = payload.Token
	barSize = payload.BarSize or 0.38
	minDuration = payload.MinDuration or 2.8
	targetSpeed = if prof and type(prof.TargetSpeed) == "number" then prof.TargetSpeed else 0.18
	targetPauseTime = if prof and type(prof.PauseTime) == "number" then prof.PauseTime else 1.1
	progressGainRate = if prof and type(prof.GainRate) == "number" then prof.GainRate else 0.36
	progressDrainRate = if prof and type(prof.DrainRate) == "number" then prof.DrainRate else 0.06
	barPos = 0.5
	barVelocity = 0
	targetPos = 0.5
	targetGoal = 0.68
	targetPauseRemaining = 0.30
	progress = 0.24
	elapsedMinigame = 0
	isCastingAnim = false

	if statusLabel then
		local tierTag = if prof and type(prof.TierLabel) == "string"
			then ` · [{prof.TierLabel}]`
			else ""
		local radarText = if payload.RadarRarity
			then ` [RADAR: {payload.RadarRarity}{if payload.RadarMutation
				then ` · {payload.RadarMutation}`
				else ""}]`
			else ""
		statusLabel.Text = `SEGURE P/ PUXAR ({payload.ZoneName}{tierTag}){radarText}`
	end
	if minigameFrame then
		minigameFrame.Visible = true
	end
end

local function finishMinigame(succeeded: boolean): ()
	local token = activeToken
	activeToken = nil
	isCastingAnim = false
	isHoldingInput = false
	if minigameFrame then
		minigameFrame.Visible = false
	end
	if castButton then
		castButton.Visible = true
	end
	if token then
		Remotes.Get("SalvageComplete"):FireServer(token, succeeded)
	end
end

local function onRenderStep(dt: number): ()
	-- Atualiza visibilidade do Beam guia por proximidade (a cada 0.2s — some ao chegar no objetivo!)
	lastBeamProximityCheck += dt
	if lastBeamProximityCheck >= 0.2 then
		lastBeamProximityCheck = 0
		if ftueBeam and ftueTargetPart then
			local character = localPlayer.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				local prof = StateController.GetProfile()
				local step = if prof then prof.Progression.TutorialStep else 99
				local hasTarget = GUIDE_STEPS[step] ~= nil and GUIDE_STEPS[step].TargetPos ~= nil
				if hasTarget then
					ftueBeam.Enabled = (root.Position - ftueTargetPart.Position).Magnitude > 16
				else
					ftueBeam.Enabled = false
				end
			end
		end
	end

	if not activeToken then
		return
	end

	elapsedMinigame += dt

	-- Física responsiva com amortecimento equilibrado (desafiador e justo!)
	local accel = if isHoldingInput then 3.0 else -2.6
	barVelocity = barVelocity * math.exp(-6.5 * dt) + accel * dt
	barVelocity = math.clamp(barVelocity, -1.05, 1.05)
	barPos += barVelocity * dt

	local halfBar = barSize * 0.5
	if barPos < halfBar then
		barPos = halfBar
		barVelocity = math.max(0, barVelocity * -0.15)
	elseif barPos > (1 - halfBar) then
		barPos = 1 - halfBar
		barVelocity = math.min(0, barVelocity * -0.15)
	end

	-- Alvo faz pausas calibradas por raridade antes de mudar de direção
	if targetPauseRemaining > 0 then
		targetPauseRemaining -= dt
	else
		local diff = targetGoal - targetPos
		if math.abs(diff) <= targetSpeed * dt + 0.015 then
			targetPos = targetGoal
			targetPauseRemaining = targetPauseTime * (0.75 + math.random() * 0.5)
			local minGoal = math.clamp(targetPos - 0.36, 0.12, 0.88)
			local maxGoal = math.clamp(targetPos + 0.36, 0.12, 0.88)
			targetGoal = minGoal + math.random() * (maxGoal - minGoal)
		else
			local dir = if diff > 0 then 1 else -1
			targetPos = math.clamp(targetPos + dir * targetSpeed * dt, 0.08, 0.92)
		end
	end

	local inside = math.abs(targetPos - barPos) <= halfBar
	if inside then
		progress = math.min(1, progress + dt * progressGainRate)
	else
		progress = math.max(0, progress - dt * progressDrainRate)
	end

	if greenZoneFrame then
		greenZoneFrame.Size = UDim2.new(barSize, 0, 1, 0)
		greenZoneFrame.Position = UDim2.new(barPos - halfBar, 0, 0, 0)
		greenZoneFrame.BackgroundColor3 = if inside
			then Color3.fromRGB(34, 197, 94)
			else Color3.fromRGB(245, 158, 11)
	end
	if markerFrame then
		markerFrame.Position = UDim2.new(targetPos, -5, 0, -4)
	end
	if progressFill then
		progressFill.Size = UDim2.new(progress, 0, 1, 0)
	end

	if progress >= 1 and elapsedMinigame >= minDuration then
		finishMinigame(true)
	elseif progress <= 0 and elapsedMinigame >= 1.4 then
		finishMinigame(false)
	end
end

function SalvageController.Init(): ()
	-- Sem dependências síncronas
end

function SalvageController.Start(): ()
	buildMobileFriendlyUI()

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not activeToken then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
			or (not gameProcessed and input.KeyCode == Enum.KeyCode.Space)
		then
			isHoldingInput = true
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.KeyCode == Enum.KeyCode.Space
		then
			isHoldingInput = false
		end
	end)

	RunService.RenderStepped:Connect(onRenderStep)

	Remotes.Get("SalvageCast").OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or type(payload.Token) ~= "string" then
			return
		end
		task.spawn(playParabolicCastAndOpenMinigame, payload)
	end)

	Remotes.Get("SalvageResult").OnClientEvent:Connect(function(result: any)
		if type(result) ~= "table" then
			return
		end
		if result.Success then
			local mutTag = if result.MutationName then `[{result.MutationName}] ` else ""
			local colorHex = RelicsConfig.RarityColors[result.Rarity]
			showToast(
				`✨ {mutTag}{result.Name} ({string.format("%.1fkg", result.Relic.WeightKg)}) · {RelicValueCalc.FormatNumber(
					result.SellValue
				)}💰`,
				colorHex
			)
			FeedbackController.PlaySound("Cast", 1.1)
		elseif result.Status == "Success" and type(result.Message) == "string" then
			showToast(result.Message, "#34D399")
		elseif result.Status == "Info" and type(result.Message) == "string" then
			showToast(result.Message, "#38BDF8")
		elseif result.Status == "Error" and type(result.Message) == "string" then
			showToast(result.Message, "#EF4444")
		elseif type(result.Reason) == "string" then
			showToast(result.Reason, "#EF4444")
		end
	end)

	StateController.OnChanged(function()
		updateFtueBeam()
	end)

	localPlayer.CharacterAdded:Connect(function()
		task.wait(0.8)
		updateFtueBeam()
	end)
end

return SalvageController
