--!strict

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local MutationsConfig = require(ReplicatedStorage.Shared.Config.MutationsConfig)
local RodsConfig = require(ReplicatedStorage.Shared.Config.RodsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local RetentionConfig = require(ReplicatedStorage.Shared.Config.RetentionConfig)
local SkillTreeConfig = require(ReplicatedStorage.Shared.Config.SkillTreeConfig)
local WeightedRandom = require(ReplicatedStorage.Shared.Util.WeightedRandom)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)

local DataService = require(script.Parent.DataService)
local WeatherService = require(script.Parent.WeatherService)
local AreaEventService = require(script.Parent.AreaEventService)
local ExplorationService = require(script.Parent.ExplorationService)
local AnnouncementService = require(script.Parent.AnnouncementService)

type RelicInstance = Types.RelicInstance

type PendingSession = {
	Token: string,
	ZoneId: string,
	RelicDef: RelicsConfig.RelicDef,
	MutationDef: MutationsConfig.MutationDef?,
	WeightKg: number,
	StartedAt: number,
	MinDuration: number,
	RigCleanup: (() -> ())?,
}

local SalvageService = {}

local activeSessions: { [Player]: PendingSession } = {}
local playerCombos: { [Player]: number } = {}
local rng = Random.new()

local RARITY_DIFFICULTY_PROFILES: {
	[string]: {
		BarBonus: number,
		TargetSpeed: number,
		PauseTime: number,
		GainRate: number,
		DrainRate: number,
		TierLabel: string,
	},
} =
	{
		Common = {
			BarBonus = 0.03,
			TargetSpeed = 0.25,
			PauseTime = 0.72,
			GainRate = 0.29,
			DrainRate = 0.11,
			TierLabel = "Fácil",
		},
		Uncommon = {
			BarBonus = -0.01,
			TargetSpeed = 0.34,
			PauseTime = 0.56,
			GainRate = 0.27,
			DrainRate = 0.14,
			TierLabel = "Normal",
		},
		Rare = {
			BarBonus = -0.03,
			TargetSpeed = 0.44,
			PauseTime = 0.42,
			GainRate = 0.25,
			DrainRate = 0.17,
			TierLabel = "Médio",
		},
		Epic = {
			BarBonus = -0.05,
			TargetSpeed = 0.54,
			PauseTime = 0.32,
			GainRate = 0.23,
			DrainRate = 0.20,
			TierLabel = "Difícil",
		},
		Legendary = {
			BarBonus = -0.07,
			TargetSpeed = 0.66,
			PauseTime = 0.22,
			GainRate = 0.21,
			DrainRate = 0.23,
			TierLabel = "Intenso",
		},
		Mythic = {
			BarBonus = -0.09,
			TargetSpeed = 0.78,
			PauseTime = 0.14,
			GainRate = 0.19,
			DrainRate = 0.26,
			TierLabel = "Mítico",
		},
	}

local passChecker: ((player: Player, passKey: string) -> boolean)? = nil
local serverLuckGetter: (() -> number)? = nil
local friendBoostGetter: ((player: Player) -> number)? = nil
local tradeLockChecker: ((player: Player) -> boolean)? = nil

function SalvageService.SetHooks(hooks: {
	HasPass: ((Player, string) -> boolean)?,
	GetServerLuck: (() -> number)?,
	GetFriendBoost: ((Player) -> number)?,
	IsInTrade: ((Player) -> boolean)?,
}): ()
	passChecker = hooks.HasPass
	serverLuckGetter = hooks.GetServerLuck
	friendBoostGetter = hooks.GetFriendBoost
	tradeLockChecker = hooks.IsInTrade
end

local function hasPass(player: Player, key: string): boolean
	if passChecker then
		return passChecker(player, key)
	end
	local data = DataService.GetData(player)
	return data ~= nil and data.Entitlements.GiftedPasses[key] == true
end

local function isInTrade(player: Player): boolean
	return if tradeLockChecker then tradeLockChecker(player) else false
end

local function isInstanceOnBoat(inst: Instance?): boolean
	local cur = inst
	while cur and cur ~= workspace do
		if CollectionService:HasTag(cur, "AbyssalBoat") then
			return true
		end
		cur = cur.Parent
	end
	return false
end

