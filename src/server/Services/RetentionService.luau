--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local RetentionConfig = require(ReplicatedStorage.Shared.Config.RetentionConfig)

local DataService = require(script.Parent.DataService)
local TelemetryService = require(script.Parent.TelemetryService)

local RetentionService = {}

local joinTimestamp: { [Player]: number } = {}
local claimedSessionChests: { [Player]: { [string]: boolean } } = {}
local friendBoostCache: { [Player]: number } = {}

local passChecker: ((player: Player, passKey: string) -> boolean)? = nil

function RetentionService.SetPassChecker(fn: (Player, string) -> boolean): ()
	passChecker = fn
end

local function recomputeAllFriendBoosts(): ()
	local allPlayers = Players:GetPlayers()
	for _, player in ipairs(allPlayers) do
		task.spawn(function()
			local friendsOnServer = 0
			for _, other in ipairs(allPlayers) do
				if other ~= player then
					local ok, isFriend = pcall(function()
						return player:IsFriendsWith(other.UserId)
					end)
					if ok and isFriend then
						friendsOnServer += 1
					end
				end
			end
			friendBoostCache[player] = math.min(
				GameConfig.FRIEND_BOOST_MAX,
				friendsOnServer * GameConfig.FRIEND_BOOST_PER_FRIEND
			)
		end)
	end
end

function RetentionService.GetFriendBoost(player: Player): number
	return friendBoostCache[player] or 0
end

