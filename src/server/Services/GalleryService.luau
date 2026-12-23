--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local SkillTreeConfig = require(ReplicatedStorage.Shared.Config.SkillTreeConfig)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)
local DataService = require(script.Parent.DataService)

local GalleryService = {}

-- Mapeamento RaftIndex (1..12) <-> Player
local playerToRaftIndex: { [Player]: number } = {}
local raftIndexToPlayer: { [number]: Player } = {}

local passChecker: ((player: Player, passKey: string) -> boolean)? = nil
local tradeLockChecker: ((player: Player) -> boolean)? = nil

function GalleryService.SetHooks(hooks: {
	HasPass: ((Player, string) -> boolean)?,
	IsInTrade: ((Player) -> boolean)?,
}): ()
	passChecker = hooks.HasPass
	tradeLockChecker = hooks.IsInTrade
end

local function getMaxPedestals(player: Player): number
	local expanded = if passChecker then passChecker(player, "GalleryExpansion") else false
	return if expanded then 12 else 6
end

local function updateRaftSign(raftIndex: number, text: string): ()
	local world = workspace:FindFirstChild("AbyssalWorld")
	local rafts = if world then world:FindFirstChild("GalleryRafts") else nil
	local raft = if rafts then rafts:FindFirstChild(`Raft_{raftIndex}`) else nil
	local deck = if raft then raft:FindFirstChild("Deck") else nil
	local signGui = if deck then deck:FindFirstChild("SignGui") else nil
	local title = if signGui then signGui:FindFirstChild("Title") else nil
	if title and title:IsA("TextLabel") then
		title.Text = text
		title.Visible = text ~= ""
	end
end

local function buildSyncPayloadForPlayer(owner: Player): { [string]: any }?
	local raftIndex = playerToRaftIndex[owner]
	local data = DataService.GetData(owner)
	if not raftIndex or not data then
		return nil
	end

	local slots: { [string]: any } = {}
	for slotId, guid in pairs(data.Gallery.Pedestals) do
		local relic = data.Inventory.Relics[guid]
		if relic then
			slots[slotId] = {
				RelicId = relic.RelicId,
				MutationId = relic.MutationId,
				WeightKg = relic.WeightKg,
				IncomePerSec = RelicValueCalc.GetIncomePerSecond(relic),
			}
		end
	end

	return {
		RaftIndex = raftIndex,
		OwnerUserId = owner.UserId,
		OwnerName = owner.DisplayName,
		Slots = slots,
	}
end

local function broadcastGalleryFor(owner: Player): ()
	local payload = buildSyncPayloadForPlayer(owner)
	if payload then
		Remotes.Get("GallerySync"):FireAllClients(payload)
	end
end

local function allocateRaft(player: Player): ()
	if playerToRaftIndex[player] then
		return
	end
	for i = 1, GameConfig.TARGET_SERVER_SIZE do
		if not raftIndexToPlayer[i] then
			raftIndexToPlayer[i] = player
			playerToRaftIndex[player] = i
			updateRaftSign(i, `Galeria de {player.DisplayName}`)
			break
		end
	end
	broadcastGalleryFor(player)
end

local function releaseRaft(player: Player): ()
	local raftIndex = playerToRaftIndex[player]
	if raftIndex then
		raftIndexToPlayer[raftIndex] = nil
		playerToRaftIndex[player] = nil
		updateRaftSign(raftIndex, "")
		Remotes.Get("GallerySync"):FireAllClients({
			RaftIndex = raftIndex,
			OwnerName = nil,
			Slots = {},
		})
	end
end

local function accumulateIncome(player: Player): ()
	local data = DataService.GetData(player)
	if not data then
		return
	end

	local now = os.time()
	local elapsed =
		math.clamp(now - data.Gallery.LastIncomeTick, 0, GameConfig.OFFLINE_GALLERY_CAP_SECONDS)
	if elapsed <= 0 then
		return
	end

	local totalPerSec = 0
	for _, guid in pairs(data.Gallery.Pedestals) do
		local relic = data.Inventory.Relics[guid]
		if relic then
			totalPerSec += RelicValueCalc.GetIncomePerSecond(relic)
		end
	end

	data.Gallery.LastIncomeTick = now
	if totalPerSec > 0 then
		local bonuses = SkillTreeConfig.ComputeBonuses(data.Progression.UnlockedSkills)
		data.Gallery.UnclaimedIncome += math.floor(
			totalPerSec * elapsed * (1 + bonuses.GalleryIncomeMult)
		)
		DataService.SyncSection(player, "Gallery")
	end
end

local function handleGalleryAction(
	player: Player,
	action: unknown,
	slotId: unknown,
	relicGuid: unknown
): ()
	if not RateLimiter.Check(player, "GalleryAction", 0.2) then
		return
	end
	if type(action) ~= "string" then
		return
	end
	if tradeLockChecker and tradeLockChecker(player) then
		return
	end

	local data = DataService.GetData(player)
	if not data then
		return
	end

	if action == "ClaimIncome" then
		accumulateIncome(player)
		local amount = math.floor(data.Gallery.UnclaimedIncome)
		if amount > 0 then
			data.Gallery.UnclaimedIncome = 0
			DataService.SyncSection(player, "Gallery")
			DataService.AddCurrency(player, "Coins", amount, "GalleryPassive", "Pedestals")
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.0 })
		end
	elseif action == "PlaceRelic" and type(slotId) == "string" and type(relicGuid) == "string" then
		local slotNum = tonumber(slotId)
		if
			not slotNum
			or slotNum < 1
			or slotNum > getMaxPedestals(player)
			or slotNum ~= math.floor(slotNum)
		then
			return
		end
		if not data.Inventory.Relics[relicGuid] then
			return
		end

		-- Remove de outro pedestal se já estiver exibida
		for existingSlot, existingGuid in pairs(data.Gallery.Pedestals) do
			if existingGuid == relicGuid then
				data.Gallery.Pedestals[existingSlot] = nil
			end
		end

		accumulateIncome(player)
		data.Gallery.Pedestals[tostring(slotNum)] = relicGuid
		DataService.SyncSection(player, "Gallery")
		DataService.SetTutorialStep(player, 5)
		broadcastGalleryFor(player)
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "CatchRare", Intensity = 0.8 })
	elseif action == "RemoveRelic" and type(slotId) == "string" then
		if data.Gallery.Pedestals[slotId] then
			accumulateIncome(player)
			data.Gallery.Pedestals[slotId] = nil
			DataService.SyncSection(player, "Gallery")
			broadcastGalleryFor(player)
		end
	end
end

function GalleryService.Init(): ()
	-- Sem dependências síncronas
end

function GalleryService.Start(): ()
	Remotes.Get("GalleryAction").OnServerEvent:Connect(handleGalleryAction)

	Players.PlayerAdded:Connect(function(player: Player)
		-- Envia todas as galerias já ocupadas no servidor para o recém-chegado
		task.delay(1.0, function()
			if player.Parent ~= Players then
				return
			end
			allocateRaft(player)
			for owner in pairs(playerToRaftIndex) do
				local payload = buildSyncPayloadForPlayer(owner)
				if payload then
					Remotes.Get("GallerySync"):FireClient(player, payload)
				end
			end
		end)
	end)

	Players.PlayerRemoving:Connect(releaseRaft)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(allocateRaft, player)
	end

	-- Tick periódico de renda passiva
	task.spawn(function()
		while true do
			task.wait(5)
			for _, player in ipairs(Players:GetPlayers()) do
				accumulateIncome(player)
			end
		end
	end)
end

return GalleryService
