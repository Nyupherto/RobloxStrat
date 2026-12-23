--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BoatsConfig = require(ReplicatedStorage.Shared.Config.BoatsConfig)
local RodsConfig = require(ReplicatedStorage.Shared.Config.RodsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local SkillTreeConfig = require(ReplicatedStorage.Shared.Config.SkillTreeConfig)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)

local UITheme = require(script.Parent.Parent.Util.UITheme)
local DeviceController = require(script.Parent.DeviceController)
local StateController = require(script.Parent.StateController)

type NudgeOffer = {
	Id: string,
	Title: string,
	Subtitle: string,
	ButtonText: string,
	TargetSection: string,
	AccentTop: Color3,
	AccentBot: Color3,
}

local NudgeController = {}

local nudgeFrame: Frame? = nil
local nudgeTitle: TextLabel? = nil
local nudgeSub: TextLabel? = nil
local nudgeCtaBtn: TextButton? = nil
local activeOffer: NudgeOffer? = nil
local dismissedIds: { [string]: boolean } = {}
local openSectionCallback: ((section: string) -> ())? = nil

function NudgeController.SetOpenSectionCallback(fn: (section: string) -> ()): ()
	openSectionCallback = fn
end

local function findBestNudge(): NudgeOffer?
	local profile = StateController.GetProfile()
	if not profile then
		return nil
	end

	local coins = profile.Currency.Coins or 0
	local pearls = profile.Currency.Pearls or 0
	local ownedBoats = profile.Inventory.Boats or {}
	local ownedRods = profile.Inventory.Rods or {}
	local unlockedZones = profile.Progression.UnlockedZones or {}
	local unlockedSkills = profile.Progression.UnlockedSkills or { Core = true }

	-- 1. Prioridade máxima: 1º barco ou próximo barco acessível!
	for _, boat in ipairs(BoatsConfig.List) do
		if not ownedBoats[boat.Id] and coins >= boat.PriceCoins then
			local id = `Boat_{boat.Id}`
			if not dismissedIds[id] then
				return {
					Id = id,
					Title = "⛵ NOVO BARCO DISPONÍVEL!",
					Subtitle = `{boat.Name} · {RelicValueCalc.FormatNumber(boat.PriceCoins)}💰`,
					ButtonText = "BARCOS",
					TargetSection = "Boats",
					AccentTop = UITheme.Colors.CyanTop,
					AccentBot = UITheme.Colors.CyanBot,
				}
			end
			break
		end
	end

	-- 2. Próximo Portão de Bioma por Moedas acessível (se já possui algum barco!)
	local hasAnyBoat = next(ownedBoats) ~= nil
	if hasAnyBoat then
		for _, zone in ipairs(ZonesConfig.List) do
			if not unlockedZones[zone.Id] and zone.UnlockCost > 0 and zone.RequiredSecrets == 0 then
				if coins >= zone.UnlockCost then
					local id = `Zone_{zone.Id}`
					if not dismissedIds[id] then
						return {
							Id = id,
							Title = "🔓 NOVO MAR DESBLOQUEÁVEL!",
							Subtitle = `{zone.Name} · {RelicValueCalc.FormatNumber(
								zone.UnlockCost
							)}💰`,
							ButtonText = "EXPLORAR",
							TargetSection = "Explore",
							AccentTop = UITheme.Colors.PinkTop,
							AccentBot = UITheme.Colors.PinkBot,
						}
					end
				end
				break
			end
		end
	end

	-- 3. Próxima Sonda acessível!
	for _, rod in ipairs(RodsConfig.List) do
		if not ownedRods[rod.Id] and rod.RequiredSecrets == 0 and coins >= rod.Cost then
			local id = `Rod_{rod.Id}`
			if not dismissedIds[id] then
				return {
					Id = id,
					Title = "⚓ NOVA SONDA DISPONÍVEL!",
					Subtitle = `{rod.Name} · {RelicValueCalc.FormatNumber(rod.Cost)}💰`,
					ButtonText = "SONDAS",
					TargetSection = "Gear",
					AccentTop = UITheme.Colors.GoldTop,
					AccentBot = UITheme.Colors.GoldBot,
				}
			end
			break
		end
	end

	-- 4. Nó disponível na Árvore Hexagonal com Pérolas!
	if pearls >= 2 then
		for _, node in ipairs(SkillTreeConfig.List) do
			if
				not unlockedSkills[node.Id]
				and (not node.ParentId or unlockedSkills[node.ParentId])
				and pearls >= node.CostPearls
			then
				local id = `Skill_{node.Id}`
				if not dismissedIds[id] then
					return {
						Id = id,
						Title = "🌟 EVOLUÇÃO PRONTA!",
						Subtitle = `{node.Icon} {node.Name} · ⭐{node.CostPearls}`,
						ButtonText = "EVOLUIR",
						TargetSection = "SkillTree",
						AccentTop = UITheme.Colors.PurpleTop,
						AccentBot = UITheme.Colors.PurpleBot,
					}
				end
				break
			end
		end
	end

	return nil
