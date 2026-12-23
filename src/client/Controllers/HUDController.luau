--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local MutationsConfig = require(ReplicatedStorage.Shared.Config.MutationsConfig)
local RodsConfig = require(ReplicatedStorage.Shared.Config.RodsConfig)
local BoatsConfig = require(ReplicatedStorage.Shared.Config.BoatsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local ExplorationConfig = require(ReplicatedStorage.Shared.Config.ExplorationConfig)
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local RetentionConfig = require(ReplicatedStorage.Shared.Config.RetentionConfig)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)

local ViewportPreview = require(script.Parent.Parent.Util.ViewportPreview)
local UITheme = require(script.Parent.Parent.Util.UITheme)
local AudioController = require(script.Parent.AudioController)
local DeviceController = require(script.Parent.DeviceController)
local StateController = require(script.Parent.StateController)

local HUDController = {}

local coinsLabel: TextLabel? = nil
local pearlsLabel: TextLabel? = nil
local topCoinsCard: Frame? = nil
local lastDisplayedCoins: number? = nil
local levelLabel: TextLabel? = nil
local galleryIncomeBtn: TextButton? = nil
local modalFrame: Frame? = nil
local modalTitle: TextLabel? = nil
local modalScroll: ScrollingFrame? = nil
local remoteSellModal: Frame? = nil
local activeModal: string? = nil

local tradeToggleCallback: (() -> ())? = nil
local skillTreeToggleCallback: (() -> ())? = nil
local skillTreeCloseCallback: (() -> ())? = nil

-- Paleta Náutica Artesanal (Madeira Naval, Latão Envelhecido & Oceano Profundo)
local SURFACE_DARK = UITheme.Colors.SurfaceDark
local CARD_DARK = UITheme.Colors.CardDark
local BORDER_SUBTLE = UITheme.Colors.BorderBrass

function HUDController.SetTradeToggleCallback(fn: () -> ()): ()
	tradeToggleCallback = fn
end

function HUDController.SetSkillTreeToggleCallback(fn: () -> (), closeFn: (() -> ())?): ()
	skillTreeToggleCallback = fn
	skillTreeCloseCallback = closeFn
end

local function styleGlass(
	frame: GuiObject,
	radius: number,
	borderColor: Color3,
	transparency: number?
): ()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = borderColor
	stroke.Transparency = transparency or 0.14
	stroke.Thickness = 2.0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
end

local function clearScroll(): ()
	if not modalScroll then
		return
	end
	for _, child in ipairs(modalScroll:GetChildren()) do
		if
			not child:IsA("UIListLayout")
			and not child:IsA("UIPadding")
			and not child:IsA("UIGridLayout")
		then
			child:Destroy()
		end
	end
end

local function ensureListLayout(): ()
	if not modalScroll then
		return
	end
	local grid = modalScroll:FindFirstChildOfClass("UIGridLayout")
	if grid then
		grid:Destroy()
	end
	if not modalScroll:FindFirstChildOfClass("UIListLayout") then
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.Parent = modalScroll
	end
end

local function ensureGridLayout(): ()
	if not modalScroll then
		return
	end
	local list = modalScroll:FindFirstChildOfClass("UIListLayout")
	if list then
		list:Destroy()
	end
	if not modalScroll:FindFirstChildOfClass("UIGridLayout") then
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(146, 134)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.Parent = modalScroll
	end
end

local function makeRowCard(parent: Instance, height: number, accentColor: Color3?): Frame
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -6, 0, height)
	card.BackgroundColor3 = CARD_DARK
	card.BackgroundTransparency = 0.08
	card.Parent = parent
	styleGlass(card, 11, accentColor or BORDER_SUBTLE, 0.5)
	return card
end

