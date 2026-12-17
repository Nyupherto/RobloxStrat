--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local MutationsConfig = require(ReplicatedStorage.Shared.Config.MutationsConfig)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)

type DisplayRecord = {
	Part: BasePart,
	BaseCFrame: CFrame,
	Phase: number,
}

local GalleryVisualController = {}

local activeDisplays: { [string]: DisplayRecord } = {}

local function clearPedestalVisual(key: string): ()
	local record = activeDisplays[key]
	if record then
		if record.Part.Parent then
			record.Part:Destroy()
		end
		activeDisplays[key] = nil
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

	local displayPart: BasePart
	if template and template:IsA("BasePart") then
		displayPart = template:Clone()
	else
		displayPart = Instance.new("Part")
		displayPart.Shape = Enum.PartType.Ball
		displayPart.Size = Vector3.new(2, 2, 2)
		displayPart.Color = Color3.fromHex(def.BaseColorHex)
	end

	-- Escala procedural por peso + estilo visual de Mutação (zero carga no servidor!)
	local avgWeight = math.max(1, (def.MinKg + def.MaxKg) * 0.5)
	local scale = math.clamp((slotData.WeightKg / avgWeight) ^ 0.35, 0.8, 1.9)
	displayPart.Name = `Display_{slotId}`
	displayPart.Size = displayPart.Size * scale
	displayPart.Anchored = true
	displayPart.CanCollide = false

	local mutName = ""
	if slotData.MutationId then
		local mut = MutationsConfig.ById[slotData.MutationId]
		if mut then
			mutName = `[{mut.Name}] `
			displayPart.Color = Color3.fromHex(mut.ColorHex)
			displayPart.Material = mut.Material

			local light = Instance.new("PointLight")
			light.Color = Color3.fromHex(mut.ColorHex)
			light.Range = mut.LightRange
			light.Brightness = 2.0
			light.Parent = displayPart

			local emitter = Instance.new("ParticleEmitter")
			emitter.Color = ColorSequence.new(Color3.fromHex(mut.ColorHex))
			emitter.Rate = mut.ParticleRate
			emitter.Lifetime = NumberRange.new(0.6, 1.2)
			emitter.Speed = NumberRange.new(1.5, 3.5)
			emitter.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.35),
				NumberSequenceKeypoint.new(1, 0),
			})
			emitter.Parent = displayPart
		end
	end

	local baseCFrame = pedestal.CFrame
		* CFrame.new(0, (pedestal.Size.Y * 0.5) + (displayPart.Size.Y * 0.5) + 0.9, 0)
	displayPart.CFrame = baseCFrame
	displayPart.Parent = pedestal

	-- Placa informativa flutuante do troféu
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 42)
	bb.StudsOffset = Vector3.new(0, displayPart.Size.Y * 0.6 + 1.5, 0)
	bb.MaxDistance = 75
	bb.Parent = displayPart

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
		Part = displayPart,
		BaseCFrame = baseCFrame,
		Phase = math.random() * math.pi * 2,
	}
end

function GalleryVisualController.Init(): ()
	-- Sem dependências síncronas
end

function GalleryVisualController.Start(): ()
	Remotes.Get("GallerySync").OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or type(payload.RaftIndex) ~= "number" then
			return
		end
		local raftIndex = payload.RaftIndex
		local slots = payload.Slots or {}

		for slot = 1, 12 do
			local slotId = tostring(slot)
			if slots[slotId] then
				spawnPedestalVisual(raftIndex, slotId, slots[slotId])
			else
				clearPedestalVisual(`{raftIndex}_{slotId}`)
			end
		end
	end)

	-- Flutuação e rotação suave client-side (zero custo de rede)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for key, rec in pairs(activeDisplays) do
			if rec.Part.Parent then
				local bob = math.sin(now * 2.2 + rec.Phase) * 0.28
				rec.Part.CFrame = rec.BaseCFrame
					* CFrame.new(0, bob, 0)
					* CFrame.Angles(0, now * 0.9 + rec.Phase, 0)
			else
				activeDisplays[key] = nil
			end
		end
	end)
end

return GalleryVisualController