-- Verifica via Voxels reais do Terreno + Raycast se o jogador está em SOLO FIRME ou BARCO e mirando ÁGUA aberta!
local function validateWaterCastTarget(
	player: Player
): (boolean, Vector3?, ZonesConfig.ZoneDef?, string?)
	local data = DataService.GetData(player)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not data or not root or not root:IsA("BasePart") or not humanoid then
		return false, nil, nil, nil
	end

	-- 1. Trava rigorosa de Solo Firme ou Barco (proíbe lançar sonda nadando ou no ar!)
	local onBoat = isInstanceOnBoat(humanoid.SeatPart)
	if not onBoat then
		local state = humanoid:GetState()
		if
			state == Enum.HumanoidStateType.Swimming
			or state == Enum.HumanoidStateType.Freefall
			or state == Enum.HumanoidStateType.Jumping
		then
			return false,
				nil,
				nil,
				"⛵ Você só pode lançar a sonda em solo firme, píer ou sobre um Barco!"
		end

		local floorCheckParams = RaycastParams.new()
		floorCheckParams.FilterDescendantsInstances = { character :: Instance }
		floorCheckParams.FilterType = Enum.RaycastFilterType.Exclude
		floorCheckParams.IgnoreWater = true
		local footHit = workspace:Raycast(root.Position, Vector3.new(0, -6.5, 0), floorCheckParams)
		if footHit and isInstanceOnBoat(footHit.Instance) then
			onBoat = true
		elseif
			humanoid.FloorMaterial == Enum.Material.Air
			or humanoid.FloorMaterial == Enum.Material.Water
			or not footHit
		then
			return false,
				nil,
				nil,
				"⛵ Fique em solo firme ou suba no seu Barco (botão ⛵ Barco) para pescar no mar!"
		end
	end

	-- Jogador não pode estar alto demais (ex: topo do Farol a Y=38) tentando pescar lá de cima
	if root.Position.Y > 18 then
		return false, nil, nil, "🌊 Desça até a margem, píer ou barco para alcançar a água!"
	end

	local playerZone = ZonesConfig.GetZoneAtPosition(root.Position)
	if not data.Progression.UnlockedZones[playerZone.Id] then
		return false,
			nil,
			nil,
			`🔒 Desbloqueie o portão de {playerZone.Name} antes de pescar aqui!`
	end

	local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local dir = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)

	-- Testa alcances à frente do personagem (12 a 22 studs) buscando água aberta
	for _, dist in ipairs({ 15, 20, 11 }) do
		local candidate = Vector3.new(root.Position.X, 0.2, root.Position.Z) + dir * dist
		local targetZone = ZonesConfig.GetZoneAtPosition(candidate)

		if data.Progression.UnlockedZones[targetZone.Id] then
			-- 1. Lê voxels do terreno ao redor do ponto da boia
			local region =
				Region3.new(candidate - Vector3.new(2, 6, 2), candidate + Vector3.new(2, 4, 2))
					:ExpandToGrid(4)
			local materials = workspace.Terrain:ReadVoxels(region, 4)
			local size = materials.Size
			local hasWater = false
			local coveredByGround = false

			for x = 1, size.X do
				for y = 1, size.Y do
					for z = 1, size.Z do
						local mat = materials[x][y][z]
						if mat == Enum.Material.Water then
							hasWater = true
						elseif y >= size.Y and mat ~= Enum.Material.Air then
							coveredByGround = true
						end
					end
				end
			end

			-- 2. Verifica se não há deque/ponte sólida cobrindo exatamente o ponto da boia
			local rayParams = RaycastParams.new()
			rayParams.FilterDescendantsInstances = { character :: Instance }
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.IgnoreWater = true
			local hit = workspace:Raycast(
				candidate + Vector3.new(0, 12, 0),
				Vector3.new(0, -11.6, 0),
				rayParams
			)
			local blockedByPart = hit ~= nil and hit.Instance.CanCollide

			if hasWater and not coveredByGround and not blockedByPart then
				return true, candidate, targetZone, nil
			end
		end
	end

	return false,
		nil,
		nil,
		"🌊 Vire-se para a água aberta na margem ou píer para lançar a sonda!"
end

