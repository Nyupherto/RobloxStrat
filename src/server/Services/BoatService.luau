--!strict

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BoatsConfig = require(ReplicatedStorage.Shared.Config.BoatsConfig)
local SkillTreeConfig = require(ReplicatedStorage.Shared.Config.SkillTreeConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local DataService = require(script.Parent.DataService)

type ActiveBoat = {
	Model: Model,
	Hull: BasePart,
	Seat: VehicleSeat,
	CargoLabel: TextLabel?,
	LinearVel: LinearVelocity,
	AlignOri: AlignOrientation,
	Yaw: number,
	WakeEmitter: ParticleEmitter?,
	Def: BoatsConfig.BoatDef,
}

local BoatService = {}

local BOAT_TAG = "AbyssalBoat"
local BOAT_COLLISION_GROUP = "PlayerBoat"
local GATE_COLLISION_GROUP = "BiomeGate"
local WATER_SURFACE_Y = 0.55
local CARGO_INTERACT_RANGE = 30

local function setupBoatCollisionGroups(): ()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(BOAT_COLLISION_GROUP)
	end)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GATE_COLLISION_GROUP)
	end)
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(
			BOAT_COLLISION_GROUP,
			GATE_COLLISION_GROUP,
			false
		)
	end)
end

local activeBoats: { [Player]: ActiveBoat } = {}
local passChecker: ((player: Player, passKey: string) -> boolean)? = nil

local function countMap(t: { [string]: any }): number
	local n = 0
	for _ in pairs(t) do
		n += 1
	end
	return n
end

local function getEffectiveCargoCap(player: Player, def: BoatsConfig.BoatDef): number
	local data = DataService.GetData(player)
	local bonuses = if data
		then SkillTreeConfig.ComputeBonuses(data.Progression.UnlockedSkills)
		else SkillTreeConfig.ComputeBonuses(nil)
	return def.CargoCapacity + bonuses.BoatCargoBonus
end

local function updateBoatCargoLabel(player: Player): ()
	local boat = activeBoats[player]
	local data = DataService.GetData(player)
	if not boat or not boat.CargoLabel or not data then
		return
	end
	local used = countMap(data.Inventory.BoatCargo)
	local cap = getEffectiveCargoCap(player, boat.Def)
	boat.CargoLabel.Text = `📦 Clique: {used}/{cap}`
end

local function isNearOwnBoat(player: Player): boolean
	local boat = activeBoats[player]
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not boat or not boat.Hull.Parent or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - boat.Hull.Position).Magnitude <= CARGO_INTERACT_RANGE
end

function BoatService.SetPassChecker(fn: (player: Player, passKey: string) -> boolean): ()
	passChecker = fn
end

local function hasFastBoatPass(player: Player): boolean
	if passChecker then
		return passChecker(player, "FastBoatTeleport")
	end
	local data = DataService.GetData(player)
	return data ~= nil and data.Entitlements.GiftedPasses.FastBoatTeleport == true
end

local function isWaterAt(pos: Vector3, ignoreChar: Instance?): boolean
	-- 1. Confirma voxels reais de água no terreno
	local region = Region3.new(pos - Vector3.new(3, 6, 3), pos + Vector3.new(3, 4, 3))
		:ExpandToGrid(4)
	local materials = workspace.Terrain:ReadVoxels(region, 4)
	local size = materials.Size
	local hasWater = false
	local blockedAbove = false
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				local mat = materials[x][y][z]
				if mat == Enum.Material.Water then
					hasWater = true
				elseif y >= size.Y and mat ~= Enum.Material.Air and mat ~= Enum.Material.Water then
					blockedAbove = true
				end
			end
		end
	end
	if not hasWater or blockedAbove then
		return false
	end

	-- 2. Rejeita qualquer ponto com píer, cais, balsa ou obstáculo acima/ao redor do casco!
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = if ignoreChar then { ignoreChar } else {}
	local blockingParts = workspace:GetPartBoundsInBox(
		CFrame.new(pos.X, pos.Y + 4.0, pos.Z),
		Vector3.new(13, 10, 20),
		overlapParams
	)
	for _, p in ipairs(blockingParts) do
		if p.CanCollide and p.Transparency < 0.95 then
			return false
		end
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = if ignoreChar then { ignoreChar } else {}
	rayParams.IgnoreWater = true
	local roofHit =
		workspace:Raycast(Vector3.new(pos.X, 26, pos.Z), Vector3.new(0, -26, 0), rayParams)
	if roofHit and roofHit.Instance.CanCollide then
		return false
	end

	return true
