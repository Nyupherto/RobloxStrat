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
local UITheme = require(script.Parent.Parent.Util.UITheme)
local AudioController = require(script.Parent.AudioController)
local StateController = require(script.Parent.StateController)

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

local ftueTargetPart: Part? = nil
local ftueWaypointRing: Part? = nil
local ftueChevrons: { BasePart } = {}
local guidePopupFrame: Frame? = nil
local guidePopupTitle: TextLabel? = nil
local guidePopupDesc: TextLabel? = nil
local comboFrame: Frame? = nil
local comboValueLabel: TextLabel? = nil
local guideDismissedStep: number = 0
local lastBeamProximityCheck = 0
local requireRemoteSellCallback: (() -> ())? = nil

function SalvageController.SetRequireRemoteSellCallback(fn: () -> ()): ()
	requireRemoteSellCallback = fn
end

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
		for _, ch in ipairs(ftueChevrons) do
			ch.Transparency = 1
		end
		if ftueWaypointRing then
			ftueWaypointRing.Transparency = 1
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
		ftueTargetPart = part

		-- Anel pulsante dourado no destino para leitura intuitiva (sem "tubo azul"!)
		local ring = Instance.new("Part")
		ring.Name = "FTUEWaypointRing"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.24, 7.6, 7.6)
		ring.Color = Color3.fromRGB(253, 224, 71)
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.35
		ring.Anchored = true
		ring.CanCollide = false
		ring.Parent = workspace
		ftueWaypointRing = ring

		-- 6 setas 3D douradas (Wedges flutuantes) deslizando em direção ao objetivo — ZERO asset externo quebrado!
		for idx = 1, 6 do
			local arrow = Instance.new("WedgePart")
			arrow.Name = `FTUEChevron_{idx}`
			arrow.Size = Vector3.new(0.28, 1.05, 1.45)
			arrow.Color = if idx % 2 == 0
				then Color3.fromRGB(253, 224, 71)
				else Color3.fromRGB(45, 212, 191)
			arrow.Material = Enum.Material.Neon
			arrow.Transparency = 0.22
			arrow.Anchored = true
			arrow.CanCollide = false
			arrow.CastShadow = false
			arrow.Parent = workspace
			table.insert(ftueChevrons, arrow)
		end
	end

	(ftueTargetPart :: Part).Position = targetPosition
	if ftueWaypointRing then
		ftueWaypointRing.CFrame = CFrame.new(targetPosition - Vector3.new(0, 1.0, 0))
			* CFrame.Angles(0, 0, math.rad(90))
	end

	local dist = (root.Position - targetPosition).Magnitude
	local showGuide = dist > 16
	if ftueWaypointRing then
		ftueWaypointRing.Transparency = if showGuide then 0.35 else 1
	end
	if not showGuide then
		for _, ch in ipairs(ftueChevrons) do
			ch.Transparency = 1
		end
	end
end

