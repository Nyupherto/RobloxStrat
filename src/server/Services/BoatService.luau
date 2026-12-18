--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BoatsConfig = require(ReplicatedStorage.Shared.Config.BoatsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local DataService = require(script.Parent.DataService)

type ActiveBoat = {
	Model: Model,
	Hull: BasePart,
	Seat: VehicleSeat,
	LinearVel: LinearVelocity,
	AngularVel: AngularVelocity,
	WakeEmitter: ParticleEmitter?,
	Def: BoatsConfig.BoatDef,
}

local BoatService = {}

local BOAT_TAG = "AbyssalBoat"
local WATER_SURFACE_Y = 0.55

local activeBoats: { [Player]: ActiveBoat } = {}
local passChecker: ((player: Player, passKey: string) -> boolean)? = nil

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

local function isWaterAt(pos: Vector3): boolean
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
	return hasWater and not blockedAbove
end

local function findWaterSpawnCFrame(player: Player): CFrame
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		local dir = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)
		local right = dir:Cross(Vector3.new(0, 1, 0)).Unit

		local offsets = {
			dir * 16,
			dir * 26,
			dir * 38,
			right * 18,
			-right * 18,
			-dir * 20,
		}
		for _, offset in ipairs(offsets) do
			local candidate =
				Vector3.new(root.Position.X + offset.X, WATER_SURFACE_Y, root.Position.Z + offset.Z)
			if isWaterAt(candidate) then
				return CFrame.lookAt(candidate, candidate + dir)
			end
		end
	end

	-- Fallback seguro: doca de lançamento na Baía Dourada em frente ao Cais Central
	return CFrame.lookAt(
		Vector3.new(18, WATER_SURFACE_Y, -24),
		Vector3.new(18, WATER_SURFACE_Y, -40)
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

	local angularVel = Instance.new("AngularVelocity")
	angularVel.Attachment0 = centerAtt
	angularVel.MaxTorque = 5e5
	angularVel.AngularVelocity = Vector3.zero
	angularVel.Parent = hull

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
		LinearVel = linearVel,
		AngularVel = angularVel,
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

	local boatId = data.Inventory.EquippedBoat or "WoodSkiff"
	local def = BoatsConfig.ById[boatId] or BoatsConfig.ById.WoodSkiff
	local spawnCF = findWaterSpawnCFrame(player)
	local active = buildBoatModel(player, def, spawnCF)
	activeBoats[player] = active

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
	if not RateLimiter.Check(player, "BoatAction", 12, 10) then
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
			DataService.PushSnapshot(player)
			return
		end
		if not DataService.TrySpendCurrency(player, "Coins", def.PriceCoins) then
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = `Moedas insuficientes para {def.Name} ({def.PriceCoins}💰).`,
			})
			return
		end
		data.Inventory.Boats[def.Id] = true
		data.Inventory.EquippedBoat = def.Id
		DataService.PushSnapshot(player)
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Status = "Info",
			Message = `⛵ Você comprou e equipou: {def.Name}!`,
		})
	elseif action == "Equip" and type(payload) == "string" then
		if data.Inventory.Boats[payload] then
			data.Inventory.EquippedBoat = payload
			DataService.PushSnapshot(player)
			if activeBoats[player] then
				despawnBoat(player)
				spawnBoatForPlayer(player)
			end
		end
	end
end

function BoatService.Init(): ()
	Remotes.Get("BoatAction").OnServerEvent:Connect(onBoatAction)
	Players.PlayerRemoving:Connect(despawnBoat)
end

function BoatService.Start(): ()
	RunService.Heartbeat:Connect(function()
		for player, boat in pairs(activeBoats) do
			if not boat.Model.Parent or not boat.Hull.Parent then
				activeBoats[player] = nil
				continue
			end

			local occupant = boat.Seat.Occupant
			if occupant then
				local throttle = boat.Seat.ThrottleFloat
				local steer = boat.Seat.SteerFloat
				local speedMult = if hasFastBoatPass(player) then 1.40 else 1.0
				local targetSpeed = boat.Def.MaxSpeed * speedMult * throttle

				-- Verifica se o barco está tentando cruzar um bioma ainda bloqueado
				local look = boat.Hull.CFrame.LookVector
				local flatLook = Vector3.new(look.X, 0, look.Z)
				local dir = if flatLook.Magnitude > 0.01
					then flatLook.Unit
					else Vector3.new(0, 0, -1)
				local nextPos = boat.Hull.Position + dir * (targetSpeed * 0.25)
				local nextZone = ZonesConfig.GetZoneAtPosition(nextPos)
				local data = DataService.GetData(player)
				if data and not data.Progression.UnlockedZones[nextZone.Id] and targetSpeed > 0 then
					targetSpeed = 0
				end

				local velVec = dir * targetSpeed
				boat.LinearVel.PlaneVelocity = Vector2.new(velVec.X, velVec.Z)

				-- Mantém o barco sempre nivelado (zera Pitch/Roll) e aplica Yaw pelo SteerFloat
				local rx, _, rz = boat.Hull.CFrame:ToOrientation()
				boat.AngularVel.AngularVelocity =
					Vector3.new(-rx * 4, -steer * boat.Def.TurnSpeed, -rz * 4)

				if boat.WakeEmitter then
					boat.WakeEmitter.Rate = if math.abs(targetSpeed) > 5 then 28 else 0
				end
			else
				-- Freio suave na água quando ninguém está no leme (estável para pescar em pé no deque!)
				boat.LinearVel.PlaneVelocity = Vector2.zero
				local rx, _, rz = boat.Hull.CFrame:ToOrientation()
				boat.AngularVel.AngularVelocity = Vector3.new(-rx * 4, 0, -rz * 4)
				if boat.WakeEmitter then
					boat.WakeEmitter.Rate = 0
				end
			end
		end
	end)
end

return BoatService