end

local function findWaterSpawnCFrame(player: Player): CFrame
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		local dir = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)
		local right = dir:Cross(Vector3.new(0, 1, 0)).Unit

		local offsets = {
			dir * 18,
			dir * 28,
			dir * 42,
			right * 22,
			-right * 22,
			dir * 20 + right * 18,
			dir * 20 - right * 18,
			-dir * 24,
		}
		for _, offset in ipairs(offsets) do
			local candidate =
				Vector3.new(root.Position.X + offset.X, WATER_SURFACE_Y, root.Position.Z + offset.Z)
			if isWaterAt(candidate, character) then
				return CFrame.lookAt(candidate, candidate + dir)
			end
		end
	end

	-- Fallback garantido em mar aberto limpo ao lado do Cais (nunca sob o píer!)
	return CFrame.lookAt(
		Vector3.new(28, WATER_SURFACE_Y, -38),
		Vector3.new(28, WATER_SURFACE_Y, -56)
	)
end

local function weldParts(part0: BasePart, part1: BasePart): ()
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part1
end

local function despawnBoat(player: Player): ()
	local existing = activeBoats[player]
	if existing then
		if existing.Model.Parent then
			existing.Model:Destroy()
		end
		activeBoats[player] = nil
	end
end

local function buildBoatModel(player: Player, def: BoatsConfig.BoatDef, spawnCF: CFrame): ActiveBoat
	local model = Instance.new("Model")
	model.Name = `Boat_{player.UserId}`
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("BoatId", def.Id)
	CollectionService:AddTag(model, BOAT_TAG)

	local hullColor = Color3.fromHex(def.HullColorHex)
	local deckColor = Color3.fromHex(def.DeckColorHex)
	local accentColor = Color3.fromHex(def.AccentColorHex)
	local sz = def.DeckSize

	-- Casco principal (PrimaryPart com física suave sobre a água)
	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = Vector3.new(sz.X, sz.Y + 0.8, sz.Z)
	hull.CFrame = spawnCF
	hull.Color = hullColor
	hull.Material = if def.Id == "WoodSkiff"
		then Enum.Material.WoodPlanks
		else Enum.Material.SmoothPlastic
	hull.TopSurface = Enum.SurfaceType.Smooth
	hull.BottomSurface = Enum.SurfaceType.Smooth
	hull.CustomPhysicalProperties = PhysicalProperties.new(0.45, 0.3, 0.1, 1, 1)
	hull.Parent = model
	CollectionService:AddTag(hull, BOAT_TAG)
	model.PrimaryPart = hull

	-- Deque superior antiderrapante (onde o jogador pode ficar de pé e lançar a sonda!)
	local deck = Instance.new("Part")
	deck.Name = "Deck"
	deck.Size = Vector3.new(sz.X - 0.6, 0.45, sz.Z - 0.8)
	deck.CFrame = spawnCF * CFrame.new(0, (sz.Y + 0.8) * 0.5 + 0.15, 0)
	deck.Color = deckColor
	deck.Material = if def.Id == "WoodSkiff" then Enum.Material.WoodPlanks else Enum.Material.Marble
	deck.Massless = true
	deck.Parent = model
	CollectionService:AddTag(deck, BOAT_TAG)
	weldParts(hull, deck)

	-- Proa afilada em cunha (WedgePart apontando para -Z)
	local bow = Instance.new("WedgePart")
	bow.Name = "Bow"
	bow.Size = Vector3.new(sz.X * 0.86, sz.Y + 0.9, sz.Z * 0.30)
	bow.CFrame = spawnCF
		* CFrame.new(0, 0.15, -sz.Z * 0.5 - sz.Z * 0.14)
		* CFrame.Angles(0, math.rad(180), 0)
	bow.Color = hullColor
	bow.Material = hull.Material
	bow.Massless = true
	bow.Parent = model
	CollectionService:AddTag(bow, BOAT_TAG)
	weldParts(hull, bow)

	-- Bordas laterais (gunwales) + friso luminoso de acento
	for _, side in ipairs({ -1, 1 }) do
		local rail = Instance.new("Part")
		rail.Name = if side < 0 then "LeftRail" else "RightRail"
		rail.Size = Vector3.new(0.55, 1.15, sz.Z)
		rail.CFrame = spawnCF * CFrame.new(side * (sz.X * 0.5 - 0.25), (sz.Y + 0.8) * 0.5 + 0.5, 0)
		rail.Color = hullColor
		rail.Material = hull.Material
		rail.Massless = true
		rail.Parent = model
		CollectionService:AddTag(rail, BOAT_TAG)
		weldParts(hull, rail)

		local trim = Instance.new("Part")
		trim.Name = "AccentTrim"
		trim.Size = Vector3.new(0.22, 0.26, sz.Z * 0.92)
		trim.CFrame = spawnCF * CFrame.new(side * (sz.X * 0.5 + 0.05), 0.35, 0)
		trim.Color = accentColor
		trim.Material = Enum.Material.Neon
		trim.CanCollide = false
		trim.Massless = true
		trim.Parent = model
		weldParts(hull, trim)
	end

	-- Lanterna / Farol de proa
	local lantern = Instance.new("Part")
	lantern.Name = "BowLantern"
	lantern.Shape = Enum.PartType.Ball
	lantern.Size = Vector3.new(0.9, 0.9, 0.9)
	lantern.CFrame = spawnCF * CFrame.new(0, (sz.Y + 0.8) * 0.5 + 1.15, -sz.Z * 0.5 - 0.6)
	lantern.Color = accentColor
	lantern.Material = Enum.Material.Neon
	lantern.CanCollide = false
	lantern.Massless = true
	lantern.Parent = model
	weldParts(hull, lantern)

	local bowLight = Instance.new("PointLight")
	bowLight.Color = accentColor
	bowLight.Range = 22
	bowLight.Brightness = 1.1
	bowLight.Parent = lantern

	-- Emissor de espuma traseira (rastro dinâmico quando em movimento)
	local wakePart = Instance.new("Part")
	wakePart.Name = "WakeEmitterPart"
	wakePart.Size = Vector3.new(sz.X * 0.7, 0.4, 0.6)
	wakePart.CFrame = spawnCF * CFrame.new(0, 0, sz.Z * 0.52)
	wakePart.Transparency = 1
	wakePart.CanCollide = false
	wakePart.Massless = true
	wakePart.Parent = model
	weldParts(hull, wakePart)

	local wake = Instance.new("ParticleEmitter")
	wake.Color = ColorSequence.new(Color3.fromRGB(224, 242, 254), accentColor)
	wake.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(1, 2.4),
	})
	wake.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	wake.Lifetime = NumberRange.new(0.45, 0.85)
	wake.Speed = NumberRange.new(2, 6)
	wake.Rate = 0
	wake.Parent = wakePart

	-- Assento de pilotagem (PC WASD + Mobile Thumbstick automático do VehicleSeat!)
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2.2, 0.8, 2.2)
	seat.CFrame = spawnCF * CFrame.new(0, (sz.Y + 0.8) * 0.5 + 0.75, sz.Z * 0.14)
	seat.Color = Color3.fromRGB(30, 41, 59)
	seat.Material = Enum.Material.Fabric
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = def.MaxSpeed
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.Massless = true
	seat.Parent = model
	CollectionService:AddTag(seat, BOAT_TAG)
	weldParts(hull, seat)

	-- Baú de Carga físico na proa do barco (armazena relíquias extras para levar ao Porto!)
	local chest = Instance.new("Part")
	chest.Name = "BoatCargoChest"
	chest.Size = Vector3.new(2.8, 1.8, 2.0)
	chest.CFrame = spawnCF * CFrame.new(0, (sz.Y + 0.8) * 0.5 + 1.1, -sz.Z * 0.24)
	chest.Color = Color3.fromRGB(118, 72, 34)
	chest.Material = Enum.Material.WoodPlanks
	chest.Massless = true
	chest.Parent = model
	CollectionService:AddTag(chest, BOAT_TAG)
	weldParts(hull, chest)

	local chestBand = Instance.new("Part")
	chestBand.Name = "ChestGoldBand"
	chestBand.Size = Vector3.new(2.9, 0.32, 2.1)
	chestBand.CFrame = chest.CFrame * CFrame.new(0, 0.45, 0)
	chestBand.Color = Color3.fromRGB(250, 204, 21)
	chestBand.Material = Enum.Material.Metal
	chestBand.CanCollide = false
	chestBand.Massless = true
	chestBand.Parent = model
	weldParts(hull, chestBand)

	local cargoGui = Instance.new("BillboardGui")
	cargoGui.Size = UDim2.fromOffset(132, 30)
	cargoGui.StudsOffset = Vector3.new(0, 2.2, 0)
	cargoGui.MaxDistance = 26
	cargoGui.AlwaysOnTop = false
	cargoGui.Parent = chest

	local cargoLbl = Instance.new("TextLabel")
	cargoLbl.Size = UDim2.fromScale(1, 1)
	cargoLbl.BackgroundColor3 = Color3.fromRGB(46, 30, 20)
	cargoLbl.BackgroundTransparency = 0.15
	cargoLbl.Font = Enum.Font.FredokaOne
	cargoLbl.TextSize = 12
	cargoLbl.TextColor3 = Color3.fromRGB(253, 224, 71)
	cargoLbl.Text = `📦 Clique: 0/{getEffectiveCargoCap(player, def)}`
	cargoLbl.Parent = cargoGui
	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(0, 8)
	cCorner.Parent = cargoLbl
	local cStroke = Instance.new("UIStroke")
	cStroke.Color = Color3.fromRGB(224, 178, 84)
	cStroke.Thickness = 1.6
	cStroke.Parent = cargoLbl

	-- ClickDetector direto no Baú! (Nunca rouba [E] de portões, nunca polui a câmera de longe!)
	local chestHoverBox = Instance.new("SelectionBox")
	chestHoverBox.Name = "ChestHoverBox"
	chestHoverBox.Adornee = chest
	chestHoverBox.Color3 = Color3.fromRGB(253, 224, 71)
	chestHoverBox.LineThickness = 0.05
	chestHoverBox.Visible = false
	chestHoverBox.Parent = chest

	local clickDetector = Instance.new("ClickDetector")
	clickDetector.Name = "BoatCargoClick"
	clickDetector.MaxActivationDistance = 28
	clickDetector.Parent = chest

	clickDetector.MouseHoverEnter:Connect(function(hoverPlayer: Player)
		if hoverPlayer == player then
			chestHoverBox.Visible = true
		end
	end)
	clickDetector.MouseHoverLeave:Connect(function(hoverPlayer: Player)
		if hoverPlayer == player then
			chestHoverBox.Visible = false
		end
	end)

	clickDetector.MouseClick:Connect(function(triggerPlayer: Player)
		if triggerPlayer ~= player then
			return
		end
		local pData = DataService.GetData(player)
		if not pData then
			return
		end
		local cap = getEffectiveCargoCap(player, def)
		local invCount = DataService.CountRelics(player)
		local cargoCount = countMap(pData.Inventory.BoatCargo)
		local nearPort = hull.Position.Z > -70

		-- Perto do Porto com espaço na mochila -> retira do barco p/ vender! Em alto mar -> guarda no barco!
		if nearPort and cargoCount > 0 and invCount < pData.Inventory.MaxRelics then
			local moved = 0
			for guid, relic in pairs(pData.Inventory.BoatCargo) do
				if DataService.CountRelics(player) >= pData.Inventory.MaxRelics then
					break
				end
				pData.Inventory.Relics[guid] = relic
				pData.Inventory.BoatCargo[guid] = nil
				moved += 1
			end
			if moved > 0 then
				DataService.SyncSection(player, "Inventory")
				updateBoatCargoLabel(player)
				Remotes.Get("FeedbackCue")
					:FireClient(player, { Kind = "CargoTransfer", Intensity = 0.8 })
				Remotes.Get("SalvageResult"):FireClient(player, {
					Status = "Success",
					Message = `📦 Retirou {moved} relíquia(s) do Baú do Barco p/ sua Mochila! Leve ao Mercador.`,
				})
			end
		elseif invCount > 0 and cargoCount < cap then
			local moved = 0
			for guid, relic in pairs(pData.Inventory.Relics) do
				if countMap(pData.Inventory.BoatCargo) >= cap then
					break
				end
				if not relic.Locked then
					pData.Inventory.BoatCargo[guid] = relic
					pData.Inventory.Relics[guid] = nil
					if pData.Inventory.EquippedRelicGuid == guid then
						pData.Inventory.EquippedRelicGuid = nil
					end
					moved += 1
				end
			end
			if moved > 0 then
				DataService.SetTutorialStep(player, 5)
				DataService.SyncSection(player, "Inventory")
				updateBoatCargoLabel(player)
				Remotes.Get("FeedbackCue")
					:FireClient(player, { Kind = "CargoTransfer", Intensity = 0.8 })
				Remotes.Get("SalvageResult"):FireClient(player, {
					Status = "Success",
					Message = `📦 Guardou {moved} relíquia(s) no Baú do Barco ({countMap(
						pData.Inventory.BoatCargo
					)}/{cap})!`,
				})
			else
				Remotes.Get("SalvageResult"):FireClient(player, {
					Status = "Error",
					Message = "Nenhuma relíquia desbloqueada para guardar (ou baú cheio).",
				})
			end
		else
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Info",
				Message = `📦 Baú do Barco: {cargoCount}/{cap} · Mochila: {invCount}/{pData.Inventory.MaxRelics}.`,
			})
		end
	end)

	-- Attachments & Constraints para deslizar suave sobre a superfície da água (Y fixo, sem virar!)
	local centerAtt = Instance.new("Attachment")
	centerAtt.Name = "BoatPhysicsAtt"
	centerAtt.Parent = hull

	local alignPos = Instance.new("AlignPosition")
	alignPos.Mode = Enum.PositionAlignmentMode.OneAttachment
	alignPos.Attachment0 = centerAtt
	alignPos.Position = Vector3.new(0, WATER_SURFACE_Y, 0)
	alignPos.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	alignPos.MaxAxesForce = Vector3.new(0, 1e6, 0) -- Só trava o eixo Y na superfície da água!
	alignPos.Responsiveness = 18
	alignPos.Parent = hull

	local linearVel = Instance.new("LinearVelocity")
	linearVel.Attachment0 = centerAtt
	linearVel.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	linearVel.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	linearVel.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	linearVel.MaxForce = 5e5
	linearVel.PlaneVelocity = Vector2.zero
	linearVel.Parent = hull

	-- Estabilizador absoluto via AlignOrientation (Pitch=0, Roll=0 sempre — IMPOSSÍVEL dar pirueta!)
	local _, initYaw, _ = spawnCF:ToOrientation()
	local alignOri = Instance.new("AlignOrientation")
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = centerAtt
	alignOri.CFrame = CFrame.Angles(0, initYaw, 0)
	alignOri.MaxTorque = 1e6
	alignOri.Responsiveness = 35
	alignOri.Parent = hull

	-- Coloca todas as peças do barco no grupo "PlayerBoat" (não trava na barreira server-side do portal!)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.CollisionGroup = BOAT_COLLISION_GROUP
		end
	end

	local boatFolder = workspace:FindFirstChild("AbyssalBoats")
	if not boatFolder then
		local created = Instance.new("Folder")
		created.Name = "AbyssalBoats"
		created.Parent = workspace
		boatFolder = created
	end
	model.Parent = boatFolder

	-- Define dono da rede no servidor para que o Heartbeat controle a física com suavidade e anti-exploit
	pcall(function()
		hull:SetNetworkOwner(nil)
	end)

	return {
		Model = model,
		Hull = hull,
		Seat = seat,
		CargoLabel = cargoLbl,
		LinearVel = linearVel,
		AlignOri = alignOri,
		Yaw = initYaw,
		WakeEmitter = wake,
		Def = def,
	}