local function makePillButton(
	parent: Instance,
	text: string,
	bg: Color3,
	size: UDim2,
	pos: UDim2,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = bg
	btn.TextColor3 = UITheme.Colors.White
	btn.Font = Enum.Font.FredokaOne
	btn.TextSize = 13
	btn.Text = text
	btn.AutoButtonColor = false
	btn.Parent = parent
	UITheme.ApplyGlossyFrame(btn, 9, UITheme.Colors.BorderInk, 2.0)
	UITheme.ApplyTextStroke(btn, 1.4)
	UITheme.AddTopSheen(btn, 9)
	UITheme.AttachSpring(btn, true)
	btn.Activated:Connect(onClick)
	return btn
end

local function renderModalContent(): ()
	local profile = StateController.GetProfile()
	local policy = StateController.GetPolicy()
	if not profile or not modalScroll or not modalTitle or not activeModal then
		return
	end

	clearScroll()

	if activeModal == "Inventory" then
		ensureListLayout()
		local invCount = 0
		for _ in pairs(profile.Inventory.Relics) do
			invCount += 1
		end
		modalTitle.Text = `🎒 Mochila ({invCount}/{profile.Inventory.MaxRelics})`

		local topCard = makeRowCard(modalScroll, 48, Color3.fromRGB(34, 197, 94))
		makePillButton(
			topCard,
			"💰 Vender Todas",
			Color3.fromRGB(22, 163, 74),
			UDim2.new(0.5, -12, 0, 34),
			UDim2.fromOffset(8, 7),
			function()
				Remotes.Get("ShopAction"):FireServer("SellAllUnlocked")
			end
		)
		makePillButton(
			topCard,
			"📦 Guardar no Barco",
			Color3.fromRGB(2, 132, 199),
			UDim2.new(0.5, -12, 0, 34),
			UDim2.new(0.5, 4, 0, 7),
			function()
				Remotes.Get("BoatAction"):FireServer("StoreAll")
			end
		)

		local nextSlot = 1
		for slot = 1, 12 do
			if not profile.Gallery.Pedestals[tostring(slot)] then
				nextSlot = slot
				break
			end
		end

		local hasAny = false
		for guid, relic in pairs(profile.Inventory.Relics) do
			local def = RelicsConfig.ById[relic.RelicId]
			if def then
				hasAny = true
				local rarityHex = RelicsConfig.RarityColors[def.Rarity] or "#94A3B8"
				local card = makeRowCard(modalScroll, 84, Color3.fromHex(rarityHex))

				-- Miniatura 3D ao vivo da Relíquia (com mutação exata!)
				ViewportPreview.CreateRelicIcon(
					card,
					relic.RelicId,
					relic.MutationId,
					false,
					UDim2.fromOffset(66, 66),
					UDim2.fromOffset(9, 9),
					rarityHex
				)

				local mut = if relic.MutationId then MutationsConfig.ById[relic.MutationId] else nil
				local mutTag = if mut then `[{mut.Name}] ` else ""
				local sellVal = RelicValueCalc.GetSellValue(relic)
				local isHeld = profile.Inventory.EquippedRelicGuid == guid

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -92, 0, 34)
				lbl.Position = UDim2.fromOffset(84, 6)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextYAlignment = Enum.TextYAlignment.Top
				lbl.TextWrapped = true
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 13
				lbl.TextColor3 = Color3.fromHex(rarityHex)
				lbl.Text =
					`{if relic.Locked then "🔒 " else ""}{mutTag}{def.Name}\n{string.format(
						"%.1fkg",
						relic.WeightKg
					)}  ·  {RelicValueCalc.FormatNumber(sellVal)} moedas`
				lbl.Parent = card

				makePillButton(
					card,
					if isHeld then "Guardar" else "✋ Mão",
					Color3.fromRGB(79, 70, 229),
					UDim2.fromOffset(78, 28),
					UDim2.fromOffset(84, 48),
					function()
						Remotes.Get("HoldRelicRequest"):FireServer(guid)
					end
				)
				makePillButton(
					card,
					`🏛️ Slot {nextSlot}`,
					Color3.fromRGB(14, 116, 144),
					UDim2.fromOffset(82, 28),
					UDim2.fromOffset(168, 48),
					function()
						Remotes.Get("GalleryAction")
							:FireServer("PlaceRelic", tostring(nextSlot), guid)
					end
				)
				makePillButton(
					card,
					if relic.Locked then "Destravar" else "Travar",
					Color3.fromRGB(51, 65, 85),
					UDim2.fromOffset(76, 28),
					UDim2.fromOffset(256, 48),
					function()
						Remotes.Get("ShopAction"):FireServer("ToggleLock", guid)
					end
				)
				if not relic.Locked then
					makePillButton(
						card,
						"Vender",
						Color3.fromRGB(22, 163, 74),
						UDim2.fromOffset(70, 28),
						UDim2.fromOffset(338, 48),
						function()
							Remotes.Get("ShopAction"):FireServer("SellOne", guid)
						end
					)
				end
			end
		end

		if not hasAny then
			local empty = makeRowCard(modalScroll, 54)
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -20, 1, 0)
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamMedium
			lbl.TextSize = 13
			lbl.TextColor3 = Color3.fromRGB(148, 163, 184)
			lbl.Text = "Sua mochila está vazia — clique em ⚓ LANÇAR SONDA!"
			lbl.Parent = empty
		end
	elseif activeModal == "Boats" then
		ensureListLayout()
		local ownedBoats = profile.Inventory.Boats or {}
		local equippedBoat = profile.Inventory.EquippedBoat or ""
		local boatCargo = profile.Inventory.BoatCargo or {}
		local activeBoatDef = BoatsConfig.ById[equippedBoat]
		local cargoUsed = 0
		for _ in pairs(boatCargo) do
			cargoUsed += 1
		end
		local cargoCap = if activeBoatDef then activeBoatDef.CargoCapacity else 0

		modalTitle.Text = `⛵ Barcos & Baú de Carga ({cargoUsed}/{cargoCap})`

		-- Card de Controle Rápido: Lançar Barco + Guardar/Retirar Carga
		local tipCard = makeRowCard(modalScroll, 88, Color3.fromRGB(56, 189, 248))
		local tipLbl = Instance.new("TextLabel")
		tipLbl.Size = UDim2.new(1, -24, 0, 34)
		tipLbl.Position = UDim2.fromOffset(12, 6)
		tipLbl.BackgroundTransparency = 1
		tipLbl.TextXAlignment = Enum.TextXAlignment.Left
		tipLbl.TextWrapped = true
		tipLbl.Font = Enum.Font.GothamMedium
		tipLbl.TextSize = 11
		tipLbl.TextColor3 = Color3.fromRGB(186, 230, 253)
		tipLbl.Text = if activeBoatDef
			then `Barco equipado: {activeBoatDef.Name} ({cargoUsed}/{cargoCap} no Baú). Guarde relíquias no barco, venda sua mochila e volte p/ buscar o resto!`
			else "Compre seu 1º barco abaixo (150💰) para navegar até outros mares e carregar relíquias extras!"
		tipLbl.Parent = tipCard

		makePillButton(
			tipCard,
			"⛵ Lançar/Guardar",
			Color3.fromRGB(2, 132, 199),
			UDim2.new(0.33, -8, 0, 32),
			UDim2.fromOffset(8, 48),
			function()
				Remotes.Get("BoatAction"):FireServer("ToggleSpawn")
				if modalFrame then
					modalFrame.Visible = false
					activeModal = nil
				end
			end
		)
		makePillButton(
			tipCard,
			"⬇️ Guardar Tudo",
			Color3.fromRGB(14, 116, 144),
			UDim2.new(0.33, -8, 0, 32),
			UDim2.new(0.33, 4, 0, 48),
			function()
				Remotes.Get("BoatAction"):FireServer("StoreAll")
			end
		)
		makePillButton(
			tipCard,
			"⬆️ Retirar p/ Mochila",
			Color3.fromRGB(22, 163, 74),
			UDim2.new(0.34, -10, 0, 32),
			UDim2.new(0.66, 4, 0, 48),
			function()
				Remotes.Get("BoatAction"):FireServer("TakeAll")
			end
		)

		-- Lista de Relíquias atualmente guardadas no Baú do Barco (se houver)
		if cargoUsed > 0 then
			for guid, relic in pairs(boatCargo) do
				local def = RelicsConfig.ById[relic.RelicId]
				if def then
					local rCol = Color3.fromHex(RelicsConfig.RarityColors[def.Rarity] or "#94A3B8")
					local cCard = makeRowCard(modalScroll, 48, rCol)
					local cLbl = Instance.new("TextLabel")
					cLbl.Size = UDim2.new(1, -110, 1, 0)
					cLbl.Position = UDim2.fromOffset(12, 0)
					cLbl.BackgroundTransparency = 1
					cLbl.TextXAlignment = Enum.TextXAlignment.Left
					cLbl.Font = Enum.Font.GothamBold
					cLbl.TextSize = 12
					cLbl.TextColor3 = rCol
					cLbl.Text = `📦 {def.Name} ({string.format("%.1fkg", relic.WeightKg)})`
					cLbl.Parent = cCard

					makePillButton(
						cCard,
						"Retirar",
						Color3.fromRGB(22, 163, 74),
						UDim2.fromOffset(88, 30),
						UDim2.new(1, -98, 0.5, -15),
						function()
							Remotes.Get("BoatAction"):FireServer("TakeRelic", guid)
						end
					)
				end
			end
		end

		for _, boat in ipairs(BoatsConfig.List) do
			local owned = ownedBoats[boat.Id] == true
			local equipped = equippedBoat == boat.Id
			local accent = Color3.fromHex(boat.AccentColorHex)
			local card = makeRowCard(modalScroll, 76, accent)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(1, -140, 0, 22)
			nameLbl.Position = UDim2.fromOffset(12, 8)
			nameLbl.BackgroundTransparency = 1
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextSize = 13
			nameLbl.TextColor3 = accent
			nameLbl.Text = `⛵ {boat.Name} · {boat.MaxSpeed}/s · 📦+{boat.CargoCapacity}`
			nameLbl.Parent = card

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, -140, 0, 36)
			descLbl.Position = UDim2.fromOffset(12, 32)
			descLbl.BackgroundTransparency = 1
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextWrapped = true
			descLbl.Font = Enum.Font.Gotham
			descLbl.TextSize = 11
			descLbl.TextColor3 = Color3.fromRGB(148, 163, 184)
			descLbl.Text = boat.Description
			descLbl.Parent = card

			if equipped then
				makePillButton(
					card,
					"✓ Equipado",
					Color3.fromRGB(22, 163, 74),
					UDim2.fromOffset(116, 34),
					UDim2.new(1, -126, 0.5, -17),
					function()
						Remotes.Get("BoatAction"):FireServer("ToggleSpawn")
					end
				)
			elseif owned then
				makePillButton(
					card,
					"Equipar",
					Color3.fromRGB(59, 130, 246),
					UDim2.fromOffset(116, 34),
					UDim2.new(1, -126, 0.5, -17),
					function()
						Remotes.Get("BoatAction"):FireServer("Equip", boat.Id)
					end
				)
			else
				makePillButton(
					card,
					`Comprar ({boat.PriceCoins}💰)`,
					Color3.fromRGB(217, 119, 6),
					UDim2.fromOffset(116, 34),
					UDim2.new(1, -126, 0.5, -17),
					function()
						Remotes.Get("BoatAction"):FireServer("Buy", boat.Id)
					end
				)
			end
		end
	elseif activeModal == "Gear" then
		ensureListLayout()
		modalTitle.Text = "⚓ Sondas, Encantamento & Zonas"

		for _, rod in ipairs(RodsConfig.List) do
			local owned = profile.Inventory.Rods[rod.Id] == true
			local equipped = profile.Inventory.EquippedRod == rod.Id
			local card =
				makeRowCard(modalScroll, 74, if equipped then Color3.fromHex(rod.ColorHex) else nil)

			-- Miniatura 3D ao vivo da Sonda!
			ViewportPreview.CreateRodIcon(
				card,
				rod.Id,
				UDim2.fromOffset(56, 56),
				UDim2.fromOffset(9, 9),
				rod.ColorHex
			)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -190, 1, -10)
			lbl.Position = UDim2.fromOffset(74, 5)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextWrapped = true
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 13
			lbl.TextColor3 = Color3.fromRGB(241, 245, 249)
			lbl.Text =
				`{rod.Name} ({rod.LuckMultiplier}x Sorte · {rod.MaxKg}kg)\n{rod.Description}`
			lbl.Parent = card

			local btnText = if equipped
				then "Equipada"
				elseif owned then "Equipar"
				else `{RelicValueCalc.FormatNumber(rod.Cost)}💰`
			local btnColor = if equipped
				then Color3.fromRGB(51, 65, 85)
				elseif owned then Color3.fromRGB(14, 165, 233)
				else Color3.fromRGB(22, 163, 74)
			makePillButton(
				card,
				btnText,
				btnColor,
				UDim2.fromOffset(102, 36),
				UDim2.new(1, -112, 0.5, -18),
				function()
					if owned and not equipped then
						Remotes.Get("ShopAction"):FireServer("EquipRod", rod.Id)
					elseif not owned then
						Remotes.Get("ShopAction"):FireServer("BuyRod", rod.Id)
					end
				end
			)
		end

		local encCard = makeRowCard(modalScroll, 58, Color3.fromRGB(168, 85, 247))
		local currentEnchant = profile.Inventory.RodEnchants[profile.Inventory.EquippedRod]
			or "Nenhum"
		local encLbl = Instance.new("TextLabel")
		encLbl.Size = UDim2.new(1, -24, 1, -8)
		encLbl.Position = UDim2.fromOffset(12, 4)
		encLbl.BackgroundTransparency = 1
		encLbl.TextXAlignment = Enum.TextXAlignment.Left
		encLbl.TextWrapped = true
		encLbl.Font = Enum.Font.GothamMedium
		encLbl.TextSize = 12
		encLbl.TextColor3 = Color3.fromRGB(216, 180, 254)
		encLbl.Text =
			`✨ Encantamento Atual: {currentEnchant}\nVá até a Bigorna Arcana no Cais do Porto ({RodsConfig.EnchantRollCost}💰) para encantar!`
		encLbl.Parent = encCard

		for _, totem in ipairs(RetentionConfig.TotemSinks) do
			local tCard = makeRowCard(modalScroll, 56, Color3.fromRGB(245, 158, 11))
			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, -135, 1, -8)
			tLbl.Position = UDim2.fromOffset(12, 4)
			tLbl.BackgroundTransparency = 1
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextSize = 12
			tLbl.TextColor3 = Color3.fromRGB(253, 224, 71)
			tLbl.Text = `🗿 {totem.Name}\n{totem.Description}`
			tLbl.Parent = tCard
			makePillButton(
				tCard,
				`{totem.CostCoins}💰`,
				Color3.fromRGB(217, 119, 6),
				UDim2.fromOffset(108, 34),
				UDim2.new(1, -118, 0.5, -17),
				function()
					Remotes.Get("ShopAction"):FireServer("BuyTotem", totem.Id)
				end
			)
		end

		for _, zone in ipairs(ZonesConfig.List) do
			local unlocked = profile.Progression.UnlockedZones[zone.Id] == true
			local zCard = makeRowCard(modalScroll, 60, Color3.fromHex(zone.AccentColorHex))
			local zLbl = Instance.new("TextLabel")
			zLbl.Size = UDim2.new(1, -135, 1, -8)
			zLbl.Position = UDim2.fromOffset(12, 4)
			zLbl.BackgroundTransparency = 1
			zLbl.TextXAlignment = Enum.TextXAlignment.Left
			zLbl.TextWrapped = true
			zLbl.Font = Enum.Font.GothamBold
			zLbl.TextSize = 12
			zLbl.TextColor3 = Color3.fromHex(zone.AccentColorHex)
			local reqParts: { string } = {}
			if unlocked then
				table.insert(reqParts, "Desbloqueada")
			else
				if zone.RequiredLevel > 1 then
					table.insert(reqParts, `Nv.{zone.RequiredLevel}`)
				end
				if zone.RequiredSecrets > 0 then
					table.insert(reqParts, `{zone.RequiredSecrets} Segredos`)
				end
				if zone.UnlockCost > 0 then
					table.insert(reqParts, `{RelicValueCalc.FormatNumber(zone.UnlockCost)}💰`)
				end
			end
			local reqStr = table.concat(reqParts, " · ")
			zLbl.Text = `🌊 {zone.Name} ({reqStr})\n{zone.Description}`
			zLbl.Parent = zCard
			makePillButton(
				zCard,
				if unlocked then "Teleportar" else "Desbloquear",
				if unlocked then Color3.fromRGB(14, 165, 233) else Color3.fromRGB(22, 163, 74),
				UDim2.fromOffset(108, 34),
				UDim2.new(1, -118, 0.5, -17),
				function()
					Remotes.Get("ShopAction")
						:FireServer(if unlocked then "TeleportZone" else "UnlockZone", zone.Id)
				end
			)
		end
	elseif activeModal == "Explore" then
		ensureListLayout()
		local foundMap = profile.Catalog.DiscoveredSecrets or {}
		local foundCount = 0
		for _ in pairs(foundMap) do
			foundCount += 1
		end
		local permBonusPct =
			math.floor(foundCount * ExplorationConfig.LuckBonusPerSecret * 100 + 0.5)
		modalTitle.Text =
			`🧭 Exploração ({foundCount}/{ExplorationConfig.TotalSecrets} Segredos · +{permBonusPct}% Sorte)`

		local summary = makeRowCard(modalScroll, 56, Color3.fromRGB(236, 72, 153))
		local sumLbl = Instance.new("TextLabel")
		sumLbl.Size = UDim2.new(1, -20, 1, -8)
		sumLbl.Position = UDim2.fromOffset(10, 4)
		sumLbl.BackgroundTransparency = 1
		sumLbl.TextXAlignment = Enum.TextXAlignment.Left
		sumLbl.TextWrapped = true
		sumLbl.Font = Enum.Font.GothamBold
		sumLbl.TextSize = 12
		sumLbl.TextColor3 = Color3.fromRGB(244, 114, 182)
		sumLbl.Text =
			`✦ Santuário Astral Secreto: {math.min(foundCount, 8)}/8 Segredos necessários para romper o Portão Rúnico no fundo do Templo do Eclipse!`
		sumLbl.Parent = summary

		for _, sec in ipairs(ExplorationConfig.Secrets) do
			local isFound = foundMap[sec.Id] == true
			local zoneDef = ZonesConfig.ById[sec.ZoneId]
			local zName = if zoneDef then zoneDef.Name else sec.ZoneId
			local card = makeRowCard(
				modalScroll,
				64,
				if isFound then Color3.fromHex(sec.ColorHex) else BORDER_SUBTLE
			)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -24, 1, -10)
			lbl.Position = UDim2.fromOffset(12, 5)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextWrapped = true
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextColor3 = if isFound
				then Color3.fromHex(sec.ColorHex)
				else Color3.fromRGB(203, 213, 225)
			lbl.Text = if isFound
				then `✓ [{zName}] {sec.Name} (+5% Sorte)\n"{sec.Lore}"`
				else `🔒 [{zName}] ??? (+{sec.RewardCoins}💰 & +5% Sorte)\n💡 Pista: {sec.Hint}`
			lbl.Parent = card
		end
	elseif activeModal == "Catalog" then
		-- Grade visual 3 colunas com Miniaturas 3D e Silhuetas misteriosas!
		ensureGridLayout()
		local discoveredCount = 0
		for _ in pairs(profile.Catalog.DiscoveredRelics) do
			discoveredCount += 1
		end
		modalTitle.Text =
			`📖 Catálogo de Relíquias ({discoveredCount}/{RelicsConfig.TotalCount})`

		for _, def in ipairs(RelicsConfig.List) do
			local found = profile.Catalog.DiscoveredRelics[def.Id] == true
			local rarityHex = RelicsConfig.RarityColors[def.Rarity] or "#94A3B8"

			local cell = Instance.new("Frame")
			cell.BackgroundColor3 = CARD_DARK
			cell.BackgroundTransparency = 0.08
			cell.Parent = modalScroll
			styleGlass(cell, 11, if found then Color3.fromHex(rarityHex) else BORDER_SUBTLE, 0.4)

			ViewportPreview.CreateRelicIcon(
				cell,
				def.Id,
				nil,
				not found,
				UDim2.fromOffset(72, 72),
				UDim2.new(0.5, -36, 0, 8),
				if found then rarityHex else "#334155"
			)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -10, 0, 44)
			lbl.Position = UDim2.fromOffset(5, 84)
			lbl.BackgroundTransparency = 1
			lbl.TextWrapped = true
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 11
			lbl.TextColor3 = if found
				then Color3.fromHex(rarityHex)
				else Color3.fromRGB(100, 116, 139)
			lbl.Text = if found then `{def.Name}\n[{def.Rarity}]` else `???\n[{def.Rarity}]`
			lbl.Parent = cell
		end
	elseif activeModal == "Shop" then
		ensureListLayout()
		modalTitle.Text = "💎 Loja Náutica — Passes, Climas & Ofertas"

		-- Vitrine Exclusiva de Ancoragem no topo (psicologia Top-Grossing!)
		local heroBanner = makeRowCard(modalScroll, 78, UITheme.Colors.GoldTop)
		heroBanner.BackgroundColor3 = Color3.fromRGB(56, 26, 78)
		local heroTitle = Instance.new("TextLabel")
		heroTitle.Size = UDim2.new(1, -138, 0, 24)
		heroTitle.Position = UDim2.fromOffset(12, 8)
		heroTitle.BackgroundTransparency = 1
		heroTitle.TextXAlignment = Enum.TextXAlignment.Left
		heroTitle.Font = Enum.Font.FredokaOne
		heroTitle.TextSize = 15
		heroTitle.TextColor3 = UITheme.Colors.GoldTop
		heroTitle.Text = "👑 DESTAQUE EXCLUSIVO · CAPITÃO VIP"
		heroTitle.Parent = heroBanner
		UITheme.ApplyTextStroke(heroTitle, 1.5)

		local heroDesc = Instance.new("TextLabel")
		heroDesc.Size = UDim2.new(1, -152, 0, 36)
		heroDesc.Position = UDim2.fromOffset(12, 34)
		heroDesc.BackgroundTransparency = 1
		heroDesc.TextXAlignment = Enum.TextXAlignment.Left
		heroDesc.TextWrapped = true
		heroDesc.Font = Enum.Font.GothamMedium
		heroDesc.TextSize = 11
		heroDesc.TextColor3 = UITheme.Colors.White
		heroDesc.Text = "+20% Moedas nas vendas, +10% Sorte, Baú VIP Diário & Tag Dourada!"
		heroDesc.Parent = heroBanner

		local vipOwned = profile.Entitlements.GiftedPasses.VIP == true
		UITheme.MakeGlossyButton(
			heroBanner,
			if vipOwned then "✓ ATIVO" else "VIP · 399 R$",
			UITheme.Colors.GoldTop,
			UITheme.Colors.GoldBot,
			UDim2.fromOffset(118, 42),
			UDim2.new(1, -128, 0.5, -21),
			function()
				if not vipOwned then
					Remotes.Get("MonetizationAction"):FireServer("BuyPass", "VIP")
				end
			end,
			13
		)

		local fpStep = profile.Entitlements.ForeverPackStep
		local fpTier = MonetizationConfig.ForeverPack[fpStep]
		if fpTier then
			local fpCard = makeRowCard(modalScroll, 62, Color3.fromRGB(250, 204, 21))
			local fpLbl = Instance.new("TextLabel")
			fpLbl.Size = UDim2.new(1, -130, 1, -8)
			fpLbl.Position = UDim2.fromOffset(12, 4)
			fpLbl.BackgroundTransparency = 1
			fpLbl.TextXAlignment = Enum.TextXAlignment.Left
			fpLbl.TextWrapped = true
			fpLbl.Font = Enum.Font.GothamBold
			fpLbl.TextSize = 13
			fpLbl.TextColor3 = Color3.fromRGB(253, 224, 71)
			fpLbl.Text = `🎁 Forever Pack (Passo {fpTier.Step}): {fpTier.RewardLabel}`
			fpLbl.Parent = fpCard
			makePillButton(
				fpCard,
				if fpTier.IsFree then "GRÁTIS!" else `{fpTier.DisplayRobux} R$`,
				Color3.fromRGB(22, 163, 74),
				UDim2.fromOffset(108, 36),
				UDim2.new(1, -118, 0.5, -18),
				function()
					if fpTier.IsFree then
						Remotes.Get("MonetizationAction"):FireServer("ClaimFreeForeverPack")
					elseif fpTier.ProductKey then
						Remotes.Get("MonetizationAction")
							:FireServer("BuyProduct", fpTier.ProductKey)
					end
				end
			)
		end

		for _, prod in ipairs(MonetizationConfig.Products) do
			local blocked = prod.IsPaidRandom
				and policy ~= nil
				and policy.ArePaidRandomItemsRestricted
			local alreadyStarter = prod.Key == "StarterPack"
				and profile.Entitlements.Flags.BoughtStarterPack == true
			if not blocked and not alreadyStarter and not string.find(prod.Key, "ForeverPack") then
				local pCard = makeRowCard(modalScroll, 58, UITheme.Colors.BorderBrass)
				local pLbl = Instance.new("TextLabel")
				pLbl.Size = UDim2.new(1, -125, 1, -8)
				pLbl.Position = UDim2.fromOffset(12, 4)
				pLbl.BackgroundTransparency = 1
				pLbl.TextXAlignment = Enum.TextXAlignment.Left
				pLbl.TextWrapped = true
				pLbl.Font = Enum.Font.GothamBold
				pLbl.TextSize = 12
				pLbl.TextColor3 = UITheme.Colors.White
				pLbl.Text = `{prod.Name}\n{prod.Description}`
				pLbl.Parent = pCard
				makePillButton(
					pCard,
					`{prod.DisplayRobux} R$`,
					UITheme.Colors.CyanBot,
					UDim2.fromOffset(100, 34),
					UDim2.new(1, -110, 0.5, -17),
					function()
						Remotes.Get("MonetizationAction"):FireServer("BuyProduct", prod.Key)
					end
				)
			end
		end

		for _, pass in ipairs(MonetizationConfig.Passes) do
			local owned = profile.Entitlements.GiftedPasses[pass.Key] == true
			local gCard = makeRowCard(modalScroll, 58, UITheme.Colors.CyanTop)
			local gLbl = Instance.new("TextLabel")
			gLbl.Size = UDim2.new(1, -125, 1, -8)
			gLbl.Position = UDim2.fromOffset(12, 4)
			gLbl.BackgroundTransparency = 1
			gLbl.TextXAlignment = Enum.TextXAlignment.Left
			gLbl.TextWrapped = true
			gLbl.Font = Enum.Font.GothamBold
			gLbl.TextSize = 12
			gLbl.TextColor3 = UITheme.Colors.White
			gLbl.Text = `⭐ {pass.Name}\n{pass.Description}`
			gLbl.Parent = gCard
			makePillButton(
				gCard,
				if owned then "Ativo" else `{pass.DisplayRobux} R$`,
				if owned then UITheme.Colors.SurfaceWoodTop else UITheme.Colors.GoldBot,
				UDim2.fromOffset(100, 34),
				UDim2.new(1, -110, 0.5, -17),
				function()
					if not owned then
						Remotes.Get("MonetizationAction"):FireServer("BuyPass", pass.Key)
					end
				end
			)
		end
	elseif activeModal == "Rewards" then
		ensureListLayout()
		modalTitle.Text = "🎁 Recompensas, Códigos & Season Pass"

		local actionsCard = makeRowCard(modalScroll, 52)
		makePillButton(
			actionsCard,
			`📅 Diário (Dia {profile.Retention.LoginStreak})`,
			Color3.fromRGB(22, 163, 74),
			UDim2.fromOffset(145, 36),
			UDim2.fromOffset(8, 8),
			function()
				Remotes.Get("RetentionAction"):FireServer("ClaimDaily")
			end
		)
		makePillButton(
			actionsCard,
			"👥 Baú Grupo",
			Color3.fromRGB(14, 165, 233),
			UDim2.fromOffset(130, 36),
			UDim2.fromOffset(161, 8),
			function()
				Remotes.Get("RetentionAction"):FireServer("ClaimGroupChest")
			end
		)
		makePillButton(
			actionsCard,
			"⭐ Baú VIP",
			Color3.fromRGB(217, 119, 6),
			UDim2.fromOffset(125, 36),
			UDim2.fromOffset(299, 8),
			function()
				Remotes.Get("RetentionAction"):FireServer("ClaimVipDaily")
			end
		)

		local codeCard = makeRowCard(modalScroll, 52)
		local codeBox = Instance.new("TextBox")
		codeBox.Size = UDim2.new(1, -128, 0, 34)
		codeBox.Position = UDim2.fromOffset(10, 9)
		codeBox.BackgroundColor3 = SURFACE_DARK
		codeBox.TextColor3 = Color3.fromRGB(248, 250, 252)
		codeBox.PlaceholderText = "Digite seu código..."
		codeBox.Font = Enum.Font.GothamBold
		codeBox.TextSize = 13
		codeBox.Text = ""
		codeBox.Parent = codeCard
		styleGlass(codeBox, 8, BORDER_SUBTLE, 0.4)

		makePillButton(
			codeCard,
			"Resgatar",
			Color3.fromRGB(79, 70, 229),
			UDim2.fromOffset(102, 34),
			UDim2.new(1, -112, 0, 9),
			function()
				if #codeBox.Text > 0 then
					Remotes.Get("RetentionAction"):FireServer("RedeemCode", codeBox.Text)
					codeBox.Text = ""
				end
			end
		)

		for _, chest in ipairs(RetentionConfig.SessionChests) do
			local cCard = makeRowCard(modalScroll, 48)
			local cLbl = Instance.new("TextLabel")
			cLbl.Size = UDim2.new(1, -120, 1, 0)
			cLbl.Position = UDim2.fromOffset(12, 0)
			cLbl.BackgroundTransparency = 1
			cLbl.TextXAlignment = Enum.TextXAlignment.Left
			cLbl.Font = Enum.Font.GothamBold
			cLbl.TextSize = 12
			cLbl.TextColor3 = Color3.fromRGB(226, 232, 240)
			cLbl.Text = `⏱️ Baú {chest.Label}  ·  +{chest.RewardCoins} moedas`
			cLbl.Parent = cCard
			makePillButton(
				cCard,
				"Coletar",
				Color3.fromRGB(22, 163, 74),
				UDim2.fromOffset(96, 32),
				UDim2.new(1, -106, 0.5, -16),
				function()
					Remotes.Get("RetentionAction"):FireServer("ClaimSessionChest", chest.Id)
				end
			)
		end

		for i = 1, 10 do
			local tier = RetentionConfig.SeasonTiers[i]
			local unlocked = profile.Retention.SeasonXP >= tier.RequiredXP
			local sCard = makeRowCard(modalScroll, 48)
			local sLbl = Instance.new("TextLabel")
			sLbl.Size = UDim2.new(1, -195, 1, 0)
			sLbl.Position = UDim2.fromOffset(12, 0)
			sLbl.BackgroundTransparency = 1
			sLbl.TextXAlignment = Enum.TextXAlignment.Left
			sLbl.Font = Enum.Font.GothamBold
			sLbl.TextSize = 12
			sLbl.TextColor3 = if unlocked
				then Color3.fromRGB(34, 197, 94)
				else Color3.fromRGB(148, 163, 184)
			sLbl.Text = `🏆 Nível {tier.Tier} ({tier.RequiredXP} XP)`
			sLbl.Parent = sCard
			makePillButton(
				sCard,
				"Grátis",
				Color3.fromRGB(14, 165, 233),
				UDim2.fromOffset(84, 30),
				UDim2.new(1, -182, 0.5, -15),
				function()
					Remotes.Get("RetentionAction")
						:FireServer("ClaimSeasonTier", { Tier = tier.Tier, IsPremium = false })
				end
			)
			makePillButton(
				sCard,
				"Premium",
				Color3.fromRGB(217, 119, 6),
				UDim2.fromOffset(84, 30),
				UDim2.new(1, -92, 0.5, -15),
				function()
					Remotes.Get("RetentionAction")
						:FireServer("ClaimSeasonTier", { Tier = tier.Tier, IsPremium = true })
				end
			)
		end
	end
