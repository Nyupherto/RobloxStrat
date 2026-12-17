--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)

local DataService = require(script.Parent.DataService)
local PolicyComplianceService = require(script.Parent.PolicyComplianceService)

type RelicInstance = Types.RelicInstance

type TradeSession = {
	Id: number,
	PlayerA: Player,
	PlayerB: Player,
	OfferA: { [string]: boolean },
	OfferB: { [string]: boolean },
	ReadyA: boolean,
	ReadyB: boolean,
	CountdownToken: number,
	Active: boolean,
}

local TradeService = {}

local nextSessionId = 1
local activeTrade: { [Player]: TradeSession } = {}
local pendingInvites: { [Player]: { [Player]: number } } = {} -- Target -> { Requester -> expiresAt }

function TradeService.IsInTrade(player: Player): boolean
	return activeTrade[player] ~= nil
end

local function serializeOffers(owner: Player, offerMap: { [string]: boolean }): { any }
	local data = DataService.GetData(owner)
	if not data then
		return {}
	end
	local list: { any } = {}
	for guid in pairs(offerMap) do
		local relic = data.Inventory.Relics[guid]
		if relic then
			table.insert(list, relic)
		end
	end
	return list
end

local function syncSession(session: TradeSession, statusText: string?): ()
	local payloadA = {
		InTrade = session.Active,
		PartnerName = session.PlayerB.DisplayName,
		MyOffers = serializeOffers(session.PlayerA, session.OfferA),
		PartnerOffers = serializeOffers(session.PlayerB, session.OfferB),
		MyReady = session.ReadyA,
		PartnerReady = session.ReadyB,
		Status = statusText or "Em negociação",
	}
	local payloadB = {
		InTrade = session.Active,
		PartnerName = session.PlayerA.DisplayName,
		MyOffers = serializeOffers(session.PlayerB, session.OfferB),
		PartnerOffers = serializeOffers(session.PlayerA, session.OfferA),
		MyReady = session.ReadyB,
		PartnerReady = session.ReadyA,
		Status = statusText or "Em negociação",
	}
	Remotes.Get("TradeUpdate"):FireClient(session.PlayerA, payloadA)
	Remotes.Get("TradeUpdate"):FireClient(session.PlayerB, payloadB)
end

local function closeSession(session: TradeSession, reason: string): ()
	if not session.Active then
		return
	end
	session.Active = false
	session.CountdownToken += 1
	activeTrade[session.PlayerA] = nil
	activeTrade[session.PlayerB] = nil

	Remotes.Get("TradeUpdate"):FireClient(session.PlayerA, { InTrade = false, Status = reason })
	Remotes.Get("TradeUpdate"):FireClient(session.PlayerB, { InTrade = false, Status = reason })
end

local function executeAtomicSwap(session: TradeSession): ()
	if not session.Active then
		return
	end

	local dataA = DataService.GetData(session.PlayerA)
	local dataB = DataService.GetData(session.PlayerB)
	if not dataA or not dataB then
		closeSession(session, "Troca cancelada (dados indisponíveis).")
		return
	end

	local itemsFromA: { RelicInstance } = {}
	local itemsFromB: { RelicInstance } = {}
	local canTradePaid = PolicyComplianceService.CanTradePaidItems(session.PlayerA)
		and PolicyComplianceService.CanTradePaidItems(session.PlayerB)

	-- 1. Valida existência e Compliance de todos os GUIDs antes de mover qualquer item
	for guid in pairs(session.OfferA) do
		local relic = dataA.Inventory.Relics[guid]
		if not relic or (relic.Origin == "Paid" and not canTradePaid) then
			closeSession(session, "Troca cancelada (item inválido ou restrito).")
			return
		end
		table.insert(itemsFromA, relic)
	end

	for guid in pairs(session.OfferB) do
		local relic = dataB.Inventory.Relics[guid]
		if not relic or (relic.Origin == "Paid" and not canTradePaid) then
			closeSession(session, "Troca cancelada (item inválido ou restrito).")
			return
		end
		table.insert(itemsFromB, relic)
	end

	-- 2. Valida capacidade de inventário pós-troca
	local finalCountA = DataService.CountRelics(session.PlayerA) - #itemsFromA + #itemsFromB
	local finalCountB = DataService.CountRelics(session.PlayerB) - #itemsFromB + #itemsFromA
	if finalCountA > dataA.Inventory.MaxRelics or finalCountB > dataB.Inventory.MaxRelics then
		closeSession(session, "Troca cancelada (inventário sem espaço).")
		return
	end

	-- 3. Troca atômica no mesmo tick (zero janela para duplicação)
	for _, relic in ipairs(itemsFromA) do
		DataService.RemoveRelic(session.PlayerA, relic.Guid)
	end
	for _, relic in ipairs(itemsFromB) do
		DataService.RemoveRelic(session.PlayerB, relic.Guid)
	end

	for _, relic in ipairs(itemsFromB) do
		DataService.AddRelic(session.PlayerA, relic)
	end
	for _, relic in ipairs(itemsFromA) do
		DataService.AddRelic(session.PlayerB, relic)
	end

	-- 4. Save imediato nos dois ProfileStores
	local handleA = DataService.GetProfileHandle(session.PlayerA)
	local handleB = DataService.GetProfileHandle(session.PlayerB)
	if handleA and handleA.Save then
		handleA:Save()
	end
	if handleB and handleB.Save then
		handleB:Save()
	end

	Remotes.Get("FeedbackCue"):FireClient(session.PlayerA, { Kind = "Purchase", Intensity = 1.2 })
	Remotes.Get("FeedbackCue"):FireClient(session.PlayerB, { Kind = "Purchase", Intensity = 1.2 })
	closeSession(session, "Troca concluída com sucesso!")
