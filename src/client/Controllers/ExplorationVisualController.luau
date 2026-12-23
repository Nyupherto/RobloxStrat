--!strict

local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local AudioController = require(script.Parent.AudioController)
local CutsceneController = require(script.Parent.CutsceneController)
local WeatherVisualController = require(script.Parent.WeatherVisualController)
local UITheme = require(script.Parent.Parent.Util.UITheme)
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
	frame.Size = UDim2.fromOffset(390, 62)
	frame.Position = UDim2.new(0.5, -195, 0, 96)
	frame.Visible = false
	frame.ZIndex = 4
	frame.Parent = screenGui
	UITheme.ApplyNauticalPanelTexture(frame, 14)

	local stroke = frame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Name = "AccentStroke"
	end

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -20, 0, 28)
	title.Position = UDim2.fromOffset(10, 6)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 17
	title.TextColor3 = UITheme.Colors.White
	title.ZIndex = 6
	title.Parent = frame
	UITheme.ApplyTextStroke(title, 1.6)

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -20, 0, 20)
	sub.Position = UDim2.fromOffset(10, 34)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.TextSize = 12
	sub.TextColor3 = UITheme.Colors.Muted
	sub.ZIndex = 6
	sub.Parent = frame

	-- Botão ergonômico Náutico Glossy de Corrida (Mobile + PC, longe do botão de Pulo!)
	local isTouch = DeviceController.IsTouchDevice()
	local sBtn = Instance.new("TextButton")
	sBtn.Name = "SprintButton"
	sBtn.Size = if isTouch then UDim2.fromOffset(78, 42) else UDim2.fromOffset(92, 46)
	sBtn.Position = if isTouch then UDim2.new(0.5, 92, 1, -66) else UDim2.new(0.5, 118, 1, -72)
	sBtn.BackgroundColor3 = UITheme.Colors.SurfaceDark
	sBtn.BackgroundTransparency = 0.08
	sBtn.TextColor3 = UITheme.Colors.White
	sBtn.Font = Enum.Font.FredokaOne
	sBtn.TextSize = if isTouch then 12 else 14
	sBtn.Text = "🏃 Correr"
	sBtn.Parent = screenGui
	UITheme.ApplyGlossyFrame(sBtn, 21, UITheme.Colors.BorderBrass, 2.2)
	UITheme.ApplyTextStroke(sBtn, 1.5)
	UITheme.AttachSpring(sBtn, true)

	local sStroke = sBtn:FindFirstChildOfClass("UIStroke") :: UIStroke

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
	-- Crossfade gradual de 2.5s no som ambiente + eco real (Reverb/EQ) + água e clima locais por bioma!
	AudioController.SetBiome(zone.Id)

	local tweenInfo = TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	-- Água muda suavemente APENAS no cliente deste jogador (cada bioma tem seu próprio mar!)
	TweenService:Create(workspace.Terrain, tweenInfo, {
		WaterColor = Color3.fromHex(zone.WaterColorHex),
		WaterTransparency = if zone.Id == "VolcanicCaldera"
			then 0.42
			elseif zone.Id == "AbyssalTrench" or zone.Id == "AstralSanctuary" then 0.48
			else 0.62,
	}):Play()

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		local targetDensity = if zone.Id == "CoralReef"
			then 0.34
			elseif zone.Id == "VolcanicCaldera" then 0.36
			elseif zone.Id == "AbyssalTrench" or zone.Id == "AstralSanctuary" then 0.38
			else 0.25
		TweenService:Create(atmo, tweenInfo, {
			Color = Color3.fromHex(zone.AtmosphereColorHex),
			Decay = Color3.fromHex(zone.AtmosphereDecayHex),
			Density = targetDensity,
		}):Play()
	end

	-- Em clima normal (Clear), cada bioma assume sua iluminação e horário próprios (Havaí vs Caverna Escura vs Eclipse!)
	if WeatherVisualController.IsClearWeather() then
		local isCavernDark = zone.Id == "CoralReef"
			or zone.Id == "AbyssalTrench"
			or zone.Id == "AstralSanctuary"
		TweenService:Create(Lighting, tweenInfo, {
			ClockTime = zone.ClockTime,
			Brightness = if zone.Id == "CoralReef"
				then 1.45
				elseif zone.Id == "VolcanicCaldera" then 2.05
				elseif isCavernDark then 1.15
				else 2.55,
			Ambient = if zone.Id == "CoralReef"
				then Color3.fromRGB(26, 48, 56)
				elseif zone.Id == "VolcanicCaldera" then Color3.fromRGB(84, 46, 32)
				elseif zone.Id == "AbyssalTrench" then Color3.fromRGB(28, 22, 52)
				elseif zone.Id == "AstralSanctuary" then Color3.fromRGB(42, 18, 54)
				else Color3.fromRGB(98, 86, 94),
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
				gate.Transparency = 1 -- Barreira lógica invisível; visual fica nos Portões Físicos 3D!

				-- Sincroniza os Portões Físicos 3D articulados (sem brigar se a Cutscene de 4s estiver rodando!)
				local doorsFolder = gate:FindFirstChild("PhysicalDoors")
				if
					doorsFolder
					and (type(zoneId) ~= "string" or not CutsceneController.IsAnimatingZone(zoneId))
				then
					for _, doorPart in ipairs(doorsFolder:GetChildren()) do
						if doorPart:IsA("BasePart") then
							local attrName = if unlocked then "OpenCF" else "ClosedCF"
							local targetCF = doorPart:GetAttribute(attrName)
							doorPart.CanCollide = not unlocked
							if typeof(targetCF) == "CFrame" then
								doorPart.CFrame = targetCF
							end
						end
					end
				end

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
			local visual = node:FindFirstChild("ArtifactVisual")
			local plinth = node:FindFirstChild("Plinth")
			if visual and visual:IsA("BasePart") then
				local glint = visual:FindFirstChild("SecretGlint")
				if glint and glint:IsA("ParticleEmitter") then
					glint.Enabled = not isFound
				end
				local light = visual:FindFirstChildOfClass("PointLight")
				if light then
					light.Enabled = not isFound
				end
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
	end)

	-- Liga a placa 3D "NEXT UPDATE! Notify Here!" à API nativa ExperienceNotificationService do Roblox!
	task.spawn(function()
		task.wait(1.6)
		local world = workspace:FindFirstChild("AbyssalWorld")
		local board = if world then world:FindFirstChild("UpdateNotifyBoard") else nil
		local prompt = if board then board:FindFirstChild("NotifyUpdatePrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function()
				pcall(function()
					local ok, canPrompt = pcall(function()
						return ExperienceNotificationService:CanPromptOptInAsync()
					end)
					if ok and canPrompt then
						ExperienceNotificationService:PromptOptIn()
					end
				end)
			end)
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
