--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SkillTreeConfig = require(ReplicatedStorage.Shared.Config.SkillTreeConfig)
local AudioController = require(script.Parent.AudioController)
local DeviceController = require(script.Parent.DeviceController)
local StateController = require(script.Parent.StateController)
local UITheme = require(script.Parent.Parent.Util.UITheme)

local localPlayer = Players.LocalPlayer

local DivingController = {}

local BASE_MAX_OXYGEN = 24
local oxygen = BASE_MAX_OXYGEN
local maxOxygen = BASE_MAX_OXYGEN
local isSubmerged = false
local lastBubbleSoundAt = 0

local barContainer: Frame? = nil
local barFill: Frame? = nil
local barLabel: TextLabel? = nil

local function getMaxOxygen(): number
	local prof = StateController.GetProfile()
	local bonuses = if prof
		then SkillTreeConfig.ComputeBonuses(prof.Progression.UnlockedSkills)
		else SkillTreeConfig.ComputeBonuses(nil)
	return BASE_MAX_OXYGEN + bonuses.OxygenBonusSeconds
end

local function buildOxygenUI(): ()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DivingOxygenUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(gui)

	local frame = Instance.new("Frame")
	frame.Name = "OxygenBar"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Size = UDim2.fromOffset(230, 34)
	frame.Position = UDim2.new(0.5, 0, 1, -138)
	frame.BackgroundColor3 = UITheme.Colors.SurfaceDark
	frame.BackgroundTransparency = 0.06
	frame.Visible = false
	frame.Parent = gui
	UITheme.ApplyGlossyFrame(frame, 12, UITheme.Colors.CyanTop, 2.0)
	barContainer = frame

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, -14, 0, 10)
	bg.Position = UDim2.new(0, 7, 1, -15)
	bg.BackgroundColor3 = UITheme.Colors.SurfaceDeep
	bg.Parent = frame
	local bgC = Instance.new("UICorner")
	bgC.CornerRadius = UDim.new(1, 0)
	bgC.Parent = bg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = UITheme.Colors.CyanTop
	fill.Parent = bg
	local fC = Instance.new("UICorner")
	fC.CornerRadius = UDim.new(1, 0)
	fC.Parent = fill
	barFill = fill

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -14, 0, 18)
	lbl.Position = UDim2.fromOffset(7, 2)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 12
	lbl.TextColor3 = UITheme.Colors.White
	lbl.Text = "🫧 Fôlego · 100%"
	lbl.Parent = frame
	UITheme.ApplyTextStroke(lbl, 1.3)
	barLabel = lbl
end

local function isNearBubbleVent(pos: Vector3): boolean
	for _, inst in ipairs(CollectionService:GetTagged("AirBubbleVent")) do
		if inst:IsA("BasePart") and (inst.Position - pos).Magnitude <= 11 then
			return true
		end
	end
	return false
end

function DivingController.Init(): ()
	-- Sem dependências síncronas
end

function DivingController.Start(): ()
	buildOxygenUI()

	StateController.OnChanged(function()
		local newMax = getMaxOxygen()
		if newMax > maxOxygen then
			oxygen += (newMax - maxOxygen)
		end
		maxOxygen = newMax
		oxygen = math.min(oxygen, maxOxygen)
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local character = localPlayer.Character
		local head = if character then character:FindFirstChild("Head") else nil
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if
			not head
			or not head:IsA("BasePart")
			or not root
			or not root:IsA("BasePart")
			or not humanoid
		then
			return
		end

		local inWaterDeep = head.Position.Y < -1.4 and humanoid.SeatPart == nil
		if inWaterDeep ~= isSubmerged then
			isSubmerged = inWaterDeep
			AudioController.SetUnderwater(isSubmerged)
		end

		if isSubmerged then
			if isNearBubbleVent(root.Position) then
				if oxygen < maxOxygen * 0.95 and os.clock() - lastBubbleSoundAt > 1.2 then
					lastBubbleSoundAt = os.clock()
					AudioController.PlaySFX("BubbleBreath")
				end
				oxygen = math.min(maxOxygen, oxygen + dt * maxOxygen * 0.9)
			else
				oxygen = math.max(0, oxygen - dt)
			end

			-- Sem fôlego: empuxo suave leva o jogador de volta à superfície (sem punição injusta!)
			if oxygen <= 0 then
				root.AssemblyLinearVelocity =
					Vector3.new(root.AssemblyLinearVelocity.X, 26, root.AssemblyLinearVelocity.Z)
			end
		else
			oxygen = math.min(maxOxygen, oxygen + dt * (maxOxygen * 0.48))
		end

		if barContainer and barFill and barLabel then
			local pct = math.clamp(oxygen / math.max(1, maxOxygen), 0, 1)
			barContainer.Visible = isSubmerged or pct < 0.99
			barFill.Size = UDim2.fromScale(pct, 1)
			barFill.BackgroundColor3 = if pct > 0.35
				then UITheme.Colors.CyanTop
				elseif pct > 0.16 then UITheme.Colors.GoldTop
				else UITheme.Colors.DangerTop
			barLabel.Text = if pct <= 0.16
				then `🫧 SUBINDO! Fôlego baixo ({math.ceil(oxygen)}s)`
				else `🫧 Fôlego · {math.ceil(oxygen)}s / {math.ceil(maxOxygen)}s`
		end
	end)
end

return DivingController