end

local function startCountdownIfReady(session: TradeSession): ()
	if not (session.ReadyA and session.ReadyB) then
		return
	end
	session.CountdownToken += 1
	local myToken = session.CountdownToken

	task.spawn(function()
		for secondsLeft = 3, 1, -1 do
			if not session.Active or session.CountdownToken ~= myToken then
				return
			end
			syncSession(session, `Confirmando troca em {secondsLeft}s...`)
			task.wait(1)
		end
		if
			session.Active
			and session.CountdownToken == myToken
			and session.ReadyA
			and session.ReadyB
		then
			executeAtomicSwap(session)
		end
	end)
end

local function handleTradeAction(player: Player, action: unknown, payload: unknown): ()
	if not RateLimiter.Check(player, "TradeAction", 0.25) then
		return
	end
	if type(action) ~= "string" then
		return
	end

	if action == "Request" and type(payload) == "number" then
		local target = Players:GetPlayerByUserId(payload)
		if not target or target == player or activeTrade[player] or activeTrade[target] then
			return
		end
		if not pendingInvites[target] then
			pendingInvites[target] = {}
		end
		pendingInvites[target][player] = os.time() + 30
		Remotes.Get("TradeUpdate"):FireClient(target, {
			InTrade = false,
			InviteFromUserId = player.UserId,
			InviteFromName = player.DisplayName,
		})
	elseif action == "AcceptInvite" and type(payload) == "number" then
		local requester = Players:GetPlayerByUserId(payload)
		if not requester or activeTrade[player] or activeTrade[requester] then
			return
		end
		local invites = pendingInvites[player]
		if not invites or not invites[requester] or invites[requester] < os.time() then
			return
		end
		invites[requester] = nil

		local session: TradeSession = {
			Id = nextSessionId,
			PlayerA = requester,
			PlayerB = player,
			OfferA = {},
			OfferB = {},
			ReadyA = false,
			ReadyB = false,
			CountdownToken = 0,
			Active = true,
		}
		nextSessionId += 1
		activeTrade[requester] = session
		activeTrade[player] = session
		syncSession(session, "Troca iniciada! Adicione relíquias.")
	elseif action == "ToggleOffer" and type(payload) == "string" then
		local session = activeTrade[player]
		if not session or not session.Active then
			return
		end
		local data = DataService.GetData(player)
		local relic = if data then data.Inventory.Relics[payload] else nil
		if not relic then
			return
		end
		if relic.Origin == "Paid" then
			local allowed = PolicyComplianceService.CanTradePaidItems(session.PlayerA)
				and PolicyComplianceService.CanTradePaidItems(session.PlayerB)
			if not allowed then
				return
			end
		end

		local offerMap = if player == session.PlayerA then session.OfferA else session.OfferB
		offerMap[payload] = if offerMap[payload] then nil else true

		-- Qualquer alteração de oferta cancela Ready/Countdown (anti-scam)
		session.ReadyA = false
		session.ReadyB = false
		session.CountdownToken += 1
		syncSession(session, "Oferta atualizada.")
	elseif action == "ToggleReady" then
		local session = activeTrade[player]
		if not session or not session.Active then
			return
		end
		if player == session.PlayerA then
			session.ReadyA = not session.ReadyA
		else
			session.ReadyB = not session.ReadyB
		end
		if not (session.ReadyA and session.ReadyB) then
			session.CountdownToken += 1
		end
		syncSession(session, "Aguardando confirmação mútua...")
		startCountdownIfReady(session)
	elseif action == "Cancel" then
		local session = activeTrade[player]
		if session then
			closeSession(session, `{player.DisplayName} cancelou a troca.`)
		end
	end
end

function TradeService.Init(): ()
	-- Sem dependências síncronas
end

function TradeService.Start(): ()
	Remotes.Get("TradeAction").OnServerEvent:Connect(handleTradeAction)

	Players.PlayerRemoving:Connect(function(player: Player)
		pendingInvites[player] = nil
		local session = activeTrade[player]
		if session then
			closeSession(session, "Troca cancelada (jogador saiu).")
		end
	end)
end

return TradeService