-- Cria Sonda 3D na mão + Boia luminosa na água + Linha curva (Beam) durante a pesca!
local function spawnPhysicalCastRig(player: Player, rodId: string, bobberPos: Vector3): (() -> ())?
	local character = player.Character
	if not character then
		return nil
	end

	local hand = character:FindFirstChild("RightHand")
		or character:FindFirstChild("Right Arm")
		or character:FindFirstChild("HumanoidRootPart")
	if not hand or not hand:IsA("BasePart") then
		return nil
	end

	local rodDef = RodsConfig.ById[rodId] or RodsConfig.ById.StarterProbe
	local accent = Color3.fromHex(rodDef.ColorHex)

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local rodsFolder = if assets then assets:FindFirstChild("Rods") else nil
	local rodTemplate = if rodsFolder then rodsFolder:FindFirstChild(rodDef.Id) else nil

	local spawnedInstances: { Instance } = {}
	local tipAttachment: Attachment? = nil

	if rodTemplate and rodTemplate:IsA("Model") then
		local rodClone = rodTemplate:Clone()
		rodClone.Name = "ActiveFishingRod"
		local primary = (
			rodClone.PrimaryPart or rodClone:FindFirstChildWhichIsA("BasePart")
		) :: BasePart
		rodClone:PivotTo(
			hand.CFrame * CFrame.new(0, 0.8, -1.1) * CFrame.Angles(math.rad(-48), 0, 0)
		)
		for _, d in ipairs(rodClone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.Massless = true
				if d ~= primary then
					local w = Instance.new("WeldConstraint")
					w.Part0 = primary
					w.Part1 = d
					w.Parent = d
				end
			elseif d:IsA("Attachment") and d.Name == "LineTip" then
				tipAttachment = d
			end
		end
		local handWeld = Instance.new("WeldConstraint")
		handWeld.Part0 = hand
		handWeld.Part1 = primary
		handWeld.Parent = primary
		rodClone.Parent = character
		table.insert(spawnedInstances, rodClone)
	end

	if not tipAttachment then
		local fallbackAtt = Instance.new("Attachment")
		fallbackAtt.Name = "FallbackRodTip"
		fallbackAtt.Position = Vector3.new(0, 0.5, -1.5)
		fallbackAtt.Parent = hand
		tipAttachment = fallbackAtt
		table.insert(spawnedInstances, fallbackAtt)
	end

	-- Boia flutuante aparece suavemente após o voo parabólico (0.55s) para não duplicar durante o arremesso!
	local bobber = Instance.new("Part")
	bobber.Name = `Bobber_{player.UserId}`
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(0.95, 0.95, 0.95)
	bobber.CFrame = CFrame.new(bobberPos)
	bobber.Color = accent
	bobber.Material = Enum.Material.Neon
	bobber.Transparency = 1
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.Parent = workspace
	table.insert(spawnedInstances, bobber)

	local ripple = Instance.new("Part")
	ripple.Name = "WaterRipple"
	ripple.Shape = Enum.PartType.Cylinder
	ripple.Size = Vector3.new(0.15, 3.2, 3.2)
	ripple.CFrame = CFrame.new(bobberPos - Vector3.new(0, 0.12, 0))
		* CFrame.Angles(0, 0, math.rad(90))
	ripple.Color = Color3.fromRGB(186, 230, 253)
	ripple.Material = Enum.Material.Neon
	ripple.Transparency = 1
	ripple.Anchored = true
	ripple.CanCollide = false
	ripple.Parent = bobber

	local bobberAtt = Instance.new("Attachment")
	bobberAtt.Parent = bobber

	local lineBeam = Instance.new("Beam")
	lineBeam.Name = "FishingLineBeam"
	lineBeam.Attachment0 = tipAttachment
	lineBeam.Attachment1 = bobberAtt
	lineBeam.Width0 = 0.12
	lineBeam.Width1 = 0.08
	lineBeam.CurveSize0 = -2.2
	lineBeam.Segments = 16
	lineBeam.FaceCamera = true
	lineBeam.LightEmission = 0.8
	lineBeam.Color = ColorSequence.new(accent, Color3.fromRGB(224, 242, 254))
	lineBeam.Enabled = false
	lineBeam.Parent = bobber

	task.delay(0.56, function()
		if bobber.Parent then
			bobber.Transparency = 0
			ripple.Transparency = 0.45
			lineBeam.Enabled = true
		end
	end)

	return function()
		for _, inst in ipairs(spawnedInstances) do
			if inst.Parent then
				inst:Destroy()
			end
		end
	end
end

local function computeLuckProfile(
	player: Player,
	hotspotMult: number
): (number, number, number, number, string)
	local data = DataService.GetData(player)
	if not data then
		return 1, 0.28, 1, 55, "StarterProbe"
	end

	local rod = RodsConfig.ById[data.Inventory.EquippedRod] or RodsConfig.ById.StarterProbe
	local enchantId = data.Inventory.RodEnchants[rod.Id]
	local enchant = if enchantId then RodsConfig.EnchantsById[enchantId] else nil
	local skillBonuses = SkillTreeConfig.ComputeBonuses(data.Progression.UnlockedSkills)

	local luck = rod.LuckMultiplier
		+ (if enchant then enchant.LuckBonus else 0)
		+ skillBonuses.LuckBonus
	local barSize = rod.BarSize + (if enchant then enchant.BarBonus else 0) + skillBonuses.BarBonus
	local weightMult = 1.0 + (if enchant then enchant.WeightBonus else 0) + skillBonuses.WeightBonus

	-- Bônus Permanente de Exploração (+5% por segredo encontrado!)
	luck *= (1 + ExplorationService.GetPermanentLuckBonus(player))

	-- Bônus do Evento Local de Área (Hotspot na água!)
	luck *= hotspotMult

	local weather = WeatherService.GetCurrentDef()
	luck *= weather.LuckMultiplier
	weightMult *= weather.WeightMultiplier

	if WeatherService.GetCurrentState().SummonedByUserId == player.UserId then
		luck *= 1.25
	end
	if DataService.HasActiveBoost(player, "PersonalLuck2x") then
		luck *= 2.0
	end
	if DataService.HasActiveBoost(player, "WeightBoost") then
		weightMult *= 1.5
	end
	if hasPass(player, "VIP") then
		luck *= 1.10
	end
	if hasPass(player, "AutoReelAssist") then
		barSize = math.min(0.68, barSize * 1.45)
	end
	if hasPass(player, "DeepRadar") then
		weightMult *= 1.35
	end
	if friendBoostGetter then
		luck *= (1 + friendBoostGetter(player))
	end
	if serverLuckGetter then
		luck *= serverLuckGetter()
	end

	return luck, math.clamp(barSize, 0.20, 0.72), weightMult, rod.MaxKg, rod.Id
end

local function clearHeldRelic(player: Player): ()
	local character = player.Character
	if not character then
		return
	end
	local existing = character:FindFirstChild("HeldRelicVisual")
	if existing then
		existing:Destroy()
	end
end

local function applyHeldRelicVisual(player: Player, relic: RelicInstance?): ()
	clearHeldRelic(player)
	if not relic then
		return
	end

	local character = player.Character
	if not character then
		return
	end

	local hand = character:FindFirstChild("RightHand")
		or character:FindFirstChild("Right Arm")
		or character:FindFirstChild("HumanoidRootPart")
	if not hand or not hand:IsA("BasePart") then
		return
	end

	local def = RelicsConfig.ById[relic.RelicId]
	if not def then
		return
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local relicsFolder = if assets then assets:FindFirstChild("Relics") else nil
	local template = if relicsFolder then relicsFolder:FindFirstChild(relic.RelicId) else nil

	local avgWeight = math.max(1, (def.MinKg + def.MaxKg) * 0.5)
	local scaleFactor = math.clamp((relic.WeightKg / avgWeight) ^ 0.42, 0.72, 2.35)

	local rootVisual: Instance
	local primaryPart: BasePart
	if template and template:IsA("Model") then
		local cloned = template:Clone()
		cloned.Name = "HeldRelicVisual"
		cloned:ScaleTo(scaleFactor)
		primaryPart = (cloned.PrimaryPart or cloned:FindFirstChildWhichIsA("BasePart")) :: BasePart
		cloned:PivotTo(hand.CFrame * CFrame.new(0, 0, -1.6 * scaleFactor))
		for _, d in ipairs(cloned:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.Massless = true
				d.Anchored = false
				if d ~= primaryPart then
					local w = Instance.new("WeldConstraint")
					w.Part0 = primaryPart
					w.Part1 = d
					w.Parent = d
				end
			end
		end
		rootVisual = cloned
	else
		local fallback = Instance.new("Part")
		fallback.Name = "HeldRelicVisual"
		fallback.Size = Vector3.new(1.8, 1.8, 1.8) * scaleFactor
		fallback.Shape = Enum.PartType.Ball
		fallback.Color = Color3.fromHex(def.BaseColorHex)
		fallback.CanCollide = false
		fallback.Massless = true
		fallback.Anchored = false
		fallback.CFrame = hand.CFrame * CFrame.new(0, 0, -1.6 * scaleFactor)
		rootVisual = fallback
		primaryPart = fallback
	end

	if relic.MutationId then
		local mut = MutationsConfig.ById[relic.MutationId]
		if mut then
			local mutColor = Color3.fromHex(mut.ColorHex)
			if rootVisual:IsA("BasePart") then
				rootVisual.Color = mutColor
				rootVisual.Material = mut.Material
			else
				for _, d in ipairs(rootVisual:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Color = mutColor
						d.Material = mut.Material
					end
				end
			end
			local light = Instance.new("PointLight")
			light.Color = mutColor
			light.Range = mut.LightRange
			light.Brightness = 2
			light.Parent = primaryPart
		end
	end

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = primaryPart
	weld.Parent = primaryPart
	rootVisual.Parent = character
end

local function handleCast(player: Player): ()
	if not RateLimiter.Check(player, "SalvageCast", 0.6) then
		return
	end
	if isInTrade(player) or activeSessions[player] then
		return
	end

	local data = DataService.GetData(player)
	if not data then
		return
	end

	if DataService.CountRelics(player) >= data.Inventory.MaxRelics then
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 1 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Success = false,
			Reason = "Inventário cheio! Venda relíquias no Mercador ou exiba na Galeria.",
		})
		return
	end

	-- Validação física rigorosa: exige água aberta na frente do personagem em bioma desbloqueado!
	local validWater, bobberPos, zone, errReason = validateWaterCastTarget(player)
	if not validWater or not bobberPos or not zone then
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.8 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Success = false,
			Reason = errReason or "🌊 Aproxime-se da água de uma área desbloqueada!",
		})
		return
	end

	local pool = RelicsConfig.ByZone[zone.Id]
	if not pool or #pool == 0 then
		return
	end

	clearHeldRelic(player)

	local hotspotMult, hotspotMutId, hotspotName =
		AreaEventService.GetHotspotBonusAt(zone.Id, bobberPos)
	local luck, barSize, weightMult, maxKg, rodId = computeLuckProfile(player, hotspotMult)
	local weatherDef = WeatherService.GetCurrentDef()

	local inEvent = hotspotMult > 1.0
	local pickedRelic = WeightedRandom.Pick(pool, function(def: RelicsConfig.RelicDef)
		if def.EventOnly and not inEvent then
			return 0
		end
		if inEvent then
			local eventBoost = if def.EventOnly then 2.2 else 1.0
			if def.Rarity == "Common" then
				return def.Weight * 0.15
			elseif def.Rarity == "Uncommon" then
				return def.Weight * 0.55
			elseif def.Rarity == "Rare" then
				return def.Weight * 3.5 * (1 + (luck - 1) * 0.65) * eventBoost
			elseif def.Rarity == "Epic" then
				return def.Weight * 5.0 * luck * eventBoost
			elseif def.Rarity == "Legendary" then
				return def.Weight * 7.5 * luck * eventBoost
			else
				return def.Weight * 10.0 * luck * eventBoost
			end
		end

		if def.Rarity == "Common" then
			return def.Weight
		elseif def.Rarity == "Uncommon" then
			return def.Weight * (1 + (luck - 1) * 0.35)
		elseif def.Rarity == "Rare" then
			return def.Weight * (1 + (luck - 1) * 0.65)
		else
			return def.Weight * luck
		end
	end, rng)

	if not pickedRelic then
		return
	end

	local skillBonuses = SkillTreeConfig.ComputeBonuses(data.Progression.UnlockedSkills)
	local hotspotMutChance = if hotspotMult > 1 then 0.25 else 0
	local mutationChance = math.min(
		0.90,
		MutationsConfig.BaseMutationChance
			+ weatherDef.MutationChanceBonus
			+ hotspotMutChance
			+ skillBonuses.MutationBonus
			+ ((luck - 1) * 0.04)
	)
	local pickedMutation: MutationsConfig.MutationDef? = nil
	if rng:NextNumber() <= mutationChance then
		local passMutMult = if hasPass(player, "MutationLuck") then 1.5 else 1.0
		pickedMutation = WeightedRandom.Pick(
			MutationsConfig.List,
			function(mut: MutationsConfig.MutationDef)
				local w = mut.Weight
				if mut.WeatherBoostId == weatherDef.Id and mut.WeatherBoostMult then
					w *= mut.WeatherBoostMult
				end
				if hotspotMutId and mut.Id == hotspotMutId then
					w *= 4.0
				end
				if mut.ValueMultiplier >= 2.8 then
					w *= passMutMult
				end
				return w
			end,
			rng
		)
	end

	local giantRoll = if rng:NextNumber()
			< (if hasPass(player, "DeepRadar") then 0.14 else 0.07)
		then 1.85
		else 1.0
	local rawKg = rng:NextNumber(pickedRelic.MinKg, pickedRelic.MaxKg) * weightMult * giantRoll
	local clampedKg = math.floor(math.min(rawKg, maxKg) * 10) / 10

	local cleanupRig = spawnPhysicalCastRig(player, rodId, bobberPos)

	local token = HttpService:GenerateGUID(false)
	activeSessions[player] = {
		Token = token,
		ZoneId = zone.Id,
		RelicDef = pickedRelic,
		MutationDef = pickedMutation,
		WeightKg = clampedKg,
		StartedAt = os.clock(),
		MinDuration = GameConfig.MIN_SALVAGE_DURATION_SECONDS,
		RigCleanup = cleanupRig,
	}

	DataService.SetTutorialStep(player, 2)
	Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Cast", Intensity = 1 })

	local zoneDisplay = if hotspotName then `{zone.Name} · ⚡ {hotspotName}` else zone.Name
	local rodDef = RodsConfig.ById[rodId] or RodsConfig.ById.StarterProbe
	local diffProfile = RARITY_DIFFICULTY_PROFILES[pickedRelic.Rarity]
		or RARITY_DIFFICULTY_PROFILES.Common
	local calibratedBarSize = math.clamp(barSize + diffProfile.BarBonus, 0.18, 0.58)

	Remotes.Get("SalvageCast"):FireClient(player, {
		Token = token,
		ZoneName = zoneDisplay,
		Difficulty = pickedRelic.Difficulty,
		DifficultyProfile = diffProfile,
		BarSize = calibratedBarSize,
		MinDuration = GameConfig.MIN_SALVAGE_DURATION_SECONDS,
		BobberPos = bobberPos,
		RodColorHex = rodDef.ColorHex,
		RadarRarity = if hasPass(player, "DeepRadar") then pickedRelic.Rarity else nil,
		RadarMutation = if hasPass(player, "DeepRadar") and pickedMutation
			then pickedMutation.Name
			else nil,
	})
