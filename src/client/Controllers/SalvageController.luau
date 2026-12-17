--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)
local DeviceController = require(script.Parent.DeviceController)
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
local toastLabel: TextLabel? = nil

local ftueBeam: Beam? = nil
local ftueTargetPart: Part? = nil

-- Estado do Minigame 60fps
local activeToken: string? = nil
local isHoldingInput = false
local barPos = 0.5
local barVelocity = 0
local barSize = 0.30
local targetPos = 0.5
local targetGoal = 0.5
local targetDifficulty = 0.35
local progress = 0.25
local elapsedMinigame = 0
local minDuration = 2.8

local function showToast(text: string, colorHex: string?): ()
	if not toastLabel then
		return
	end
	toastLabel.Text = text
	toastLabel.TextColor3 = if colorHex
		then Color3.fromHex(colorHex)
		else Color3.fromRGB(248, 250, 252)
	toastLabel.Visible = true
	task.delay(3.2, function()
		if toastLabel and toastLabel.Text == text then
			toastLabel.Visible = false
		end
	end)
end

local function updateFtueBeam(): ()
	local profile = StateController.GetProfile()
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not profile or not root or not root:IsA("BasePart") then
		return
	end

	local step = profile.Progression.TutorialStep
	if step >= 5 then
		if ftueBeam then
			ftueBeam.Enabled = false
		end
		return
	end

	local targetPosition = Vector3.new(0, 3, -55) -- Água das Águas Rasas
	if step == 3 then
		-- Guia até o Balcão do Mercador no Cais
		targetPosition = Vector3.new(-18, 5, -8)
	elseif step == 4 then
		-- Guia até a Galeria Flutuante
		targetPosition = Vector3.new(26, 4, -18)
	end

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
		created.Parent = root
		rootAtt = created
	end

	if not ftueBeam then
		local beam = Instance.new("Beam")
		beam.Name = "FTUEGuideBeam"
		beam.Width0 = 0.7
		beam.Width1 = 0.7
		beam.Color = ColorSequence.new(Color3.fromRGB(56, 189, 248))
		beam.LightEmission = 1
		beam.FaceCamera = true
		beam.Parent = workspace
		ftueBeam = beam
	end

	local beam = ftueBeam :: Beam
	beam.Attachment0 = rootAtt :: Attachment
	beam.Attachment1 = (ftueTargetPart :: Part):FindFirstChild("TargetAtt") :: Attachment
	beam.Enabled = true
end

local function buildMobileFriendlyUI(): ()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SalvageMinigameUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(screenGui)

	-- Botão grande ergonômico p/ polegar (Mobile-First)
	local castBtn = Instance.new("TextButton")
	castBtn.Name = "CastButton"
	castBtn.Size = UDim2.fromOffset(180, 58)
	castBtn.Position = UDim2.new(0.5, -90, 1, -92)
	castBtn.BackgroundColor3 = Color3.fromRGB(14, 165, 233)
	castBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	castBtn.Font = Enum.Font.GothamBold
	castBtn.TextSize = 18
	castBtn.Text = "⚓ LANÇAR SONDA"
	castBtn.AutoButtonColor = true
	castBtn.Parent = screenGui

	local castCorner = Instance.new("UICorner")
	castCorner.CornerRadius = UDim.new(0, 14)
	castCorner.Parent = castBtn
	local castStroke = Instance.new("UIStroke")
	castStroke.Color = Color3.fromRGB(186, 230, 253)
	castStroke.Thickness = 2
	castStroke.Parent = castBtn
	castButton = castBtn

	castBtn.Activated:Connect(function()
		if activeToken then
			return
		end
		-- Envia a zona mais próxima (servidor valida autoritativamente)
		local character = localPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local bestZoneId = "Shallows"
		if root and root:IsA("BasePart") then
			local bestDist = math.huge
			for _, z in ipairs(ZonesConfig.List) do
				local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(
					z.Center.X,
					0,
					z.Center.Z
				)).Magnitude
				if d < bestDist then
					bestDist = d
					bestZoneId = z.Id
				end
			end
		end
		Remotes.Get("SalvageCast"):FireServer(bestZoneId)
	end)

	-- Toast de recompensa
	local toast = Instance.new("TextLabel")
	toast.Name = "CatchToast"
	toast.Size = UDim2.new(0, 440, 0, 44)
	toast.Position = UDim2.new(0.5, -220, 0, 84)
	toast.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	toast.BackgroundTransparency = 0.15
	toast.Font = Enum.Font.GothamBold
	toast.TextSize = 16
	toast.TextColor3 = Color3.fromRGB(248, 250, 252)
	toast.Visible = false
	toast.Parent = screenGui
	local toastCorner = Instance.new("UICorner")
	toastCorner.CornerRadius = UDim.new(0, 10)
	toastCorner.Parent = toast
	toastLabel = toast

	-- Container do Minigame (Toque em qualquer lugar da tela segura a barra!)
	local frame = Instance.new("Frame")
	frame.Name = "MinigameContainer"
	frame.Size = UDim2.fromOffset(360, 118)
	frame.Position = UDim2.new(0.5, -180, 1, -218)
	frame.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	frame.BackgroundTransparency = 0.08
	frame.Visible = false
	frame.Parent = screenGui
	local frameCorner = Instance.new("UICorner")
	frameCorner.CornerRadius = UDim.new(0, 14)
	frameCorner.Parent = frame
	local frameStroke = Instance.new("UIStroke")
	frameStroke.Color = Color3.fromRGB(99, 102, 241)
	frameStroke.Thickness = 2
	frameStroke.Parent = frame
	minigameFrame = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -20, 0, 24)
	title.Position = UDim2.fromOffset(10, 8)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextColor3 = Color3.fromRGB(226, 232, 240)
	title.Text = "SEGURE A TELA / ESPAÇO PARA PUXAR!"
	title.Parent = frame
	statusLabel = title

	-- Trilho da barra de tensão
	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -28, 0, 32)
	track.Position = UDim2.fromOffset(14, 40)
	track.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	track.Parent = frame
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 8)
	trackCorner.Parent = track

	local green = Instance.new("Frame")
	green.Size = UDim2.new(0.30, 0, 1, 0)
	green.Position = UDim2.new(0.35, 0, 0, 0)
	green.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
	green.BackgroundTransparency = 0.25
	green.Parent = track
	local greenCorner = Instance.new("UICorner")
	greenCorner.CornerRadius = UDim.new(0, 8)
	greenCorner.Parent = green
	greenZoneFrame = green

	local marker = Instance.new("Frame")
	marker.Size = UDim2.new(0, 10, 1, 6)
	marker.Position = UDim2.new(0.5, -5, 0, -3)
	marker.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
	marker.Parent = track
	local markerCorner = Instance.new("UICorner")
	markerCorner.CornerRadius = UDim.new(0, 4)
	markerCorner.Parent = marker
	markerFrame = marker

	-- Barra de progresso da extração
	local progBg = Instance.new("Frame")
	progBg.Size = UDim2.new(1, -28, 0, 14)
	progBg.Position = UDim2.fromOffset(14, 86)
	progBg.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	progBg.Parent = frame
	local progBgCorner = Instance.new("UICorner")
	progBgCorner.CornerRadius = UDim.new(0, 6)
	progBgCorner.Parent = progBg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0.25, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
	fill.Parent = progBg
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 6)
	fillCorner.Parent = fill
	progressFill = fill