local function buildMobileFriendlyUI(): ()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SalvageMinigameUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false -- Nunca invade a barra nativa do Roblox
	screenGui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(screenGui)

	-- Botão principal Náutico Turquesa Glossy (Mobile-First + Mola elástica!)
	local isTouch = DeviceController.IsTouchDevice()
	local castBtn = UITheme.MakeGlossyButton(
		screenGui,
		"⚓  LANÇAR SONDA",
		UITheme.Colors.CyanTop,
		UITheme.Colors.CyanBot,
		if isTouch then UDim2.fromOffset(168, 48) else UDim2.fromOffset(216, 54),
		if isTouch then UDim2.new(0.5, -84, 1, -69) else UDim2.new(0.5, -108, 1, -76),
		function()
			if activeToken or isCastingAnim then
				return
			end
			Remotes.Get("SalvageCast"):FireServer()
		end,
		if isTouch then 14 else 17
	)
	castBtn.Name = "CastButton"
	castButton = castBtn

	-- Toast refinado na paleta Náutica (Madeira + Latão) abaixo do clima
	local tFrame = Instance.new("Frame")
	tFrame.Name = "CatchToast"
	tFrame.AnchorPoint = Vector2.new(0.5, 0)
	tFrame.Size = UDim2.fromOffset(396, 44)
	tFrame.Position = UDim2.new(0.5, 0, 0, 108)
	tFrame.Visible = false
	tFrame.ZIndex = 4
	tFrame.Parent = screenGui
	UITheme.ApplyNauticalPanelTexture(tFrame, 12)
	toastFrame = tFrame
	toastStroke = tFrame:FindFirstChildOfClass("UIStroke")

	local toast = Instance.new("TextLabel")
	toast.Size = UDim2.new(1, -20, 1, 0)
	toast.Position = UDim2.fromOffset(10, 0)
	toast.BackgroundTransparency = 1
	toast.Font = Enum.Font.FredokaOne
	toast.TextSize = 15
	toast.TextColor3 = UITheme.Colors.White
	toast.ZIndex = 6
	toast.Parent = tFrame
	UITheme.ApplyTextStroke(toast, 1.6)
	toastLabel = toast

	-- Container Náutico (Madeira + Latão + Mar Profundo) do Minigame 60fps
	local frame = Instance.new("Frame")
	frame.Name = "MinigameContainer"
	frame.Size = UDim2.fromOffset(370, 120)
	frame.Position = UDim2.new(0.5, -185, 1, -184)
	frame.Visible = false
	frame.ZIndex = 4
	frame.Parent = screenGui
	UITheme.ApplyNauticalPanelTexture(frame, 16)
	minigameFrame = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -24, 0, 24)
	title.Position = UDim2.fromOffset(12, 8)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 14
	title.TextColor3 = UITheme.Colors.White
	title.Text = "SEGURE A TELA / ESPAÇO PARA PUXAR!"
	title.ZIndex = 6
	title.Parent = frame
	UITheme.ApplyTextStroke(title, 1.5)
	statusLabel = title

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -28, 0, 32)
	track.Position = UDim2.fromOffset(14, 38)
	track.BackgroundColor3 = UITheme.Colors.CardDark
	track.ZIndex = 6
	track.Parent = frame
	UITheme.ApplyGlossyFrame(track, 10, UITheme.Colors.BorderBrass, 1.8)

	local green = Instance.new("Frame")
	green.Size = UDim2.new(0.30, 0, 1, 0)
	green.Position = UDim2.new(0.35, 0, 0, 0)
	green.BackgroundColor3 = UITheme.Colors.EmeraldTop
	green.BackgroundTransparency = 0.15
	green.ZIndex = 7
	green.Parent = track
	local greenCorner = Instance.new("UICorner")
	greenCorner.CornerRadius = UDim.new(0, 10)
	greenCorner.Parent = green
	greenZoneFrame = green

	local marker = Instance.new("Frame")
	marker.Size = UDim2.new(0, 10, 1, 8)
	marker.Position = UDim2.new(0.5, -5, 0, -4)
	marker.BackgroundColor3 = UITheme.Colors.GoldTop
	marker.ZIndex = 8
	marker.Parent = track
	local markerCorner = Instance.new("UICorner")
	markerCorner.CornerRadius = UDim.new(1, 0)
	markerCorner.Parent = marker
	markerFrame = marker

	local progBg = Instance.new("Frame")
	progBg.Size = UDim2.new(1, -28, 0, 14)
	progBg.Position = UDim2.fromOffset(14, 84)
	progBg.BackgroundColor3 = UITheme.Colors.CardDark
	progBg.ZIndex = 6
	progBg.Parent = frame
	UITheme.ApplyGlossyFrame(progBg, 8, UITheme.Colors.BorderSubtle, 1.4)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0.25, 0, 1, 0)
	fill.BackgroundColor3 = UITheme.Colors.CyanTop
	fill.ZIndex = 7
	fill.Parent = progBg
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill
	progressFill = fill

	-- Objetivo Compacto no Topo-Esquerdo (estilo "Mercúrio 1/4" — libera 100% do lado direito p/ câmera mobile!)
	local gFrame = Instance.new("Frame")
	gFrame.Name = "OnboardingPopup"
	gFrame.Size = UDim2.fromOffset(224, 62)
	gFrame.Position = if isTouch then UDim2.fromOffset(124, 100) else UDim2.fromOffset(14, 102)
	gFrame.BackgroundColor3 = UITheme.Colors.SurfaceDark
	gFrame.BackgroundTransparency = 0.08
	gFrame.Visible = false
	gFrame.Parent = screenGui
	UITheme.ApplyGlossyFrame(gFrame, 12, UITheme.Colors.BorderBrass, 2.0)

	local gAccent = Instance.new("Frame")
	gAccent.Size = UDim2.new(0, 4, 0.68, 0)
	gAccent.Position = UDim2.new(0, 6, 0.16, 0)
	gAccent.BackgroundColor3 = UITheme.Colors.GoldTop
	gAccent.BorderSizePixel = 0
	gAccent.Parent = gFrame
	local gaCorner = Instance.new("UICorner")
	gaCorner.CornerRadius = UDim.new(1, 0)
	gaCorner.Parent = gAccent

	local gTitle = Instance.new("TextLabel")
	gTitle.Size = UDim2.new(1, -40, 0, 20)
	gTitle.Position = UDim2.fromOffset(14, 6)
	gTitle.BackgroundTransparency = 1
	gTitle.TextXAlignment = Enum.TextXAlignment.Left
	gTitle.Font = Enum.Font.FredokaOne
	gTitle.TextSize = 12
	gTitle.TextColor3 = UITheme.Colors.GoldTop
	gTitle.Text = ""
	gTitle.Parent = gFrame
	UITheme.ApplyTextStroke(gTitle, 1.3)

	local gDesc = Instance.new("TextLabel")
	gDesc.Size = UDim2.new(1, -20, 0, 32)
	gDesc.Position = UDim2.fromOffset(14, 26)
	gDesc.BackgroundTransparency = 1
	gDesc.TextXAlignment = Enum.TextXAlignment.Left
	gDesc.TextYAlignment = Enum.TextYAlignment.Top
	gDesc.TextWrapped = true
	gDesc.Font = Enum.Font.GothamMedium
	gDesc.TextSize = 10
	gDesc.TextColor3 = UITheme.Colors.White
	gDesc.Text = ""
	gDesc.Parent = gFrame

	local gClose = Instance.new("TextButton")
	gClose.Size = UDim2.fromOffset(22, 22)
	gClose.Position = UDim2.new(1, -26, 0, 4)
	gClose.BackgroundTransparency = 1
	gClose.Font = Enum.Font.FredokaOne
	gClose.TextSize = 13
	gClose.TextColor3 = UITheme.Colors.Muted
	gClose.Text = "X"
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

	-- Contador Glossy de Combo Streak de Pescarias (não bloqueia toque de câmera!)
	local cFrame = Instance.new("Frame")
	cFrame.Name = "ComboStreakWidget"
	cFrame.AnchorPoint = Vector2.new(1, 0.5)
	cFrame.Size = UDim2.fromOffset(108, 52)
	cFrame.Position = UDim2.new(1, -14, 0.44, 0)
	cFrame.BackgroundColor3 = UITheme.Colors.SurfaceDark
	cFrame.BackgroundTransparency = 0.14
	cFrame.Active = false
	cFrame.Visible = false
	cFrame.Parent = screenGui
	UITheme.ApplyGlossyFrame(cFrame, 14, UITheme.Colors.GoldTop, 2.2)

	local cTop = Instance.new("TextLabel")
	cTop.Size = UDim2.new(1, 0, 0, 18)
	cTop.Position = UDim2.fromOffset(0, 4)
	cTop.BackgroundTransparency = 1
	cTop.Font = Enum.Font.FredokaOne
	cTop.TextSize = 11
	cTop.TextColor3 = UITheme.Colors.Muted
	cTop.Text = "🔥 COMBO"
	cTop.Parent = cFrame
	UITheme.ApplyTextStroke(cTop, 1.2)

	local cVal = Instance.new("TextLabel")
	cVal.Size = UDim2.new(1, 0, 0, 28)
	cVal.Position = UDim2.fromOffset(0, 20)
	cVal.BackgroundTransparency = 1
	cVal.Font = Enum.Font.FredokaOne
	cVal.TextSize = 22
	cVal.TextColor3 = UITheme.Colors.GoldTop
	cVal.Text = "x2"
	cVal.Parent = cFrame
	UITheme.ApplyTextStroke(cVal, 2.0)

	comboFrame = cFrame
	comboValueLabel = cVal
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

	-- Fase 3: Breve flutuação natural pós-splash (0.26s) e entrada fluida no minigame (sem BiteAlert redundante!)
	local bobTime = 0
	while bobTime < 0.26 and flyBobber.Parent do
		local dt = RunService.RenderStepped:Wait()
		bobTime += dt
		flyBobber.Position =
			Vector3.new(bobberPos.X, bobberPos.Y + math.sin(bobTime * 14) * 0.20, bobberPos.Z)
	end

	if flyBobber.Parent then
		flyBobber:Destroy()
	end
	if startAtt and startAtt.Parent then
		startAtt:Destroy()
	end

	-- Fase 4: Abre o Minigame calibrado por raridade + inicia som dinâmico da roldana!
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

	AudioController.StartReelLoop()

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
	AudioController.StopReelLoop()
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
	-- Anima as 6 setas 3D douradas deslizando suavemente em direção ao objetivo + pulso no anel de chão
	lastBeamProximityCheck += dt
	if ftueTargetPart and #ftueChevrons > 0 then
		local character = localPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local prof = StateController.GetProfile()
		local step = if prof then prof.Progression.TutorialStep else 99
		local hasTarget = GUIDE_STEPS[step] ~= nil and GUIDE_STEPS[step].TargetPos ~= nil
		if root and root:IsA("BasePart") and hasTarget then
			local targetPosVec = ftueTargetPart.Position
			local delta = targetPosVec - root.Position
			local dist = delta.Magnitude
			local show = dist > 16
			if ftueWaypointRing then
				local pulse = 7.4 + math.sin(os.clock() * 4.2) * 0.85
				ftueWaypointRing.Size = Vector3.new(0.24, pulse, pulse)
				ftueWaypointRing.Transparency = if show then 0.35 else 1
			end
			if show then
				local tNow = os.clock() * 0.55
				local startVec = root.Position + Vector3.new(0, 1.0, 0)
				local endVec = targetPosVec + Vector3.new(0, 0.9, 0)
				for idx, arrow in ipairs(ftueChevrons) do
					local alpha = (tNow + (idx - 1) / #ftueChevrons) % 1
					local pos = startVec:Lerp(endVec, alpha)
					local bob = math.sin(os.clock() * 5 + idx) * 0.25
					local cf = CFrame.lookAt(pos + Vector3.new(0, bob, 0), endVec)
						* CFrame.Angles(0, 0, math.rad(90))
					arrow.CFrame = cf
					local edgeFade = math.min(alpha / 0.14, (1 - alpha) / 0.14, 1)
					arrow.Transparency = 1 - edgeFade * 0.82
				end
			else
				for _, arrow in ipairs(ftueChevrons) do
					arrow.Transparency = 1
				end
			end
		else
			for _, arrow in ipairs(ftueChevrons) do
				arrow.Transparency = 1
			end
			if ftueWaypointRing then
				ftueWaypointRing.Transparency = 1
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
	AudioController.UpdateReelLoop(inside, progress)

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
			local pearlTag = if type(result.PearlsAwarded) == "number"
					and result.PearlsAwarded > 0
				then ` · +{result.PearlsAwarded}⭐`
				else ""
			local colorHex = RelicsConfig.RarityColors[result.Rarity]
			showToast(
				`✨ {mutTag}{result.Name} ({string.format("%.1fkg", result.Relic.WeightKg)}) · {RelicValueCalc.FormatNumber(
					result.SellValue
				)}💰{pearlTag}`,
				colorHex
			)
			-- Atualiza Combo Streak visual (estilo Destroy Planets!)
			if comboFrame and comboValueLabel and type(result.Combo) == "number" then
				if result.Combo >= 2 then
					comboValueLabel.Text = `x{result.Combo}`
					comboFrame.Visible = true
					comboFrame.Size = UDim2.fromOffset(118, 58)
					TweenService:Create(
						comboFrame,
						TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
						{ Size = UDim2.fromOffset(108, 52) }
					):Play()
					AudioController.PlaySFX("ComboUp")
				else
					comboFrame.Visible = false
				end
			end
		elseif result.Status == "RequireRemoteSell" then
			if requireRemoteSellCallback then
				requireRemoteSellCallback()
			elseif type(result.Message) == "string" then
				showToast(result.Message, "#FDE047")
			end
		elseif result.Status == "Success" and type(result.Message) == "string" then
			showToast(result.Message, "#4ADE80")
		elseif result.Status == "Info" and type(result.Message) == "string" then
			showToast(result.Message, "#2DD4BF")
		elseif result.Status == "Error" and type(result.Message) == "string" then
			showToast(result.Message, "#FB7185")
		elseif type(result.Reason) == "string" then
			if result.Combo == 0 and comboFrame then
				comboFrame.Visible = false
			end
			showToast(result.Reason, "#FB7185")
		end
	end)

	StateController.OnChanged(function()
		updateFtueBeam()
	end)

	localPlayer.CharacterRemoving:Connect(function()
		AudioController.StopReelLoop()
	end)

	localPlayer.CharacterAdded:Connect(function()
		AudioController.StopReelLoop()
		task.wait(0.8)
		updateFtueBeam()
	end)
end

return SalvageController