end

local function handleComplete(player: Player, token: unknown, succeeded: unknown): ()
	if not RateLimiter.Check(player, "SalvageComplete", 0.3) then
		return
	end

	local session = activeSessions[player]
	if not session then
		return
	end
	activeSessions[player] = nil
	if session.RigCleanup then
		session.RigCleanup()
	end

	if type(token) ~= "string" or token ~= session.Token then
		return
	end

	if succeeded ~= true then
		playerCombos[player] = 0
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.8 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Success = false,
			Combo = 0,
			Reason = "A relíquia escapou! Mantenha o indicador na zona verde.",
		})
		return
	end

	local elapsed = os.clock() - session.StartedAt
	if elapsed < (session.MinDuration - 0.25) then
		return
	end

	local newCombo = math.min(25, (playerCombos[player] or 0) + 1)
	playerCombos[player] = newCombo
	local comboXpMult = 1 + math.min(10, newCombo - 1) * 0.05

	local relic: RelicInstance = {
		Guid = HttpService:GenerateGUID(false),
		RelicId = session.RelicDef.Id,
		MutationId = if session.MutationDef then session.MutationDef.Id else nil,
		WeightKg = session.WeightKg,
		CaughtAt = os.time(),
		Origin = "Gameplay",
		Locked = session.RelicDef.Rarity == "Legendary" or session.RelicDef.Rarity == "Mythic",
	}

	if not DataService.AddRelic(player, relic) then
		return
	end

	DataService.SetTutorialStep(player, 3)
	local baseXp = if session.RelicDef.Rarity == "Mythic"
		then 140
		elseif session.RelicDef.Rarity == "Legendary" then 75
		elseif session.RelicDef.Rarity == "Epic" then 42
		else 22
	DataService.AddSeasonXP(player, math.floor(baseXp * comboXpMult))

	-- Economia de Pérolas (⭐) para a Árvore de Evolução Hexagonal!
	local pearlsAwarded = if session.RelicDef.Rarity == "Mythic"
		then 8
		elseif session.RelicDef.Rarity == "Legendary" then 4
		elseif session.RelicDef.Rarity == "Epic" then 2
		elseif session.RelicDef.Rarity == "Rare" or session.MutationDef ~= nil then 1
		else 0
	if pearlsAwarded > 0 then
		DataService.AddCurrency(player, "Pearls", pearlsAwarded, "RareCatch", session.RelicDef.Id)
	end

	local feedbackKind: Types.FeedbackKind = "CatchCommon"
	if session.RelicDef.Rarity == "Mythic" or session.RelicDef.Rarity == "Legendary" then
		feedbackKind = "CatchMythic"
		AnnouncementService.BroadcastMythicCatch(
			player,
			session.RelicDef.Name,
			if session.MutationDef then session.MutationDef.Name else nil,
			relic.WeightKg
		)
	elseif
		session.RelicDef.Rarity == "Epic"
		or session.RelicDef.Rarity == "Rare"
		or session.MutationDef ~= nil
	then
		feedbackKind = "CatchRare"
	end

	Remotes.Get("FeedbackCue"):FireClient(player, { Kind = feedbackKind, Intensity = 1 })
	Remotes.Get("SalvageResult"):FireClient(player, {
		Success = true,
		Relic = relic,
		Name = session.RelicDef.Name,
		Rarity = session.RelicDef.Rarity,
		MutationName = if session.MutationDef then session.MutationDef.Name else nil,
		SellValue = RelicValueCalc.GetSellValue(relic),
		Combo = newCombo,
		PearlsAwarded = pearlsAwarded,
	})