end

local function openModal(name: string): ()
	if name == "SkillTree" then
		if modalFrame then
			modalFrame.Visible = false
			activeModal = nil
		end
		if skillTreeToggleCallback then
			skillTreeToggleCallback()
		end
		return
	elseif name == "Trade" then
		if skillTreeCloseCallback then
			skillTreeCloseCallback()
		end
		if modalFrame then
			modalFrame.Visible = false
			activeModal = nil
		end
		if tradeToggleCallback then
			tradeToggleCallback()
		end
		return
	end
	if skillTreeCloseCallback then
		skillTreeCloseCallback()
	end
	if not modalFrame then
		return
	end
	activeModal = name
	modalFrame.Visible = true
	renderModalContent()
end

function HUDController.OpenSection(name: string): ()
	openModal(name)
end

function HUDController.OpenRemoteSellPrompt(): ()
	if remoteSellModal then
		remoteSellModal.Visible = true
	end
end

local function toggleModal(name: string): ()
	if not modalFrame then
		return
	end
	if activeModal == name and modalFrame.Visible then
		modalFrame.Visible = false
		activeModal = nil
	else
		openModal(name)
	end
end

local function spawnCoinDeltaFloat(delta: number): ()
	if not topCoinsCard or delta == 0 then
		return
	end
	local isGain = delta > 0
	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromOffset(130, 24)
	tag.Position = UDim2.new(0, 14, 1, 2)
	tag.BackgroundTransparency = 1
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.Font = Enum.Font.GothamBold
	tag.TextSize = 14
	tag.TextColor3 = if isGain then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(125, 211, 252)
	tag.TextStrokeTransparency = 0.4
	tag.Text = if isGain
		then `+{RelicValueCalc.FormatNumber(delta)}💰`
		else `-{RelicValueCalc.FormatNumber(math.abs(delta))}💰`
	tag.Parent = topCoinsCard

	local tw = TweenService:Create(
		tag,
		TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0, 14, 1, -26), TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	tw:Play()
	tw.Completed:Connect(function()
		if tag.Parent then
			tag:Destroy()
		end
	end)

	-- Pop suave e alegre + som de moeda quando ganha dinheiro (sem tremer!)
	if isGain then
		AudioController.PlaySFX("CoinGain")
		topCoinsCard.Size = UDim2.fromOffset(224, 44)
		TweenService:Create(
			topCoinsCard,
			TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = UDim2.fromOffset(216, 40) }
		):Play()
	end
