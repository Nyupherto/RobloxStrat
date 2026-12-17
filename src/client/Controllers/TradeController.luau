--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local ViewportPreview = require(script.Parent.Parent.Util.ViewportPreview)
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
	color: Color3,
	size: UDim2,
	pos: UDim2,
	fn: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.Text = text
	btn.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = btn
	btn.Activated:Connect(fn)
	return btn
end

local function renderTradeUI(): ()
	if not contentScroll or not statusLabel then
		return
	end
	clearContent()
	statusLabel.Text = lastTradeState.Status or "Central de Trocas"

	if lastTradeState.InviteFromUserId then
		local inv = Instance.new("Frame")
		inv.Size = UDim2.new(1, -8, 0, 54)
		inv.BackgroundColor3 = Color3.fromRGB(30, 58, 138)
		inv.Parent = contentScroll
		local ic = Instance.new("UICorner")
		ic.CornerRadius = UDim.new(0, 10)
		ic.Parent = inv

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -110, 1, 0)
		lbl.Position = UDim2.fromOffset(10, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 13
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.Text = `Convite de {lastTradeState.InviteFromName}!`
		lbl.Parent = inv

		local invUserId = lastTradeState.InviteFromUserId
		makeButton(
			inv,
			"Aceitar",
			Color3.fromRGB(22, 163, 74),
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
				row.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
				row.Parent = contentScroll
				local rc = Instance.new("UICorner")
				rc.CornerRadius = UDim.new(0, 8)
				rc.Parent = row

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -115, 1, 0)
				lbl.Position = UDim2.fromOffset(10, 0)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 13
				lbl.TextColor3 = Color3.fromRGB(241, 245, 249)
				lbl.Text = other.DisplayName
				lbl.Parent = row

				makeButton(
					row,
					"Convidar",
					Color3.fromRGB(14, 165, 233),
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
	controls.Parent = contentScroll

	makeButton(
		controls,
		if lastTradeState.MyReady then "✓ Pronto (Desmarcar)" else "Confirmar Oferta",
		if lastTradeState.MyReady then Color3.fromRGB(22, 163, 74) else Color3.fromRGB(99, 102, 241),
		UDim2.new(0.55, -6, 0, 38),
		UDim2.fromOffset(0, 4),
		function()
			Remotes.Get("TradeAction"):FireServer("ToggleReady")
		end
	)
	makeButton(
		controls,
		"Cancelar Troca",
		Color3.fromRGB(220, 38, 38),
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
				then Color3.fromRGB(30, 58, 138)
				else Color3.fromRGB(19, 29, 49)
			row.Parent = contentScroll
			local rc = Instance.new("UICorner")
			rc.CornerRadius = UDim.new(0, 10)
			rc.Parent = row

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
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextColor3 = Color3.fromHex(rarityHex)
			lbl.Text = `{def.Name} ({string.format("%.1fkg", relic.WeightKg)})`
			lbl.Parent = row

			makeButton(
				row,
				if offeredSet[guid] then "Remover" else "Oferecer",
				if offeredSet[guid]
					then Color3.fromRGB(217, 119, 6)
					else Color3.fromRGB(22, 163, 74),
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
	frame.Size = UDim2.fromOffset(420, 350)
	frame.Position = UDim2.new(0.5, -210, 0.5, -175)
	frame.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	frame.Visible = false
	frame.Parent = screenGui
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0, 14)
	fc.Parent = frame
	local fs = Instance.new("UIStroke")
	fs.Color = Color3.fromRGB(245, 158, 11)
	fs.Thickness = 2
	fs.Parent = frame
	tradeFrame = frame

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -54, 0, 38)
	lbl.Position = UDim2.fromOffset(14, 6)
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 14
	lbl.TextColor3 = Color3.fromRGB(250, 204, 21)
	lbl.Text = "🤝 Central de Trocas"
	lbl.Parent = frame
	statusLabel = lbl

	makeButton(
		frame,
		"✕",
		Color3.fromRGB(220, 38, 38),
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