local function handleRetentionAction(player: Player, action: unknown, payload: unknown): ()
	if not RateLimiter.Check(player, "RetentionAction", 0.3) then
		return
	end
	if type(action) ~= "string" then
		return
	end

	local data = DataService.GetData(player)
	if not data then
		return
	end

	local today = math.floor(os.time() / 86400)

	if action == "ClaimDaily" then
		if data.Retention.LastDailyClaimDay == today then
			return
		end
		if data.Retention.LastDailyClaimDay == today - 1 then
			data.Retention.LoginStreak = (data.Retention.LoginStreak % 7) + 1
		else
			data.Retention.LoginStreak = 1
		end
		data.Retention.LastDailyClaimDay = today
		data.Retention.LastLoginDay = today

		local reward = RetentionConfig.DailyStreakCoins[data.Retention.LoginStreak] or 150
		DataService.SyncSection(player, "Retention")
		DataService.AddCurrency(
			player,
			"Coins",
			reward,
			"DailyStreak",
			`Day_{data.Retention.LoginStreak}`
		)
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.1 })
	elseif action == "ClaimSessionChest" and type(payload) == "string" then
		local joinedAt = joinTimestamp[player]
		if not joinedAt then
			return
		end
		local claimed = claimedSessionChests[player]
		if not claimed then
			claimed = {}
			claimedSessionChests[player] = claimed
		end
		if claimed[payload] then
			return
		end

		local elapsed = os.time() - joinedAt
		for _, chest in ipairs(RetentionConfig.SessionChests) do
			if chest.Id == payload and elapsed >= chest.RequiredSeconds then
				claimed[payload] = true
				DataService.AddCurrency(
					player,
					"Coins",
					chest.RewardCoins,
					"SessionChest",
					chest.Id
				)
				if chest.BoostId and chest.BoostSeconds then
					DataService.GrantBoost(player, chest.BoostId, chest.BoostSeconds)
				end
				Remotes.Get("FeedbackCue")
					:FireClient(player, { Kind = "Purchase", Intensity = 1.0 })
				break
			end
		end
	elseif action == "ClaimGroupChest" then
		if data.Retention.LastGroupClaimDay == today then
			return
		end
		local inGroup = false
		if GameConfig.GROUP_ID > 0 then
			local ok, result = pcall(function()
				return player:IsInGroup(GameConfig.GROUP_ID)
			end)
			inGroup = ok and result == true
		elseif RunService:IsStudio() then
			inGroup = true
		end
		if not inGroup then
			return
		end
		data.Retention.LastGroupClaimDay = today
		DataService.SyncSection(player, "Retention")
		DataService.AddCurrency(
			player,
			"Coins",
			RetentionConfig.GroupChestCoins,
			"GroupChest",
			"DailyGroup"
		)
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.0 })
	elseif action == "ClaimVipDaily" then
		if data.Retention.LastVipClaimDay == today then
			return
		end
		local isVip = if passChecker then passChecker(player, "VIP") else false
		if not isVip then
			return
		end
		data.Retention.LastVipClaimDay = today
		DataService.SyncSection(player, "Retention")
		DataService.AddCurrency(
			player,
			"Coins",
			RetentionConfig.VipDailyCoins,
			"VipChest",
			"DailyVip"
		)
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.1 })
	elseif action == "RedeemCode" and type(payload) == "string" then
		if #payload > 32 then
			return
		end
		local normalized = string.upper((string.gsub(payload, "%s+", "")))
		local codeDef = RetentionConfig.Codes[normalized]
		if not codeDef or not codeDef.Active or data.Retention.RedeemedCodes[normalized] then
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.8 })
			return
		end

		data.Retention.RedeemedCodes[normalized] = true
		if not data.Retention.AttributedSource then
			data.Retention.AttributedSource = codeDef.AttributionTag
		end
		DataService.SyncSection(player, "Retention")
		DataService.AddCurrency(player, "Coins", codeDef.RewardCoins, "PromoCode", normalized)
		if codeDef.BoostId and codeDef.BoostSeconds then
			DataService.GrantBoost(player, codeDef.BoostId, codeDef.BoostSeconds)
		end
		TelemetryService.LogCustom(player, "CodeRedeemed", 1, {
			Code = normalized,
			Source = codeDef.AttributionTag,
		})
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "CatchRare", Intensity = 1.1 })
	elseif action == "ClaimSeasonTier" and type(payload) == "table" then
		local tierNum = (payload :: any).Tier
		local isPremium = (payload :: any).IsPremium == true
		if type(tierNum) ~= "number" or tierNum < 1 or tierNum > #RetentionConfig.SeasonTiers then
			return
		end

		local tierDef = RetentionConfig.SeasonTiers[tierNum]
		if data.Retention.SeasonXP < tierDef.RequiredXP then
			return
		end

		local tierKey = tostring(tierNum)
		if isPremium then
			local seasonKey = tostring(data.Retention.SeasonId)
			if
				not data.Retention.PremiumSeasons[seasonKey]
				or data.Retention.ClaimedPremiumTiers[tierKey]
			then
				return
			end
			data.Retention.ClaimedPremiumTiers[tierKey] = true
			DataService.SyncSection(player, "Retention")
			DataService.AddCurrency(
				player,
				"Coins",
				tierDef.PremiumCoins,
				"SeasonPassPremium",
				`Tier_{tierNum}`
			)
		else
			if data.Retention.ClaimedFreeTiers[tierKey] then
				return
			end
			data.Retention.ClaimedFreeTiers[tierKey] = true
			DataService.SyncSection(player, "Retention")
			DataService.AddCurrency(
				player,
				"Coins",
				tierDef.FreeCoins,
				"SeasonPassFree",
				`Tier_{tierNum}`
			)
		end
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.1 })
	end
end

function RetentionService.Init(): ()
	-- Sem dependências síncronas
end

function RetentionService.Start(): ()
	Remotes.Get("RetentionAction").OnServerEvent:Connect(handleRetentionAction)

	Players.PlayerAdded:Connect(function(player: Player)
		joinTimestamp[player] = os.time()
		claimedSessionChests[player] = {}
		recomputeAllFriendBoosts()
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		joinTimestamp[player] = nil
		claimedSessionChests[player] = nil
		friendBoostCache[player] = nil
		recomputeAllFriendBoosts()
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		joinTimestamp[player] = os.time()
		claimedSessionChests[player] = {}
	end
	recomputeAllFriendBoosts()
end

return RetentionService
