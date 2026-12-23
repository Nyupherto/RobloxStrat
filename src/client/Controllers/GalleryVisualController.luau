--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local MutationsConfig = require(ReplicatedStorage.Shared.Config.MutationsConfig)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)

type DisplayRecord = {
	Root: Instance,
	BaseCFrame: CFrame,
	Phase: number,
}

local GalleryVisualController = {}

local activeDisplays: { [string]: DisplayRecord } = {}

local function clearPedestalVisual(key: string): ()
	local record = activeDisplays[key]
	if record then
		if record.Root.Parent then
			record.Root:Destroy()
		end
		activeDisplays[key] = nil
	end
end

local function applyMutationToInstance(root: Instance, mut: MutationsConfig.MutationDef): ()
	local targets: { BasePart } = {}
	if root:IsA("BasePart") then
		table.insert(targets, root)
	end
	for _, desc in ipairs(root:GetDescendants()) do
		if desc:IsA("BasePart") then
			table.insert(targets, desc)
		end
	end

	local mutColor = Color3.fromHex(mut.ColorHex)
	for _, part in ipairs(targets) do
		part.Color = mutColor
		part.Material = mut.Material
	end

	local host = if root:IsA("Model")
		then root.PrimaryPart or targets[1]
		elseif root:IsA("BasePart") then root
		else nil
	if host then
		local light = Instance.new("PointLight")
		light.Color = mutColor
		light.Range = mut.LightRange
		light.Brightness = 2.0
		light.Parent = host

		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(mutColor)
		emitter.Rate = mut.ParticleRate
		emitter.Lifetime = NumberRange.new(0.6, 1.2)
		emitter.Speed = NumberRange.new(1.5, 3.2)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Parent = host
	end
end

