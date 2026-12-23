--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local AudioController = require(script.Parent.AudioController)
local DeviceController = require(script.Parent.DeviceController)
local UITheme = require(script.Parent.Parent.Util.UITheme)

local localPlayer = Players.LocalPlayer

local CutsceneController = {}

local isPlaying = false
local activeZoneCutscene: string? = nil
local skipRequested = false

local topBar: Frame? = nil
local botBar: Frame? = nil
local bannerLabel: TextLabel? = nil
local skipBtn: TextButton? = nil

function CutsceneController.IsAnimatingZone(zoneId: string): boolean
	return isPlaying and activeZoneCutscene == zoneId
end

local function buildCutsceneOverlay(): ()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "GateCutsceneUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 45
	gui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(gui)

	local tBar = Instance.new("Frame")
	tBar.Name = "LetterboxTop"
	tBar.Size = UDim2.new(1, 0, 0, 54)
	tBar.Position = UDim2.new(0, 0, 0, -56)
	tBar.BackgroundColor3 = Color3.fromRGB(10, 8, 6)
	tBar.BorderSizePixel = 0
	tBar.Parent = gui
	topBar = tBar

	local bBar = Instance.new("Frame")
	bBar.Name = "LetterboxBot"
	bBar.Size = UDim2.new(1, 0, 0, 62)
	bBar.Position = UDim2.new(0, 0, 1, 2)
	bBar.BackgroundColor3 = Color3.fromRGB(10, 8, 6)
	bBar.BorderSizePixel = 0
	bBar.Parent = gui
	botBar = bBar

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -40, 1, 0)
	lbl.Position = UDim2.fromOffset(20, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 20
	lbl.TextColor3 = UITheme.Colors.GoldTop
	lbl.Text = ""
	lbl.Parent = bBar
	UITheme.ApplyTextStroke(lbl, 2.0)
	bannerLabel = lbl

	local sBtn = UITheme.MakeGlossyButton(
		gui,
		"Pular [Espaço]",
		UITheme.Colors.SurfaceWoodTop,
		UITheme.Colors.SurfaceWoodBot,
		UDim2.fromOffset(128, 34),
		UDim2.new(1, -144, 0, 14),
		function()
			skipRequested = true
		end,
		12
	)
	sBtn.Visible = false
	skipBtn = sBtn
end

local function setLetterbox(show: boolean, titleText: string?): ()
	if topBar then
		TweenService:Create(topBar, TweenInfo.new(0.32, Enum.EasingStyle.Quad), {
			Position = if show then UDim2.new(0, 0, 0, 0) else UDim2.new(0, 0, 0, -58),
		}):Play()
	end
	if botBar then
		TweenService:Create(botBar, TweenInfo.new(0.32, Enum.EasingStyle.Quad), {
			Position = if show then UDim2.new(0, 0, 1, -62) else UDim2.new(0, 0, 1, 4),
		}):Play()
	end
	if bannerLabel and titleText then
		bannerLabel.Text = titleText
	end
	if skipBtn then
		skipBtn.Visible = show
	end
end

local function spawnGateOpenBurst(centerPos: Vector3, accentColor: Color3, isSteam: boolean): ()
	local anchor = Instance.new("Part")
	anchor.Name = "GateOpenBurstVFX"
	anchor.Size = Vector3.new(18, 4, 4)
	anchor.CFrame = CFrame.new(centerPos)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Parent = workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = if isSteam
		then ColorSequence.new(Color3.fromRGB(248, 240, 232), Color3.fromRGB(251, 146, 60))
		else ColorSequence.new(accentColor, Color3.fromRGB(253, 224, 71))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if isSteam then 3.2 else 1.4),
		NumberSequenceKeypoint.new(1, if isSteam then 7.5 else 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(1.2, 2.2)
	emitter.Speed = NumberRange.new(10, 24)
	emitter.SpreadAngle = Vector2.new(65, 65)
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(55)

	task.delay(2.8, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function animatePhysicalGateDoors(gatePart: BasePart, instant: boolean): ()
	local doorsModel = gatePart:FindFirstChild("PhysicalDoors")
	if not doorsModel then
		return
	end
	local dur = if instant then 0 else 1.85
	for _, child in ipairs(doorsModel:GetChildren()) do
		if child:IsA("BasePart") then
			child.CanCollide = false
			local openCF = child:GetAttribute("OpenCF")
			if typeof(openCF) == "CFrame" then
				if instant then
					child.CFrame = openCF
				else
					TweenService:Create(
						child,
						TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut),
						{ CFrame = openCF }
					):Play()
				end
			end
		end
	end
end

function CutsceneController.PlayGateUnlock(zoneId: string): ()
	if isPlaying then
		return
	end
	local zone = ZonesConfig.ById[zoneId]
	local world = workspace:FindFirstChild("AbyssalWorld")
	local gates = if world then world:FindFirstChild("BiomeGates") else nil
	local gatePart = if gates then gates:FindFirstChild(`Gate_{zoneId}`) else nil
	if not zone or not gatePart or not gatePart:IsA("BasePart") then
		return
	end

	local camera = workspace.CurrentCamera
	if not camera then
		animatePhysicalGateDoors(gatePart, true)
		return
	end

	isPlaying = true
	activeZoneCutscene = zoneId
	skipRequested = false

	local savedType = camera.CameraType
	local gatePos = Vector3.new(0, 14, zone.GateZ or gatePart.Position.Z)
	local accent = Color3.fromHex(zone.AccentColorHex)
	local doorStyle = gatePart:GetAttribute("DoorStyle")

	-- Failsafe absoluto: garante devolução da câmera em até 4.6s mesmo em caso de erro!
	local cleanedUp = false
	local function cleanup(): ()
		if cleanedUp then
			return
		end
		cleanedUp = true
		animatePhysicalGateDoors(gatePart, true)
		setLetterbox(false, nil)
		if workspace.CurrentCamera then
			workspace.CurrentCamera.CameraType = if savedType == Enum.CameraType.Scriptable
				then Enum.CameraType.Custom
				else savedType
		end
		isPlaying = false
		activeZoneCutscene = nil
	end

	task.delay(4.6, cleanup)

	task.spawn(function()
		pcall(function()
			setLetterbox(true, `🔓 NOVA ÁREA DESBLOQUEADA · {zone.Name}`)
			camera.CameraType = Enum.CameraType.Scriptable

			local character = localPlayer.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			local playerPos = if root and root:IsA("BasePart")
				then root.Position
				else gatePos + Vector3.new(0, 4, 46)

			-- Plano 1 (0.0s – 0.9s): Enquadra o jogador / barco em primeiro plano olhando o portão
			local shot1Pos = Vector3.new(
				math.clamp(playerPos.X + 14, -26, 26),
				math.max(playerPos.Y + 8, 12),
				math.max(playerPos.Z + 18, gatePos.Z + 52)
			)
			local shot1CF = CFrame.lookAt(shot1Pos, gatePos + Vector3.new(0, 4, 0))
			TweenService:Create(
				camera,
				TweenInfo.new(0.85, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out),
				{ CFrame = shot1CF }
			):Play()

			local t1 = 0
			while t1 < 0.9 and not skipRequested do
				t1 += RunService.RenderStepped:Wait()
			end
			if skipRequested then
				cleanup()
				return
			end

			-- Plano 2 (0.9s – 2.8s): Câmera desliza p/ o portão físico abrindo + som pesado + partículas + micro-shake!
			AudioController.PlaySFX("GateOpen")
			spawnGateOpenBurst(Vector3.new(0, 8, gatePos.Z), accent, doorStyle == "SinkSteam")
			animatePhysicalGateDoors(gatePart, false)

			local shot2Start = camera.CFrame
			local shot2End = CFrame.lookAt(
				Vector3.new(0, 17, gatePos.Z + 38),
				Vector3.new(0, 12, gatePos.Z - 24)
			)
			local t2 = 0
			local dur2 = 1.9
			while t2 < dur2 and not skipRequested do
				t2 += RunService.RenderStepped:Wait()
				local a = math.clamp(t2 / dur2, 0, 1)
				local ease = a * a * (3 - 2 * a)
				local baseCF = shot2Start:Lerp(shot2End, ease)
				local shakeMag = (1 - a) * 0.42
				local shake = CFrame.new(
					(math.random() - 0.5) * shakeMag,
					(math.random() - 0.5) * shakeMag,
					0
				)
				camera.CFrame = baseCF * shake
			end
			if skipRequested then
				cleanup()
				return
			end

			-- Plano 3 (2.8s – 4.0s): Vislumbre épico do novo bioma além do portão aberto!
			local shot3End = CFrame.lookAt(
				Vector3.new(0, 22, gatePos.Z - 18),
				Vector3.new(0, 10, gatePos.Z - 140)
			)
			TweenService:Create(
				camera,
				TweenInfo.new(1.15, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ CFrame = shot3End }
			):Play()
			local t3 = 0
			while t3 < 1.2 and not skipRequested do
				t3 += RunService.RenderStepped:Wait()
			end
		end)
		cleanup()
	end)
end

function CutsceneController.Init(): ()
	-- Sem dependências síncronas
end

function CutsceneController.Start(): ()
	buildCutsceneOverlay()

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if isPlaying and not gameProcessed and input.KeyCode == Enum.KeyCode.Space then
			skipRequested = true
		end
	end)

	Remotes.Get("GateCutscene").OnClientEvent:Connect(function(zoneId: unknown)
		if type(zoneId) == "string" then
			CutsceneController.PlayGateUnlock(zoneId)
		end
	end)
end

return CutsceneController