end

local function handleHoldRelic(player: Player, guid: unknown): ()
	if not RateLimiter.Check(player, "HoldRelicRequest", 0.25) then
		return
	end
	if activeSessions[player] then
		return
	end
	local data = DataService.GetData(player)
	if not data then
		return
	end

	if guid == nil or guid == "" then
		data.Inventory.EquippedRelicGuid = nil
		clearHeldRelic(player)
		DataService.SyncSection(player, "Inventory")
		return
	end

	if type(guid) ~= "string" then
		return
	end

	local relic = data.Inventory.Relics[guid]
	if not relic then
		return
	end

	if data.Inventory.EquippedRelicGuid == guid then
		data.Inventory.EquippedRelicGuid = nil
		clearHeldRelic(player)
	else
		data.Inventory.EquippedRelicGuid = guid
		applyHeldRelicVisual(player, relic)
	end
	DataService.SyncSection(player, "Inventory")
end

local function isNearMerchant(player: Player): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end
	local world = workspace:FindFirstChild("AbyssalWorld")
	local merchant = if world then world:FindFirstChild("MerchantStand") else nil
	if merchant and merchant:IsA("BasePart") then
		return (root.Position - merchant.Position).Magnitude <= 30
	end
	return (root.Position - Vector3.new(-25, 5, 10)).Magnitude <= 32
