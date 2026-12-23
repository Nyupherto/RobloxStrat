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
	-- Evita que o avatar sentado (CollisionGroup Default) colida na barreira server-side do portão!
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable("Default", GATE_COLLISION_GROUP, false)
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
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("BoatId", def.Id)
	CollectionService:AddTag(model, BOAT_TAG)

	local hullColor = Color3.fromHex(def.HullColorHex)
	local deckColor = Color3.fromHex(def.DeckColorHex)
	local accentColor = Color3.fromHex(def.AccentColorHex)
	local sz = def.DeckSize

	-- Casco principal (PrimaryPart com física estável sobre a água)
	local hullMat = if def.Id == "WoodSkiff" or def.Id == "ObsidianShip"
		then Enum.Material.WoodPlanks
		else Enum.Material.SmoothPlastic
	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = Vector3.new(sz.X, sz.Y + 0.85, sz.Z)
	hull.CFrame = spawnCF
	hull.Color = hullColor
	hull.Material = hullMat
	hull.TopSurface = Enum.SurfaceType.Smooth
	hull.BottomSurface = Enum.SurfaceType.Smooth
	hull.CustomPhysicalProperties = PhysicalProperties.new(0.45, 0.3, 0.1, 1, 1)
	hull.Parent = model
	CollectionService:AddTag(hull, BOAT_TAG)
	model.PrimaryPart = hull

	-- Helper enxuto para peças esculpidas soldadas ao casco (sem peso extra na física!)
	local function addBoatPart(
		name: string,
		size: Vector3,
		offsetCF: CFrame,
		color: Color3,
		mat: Enum.Material,
		canCollide: boolean?,
		shape: Enum.PartType?,
		transparency: number?,
		isWedge: boolean?
	): BasePart
		local p: BasePart = if isWedge then Instance.new("WedgePart") else Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = spawnCF * offsetCF
		p.Color = color
		p.Material = mat
		p.Transparency = transparency or 0
		p.CanCollide = if canCollide ~= nil then canCollide else false
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if not isWedge and shape and p:IsA("Part") then
			p.Shape = shape
		end
		p.Parent = model
		if p.CanCollide then
			CollectionService:AddTag(p, BOAT_TAG)
		end
		weldParts(hull, p)
		return p
	end

	local deckTopY = (sz.Y + 0.85) * 0.5
	local halfX = sz.X * 0.5
	local halfZ = sz.Z * 0.5

	-- Deque superior antiderrapante (onde o jogador pode ficar de pé e lançar a sonda!)
	addBoatPart(
		"Deck",
		Vector3.new(sz.X - 0.5, 0.36, sz.Z - 0.6),
		CFrame.new(0, deckTopY + 0.12, 0),
		deckColor,
		if def.Id == "CoralSpeedboat" then Enum.Material.SmoothPlastic else Enum.Material.WoodPlanks,
		true
	)

	-- Proa afilada em V real (duas chapas anguladas + quilha central + bico integrado, zero cunha solta!)
	local bowLen = sz.Z * 0.34
	for _, side in ipairs({ -1, 1 }) do
		addBoatPart(
			if side < 0 then "BowPort" else "BowStarboard",
			Vector3.new(0.7, sz.Y + 1.05, bowLen),
			CFrame.new(side * (halfX * 0.48), 0.12, -halfZ - bowLen * 0.38)
				* CFrame.Angles(0, math.rad(side * -26), 0),
			hullColor,
			hullMat,
			true
		)
	end
	addBoatPart(
		"BowDeckTriangle",
		Vector3.new(sz.X * 0.72, 0.35, bowLen * 0.85),
		CFrame.new(0, deckTopY + 0.12, -halfZ - bowLen * 0.32),
		deckColor,
		Enum.Material.WoodPlanks,
		true
	)
	addBoatPart(
		"BowKeel",
		Vector3.new(0.65, sz.Y + 1.2, bowLen * 0.9),
		CFrame.new(0, 0.08, -halfZ - bowLen * 0.48) * CFrame.Angles(math.rad(-14), 0, 0),
		Color3.fromRGB(224, 178, 84),
		Enum.Material.Metal,
		false
	)

	-- Bordas laterais (gunwales) com acabamento superior de madeira/latão + friso de acento
	for _, side in ipairs({ -1, 1 }) do
		addBoatPart(
			if side < 0 then "LeftRail" else "RightRail",
			Vector3.new(0.55, 1.15, sz.Z + 0.2),
			CFrame.new(side * (halfX - 0.25), deckTopY + 0.52, 0),
			hullColor,
			hullMat,
			true
		)
		addBoatPart(
			"GunwaleCap",
			Vector3.new(0.74, 0.24, sz.Z + 0.4),
			CFrame.new(side * (halfX - 0.25), deckTopY + 1.15, 0),
			Color3.fromRGB(168, 122, 62),
			Enum.Material.WoodPlanks,
			false
		)
		addBoatPart(
			"AccentTrim",
			Vector3.new(0.18, 0.22, sz.Z * 0.88),
			CFrame.new(side * (halfX + 0.04), 0.25, 0),
			accentColor,
			Enum.Material.Neon,
			false
		)
	end
	-- Popa fechada
	addBoatPart(
		"SternTransom",
		Vector3.new(sz.X, 1.25, 0.6),
		CFrame.new(0, deckTopY + 0.56, halfZ - 0.2),
		hullColor,
		hullMat,
		true
	)

	-- =========================================================================
	-- SILHUETAS EXCLUSIVAS ESCULPIDAS POR MODELO DE EMBARCAÇÃO!
	-- =========================================================================
	if def.Id == "WoodSkiff" then
		-- Bote do Pescador: bancos de tábuas, remos presos nas laterais e poste de lampião de latão!
		addBoatPart(
			"FrontBench",
			Vector3.new(sz.X - 1.2, 0.28, 1.35),
			CFrame.new(0, deckTopY + 0.65, -halfZ * 0.45),
			Color3.fromRGB(142, 94, 52),
			Enum.Material.WoodPlanks,
			false
		)
		for _, side in ipairs({ -1, 1 }) do
			-- Remo de madeira preso na borda
			addBoatPart(
				"OarShaft",
				Vector3.new(0.22, 0.22, 6.2),
				CFrame.new(side * (halfX + 0.12), deckTopY + 1.25, 0.6),
				Color3.fromRGB(164, 114, 66),
				Enum.Material.Wood,
				false
			)
			addBoatPart(
				"OarBlade",
				Vector3.new(0.16, 0.72, 1.8),
				CFrame.new(side * (halfX + 0.14), deckTopY + 1.25, 3.6),
				Color3.fromRGB(186, 134, 78),
				Enum.Material.Wood,
				false
			)
		end
		addBoatPart(
			"LanternPost",
			Vector3.new(0.26, 2.8, 0.26),
			CFrame.new(0, deckTopY + 1.5, -halfZ - 0.9),
			Color3.fromRGB(182, 138, 62),
			Enum.Material.Metal,
			false
		)
	elseif def.Id == "CoralSpeedboat" then
		-- Lancha Coralina: para-brisa panorâmico turquesa, console de comando, volante e 2 motores de popa!
		addBoatPart(
			"HelmConsole",
			Vector3.new(3.2, 1.8, 2.0),
			CFrame.new(0, deckTopY + 1.05, -2.0),
			Color3.fromRGB(241, 245, 249),
			Enum.Material.SmoothPlastic,
			false
		)
		addBoatPart(
			"WindshieldCenter",
			Vector3.new(sz.X - 1.6, 1.8, 0.26),
			CFrame.new(0, deckTopY + 2.2, -2.9) * CFrame.Angles(math.rad(-28), 0, 0),
			Color3.fromRGB(45, 212, 191),
			Enum.Material.Glass,
			false,
			nil,
			0.38
		)
		addBoatPart(
			"SteeringWheel",
			Vector3.new(0.24, 1.35, 1.35),
			CFrame.new(0, deckTopY + 1.8, -1.0) * CFrame.Angles(0, math.rad(90), math.rad(18)),
			Color3.fromRGB(30, 41, 59),
			Enum.Material.Metal,
			false,
			Enum.PartType.Cylinder
		)
		for _, mx in ipairs({ -1.6, 1.6 }) do
			addBoatPart(
				"OutboardMotor",
				Vector3.new(1.25, 2.1, 1.6),
				CFrame.new(mx, deckTopY + 0.65, halfZ + 0.75),
				Color3.fromRGB(30, 41, 59),
				Enum.Material.Metal,
				false
			)
			addBoatPart(
				"MotorTrim",
				Vector3.new(1.3, 0.35, 1.1),
				CFrame.new(mx, deckTopY + 1.4, halfZ + 0.75),
				accentColor,
				Enum.Material.Neon,
				false
			)
		end
	elseif def.Id == "ObsidianShip" then
		-- Caravela de Obsidiana: gurupés frontal, mastro central, vela estufada, cesto da gávea e cabine de popa!
		addBoatPart(
			"Bowsprit",
			Vector3.new(0.55, 0.55, 7.5),
			CFrame.new(0, deckTopY + 1.7, -halfZ - 3.2) * CFrame.Angles(math.rad(16), 0, 0),
			Color3.fromRGB(68, 42, 26),
			Enum.Material.WoodPlanks,
			false
		)
		addBoatPart(
			"MainMast",
			Vector3.new(13.5, 0.95, 0.95),
			CFrame.new(0, deckTopY + 6.8, -1.8) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(72, 46, 28),
			Enum.Material.Wood,
			false,
			Enum.PartType.Cylinder
		)
		addBoatPart(
			"YardArm",
			Vector3.new(0.55, 9.8, 0.55),
			CFrame.new(0, deckTopY + 10.6, -2.2) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(72, 46, 28),
			Enum.Material.Wood,
			false,
			Enum.PartType.Cylinder
		)
		addBoatPart(
			"MainSail",
			Vector3.new(9.2, 6.2, 0.25),
			CFrame.new(0, deckTopY + 7.5, -2.55) * CFrame.Angles(math.rad(-6), 0, 0),
			Color3.fromRGB(168, 44, 34),
			Enum.Material.Fabric,
			false
		)
		addBoatPart(
			"CrowsNest",
			Vector3.new(1.2, 2.6, 2.6),
			CFrame.new(0, deckTopY + 12.6, -1.8) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(88, 56, 32),
			Enum.Material.WoodPlanks,
			false,
			Enum.PartType.Cylinder
		)
		addBoatPart(
			"SternCabin",
			Vector3.new(sz.X - 1.4, 3.2, 4.6),
			CFrame.new(0, deckTopY + 1.75, halfZ - 2.6),
			Color3.fromRGB(48, 32, 24),
			Enum.Material.WoodPlanks,
			false
		)
		for _, px in ipairs({ -2.2, 0, 2.2 }) do
			addBoatPart(
				"CabinPorthole",
				Vector3.new(0.2, 1.0, 1.0),
				CFrame.new(px, deckTopY + 2.1, halfZ - 0.25) * CFrame.Angles(0, math.rad(90), 0),
				Color3.fromRGB(251, 146, 60),
				Enum.Material.Neon,
				false,
				Enum.PartType.Cylinder
			)
		end
	else
		-- Iate Astral: superestrutura de 2 deques com ponte panorâmica de vidro e arco radar celestial!
		addBoatPart(
			"YachtCabinBase",
			Vector3.new(sz.X - 1.8, 3.6, 8.8),
			CFrame.new(0, deckTopY + 1.95, 2.4),
			Color3.fromRGB(241, 245, 249),
			Enum.Material.SmoothPlastic,
			false
		)
		addBoatPart(
			"YachtBridgeGlass",
			Vector3.new(sz.X - 1.5, 2.0, 6.2),
			CFrame.new(0, deckTopY + 2.35, 0.8),
			Color3.fromRGB(30, 27, 75),
			Enum.Material.Glass,
			false,
			nil,
			0.28
		)
		addBoatPart(
			"FlybridgeDeck",
			Vector3.new(sz.X - 2.2, 0.55, 7.6),
			CFrame.new(0, deckTopY + 4.0, 2.6),
			Color3.fromRGB(248, 250, 252),
			Enum.Material.SmoothPlastic,
			false
		)
		addBoatPart(
			"RadarArch",
			Vector3.new(sz.X - 2.0, 0.65, 1.2),
			CFrame.new(0, deckTopY + 7.2, 3.6),
			Color3.fromRGB(224, 178, 84),
			Enum.Material.Metal,
			false
		)
		for _, sx in ipairs({ -(halfX - 1.6), halfX - 1.6 }) do
			addBoatPart(
				"RadarArchLeg",
				Vector3.new(0.55, 3.3, 0.9),
				CFrame.new(sx, deckTopY + 5.6, 3.6) * CFrame.Angles(math.rad(-14), 0, 0),
				Color3.fromRGB(241, 245, 249),
				Enum.Material.SmoothPlastic,
				false
			)
		end
		addBoatPart(
			"AstralOrbMast",
			Vector3.new(1.5, 1.5, 1.5),
			CFrame.new(0, deckTopY + 8.3, 3.6),
			accentColor,
			Enum.Material.Neon,
			false,
			Enum.PartType.Ball
		)
	end

	-- Lanterna / Farol de proa
	local lantern = addBoatPart(
		"BowLantern",
		Vector3.new(0.85, 0.85, 0.85),
		CFrame.new(0, deckTopY + (if def.Id == "WoodSkiff" then 2.9 else 1.25), -halfZ - 0.9),
		accentColor,
		Enum.Material.Neon,
		false,
		Enum.PartType.Ball
	)

	local bowLight = Instance.new("PointLight")
	bowLight.Color = accentColor
	bowLight.Range = 24
	bowLight.Brightness = 1.15
	bowLight.Parent = lantern

	-- Emissor de espuma traseira (rastro dinâmico quando em movimento)
	local wakePart = addBoatPart(
		"WakeEmitterPart",
		Vector3.new(sz.X * 0.7, 0.4, 0.6),
		CFrame.new(0, 0, halfZ + 0.35),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic,
		false,
		nil,
		1
	)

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

				-- Barreira lógica por jogador no servidor: mede na proa real do barco (sem frear 30 studs antes!)
				local probeDist = math.max(8, boat.Def.DeckSize.Z * 0.5 + 3.5)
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
