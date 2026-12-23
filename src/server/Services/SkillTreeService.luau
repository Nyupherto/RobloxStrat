--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local SkillTreeConfig = require(ReplicatedStorage.Shared.Config.SkillTreeConfig)
local DataService = require(script.Parent.DataService)

local SkillTreeService = {}

local passChecker: ((player: Player, passKey: string) -> boolean)? = nil

function SkillTreeService.SetPassChecker(fn: (player: Player, passKey: string) -> boolean): ()
	passChecker = fn
end

function SkillTreeService.GetBonuses(player: Player): SkillTreeConfig.SkillBonuses
	local data = DataService.GetData(player)
	if not data then
		return SkillTreeConfig.ComputeBonuses(nil)
	end
	return SkillTreeConfig.ComputeBonuses(data.Progression.UnlockedSkills)
end

local function recalculateMaxRelics(player: Player): ()
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local hasInfinite = if passChecker then passChecker(player, "InfiniteStorage") else false
	if hasInfinite then
		data.Inventory.MaxRelics = 500
	else
		local bonuses = SkillTreeService.GetBonuses(player)
		data.Inventory.MaxRelics = 6 + bonuses.BackpackBonus
	end
end

local function onSkillTreeAction(player: Player, action: unknown, nodeId: unknown): ()
	if action ~= "Unlock" or type(nodeId) ~= "string" then
		return
	end
	if not RateLimiter.Check(player, "SkillTreeAction", 0.3) then
		return
	end

	local data = DataService.GetData(player)
	local node = SkillTreeConfig.ById[nodeId]
	if not data or not node then
		return
	end

	if not data.Progression.UnlockedSkills then
		data.Progression.UnlockedSkills = { Core = true }
	end
	if data.Progression.UnlockedSkills[node.Id] then
		return
	end

	if node.ParentId and not data.Progression.UnlockedSkills[node.ParentId] then
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.7 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Status = "Error",
			Message = "🔒 Desbloqueie primeiro o nó anterior conectado na Árvore!",
		})
		return
	end

	if
		node.CostPearls > 0
		and not DataService.SpendCurrency(player, "Pearls", node.CostPearls, "SkillTree", node.Id)
	then
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.8 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Status = "Error",
			Message = `⭐ Pérolas insuficientes! Custo: {node.CostPearls}⭐ (ganhe subindo de nível, pescando raros e achando Segredos!).`,
		})
		return
	end

	data.Progression.UnlockedSkills[node.Id] = true
	recalculateMaxRelics(player)
	DataService.SyncSection(player, "Progression")
	DataService.SyncSection(player, "Inventory")

	Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "CatchRare", Intensity = 1.0 })
	Remotes.Get("SalvageResult"):FireClient(player, {
		Status = "Success",
		Message = `🌟 Evolução Desbloqueada: {node.Icon} {node.Name} ({node.Description})`,
	})
end

function SkillTreeService.Init(): ()
	Remotes.Get("SkillTreeAction").OnServerEvent:Connect(onSkillTreeAction)
end

function SkillTreeService.Start(): ()
	-- Sem loops contínuos necessários
end

return SkillTreeService
