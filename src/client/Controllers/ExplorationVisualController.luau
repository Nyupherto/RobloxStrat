--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local AudioController = require(script.Parent.AudioController)
local DeviceController = require(script.Parent.DeviceController)
local StateController = require(script.Parent.StateController)

local localPlayer = Players.LocalPlayer

local ExplorationVisualController = {}

local BASE_WALK_SPEED = 21
local SPRINT_SPEED = 32
local FAST_SPRINT_SPEED = 38

local currentBiomeId: string? = nil
local isSprinting = false
local sprintBtn: TextButton? = nil
local sprintStroke: UIStroke? = nil

local biomeTitleLabel: TextLabel? = nil
local biomeSubLabel: TextLabel? = nil
local biomeBannerFrame: Frame? = nil

local ambientRigPart: Part? = nil
local ambientEmitter: ParticleEmitter? = nil
local lighthouseBeamPivot: Part? = nil

local function applyCurrentMovementSpeed(): ()
	local character = localPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid then
		return
	end

	local profile = StateController.GetProfile()
	local hasFastPass = profile ~= nil
		and profile.Entitlements.GiftedPasses.FastBoatTeleport == true
	if isSprinting then
		humanoid.WalkSpeed = if hasFastPass then FAST_SPRINT_SPEED else SPRINT_SPEED
	else
		humanoid.WalkSpeed = if hasFastPass then 25 else BASE_WALK_SPEED
	end

	if sprintStroke then
		sprintStroke.Color = if isSprinting
			then Color3.fromRGB(52, 211, 153)
			else Color3.fromRGB(71, 85, 105)
	end
	if sprintBtn then
		sprintBtn.Text = if isSprinting then "🏃 ON" else "🏃 Correr"
	end
end

local function ensureAmbientParticleRig(): ()
	if ambientRigPart then
		return
	end
	local part = Instance.new("Part")
	part.Name = "BiomeAmbientParticles"
	part.Size = Vector3.new(36, 1, 36)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.Parent = workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 12
	emitter.Lifetime = NumberRange.new(2.5, 4.2)
	emitter.Speed = NumberRange.new(0.8, 2.2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 0.85
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.24),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = part

	ambientRigPart = part
	ambientEmitter = emitter
end

local function ensureLighthouseSweepBeam(): ()
	if lighthouseBeamPivot then
		return
	end
	local world = workspace:FindFirstChild("AbyssalWorld")
	local b1 = if world then world:FindFirstChild("Biome1_PortoDeSolis") else nil
	local beacon = if b1 then b1:FindFirstChild("LighthouseBeacon") else nil
	if not beacon or not beacon:IsA("BasePart") then
		return
	end

	local pivot = Instance.new("Part")
	pivot.Name = "LighthouseSweepRig"
	pivot.Size = Vector3.new(1, 1, 1)
	pivot.Transparency = 1
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CFrame = beacon.CFrame
	pivot.Parent = beacon

	local att0 = Instance.new("Attachment")
	att0.Position = Vector3.new(0, 0, 0)
	att0.Parent = pivot

	local att1 = Instance.new("Attachment")
	att1.Position = Vector3.new(0, 2, -135)
	att1.Parent = pivot

	local beam = Instance.new("Beam")
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Width0 = 2.2
	beam.Width1 = 20
	beam.LightEmission = 0.75
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 244, 200))
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.80),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	beam.Parent = pivot

	lighthouseBeamPivot = pivot
end