end

local function handleShopAction(
	player: Player,
	action: unknown,
	payload: unknown,
	fromMerchantNpc: boolean?
): ()
	if not RateLimiter.Check(player, "ShopAction", 0.2) then
		return
	end
	if type(action) ~= "string" or isInTrade(player) then
		return
	end

	local data = DataService.GetData(player)
	if not data then
		return
	end

	local skillBonuses = SkillTreeConfig.ComputeBonuses(data.Progression.UnlockedSkills)
	local vipMult = (if hasPass(player, "VIP") then 1.2 else 1.0) * (1 + skillBonuses.SellValueMult)

	if action == "SellOne" and type(payload) == "string" then
		if
			not fromMerchantNpc
			and not isNearMerchant(player)
			and not hasPass(player, "RemoteSell")
		then
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "RequireRemoteSell",
				PassKey = "RemoteSell",
				Message = "⛵ Volte ao Mercador do Porto p/ vender grátis ou desbloqueie o Mercador Portátil!",
			})
			return
		end
		local relic = data.Inventory.Relics[payload]
		if not relic or relic.Locked then
			return
		end
		local sellValue = math.floor(RelicValueCalc.GetSellValue(relic) * vipMult)
		if DataService.RemoveRelic(player, payload) then
			DataService.AddCurrency(player, "Coins", sellValue, "SellRelic", relic.RelicId)
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 0.8 })
		end
	elseif action == "SellAllUnlocked" then
		if
			not fromMerchantNpc
			and not isNearMerchant(player)
			and not hasPass(player, "RemoteSell")
		then
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "RequireRemoteSell",
				PassKey = "RemoteSell",
				Message = "⛵ Mochila cheia em alto-mar? Desbloqueie o Mercador Portátil ou volte ao Porto grátis!",
			})
			return
		end
		local inPedestal: { [string]: boolean } = {}
		for _, placedGuid in pairs(data.Gallery.Pedestals) do
			inPedestal[placedGuid] = true
		end

		local toSell: { string } = {}
		local totalCoins = 0
		for guid, relic in pairs(data.Inventory.Relics) do
			if not relic.Locked and not inPedestal[guid] then
				table.insert(toSell, guid)
				totalCoins += math.floor(RelicValueCalc.GetSellValue(relic) * vipMult)
			end
		end

		if #toSell > 0 and totalCoins > 0 then
			for _, guid in ipairs(toSell) do
				data.Inventory.Relics[guid] = nil
				if data.Inventory.EquippedRelicGuid == guid then
					data.Inventory.EquippedRelicGuid = nil
					clearHeldRelic(player)
				end
			end
			DataService.SyncSection(player, "Inventory")
			DataService.AddCurrency(player, "Coins", totalCoins, "SellAllRelics", "Batch")
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.0 })
		end
	elseif action == "ToggleLock" and type(payload) == "string" then
		local relic = data.Inventory.Relics[payload]
		if relic then
			relic.Locked = not relic.Locked
			DataService.SyncSection(player, "Inventory")
		end
	elseif action == "BuyRod" and type(payload) == "string" then
		local rod = RodsConfig.ById[payload]
		if not rod or data.Inventory.Rods[rod.Id] then
			return
		end
		if rod.RequiredSecrets > 0 and DataService.CountSecrets(player) < rod.RequiredSecrets then
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.9 })
			Remotes.Get("SalvageResult"):FireClient(player, {
				Success = false,
				Reason = `🧭 {rod.Name} exige {rod.RequiredSecrets} Segredos descobertos!`,
			})
			return
		end
		if DataService.SpendCurrency(player, "Coins", rod.Cost, "BuyRod", rod.Id) then
			data.Inventory.Rods[rod.Id] = true
			data.Inventory.EquippedRod = rod.Id
			DataService.SyncSection(player, "Inventory")
			DataService.SetTutorialStep(player, 4)
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.2 })
		end
	elseif action == "EquipRod" and type(payload) == "string" then
		if data.Inventory.Rods[payload] then
			data.Inventory.EquippedRod = payload
			DataService.SyncSection(player, "Inventory")
		end
	elseif action == "UnlockZone" and type(payload) == "string" then
		ExplorationService.TryUnlockZone(player, payload)
	elseif action == "TeleportZone" and type(payload) == "string" then
		local zone = ZonesConfig.ById[payload]
		if not zone or not data.Progression.UnlockedZones[zone.Id] then
			return
		end
		if zone.Id ~= "Shallows" and not hasPass(player, "FastBoatTeleport") then
			Remotes.Get("SalvageResult"):FireClient(player, {
				Success = false,
				Reason = "⛵ Teleporte rápido exige o passe Teleporte & Barco 2x (ou caminhe pelos portões abertos!).",
			})
			return
		end
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			root.CFrame = CFrame.new(zone.TeleportPos)
		end
	elseif action == "EnchantRod" then
		-- Validação física rigorosa: jogador precisa estar perto da Bigorna Arcana no Cais!
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local world = workspace:FindFirstChild("AbyssalWorld")
		local anvil = if world then world:FindFirstChild("EnchantAnvil") else nil
		if
			not root
			or not root:IsA("BasePart")
			or not anvil
			or not anvil:IsA("BasePart")
			or (root.Position - anvil.Position).Magnitude > 16
		then
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.8 })
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = "✨ Aproxime-se da Bigorna Arcana no Cais do Porto para encantar sua sonda!",
			})
			return
		end

		local rodId = data.Inventory.EquippedRod
		if
			DataService.SpendCurrency(
				player,
				"Coins",
				RodsConfig.EnchantRollCost,
				"EnchantRod",
				rodId
			)
		then
			local picked = WeightedRandom.Pick(
				RodsConfig.Enchants,
				function(e: RodsConfig.EnchantDef)
					return e.Weight
				end,
				rng
			)
			if picked then
				data.Inventory.RodEnchants[rodId] = picked.Id
				DataService.SyncSection(player, "Inventory")
				Remotes.Get("FeedbackCue")
					:FireClient(player, { Kind = "CatchRare", Intensity = 1.0 })
				Remotes.Get("SalvageResult"):FireClient(player, {
					Status = "Success",
					Message = `✨ Sonda encantada com: {picked.Name} ({picked.Description})!`,
				})
			end
		else
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.8 })
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = `Moedas insuficientes! Encantar custa {RodsConfig.EnchantRollCost}💰.`,
			})
		end
	elseif action == "BuyTotem" and type(payload) == "string" then
		for _, totem in ipairs(RetentionConfig.TotemSinks) do
			if totem.Id == payload then
				if
					DataService.SpendCurrency(
						player,
						"Coins",
						totem.CostCoins,
						"BuyTotem",
						totem.Id
					)
				then
					DataService.GrantBoost(player, totem.BoostId, totem.DurationSeconds)
					Remotes.Get("FeedbackCue")
						:FireClient(player, { Kind = "Purchase", Intensity = 1.0 })
				end
				break
			end
		end
	end
