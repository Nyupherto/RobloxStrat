--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local ViewportPreview = require(script.Parent.Parent.Util.ViewportPreview)
local UITheme = require(script.Parent.Parent.Util.UITheme)
local DeviceController = require(script.Parent.DeviceController)
local StateController = require(script.Parent.StateController)

local localPlayer = Players.LocalPlayer

local TradeController = {}

local tradeFrame: Frame? = nil
local statusLabel: TextLabel? = nil
local contentScroll: ScrollingFrame? = nil
local lastTradeState: any = { InTrade = false, Status = "Selecione um jogador para trocar." }

local function clearContent(): ()
	if not contentScroll then
		return
	end
	for _, child in ipairs(contentScroll:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function makeButton(
	parent: Instance,
	text: string,
	topColor: Color3,
	botColor: Color3,
	size: UDim2,
	pos: UDim2,
	fn: () -> ()
): TextButton
	return UITheme.MakeGlossyButton(parent, text, topColor, botColor, size, pos, fn, 12)
end

local function renderTradeUI(): ()
	if not contentScroll or not statusLabel then
		return
	end
	clearContent()
	statusLabel.Text = lastTradeState.Status or "🤝 Central de Trocas"

	if lastTradeState.InviteFromUserId then
		local inv = Instance.new("Frame")
		inv.Size = UDim2.new(1, -8, 0, 54)
		inv.BackgroundColor3 = UITheme.Colors.CardWarm
		inv.ZIndex = 4
		inv.Parent = contentScroll
		UITheme.ApplyGlossyFrame(inv, 10, UITheme.Colors.GoldTop, 2.0)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -110, 1, 0)
		lbl.Position = UDim2.fromOffset(10, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextSize = 14
		lbl.TextColor3 = UITheme.Colors.White
		lbl.Text = `Convite de {lastTradeState.InviteFromName}!`
		lbl.ZIndex = 5
		lbl.Parent = inv
		UITheme.ApplyTextStroke(lbl, 1.5)

		local invUserId = lastTradeState.InviteFromUserId
		makeButton(
			inv,
			"Aceitar",
			UITheme.Colors.EmeraldTop,
			UITheme.Colors.EmeraldBot,
			UDim2.fromOffset(92, 36),
			UDim2.new(1, -100, 0.5, -18),
			function()
				Remotes.Get("TradeAction"):FireServer("AcceptInvite", invUserId)
			end
		)
	end

	if not lastTradeState.InTrade then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= localPlayer then
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -8, 0, 46)
				row.BackgroundColor3 = UITheme.Colors.CardDark
				row.ZIndex = 4
				row.Parent = contentScroll
				UITheme.ApplyGlossyFrame(row, 10, UITheme.Colors.BorderSubtle, 1.8)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -115, 1, 0)
				lbl.Position = UDim2.fromOffset(10, 0)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Font = Enum.Font.FredokaOne
				lbl.TextSize = 14
				lbl.TextColor3 = UITheme.Colors.White
				lbl.Text = other.DisplayName
				lbl.ZIndex = 5
				lbl.Parent = row
				UITheme.ApplyTextStroke(lbl, 1.4)

				makeButton(
					row,
					"Convidar",
					UITheme.Colors.CyanTop,
					UITheme.Colors.CyanBot,
					UDim2.fromOffset(96, 32),
					UDim2.new(1, -104, 0.5, -16),
					function()
						Remotes.Get("TradeAction"):FireServer("Request", other.UserId)
					end
				)
			end
		end
		return
	end

	-- Em troca ativa: botões Confirmar / Cancelar + suas relíquias
	local controls = Instance.new("Frame")
	controls.Size = UDim2.new(1, -8, 0, 46)
	controls.BackgroundTransparency = 1
	controls.ZIndex = 4
	controls.Parent = contentScroll

	makeButton(
		controls,
		if lastTradeState.MyReady then "✓ Pronto (Desmarcar)" else "Confirmar Oferta",
		if lastTradeState.MyReady then UITheme.Colors.EmeraldTop else UITheme.Colors.CyanTop,
		if lastTradeState.MyReady then UITheme.Colors.EmeraldBot else UITheme.Colors.CyanBot,
		UDim2.new(0.55, -6, 0, 38),
		UDim2.fromOffset(0, 4),
		function()
			Remotes.Get("TradeAction"):FireServer("ToggleReady")
		end
	)
	makeButton(
		controls,
		"Cancelar Troca",
		UITheme.Colors.DangerTop,
		UITheme.Colors.DangerBot,
		UDim2.new(0.45, -6, 0, 38),
		UDim2.new(0.55, 6, 0, 4),
		function()
			Remotes.Get("TradeAction"):FireServer("Cancel")
		end
	)

	local profile = StateController.GetProfile()
	if not profile then
		return
	end

	local offeredSet: { [string]: boolean } = {}
	for _, r in ipairs(lastTradeState.MyOffers or {}) do
		offeredSet[r.Guid] = true
	end

	for guid, relic in pairs(profile.Inventory.Relics) do
		local def = RelicsConfig.ById[relic.RelicId]
		if def then
			local rarityHex = RelicsConfig.RarityColors[def.Rarity] or "#94A3B8"
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 56)
			row.BackgroundColor3 = if offeredSet[guid]
				then UITheme.Colors.CardWarm
				else UITheme.Colors.CardDark
			row.ZIndex = 4
			row.Parent = contentScroll
			UITheme.ApplyGlossyFrame(
				row,
				10,
				if offeredSet[guid] then UITheme.Colors.GoldTop else UITheme.Colors.BorderSubtle,
				1.8
			)

			ViewportPreview.CreateRelicIcon(
				row,
				relic.RelicId,
				relic.MutationId,
				false,
				UDim2.fromOffset(42, 42),
				UDim2.fromOffset(7, 7),
				rarityHex
			)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -162, 1, 0)
			lbl.Position = UDim2.fromOffset(56, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextSize = 13
			lbl.TextColor3 = Color3.fromHex(rarityHex)
			lbl.Text = `{def.Name} ({string.format("%.1fkg", relic.WeightKg)})`
			lbl.ZIndex = 5
			lbl.Parent = row
			UITheme.ApplyTextStroke(lbl, 1.4)

			makeButton(
				row,
				if offeredSet[guid] then "Remover" else "Oferecer",
				if offeredSet[guid] then UITheme.Colors.GoldTop else UITheme.Colors.EmeraldTop,
				if offeredSet[guid] then UITheme.Colors.GoldBot else UITheme.Colors.EmeraldBot,
				UDim2.fromOffset(90, 32),
				UDim2.new(1, -98, 0.5, -16),
				function()
					Remotes.Get("TradeAction"):FireServer("ToggleOffer", guid)
				end
			)
		end
	end
end

function TradeController.Toggle(): ()
	if not tradeFrame then
		return
	end
	tradeFrame.Visible = not tradeFrame.Visible
	if tradeFrame.Visible then
		renderTradeUI()
	end
end

function TradeController.Init(): ()
	-- Sem dependências síncronas
end

function TradeController.Start(): ()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "TradeUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(screenGui)

	local frame = Instance.new("Frame")
	frame.Visible = false
	frame.ZIndex = 2
	frame.Parent = screenGui
	UITheme.ApplyResponsiveModal(frame, 440, 360)
	UITheme.ApplyNauticalPanelTexture(frame, 18)
	tradeFrame = frame

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -54, 0, 38)
	lbl.Position = UDim2.fromOffset(16, 6)
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 16
	lbl.TextColor3 = UITheme.Colors.GoldTop
	lbl.Text = "🤝 Central de Trocas"
	lbl.ZIndex = 4
	lbl.Parent = frame
	UITheme.ApplyTextStroke(lbl, 1.8)
	statusLabel = lbl

	makeButton(
		frame,
		"X",
		UITheme.Colors.DangerTop,
		UITheme.Colors.DangerBot,
		UDim2.fromOffset(32, 32),
		UDim2.new(1, -40, 0, 8),
		function()
			frame.Visible = false
		end
	)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -20, 1, -54)
	scroll.Position = UDim2.fromOffset(10, 48)
	scroll.BackgroundTransparency = 1
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = UITheme.Colors.BorderBrass
	scroll.ZIndex = 4
	scroll.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.Parent = scroll
	contentScroll = scroll

	Remotes.Get("TradeUpdate").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" then
			return
		end
		lastTradeState = state
		if state.InTrade or state.InviteFromUserId then
			frame.Visible = true
		end
		if frame.Visible then
			renderTradeUI()
		end
	end)
end

return TradeController