end

local function spawnBoatForPlayer(player: Player): ()
	local data = DataService.GetData(player)
	if not data then
		return
	end

	if activeBoats[player] then
		despawnBoat(player)
		Remotes.Get("SalvageResult"):FireClient(player, {
			Status = "Info",
			Message = "⛵ Barco recolhido para a marina.",
		})
		return
	end

	local boatId = data.Inventory.EquippedBoat
	local def = if type(boatId) == "string" and data.Inventory.Boats[boatId]
		then BoatsConfig.ById[boatId]
		else nil
	if not def then
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.8 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Status = "Error",
			Message = "⛵ Você ainda não possui barco! Junte 150💰 e compre o Bote do Pescador em '⛵ Barcos'.",
		})
		return
	end

	local spawnCF = findWaterSpawnCFrame(player)
	local active = buildBoatModel(player, def, spawnCF)
	activeBoats[player] = active
	updateBoatCargoLabel(player)

	-- Posiciona o jogador diretamente no assento do barco para navegar na hora!
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid and humanoid.Health > 0 then
		task.defer(function()
			if active.Seat.Parent and humanoid.Parent then
				active.Seat:Sit(humanoid)
			end
		end)
	end

	Remotes.Get("SalvageResult"):FireClient(player, {
		Status = "Info",
		Message = `⛵ {def.Name} lançado! Use WASD/Joystick para navegar e Pule no deque para pescar.`,
	})