end

function SalvageService.Init(): ()
	-- Sem dependências síncronas
end

function SalvageService.Start(): ()
	Remotes.Get("SalvageCast").OnServerEvent:Connect(function(player: Player)
		handleCast(player)
	end)
	Remotes.Get("SalvageComplete").OnServerEvent:Connect(handleComplete)
	Remotes.Get("HoldRelicRequest").OnServerEvent:Connect(handleHoldRelic)
	Remotes.Get("ShopAction").OnServerEvent:Connect(handleShopAction)

	local world = workspace:FindFirstChild("AbyssalWorld")
	local stand = if world then world:FindFirstChild("MerchantStand") else nil
	local sellPrompt = if stand then stand:FindFirstChild("QuickSellPrompt") else nil
	if sellPrompt and sellPrompt:IsA("ProximityPrompt") then
		sellPrompt.Triggered:Connect(function(player: Player)
			handleShopAction(player, "SellAllUnlocked", nil, true)
		end)
	end

	local anvil = if world then world:FindFirstChild("EnchantAnvil") else nil
	local encPrompt = if anvil then anvil:FindFirstChild("QuickEnchantPrompt") else nil
	if encPrompt and encPrompt:IsA("ProximityPrompt") then
		encPrompt.Triggered:Connect(function(player: Player)
			handleShopAction(player, "EnchantRod", nil)
		end)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		local session = activeSessions[player]
		if session and session.RigCleanup then
			session.RigCleanup()
		end
		activeSessions[player] = nil
		playerCombos[player] = nil
	end)
end

return SalvageService