end

local function finishMinigame(succeeded: boolean): ()
	local token = activeToken
	activeToken = nil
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
	if not activeToken then
		return
	end

	elapsedMinigame += dt

	-- Física suave da barra verde controlada pelo jogador (Toque / Mouse / Espaço)
	local accel = if isHoldingInput then 2.3 else -2.1
	barVelocity = math.clamp(barVelocity + accel * dt, -1.25, 1.25)
	barPos += barVelocity * dt

	local halfBar = barSize * 0.5
	if barPos < halfBar then
		barPos = halfBar
		barVelocity = math.max(0, barVelocity * -0.25)
	elseif barPos > (1 - halfBar) then
		barPos = 1 - halfBar
		barVelocity = math.min(0, barVelocity * -0.25)
	end

	-- Movimento da Relíquia (dificuldade escalável)
	if math.abs(targetPos - targetGoal) < 0.03 then
		targetGoal = math.clamp(0.12 + math.random() * 0.76, 0.10, 0.90)
	end
	local moveSpeed = 0.22 + (targetDifficulty * 0.55)
	local dir = if targetGoal > targetPos then 1 else -1
	targetPos = math.clamp(targetPos + dir * moveSpeed * dt, 0.06, 0.94)

	-- Checa se o indicador está dentro da zona verde
	local inside = math.abs(targetPos - barPos) <= halfBar
	if inside then
		progress = math.min(1, progress + dt * 0.30)
	else
		progress = math.max(0, progress - dt * (0.14 + targetDifficulty * 0.12))
	end

	if greenZoneFrame then
		greenZoneFrame.Size = UDim2.new(barSize, 0, 1, 0)
		greenZoneFrame.Position = UDim2.new(barPos - halfBar, 0, 0, 0)
		greenZoneFrame.BackgroundColor3 = if inside
			then Color3.fromRGB(34, 197, 94)
			else Color3.fromRGB(245, 158, 11)
	end
	if markerFrame then
		markerFrame.Position = UDim2.new(targetPos, -5, 0, -3)
	end
	if progressFill then
		progressFill.Size = UDim2.new(progress, 0, 1, 0)
	end

	-- Respeita MinDuration do servidor para evitar encerramento prematuro
	if progress >= 1 and elapsedMinigame >= minDuration then
		finishMinigame(true)
	elseif progress <= 0 and elapsedMinigame >= 1.2 then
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
		activeToken = payload.Token
		targetDifficulty = payload.Difficulty or 0.35
		barSize = payload.BarSize or 0.30
		minDuration = payload.MinDuration or 2.8
		barPos = 0.5
		barVelocity = 0
		targetPos = 0.5
		targetGoal = 0.65
		progress = 0.28
		elapsedMinigame = 0

		if statusLabel then
			local radarText = if payload.RadarRarity
				then ` [RADAR: {payload.RadarRarity}{if payload.RadarMutation
					then ` · {payload.RadarMutation}`
					else ""}]`
				else ""
			statusLabel.Text = `SEGURE P/ PUXAR ({payload.ZoneName}){radarText}`
		end
		if minigameFrame then
			minigameFrame.Visible = true
		end
		if castButton then
			castButton.Visible = false
		end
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
				)} moedas`,
				colorHex
			)
		elseif type(result.Reason) == "string" then
			showToast(result.Reason, "#EF4444")
		end
		FeedbackController.PlaySound("Cast", 1.1)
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