local function buildExplorationOverlay(): ()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "BiomeBannerUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(screenGui)

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(390, 58)
	frame.Position = UDim2.new(0.5, -195, 0, 96)
	frame.BackgroundColor3 = Color3.fromRGB(11, 18, 32)
	frame.BackgroundTransparency = 0.12
	frame.Visible = false
	frame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Name = "AccentStroke"
	stroke.Color = Color3.fromRGB(56, 189, 248)
	stroke.Thickness = 1.6
	stroke.Transparency = 0.25
	stroke.Parent = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -20, 0, 28)
	title.Position = UDim2.fromOffset(10, 6)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 16
	title.TextColor3 = Color3.fromRGB(248, 250, 252)
	title.Parent = frame

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -20, 0, 20)
	sub.Position = UDim2.fromOffset(10, 32)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamMedium
	sub.TextSize = 12
	sub.TextColor3 = Color3.fromRGB(148, 163, 184)
	sub.Parent = frame

	-- Botão ergonômico de Corrida (Mobile + PC) ao lado do botão Lançar Sonda
	local sBtn = Instance.new("TextButton")
	sBtn.Name = "SprintButton"
	sBtn.Size = UDim2.fromOffset(88, 44)
	sBtn.Position = UDim2.new(0.5, 118, 1, -71)
	sBtn.BackgroundColor3 = Color3.fromRGB(11, 18, 32)
	sBtn.BackgroundTransparency = 0.14
	sBtn.TextColor3 = Color3.fromRGB(241, 245, 249)
	sBtn.Font = Enum.Font.GothamBold
	sBtn.TextSize = 13
	sBtn.Text = "🏃 Correr"
	sBtn.Parent = screenGui

	local sCorner = Instance.new("UICorner")
	sCorner.CornerRadius = UDim.new(1, 0)
	sCorner.Parent = sBtn

	local sStroke = Instance.new("UIStroke")
	sStroke.Color = Color3.fromRGB(71, 85, 105)
	sStroke.Thickness = 1.5
	sStroke.Parent = sBtn

	sBtn.Activated:Connect(function()
		isSprinting = not isSprinting
		applyCurrentMovementSpeed()
	end)

	sprintBtn = sBtn
	sprintStroke = sStroke
	biomeBannerFrame = frame
	biomeTitleLabel = title
	biomeSubLabel = sub
end

local function showBiomeTransition(zone: ZonesConfig.ZoneDef): ()
	-- Crossfade gradual de 2.5s na música e ambiência ao cruzar o portal do bioma!
	AudioController.SetBiome(zone.Id)

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		TweenService:Create(atmo, TweenInfo.new(2.0, Enum.EasingStyle.Sine), {
			Color = Color3.fromHex(zone.AtmosphereColorHex),
			Decay = Color3.fromHex(zone.AtmosphereDecayHex),
		}):Play()
	end

	local accent = Color3.fromHex(zone.AccentColorHex)
	if ambientEmitter then
		ambientEmitter.Color = ColorSequence.new(accent)
		ambientEmitter.Rate = if zone.Id == "VolcanicCaldera"
				or zone.Id == "AstralSanctuary"
			then 20
			else 12
	end

	if not biomeBannerFrame or not biomeTitleLabel or not biomeSubLabel then
		return
	end
	biomeTitleLabel.Text = `🧭  {zone.Name}`
	biomeTitleLabel.TextColor3 = accent
	biomeSubLabel.Text = zone.Description
	local stroke = biomeBannerFrame:FindFirstChild("AccentStroke")
	if stroke and stroke:IsA("UIStroke") then
		stroke.Color = accent
	end
	biomeBannerFrame.Visible = true
	local expectedName = biomeTitleLabel.Text
	task.delay(3.2, function()
		if biomeTitleLabel and biomeTitleLabel.Text == expectedName and biomeBannerFrame then
			biomeBannerFrame.Visible = false
		end
	end)
end