end

local function refreshNudge(): ()
	if not nudgeFrame or not nudgeTitle or not nudgeSub or not nudgeCtaBtn then
		return
	end
	local offer = findBestNudge()
	if not offer then
		activeOffer = nil
		nudgeFrame.Visible = false
		return
	end

	local isNew = activeOffer == nil or activeOffer.Id ~= offer.Id
	activeOffer = offer
	nudgeTitle.Text = offer.Title
	nudgeSub.Text = offer.Subtitle
	local lbl = nudgeCtaBtn:FindFirstChild("Label")
	if lbl and lbl:IsA("TextLabel") then
		lbl.Text = offer.ButtonText
	end

	nudgeFrame.Visible = true
	if isNew then
		nudgeFrame.Position = UDim2.new(0.5, 0, 0, 32)
		TweenService:Create(
			nudgeFrame,
			TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, 0, 0, 50) }
		):Play()
	end
end

local function buildUI(): ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "UpgradeNudgeUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 10
	gui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(gui)

	local frame = Instance.new("Frame")
	frame.Name = "NudgeBanner"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Size = UDim2.fromOffset(322, 54)
	frame.Position = UDim2.new(0.5, 0, 0, 50)
	frame.Visible = false
	frame.Parent = gui
	UITheme.ApplyNauticalPanelTexture(frame, 14)
	nudgeFrame = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -132, 0, 22)
	title.Position = UDim2.fromOffset(12, 6)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 14
	title.TextColor3 = UITheme.Colors.GoldTop
	title.Text = ""
	title.Parent = frame
	UITheme.ApplyTextStroke(title, 1.6)
	nudgeTitle = title

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -132, 0, 20)
	sub.Position = UDim2.fromOffset(12, 28)
	sub.BackgroundTransparency = 1
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.Font = Enum.Font.GothamBold
	sub.TextSize = 12
	sub.TextColor3 = UITheme.Colors.White
	sub.Text = ""
	sub.Parent = frame
	UITheme.ApplyTextStroke(sub, 1.3)
	nudgeSub = sub

	nudgeCtaBtn = UITheme.MakeGlossyButton(
		frame,
		"ABRIR",
		UITheme.Colors.EmeraldTop,
		UITheme.Colors.EmeraldBot,
		UDim2.fromOffset(82, 34),
		UDim2.new(1, -116, 0.5, -17),
		function()
			if activeOffer and openSectionCallback then
				openSectionCallback(activeOffer.TargetSection)
			end
		end,
		12
	)

	UITheme.MakeGlossyButton(
		frame,
		"X",
		UITheme.Colors.DangerTop,
		UITheme.Colors.DangerBot,
		UDim2.fromOffset(28, 28),
		UDim2.new(1, -33, 0.5, -14),
		function()
			if activeOffer then
				dismissedIds[activeOffer.Id] = true
			end
			refreshNudge()
		end,
		13
	)
end

function NudgeController.Init(): ()
	-- Sem dependências síncronas
end

function NudgeController.Start(): ()
	buildUI()
	StateController.OnChanged(refreshNudge)
	refreshNudge()
end

return NudgeController