local function spawnPedestalVisual(raftIndex: number, slotId: string, slotData: any): ()
	local key = `{raftIndex}_{slotId}`
	clearPedestalVisual(key)

	local world = workspace:FindFirstChild("AbyssalWorld")
	local rafts = if world then world:FindFirstChild("GalleryRafts") else nil
	local raft = if rafts then rafts:FindFirstChild(`Raft_{raftIndex}`) else nil
	local pedestals = if raft then raft:FindFirstChild("Pedestals") else nil
	local pedestal = if pedestals then pedestals:FindFirstChild(`Pedestal_{slotId}`) else nil
	if not pedestal or not pedestal:IsA("BasePart") then
		return
	end

	local def = RelicsConfig.ById[slotData.RelicId]
	if not def then
		return
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local relicsFolder = if assets then assets:FindFirstChild("Relics") else nil
	local template = if relicsFolder then relicsFolder:FindFirstChild(def.Id) else nil

	local avgWeight = math.max(1, (def.MinKg + def.MaxKg) * 0.5)
	local scale = math.clamp((slotData.WeightKg / avgWeight) ^ 0.35, 0.78, 1.75)

	local displayRoot: Instance
	local anchorPart: BasePart
	if template and template:IsA("Model") then
		local cloned = template:Clone()
		cloned.Name = `Display_{slotId}`
		cloned:ScaleTo(scale)
		for _, d in ipairs(cloned:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
		displayRoot = cloned
		anchorPart = (cloned.PrimaryPart or cloned:FindFirstChildWhichIsA("BasePart")) :: BasePart
	else
		local fallback = Instance.new("Part")
		fallback.Name = `Display_{slotId}`
		fallback.Shape = Enum.PartType.Ball
		fallback.Size = Vector3.new(1.8, 1.8, 1.8) * scale
		fallback.Color = Color3.fromHex(def.BaseColorHex)
		fallback.Anchored = true
		fallback.CanCollide = false
		displayRoot = fallback
		anchorPart = fallback
	end

	local mutName = ""
	if slotData.MutationId then
		local mut = MutationsConfig.ById[slotData.MutationId]
		if mut then
			mutName = `[{mut.Name}] `
			applyMutationToInstance(displayRoot, mut)
		end
	end

	local baseCFrame = pedestal.CFrame * CFrame.new(0, 2.35 + (scale * 0.65), 0)
	if displayRoot:IsA("Model") then
		displayRoot:PivotTo(baseCFrame)
	elseif displayRoot:IsA("BasePart") then
		displayRoot.CFrame = baseCFrame
	end
	displayRoot.Parent = pedestal

	-- Placa 3D em escala real do mundo (discreta e elegante)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(6.8, 1.9)
	bb.StudsOffset = Vector3.new(0, 2.1 + scale * 0.5, 0)
	bb.MaxDistance = 42
	bb.Parent = anchorPart

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextStrokeTransparency = 0.25
	label.TextColor3 = Color3.fromHex(RelicsConfig.RarityColors[def.Rarity] or "#FFFFFF")
	label.Text = `{mutName}{def.Name}\n+{RelicValueCalc.FormatNumber(
		math.floor((slotData.IncomePerSec or 1) * 60)
	)}/min`
	label.Parent = bb

	activeDisplays[key] = {
		Root = displayRoot,
		BaseCFrame = baseCFrame,
		Phase = math.random() * math.pi * 2,
	}
end

function GalleryVisualController.Init(): ()
	-- Sem dependências síncronas
end

local function highlightLocalPlayerRaft(raftIndex: number, isOwner: boolean): ()
	local world = workspace:FindFirstChild("AbyssalWorld")
	local rafts = if world then world:FindFirstChild("GalleryRafts") else nil
	local raft = if rafts then rafts:FindFirstChild(`Raft_{raftIndex}`) else nil
	local deck = if raft then raft:FindFirstChild("Deck") else nil
	if not deck or not deck:IsA("BasePart") then
		return
	end

	local existingGlow = deck:FindFirstChild("OwnerRaftHighlight")
	if isOwner then
		if not existingGlow then
			local hl = Instance.new("SelectionBox")
			hl.Name = "OwnerRaftHighlight"
			hl.Adornee = deck
			hl.Color3 = Color3.fromRGB(250, 204, 21)
			hl.LineThickness = 0.08
			hl.SurfaceTransparency = 0.92
			hl.SurfaceColor3 = Color3.fromRGB(250, 204, 21)
			hl.Parent = deck
		end
		local signGui = deck:FindFirstChild("SignGui")
		local title = if signGui then signGui:FindFirstChild("Title") else nil
		if title and title:IsA("TextLabel") then
			title.Text = "🏛️ SUA GALERIA · Exponha Relíquias!"
			title.TextColor3 = Color3.fromRGB(253, 224, 71)
			title.Visible = true
		end
	elseif existingGlow then
		existingGlow:Destroy()
	end
end

function GalleryVisualController.Start(): ()
	Remotes.Get("GallerySync").OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or type(payload.RaftIndex) ~= "number" then
			return
		end
		local raftIndex = payload.RaftIndex
		local slots = payload.Slots or {}

		local isLocalOwner = type(payload.OwnerUserId) == "number"
			and payload.OwnerUserId == Players.LocalPlayer.UserId
		highlightLocalPlayerRaft(raftIndex, isLocalOwner)

		for slot = 1, 12 do
			local slotId = tostring(slot)
			if slots[slotId] then
				spawnPedestalVisual(raftIndex, slotId, slots[slotId])
			else
				clearPedestalVisual(`{raftIndex}_{slotId}`)
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for key, rec in pairs(activeDisplays) do
			if rec.Root.Parent then
				local bob = math.sin(now * 2.2 + rec.Phase) * 0.25
				local targetCF = rec.BaseCFrame
					* CFrame.new(0, bob, 0)
					* CFrame.Angles(0, now * 0.9 + rec.Phase, 0)
				if rec.Root:IsA("Model") then
					rec.Root:PivotTo(targetCF)
				elseif rec.Root:IsA("BasePart") then
					rec.Root.CFrame = targetCF
				end
			else
				activeDisplays[key] = nil
			end
		end
	end)
end

return GalleryVisualController