end

local function refreshTopHud(): ()
	local profile = StateController.GetProfile()
	if not profile then
		return
	end
	if coinsLabel then
		local newCoins = profile.Currency.Coins
		if lastDisplayedCoins ~= nil and newCoins ~= lastDisplayedCoins then
			spawnCoinDeltaFloat(newCoins - lastDisplayedCoins)
		end
		lastDisplayedCoins = newCoins
		coinsLabel.Text = `💰 {RelicValueCalc.FormatNumber(newCoins)}`
	end
	if pearlsLabel then
		pearlsLabel.Text = `⭐ {RelicValueCalc.FormatNumber(profile.Currency.Pearls or 0)}`
	end
	if levelLabel then
		levelLabel.Text = `Nv.{profile.Progression.Level}`
	end
	if galleryIncomeBtn then
		local unclaimed = math.floor(profile.Gallery.UnclaimedIncome)
		galleryIncomeBtn.Text = `🏛️  Galeria: +{RelicValueCalc.FormatNumber(unclaimed)}`
	end
	if modalFrame and modalFrame.Visible then
		renderModalContent()
	end
end

local function buildHud(): ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "AbyssalHUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false -- ZERO sobreposição com a Topbar do Roblox!
	screenGui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(screenGui)

	-- Painel Náutico de Moedas, Pérolas & Nível (Madeira + Latão Envelhecido!)
	local topCard = Instance.new("Frame")
	topCard.Size = UDim2.fromOffset(224, 44)
	topCard.Position = UDim2.fromOffset(14, 10)
	topCard.Parent = screenGui
	UITheme.ApplyNauticalPanelTexture(topCard, 12)
	topCoinsCard = topCard

	local coins = Instance.new("TextLabel")
	coins.Size = UDim2.fromOffset(96, 44)
	coins.Position = UDim2.fromOffset(10, 0)
	coins.BackgroundTransparency = 1
	coins.TextXAlignment = Enum.TextXAlignment.Left
	coins.Font = Enum.Font.FredokaOne
	coins.TextSize = 15
	coins.TextColor3 = UITheme.Colors.GoldTop
	coins.Text = "💰 0"
	coins.ZIndex = 3
	coins.Parent = topCard
	UITheme.ApplyTextStroke(coins, 1.8)
	coinsLabel = coins

	local pearls = Instance.new("TextLabel")
	pearls.Size = UDim2.fromOffset(64, 44)
	pearls.Position = UDim2.fromOffset(108, 0)
	pearls.BackgroundTransparency = 1
	pearls.TextXAlignment = Enum.TextXAlignment.Left
	pearls.Font = Enum.Font.FredokaOne
	pearls.TextSize = 14
	pearls.TextColor3 = UITheme.Colors.PurpleTop
	pearls.Text = "⭐ 0"
	pearls.ZIndex = 3
	pearls.Parent = topCard
	UITheme.ApplyTextStroke(pearls, 1.6)
	pearlsLabel = pearls

	local lvl = Instance.new("TextLabel")
	lvl.Size = UDim2.fromOffset(44, 44)
	lvl.Position = UDim2.new(1, -50, 0, 0)
	lvl.BackgroundTransparency = 1
	lvl.TextXAlignment = Enum.TextXAlignment.Right
	lvl.Font = Enum.Font.GothamBold
	lvl.TextSize = 12
	lvl.TextColor3 = UITheme.Colors.Muted
	lvl.Text = "Nv.1"
	lvl.ZIndex = 3
	lvl.Parent = topCard
	UITheme.ApplyTextStroke(lvl, 1.4)
	levelLabel = lvl

	local galBtn = Instance.new("TextButton")
	galBtn.Size = UDim2.fromOffset(224, 34)
	galBtn.Position = UDim2.fromOffset(14, 60)
	galBtn.BackgroundColor3 = CARD_DARK
	galBtn.BackgroundTransparency = 0.08
	galBtn.TextColor3 = UITheme.Colors.CyanTop
	galBtn.Font = Enum.Font.FredokaOne
	galBtn.TextSize = 13
	galBtn.Text = "🏛️  Galeria: +0"
	galBtn.Parent = screenGui
	UITheme.ApplyGlossyFrame(galBtn, 10, UITheme.Colors.CyanTop, 2.0)
	UITheme.ApplyTextStroke(galBtn, 1.5)
	UITheme.AttachSpring(galBtn, true)
	galBtn.Activated:Connect(function()
		Remotes.Get("GalleryAction"):FireServer("ClaimIncome")
	end)
	galleryIncomeBtn = galBtn

	-- Botão de Mixer de Áudio (🔊) + Painel Náutico com 3 canais independentes
	local audioBtn = Instance.new("TextButton")
	audioBtn.Name = "AudioMixerButton"
	audioBtn.Size = UDim2.fromOffset(42, 44)
	audioBtn.Position = UDim2.fromOffset(244, 10)
	audioBtn.BackgroundColor3 = SURFACE_DARK
	audioBtn.BackgroundTransparency = 0.05
	audioBtn.TextColor3 = UITheme.Colors.White
	audioBtn.Font = Enum.Font.FredokaOne
	audioBtn.TextSize = 17
	audioBtn.Text = "🔊"
	audioBtn.Parent = screenGui
	UITheme.ApplyGlossyFrame(audioBtn, 12, UITheme.Colors.BorderBrass, 2.2)
	UITheme.AttachSpring(audioBtn, true)

	local mixerPanel = Instance.new("Frame")
	mixerPanel.Name = "AudioMixerPanel"
	mixerPanel.Size = UDim2.fromOffset(252, 168)
	mixerPanel.Position = UDim2.fromOffset(244, 60)
	mixerPanel.Visible = false
	mixerPanel.ZIndex = 20
	mixerPanel.Parent = screenGui
	UITheme.ApplyNauticalPanelTexture(mixerPanel, 14)

	local mixerTitle = Instance.new("TextLabel")
	mixerTitle.Size = UDim2.new(1, -16, 0, 24)
	mixerTitle.Position = UDim2.fromOffset(10, 6)
	mixerTitle.BackgroundTransparency = 1
	mixerTitle.TextXAlignment = Enum.TextXAlignment.Left
	mixerTitle.Font = Enum.Font.FredokaOne
	mixerTitle.TextSize = 13
	mixerTitle.TextColor3 = UITheme.Colors.GoldTop
	mixerTitle.Text = "🎛️  Mixer de Volume"
	mixerTitle.ZIndex = 22
	mixerTitle.Parent = mixerPanel
	UITheme.ApplyTextStroke(mixerTitle, 1.5)

	local channels: { { Key: AudioController.AudioChannel, Label: string, Color: Color3 } } = {
		{ Key = "Music", Label = "🎵 Música", Color = UITheme.Colors.GoldTop },
		{ Key = "Ambience", Label = "🌊 Mar/Barco", Color = UITheme.Colors.CyanTop },
		{ Key = "SFX", Label = "🔔 Efeitos", Color = UITheme.Colors.EmeraldTop },
	}

	local function refreshAudioIcon(): ()
		audioBtn.Text = if AudioController.IsAllMuted() then "🔇" else "🔊"
	end

	for idx, ch in ipairs(channels) do
		local rowY = 32 + (idx - 1) * 44
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -16, 0, 38)
		row.Position = UDim2.fromOffset(8, rowY)
		row.BackgroundColor3 = CARD_DARK
		row.BackgroundTransparency = 0.2
		row.ZIndex = 21
		row.Parent = mixerPanel
		styleGlass(row, 8, BORDER_SUBTLE, 0.55)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromOffset(84, 20)
		lbl.Position = UDim2.fromOffset(8, 2)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 11
		lbl.TextColor3 = Color3.fromRGB(226, 232, 240)
		lbl.Text = ch.Label
		lbl.ZIndex = 22
		lbl.Parent = row

		local pctLbl = Instance.new("TextLabel")
		pctLbl.Size = UDim2.fromOffset(42, 20)
		pctLbl.Position = UDim2.fromOffset(92, 2)
		pctLbl.BackgroundTransparency = 1
		pctLbl.TextXAlignment = Enum.TextXAlignment.Right
		pctLbl.Font = Enum.Font.GothamMedium
		pctLbl.TextSize = 11
		pctLbl.TextColor3 = ch.Color
		pctLbl.ZIndex = 22
		pctLbl.Parent = row

		local barBg = Instance.new("Frame")
		barBg.Size = UDim2.fromOffset(126, 6)
		barBg.Position = UDim2.fromOffset(8, 25)
		barBg.BackgroundColor3 = UITheme.Colors.SurfaceDeep
		barBg.ZIndex = 22
		barBg.Parent = row
		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(1, 0)
		bCorner.Parent = barBg

		local barFill = Instance.new("Frame")
		barFill.Size = UDim2.new(0.75, 0, 1, 0)
		barFill.BackgroundColor3 = ch.Color
		barFill.ZIndex = 23
		barFill.Parent = barBg
		local fCorner = Instance.new("UICorner")
		fCorner.CornerRadius = UDim.new(1, 0)
		fCorner.Parent = barFill

		local chMuteBtn = Instance.new("TextButton")
		chMuteBtn.Size = UDim2.fromOffset(26, 26)
		chMuteBtn.Position = UDim2.new(1, -90, 0.5, -13)
		chMuteBtn.BackgroundColor3 = UITheme.Colors.SurfaceWoodTop
		chMuteBtn.TextColor3 = UITheme.Colors.White
		chMuteBtn.Font = Enum.Font.GothamBold
		chMuteBtn.TextSize = 12
		chMuteBtn.ZIndex = 22
		chMuteBtn.Parent = row
		local cmCorner = Instance.new("UICorner")
		cmCorner.CornerRadius = UDim.new(0, 6)
		cmCorner.Parent = chMuteBtn

		local minusBtn = Instance.new("TextButton")
		minusBtn.Size = UDim2.fromOffset(26, 26)
		minusBtn.Position = UDim2.new(1, -60, 0.5, -13)
		minusBtn.BackgroundColor3 = UITheme.Colors.CardWarm
		minusBtn.TextColor3 = UITheme.Colors.White
		minusBtn.Font = Enum.Font.GothamBold
		minusBtn.TextSize = 14
		minusBtn.Text = "-"
		minusBtn.ZIndex = 22
		minusBtn.Parent = row
		local mnCorner = Instance.new("UICorner")
		mnCorner.CornerRadius = UDim.new(0, 6)
		mnCorner.Parent = minusBtn

		local plusBtn = Instance.new("TextButton")
		plusBtn.Size = UDim2.fromOffset(26, 26)
		plusBtn.Position = UDim2.new(1, -30, 0.5, -13)
		plusBtn.BackgroundColor3 = UITheme.Colors.CardWarm
		plusBtn.TextColor3 = UITheme.Colors.White
		plusBtn.Font = Enum.Font.GothamBold
		plusBtn.TextSize = 14
		plusBtn.Text = "+"
		plusBtn.ZIndex = 22
		plusBtn.Parent = row
		local plCorner = Instance.new("UICorner")
		plCorner.CornerRadius = UDim.new(0, 6)
		plCorner.Parent = plusBtn

		local function syncRow(): ()
			local vol, isMuted = AudioController.GetChannelState(ch.Key)
			local eff = if isMuted then 0 else vol
			pctLbl.Text = `{math.floor(eff * 100 + 0.5)}%`
			barFill.Size = UDim2.new(eff, 0, 1, 0)
			chMuteBtn.Text = if isMuted then "🔇" else "🔊"
			refreshAudioIcon()
		end

		chMuteBtn.Activated:Connect(function()
			AudioController.ToggleChannelMute(ch.Key)
			syncRow()
		end)
		minusBtn.Activated:Connect(function()
			local vol = AudioController.GetChannelState(ch.Key)
			AudioController.SetChannelVolume(ch.Key, vol - 0.1)
			syncRow()
		end)
		plusBtn.Activated:Connect(function()
			local vol = AudioController.GetChannelState(ch.Key)
			AudioController.SetChannelVolume(ch.Key, vol + 0.1)
			syncRow()
		end)

		syncRow()
	end

	audioBtn.Activated:Connect(function()
		mixerPanel.Visible = not mixerPanel.Visible
	end)

	-- Navegação Lateral Top-Grossing (Esquerda 2x2 Core compacta + Direita Meta recolhível — tela limpa!)
	local isTouch = DeviceController.IsTouchDevice()
	local coreButtons = {
		{ Icon = "🎒", Short = "Mochila", Key = "Inventory", Accent = UITheme.Colors.CyanTop },
		{ Icon = "⛵", Short = "Barcos", Key = "Boats", Accent = UITheme.Colors.EmeraldTop },
		{ Icon = "⚓", Short = "Sondas", Key = "Gear", Accent = UITheme.Colors.GoldTop },
		{ Icon = "🌟", Short = "Evoluir", Key = "SkillTree", Accent = UITheme.Colors.PurpleTop },
	}
	local metaButtons = {
		{ Icon = "💎", Short = "Loja", Key = "Shop", Accent = UITheme.Colors.GoldTop },
		{ Icon = "🎁", Short = "Prêmios", Key = "Rewards", Accent = UITheme.Colors.EmeraldTop },
		{ Icon = "🧭", Short = "Explorar", Key = "Explore", Accent = UITheme.Colors.PinkTop },
		{ Icon = "📖", Short = "Álbum", Key = "Catalog", Accent = UITheme.Colors.CyanTop },
		{ Icon = "🤝", Short = "Trocas", Key = "Trade", Accent = UITheme.Colors.BorderBrass },
	}

	local function buildIconTile(
		parent: Instance,
		item: { Icon: string, Short: string, Key: string, Accent: Color3 },
		tileW: number,
		tileH: number,
		onActivatedExtra: (() -> ())?
	): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = `NavTile_{item.Key}`
		btn.Size = UDim2.fromOffset(tileW, tileH)
		btn.BackgroundColor3 = SURFACE_DARK
		btn.BackgroundTransparency = 0.06
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.ZIndex = 4
		btn.Parent = parent
		UITheme.ApplyGlossyFrame(btn, 12, item.Accent, 2.0)
		UITheme.AddTopSheen(btn, 12)
		UITheme.AttachSpring(btn, true)

		local ico = Instance.new("TextLabel")
		ico.Size = UDim2.new(1, 0, 0.58, 0)
		ico.Position = UDim2.fromOffset(0, 2)
		ico.BackgroundTransparency = 1
		ico.Font = Enum.Font.FredokaOne
		ico.TextSize = if isTouch then 20 else 23
		ico.TextColor3 = UITheme.Colors.White
		ico.Text = item.Icon
		ico.Parent = btn

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -4, 0.36, 0)
		lbl.Position = UDim2.new(0, 2, 0.60, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextSize = if isTouch then 10 else 11
		lbl.TextColor3 = UITheme.Colors.White
		lbl.Text = item.Short
		lbl.Parent = btn
		UITheme.ApplyTextStroke(lbl, 1.3)

		btn.Activated:Connect(function()
			if onActivatedExtra then
				onActivatedExtra()
			end
			if item.Key == "Trade" or item.Key == "SkillTree" then
				openModal(item.Key)
			else
				toggleModal(item.Key)
			end
		end)
		return btn
	end

	-- 1. Grade 2x2 Esquerda (Ações Core — compacta e acima do Thumbstick no celular!)
	local coreW = if isTouch then 58 else 66
	local coreH = if isTouch then 52 else 58
	local coreNav = Instance.new("Frame")
	coreNav.Name = "CoreNavGrid"
	coreNav.Size = UDim2.fromOffset(coreW * 2 + 8, coreH * 2 + 8)
	coreNav.Position = if isTouch then UDim2.fromOffset(14, 102) else UDim2.new(0, 14, 0.5, -62)
	coreNav.BackgroundTransparency = 1
	coreNav.Parent = screenGui

	local coreGrid = Instance.new("UIGridLayout")
	coreGrid.CellSize = UDim2.fromOffset(coreW, coreH)
	coreGrid.CellPadding = UDim2.fromOffset(6, 6)
	coreGrid.SortOrder = Enum.SortOrder.LayoutOrder
	coreGrid.Parent = coreNav

	for idx, b in ipairs(coreButtons) do
		local tile = buildIconTile(coreNav, b, coreW, coreH, nil)
		tile.LayoutOrder = idx
	end

	-- 2. Barra Meta Direita Compacta & Recolhível (Loja, Prêmios, Explorar, Álbum, Trocas)
	local metaW = if isTouch then 54 else 62
	local metaH = if isTouch then 48 else 54
	local metaVisible = not isTouch

	local metaToggle = Instance.new("TextButton")
	metaToggle.Name = "MetaRailToggle"
	metaToggle.Size = UDim2.fromOffset(metaW, 24)
	metaToggle.Position = if isTouch
		then UDim2.new(1, -(metaW + 14), 0, 74)
		else UDim2.new(1, -(metaW + 14), 0.5, -162)
	metaToggle.BackgroundColor3 = SURFACE_DARK
	metaToggle.BackgroundTransparency = 0.08
	metaToggle.Font = Enum.Font.FredokaOne
	metaToggle.TextSize = 11
	metaToggle.TextColor3 = UITheme.Colors.GoldTop
	metaToggle.Text = if metaVisible then "▲ Menu" else "▼ Menu"
	metaToggle.AutoButtonColor = false
	metaToggle.Parent = screenGui
	UITheme.ApplyGlossyFrame(metaToggle, 8, UITheme.Colors.BorderBrass, 1.8)
	UITheme.AttachSpring(metaToggle, true)

	local metaRail = Instance.new("Frame")
	metaRail.Name = "MetaNavRail"
	metaRail.Size = UDim2.fromOffset(metaW, (metaH + 6) * #metaButtons)
	metaRail.Position = if isTouch
		then UDim2.new(1, -(metaW + 14), 0, 102)
		else UDim2.new(1, -(metaW + 14), 0.5, -132)
	metaRail.BackgroundTransparency = 1
	metaRail.Visible = metaVisible
	metaRail.Parent = screenGui

	local metaLayout = Instance.new("UIListLayout")
	metaLayout.Padding = UDim.new(0, 6)
	metaLayout.SortOrder = Enum.SortOrder.LayoutOrder
	metaLayout.Parent = metaRail

	for idx, b in ipairs(metaButtons) do
		local tile = buildIconTile(metaRail, b, metaW, metaH, function()
			if isTouch then
				metaVisible = false
				metaRail.Visible = false
				metaToggle.Text = "▼ Menu"
			end
		end)
		tile.LayoutOrder = idx
	end

	metaToggle.Activated:Connect(function()
		metaVisible = not metaVisible
		metaRail.Visible = metaVisible
		metaToggle.Text = if metaVisible then "▲ Menu" else "▼ Menu"
	end)

	-- 3. Popup Soft-Paywall transparente para "Vender Tudo" em alto-mar (Mercador Portátil 149 R$)
	local rsModal = Instance.new("Frame")
	rsModal.Name = "RemoteSellPromptModal"
	rsModal.AnchorPoint = Vector2.new(0.5, 0.5)
	rsModal.Size = UDim2.fromOffset(370, 214)
	rsModal.Position = UDim2.fromScale(0.5, 0.5)
	rsModal.Visible = false
	rsModal.ZIndex = 24
	rsModal.Parent = screenGui
	UITheme.ApplyNauticalPanelTexture(rsModal, 18)
	remoteSellModal = rsModal

	local rsTitle = Instance.new("TextLabel")
	rsTitle.Size = UDim2.new(1, -24, 0, 36)
	rsTitle.Position = UDim2.fromOffset(12, 12)
	rsTitle.BackgroundTransparency = 1
	rsTitle.Font = Enum.Font.FredokaOne
	rsTitle.TextSize = 18
	rsTitle.TextColor3 = UITheme.Colors.GoldTop
	rsTitle.Text = "⛵ Mercador Portátil"
	rsTitle.Parent = rsModal
	UITheme.ApplyTextStroke(rsTitle, 1.8)

	local rsDesc = Instance.new("TextLabel")
	rsDesc.Size = UDim2.new(1, -32, 0, 82)
	rsDesc.Position = UDim2.fromOffset(16, 52)
	rsDesc.BackgroundTransparency = 1
	rsDesc.TextWrapped = true
	rsDesc.Font = Enum.Font.GothamBold
	rsDesc.TextSize = 13
	rsDesc.TextColor3 = UITheme.Colors.White
	rsDesc.Text =
		"Mochila cheia em alto-mar? Com o Passe Mercador Portátil você vende todas as relíquias de qualquer lugar do oceano sem precisar voltar ao cais!\n\n(No Mercador do Porto de Solis a venda continua 100% grátis.)"
	rsDesc.Parent = rsModal

	UITheme.MakeGlossyButton(
		rsModal,
		"DESBLOQUEAR · 149 R$",
		UITheme.Colors.GoldTop,
		UITheme.Colors.GoldBot,
		UDim2.fromOffset(204, 42),
		UDim2.new(0, 18, 1, -56),
		function()
			rsModal.Visible = false
			Remotes.Get("MonetizationAction"):FireServer("BuyPass", "RemoteSell")
		end,
		13
	)

	UITheme.MakeGlossyButton(
		rsModal,
		"Voltar",
		UITheme.Colors.CardWarm,
		UITheme.Colors.SurfaceWoodBot,
		UDim2.fromOffset(116, 42),
		UDim2.new(1, -134, 1, -56),
		function()
			rsModal.Visible = false
		end,
		13
	)

	-- Botão rápido ergonômico "⛵ Barco" Náutico Glossy (PC + Mobile)
	local quickBoatBtn = Instance.new("TextButton")
	quickBoatBtn.Name = "QuickBoatButton"
	quickBoatBtn.Size = if isTouch then UDim2.fromOffset(78, 42) else UDim2.fromOffset(92, 46)
	quickBoatBtn.Position = if isTouch
		then UDim2.new(0.5, -170, 1, -66)
		else UDim2.new(0.5, -210, 1, -72)
	quickBoatBtn.BackgroundColor3 = SURFACE_DARK
	quickBoatBtn.BackgroundTransparency = 0.06
	quickBoatBtn.TextColor3 = UITheme.Colors.White
	quickBoatBtn.Font = Enum.Font.FredokaOne
	quickBoatBtn.TextSize = if isTouch then 12 else 14
	quickBoatBtn.Text = "⛵ Barco"
	quickBoatBtn.Parent = screenGui
	UITheme.ApplyGlossyFrame(quickBoatBtn, 21, UITheme.Colors.CyanTop, 2.2)
	UITheme.ApplyTextStroke(quickBoatBtn, 1.5)
	UITheme.AttachSpring(quickBoatBtn, true)
	quickBoatBtn.Activated:Connect(function()
		Remotes.Get("BoatAction"):FireServer("ToggleSpawn")
	end)

	-- Modal Náutico 100% Responsivo (Madeira Naval + Latão + Rebites — nunca corta no celular!)
	local modal = Instance.new("Frame")
	modal.Name = "MainModal"
	modal.Visible = false
	modal.Parent = screenGui
	UITheme.ApplyResponsiveModal(modal, 540, 420)
	UITheme.ApplyNauticalPanelTexture(modal, 18)
	modalFrame = modal

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -62, 0, 42)
	title.Position = UDim2.fromOffset(18, 6)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 17
	title.TextColor3 = UITheme.Colors.GoldTop
	title.ZIndex = 3
	title.Parent = modal
	UITheme.ApplyTextStroke(title, 1.8)
	modalTitle = title

	UITheme.MakeGlossyButton(
		modal,
		"X",
		UITheme.Colors.DangerTop,
		UITheme.Colors.DangerBot,
		UDim2.fromOffset(34, 34),
		UDim2.new(1, -44, 0, 10),
		function()
			modal.Visible = false
			activeModal = nil
		end,
		16
	)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -24, 1, -60)
	scroll.Position = UDim2.fromOffset(12, 50)
	scroll.BackgroundTransparency = 1
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.Colors.BorderBrass
	scroll.ZIndex = 3
	scroll.Parent = modal
	modalScroll = scroll
	ensureListLayout()
end

function HUDController.Init(): ()
	-- Sem dependências síncronas
end

function HUDController.Start(): ()
	buildHud()
	StateController.OnChanged(refreshTopHud)
	refreshTopHud()
end

return HUDController