local function syncGatesAndSecrets(): ()
	local profile = StateController.GetProfile()
	if not profile then
		return
	end

	applyCurrentMovementSpeed()

	local world = workspace:FindFirstChild("AbyssalWorld")
	if not world then
		return
	end

	local gates = world:FindFirstChild("BiomeGates")
	if gates then
		for _, gate in ipairs(gates:GetChildren()) do
			if gate:IsA("BasePart") then
				local zoneId = gate:GetAttribute("ZoneId")
				local unlocked = type(zoneId) == "string"
					and profile.Progression.UnlockedZones[zoneId] == true
				gate.CanCollide = not unlocked
				TweenService:Create(gate, TweenInfo.new(0.6), {
					Transparency = if unlocked then 0.94 else 0.25,
				}):Play()

				local prompt = gate:FindFirstChild("GateUnlockPrompt", true)
				if prompt and prompt:IsA("ProximityPrompt") then
					prompt.Enabled = not unlocked
				end

				local signGui = gate:FindFirstChild("SignGui")
				local title = if signGui then signGui:FindFirstChild("Title") else nil
				if title and title:IsA("TextLabel") then
					title.Visible = not unlocked
				end
			end
		end
	end

	local secrets = world:FindFirstChild("ExplorationSecrets")
	local foundMap = profile.Catalog.DiscoveredSecrets or {}
	if secrets then
		for _, node in ipairs(secrets:GetChildren()) do
			local secretId = string.gsub(node.Name, "^Secret_", "")
			local isFound = foundMap[secretId] == true
			local orb = node:FindFirstChild("ArtifactOrb")
			local plinth = node:FindFirstChild("Plinth")
			if orb and orb:IsA("BasePart") then
				orb.Transparency = if isFound then 0.68 else 0.05
			end
			local prompt = if plinth then plinth:FindFirstChild("SecretPrompt") else nil
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = not isFound
			end
		end
	end
end

function ExplorationVisualController.Init(): ()
	-- Sem dependências síncronas
end

function ExplorationVisualController.Start(): ()
	buildExplorationOverlay()
	ensureAmbientParticleRig()

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.LeftShift then
			isSprinting = true
			applyCurrentMovementSpeed()
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftShift then
			isSprinting = false
			applyCurrentMovementSpeed()
		end
	end)

	localPlayer.CharacterAdded:Connect(function()
		task.wait(0.3)
		applyCurrentMovementSpeed()
	end)

	StateController.OnChanged(function()
		syncGatesAndSecrets()
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local world = workspace:FindFirstChild("AbyssalWorld")

		if lighthouseBeamPivot and lighthouseBeamPivot.Parent then
			local basePos = lighthouseBeamPivot.Position
			lighthouseBeamPivot.CFrame = CFrame.new(basePos) * CFrame.Angles(0, now * 0.45, 0)
		end

		local character = localPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") and ambientRigPart then
			ambientRigPart.CFrame = CFrame.new(root.Position + Vector3.new(0, 8, 0))
		end

		local secrets = if world then world:FindFirstChild("ExplorationSecrets") else nil
		if secrets then
			for idx, node in ipairs(secrets:GetChildren()) do
				local orb = node:FindFirstChild("ArtifactOrb")
				local plinth = node:FindFirstChild("Plinth")
				if orb and orb:IsA("BasePart") and plinth and plinth:IsA("BasePart") then
					local bob = math.sin(now * 2.4 + idx) * 0.35
					orb.CFrame = CFrame.new(plinth.Position + Vector3.new(0, 2.5 + bob, 0))
				end
			end
		end

		-- Prompt do Baú do Barco só aparece quando a CÂMERA está próxima (<= 24 studs) e o jogador NÃO está pilotando!
		local boatsFolder = workspace:FindFirstChild("AbyssalBoats")
		local camera = workspace.CurrentCamera
		if boatsFolder and camera then
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			local isDriving = humanoid ~= nil and humanoid.SeatPart ~= nil
			local camPos = camera.CFrame.Position
			for _, boatModel in ipairs(boatsFolder:GetChildren()) do
				local chest = boatModel:FindFirstChild("BoatCargoChest")
				local prompt = if chest then chest:FindFirstChild("BoatCargoPrompt") else nil
				if chest and chest:IsA("BasePart") and prompt and prompt:IsA("ProximityPrompt") then
					local camDist = (camPos - chest.Position).Magnitude
					prompt.Enabled = (not isDriving) and (camDist <= 24)
				end
			end
		end
	end)

	task.spawn(function()
		task.wait(1.2)
		ensureLighthouseSweepBeam()
		syncGatesAndSecrets()
		applyCurrentMovementSpeed()
		while true do
			task.wait(0.6)
			local character = localPlayer.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				local zone = ZonesConfig.GetZoneAtPosition(root.Position)
				if zone.Id ~= currentBiomeId then
					currentBiomeId = zone.Id
					showBiomeTransition(zone)
				end
			end
		end
	end)
end

return ExplorationVisualController