end

local function onBoatAction(player: Player, action: unknown, payload: unknown): ()
	if type(action) ~= "string" then
		return
	end
	if not RateLimiter.Check(player, "BoatAction", 0.35) then
		return
	end

	local data = DataService.GetData(player)
	if not data then
		return
	end

	if action == "ToggleSpawn" or action == "Spawn" then
		spawnBoatForPlayer(player)
	elseif action == "Despawn" then
		despawnBoat(player)
	elseif action == "Buy" and type(payload) == "string" then
		local def = BoatsConfig.ById[payload]
		if not def then
			return
		end
		if data.Inventory.Boats[def.Id] then
			data.Inventory.EquippedBoat = def.Id
			DataService.SyncSection(player, "Inventory")
			return
		end
		if not DataService.SpendCurrency(player, "Coins", def.PriceCoins, "BuyBoat", def.Id) then
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = `Moedas insuficientes para {def.Name} ({def.PriceCoins}💰).`,
			})
			return
		end
		data.Inventory.Boats[def.Id] = true
		data.Inventory.EquippedBoat = def.Id
		DataService.SetTutorialStep(player, 4)
		DataService.SyncSection(player, "Inventory")
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Status = "Info",
			Message = `⛵ Você comprou e equipou: {def.Name}! Clique em ⛵ Barco para navegar.`,
		})
	elseif action == "Equip" and type(payload) == "string" then
		if data.Inventory.Boats[payload] then
			data.Inventory.EquippedBoat = payload
			DataService.SyncSection(player, "Inventory")
			if activeBoats[player] then
				despawnBoat(player)
				spawnBoatForPlayer(player)
			end
		end
	elseif action == "StoreAll" or action == "StoreRelic" then
		if not isNearOwnBoat(player) then
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = "⛵ Aproxime-se do seu barco lançado na água para guardar carga no Baú!",
			})
			return
		end
		local boat = activeBoats[player]
		if not boat then
			return
		end
		local cap = getEffectiveCargoCap(player, boat.Def)
		local moved = 0
		if action == "StoreRelic" and type(payload) == "string" then
			local relic = data.Inventory.Relics[payload]
			if relic and not relic.Locked and countMap(data.Inventory.BoatCargo) < cap then
				data.Inventory.BoatCargo[payload] = relic
				data.Inventory.Relics[payload] = nil
				if data.Inventory.EquippedRelicGuid == payload then
					data.Inventory.EquippedRelicGuid = nil
				end
				moved = 1
			end
		else
			for guid, relic in pairs(data.Inventory.Relics) do
				if countMap(data.Inventory.BoatCargo) >= cap then
					break
				end
				if not relic.Locked then
					data.Inventory.BoatCargo[guid] = relic
					data.Inventory.Relics[guid] = nil
					if data.Inventory.EquippedRelicGuid == guid then
						data.Inventory.EquippedRelicGuid = nil
					end
					moved += 1
				end
			end
		end
		if moved > 0 then
			DataService.SetTutorialStep(player, 5)
			DataService.SyncSection(player, "Inventory")
			updateBoatCargoLabel(player)
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Info",
				Message = `📦 Guardou {moved} relíquia(s) no Baú do Barco ({countMap(
					data.Inventory.BoatCargo
				)}/{cap})!`,
			})
		else
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = `Baú do Barco cheio ({countMap(data.Inventory.BoatCargo)}/{cap}) ou mochila vazia.`,
			})
		end
	elseif action == "TakeAll" or action == "TakeRelic" then
		if not isNearOwnBoat(player) then
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = "⛵ Aproxime-se do seu barco para retirar relíquias do Baú!",
			})
			return
		end
		local moved = 0
		if action == "TakeRelic" and type(payload) == "string" then
			local relic = data.Inventory.BoatCargo[payload]
			if relic and DataService.CountRelics(player) < data.Inventory.MaxRelics then
				data.Inventory.Relics[payload] = relic
				data.Inventory.BoatCargo[payload] = nil
				moved = 1
			end
		else
			for guid, relic in pairs(data.Inventory.BoatCargo) do
				if DataService.CountRelics(player) >= data.Inventory.MaxRelics then
					break
				end
				data.Inventory.Relics[guid] = relic
				data.Inventory.BoatCargo[guid] = nil
				moved += 1
			end
		end
		if moved > 0 then
			DataService.SyncSection(player, "Inventory")
			updateBoatCargoLabel(player)
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Info",
				Message = `📦 Retirou {moved} relíquia(s) do Barco para a Mochila! Agora leve ao Mercador.`,
			})
		else
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = "Mochila cheia! Venda primeiro no Mercador e volte ao barco para pegar o resto.",
			})
		end
	end
end

function BoatService.Init(): ()
	setupBoatCollisionGroups()
	Remotes.Get("BoatAction").OnServerEvent:Connect(onBoatAction)
	Players.PlayerRemoving:Connect(despawnBoat)
end

function BoatService.Start(): ()
	RunService.Heartbeat:Connect(function(dt: number)
		for player, boat in pairs(activeBoats) do
			if not boat.Model.Parent or not boat.Hull.Parent then
				activeBoats[player] = nil
				continue
			end

			local occupant = boat.Seat.Occupant
			if occupant then
				local throttle = boat.Seat.ThrottleFloat
				local steer = boat.Seat.SteerFloat
				local pData = DataService.GetData(player)
				local skillBonuses = if pData
					then SkillTreeConfig.ComputeBonuses(pData.Progression.UnlockedSkills)
					else SkillTreeConfig.ComputeBonuses(nil)
				local speedMult = (if hasFastBoatPass(player) then 1.40 else 1.0)
					* (1 + skillBonuses.BoatSpeedMult)
				local targetSpeed = boat.Def.MaxSpeed * speedMult * throttle

				-- Gira suavemente apenas no eixo Y (Yaw) mantendo Pitch=0 e Roll=0!
				boat.Yaw -= steer * boat.Def.TurnSpeed * dt
				boat.AlignOri.CFrame = CFrame.Angles(0, boat.Yaw, 0)

				local dir = (CFrame.Angles(0, boat.Yaw, 0)).LookVector
				local flatDir = Vector3.new(dir.X, 0, dir.Z)
				if flatDir.Magnitude > 0.01 then
					flatDir = flatDir.Unit
				else
					flatDir = Vector3.new(0, 0, -1)
				end

				-- Barreira lógica por jogador no servidor: bloqueia bioma trancado e libera bioma desbloqueado!
				local probeDist = math.max(14, math.abs(targetSpeed) * 0.35)
				local probeDir = if targetSpeed >= 0 then flatDir else -flatDir
				local nextPos = boat.Hull.Position + probeDir * probeDist
				local nextZone = ZonesConfig.GetZoneAtPosition(nextPos)
				local data = DataService.GetData(player)
				if
					data
					and not data.Progression.UnlockedZones[nextZone.Id]
					and math.abs(targetSpeed) > 0.1
				then
					targetSpeed = 0
				end

				local velVec = flatDir * targetSpeed
				boat.LinearVel.PlaneVelocity = Vector2.new(velVec.X, velVec.Z)

				if boat.WakeEmitter then
					boat.WakeEmitter.Rate = if math.abs(targetSpeed) > 5 then 28 else 0
				end
			else
				-- Freio suave e estável na água quando ninguém está no leme
				boat.LinearVel.PlaneVelocity = Vector2.zero
				boat.AlignOri.CFrame = CFrame.Angles(0, boat.Yaw, 0)
				if boat.WakeEmitter then
					boat.WakeEmitter.Rate = 0
				end
			end
		end
	end)
end

return BoatService
