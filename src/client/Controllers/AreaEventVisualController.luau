--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

type AreaEventState = Types.AreaEventState

type HotspotVisual = {
	Model: Model,
	Ring: BasePart,
	TreasureGlints: { BasePart },
	BasePos: Vector3,
	State: AreaEventState,
	TimerLabel: TextLabel,
}

local AreaEventVisualController = {}

local activeVisuals: { HotspotVisual } = {}

local function clearVisuals(): ()
	for _, v in ipairs(activeVisuals) do
		if v.Model.Parent then
			v.Model:Destroy()
		end
	end
	table.clear(activeVisuals)
end

local function createHotspotVisual(ev: AreaEventState): HotspotVisual
	local col = Color3.fromHex(ev.ColorHex)
	local model = Instance.new("Model")
	model.Name = `Hotspot_{ev.EventId}`

	-- Anel externo luminoso na superfície da água
	local ring = Instance.new("Part")
	ring.Name = "VortexRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, ev.Radius * 1.45, ev.Radius * 1.45)
	ring.CFrame = CFrame.new(ev.Position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = col
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.45
	ring.Anchored = true
	ring.CanCollide = false
	ring.Parent = model

	-- Coluna vertical suave visível à distância dentro do bioma
	local pillar = Instance.new("Part")
	pillar.Name = "SkyBeam"
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Size = Vector3.new(44, 4.5, 4.5)
	pillar.CFrame = CFrame.new(ev.Position + Vector3.new(0, 22, 0))
		* CFrame.Angles(0, 0, math.rad(90))
	pillar.Color = col
	pillar.Material = Enum.Material.Neon
	pillar.Transparency = 0.72
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.Parent = model

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(col)
	emitter.Rate = 18
	emitter.Lifetime = NumberRange.new(1.0, 1.8)
	emitter.Speed = NumberRange.new(4, 8)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = ring

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(18, 4.0)
	bb.StudsOffset = Vector3.new(0, 9, 0)
	bb.MaxDistance = 260
	bb.Parent = ring

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(11, 18, 32)
	lbl.BackgroundTransparency = 0.2
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = col
	lbl.Text = `⚡ {ev.Name}\n{string.format("%.1fx", ev.LuckMultiplier)} Sorte`
	lbl.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = lbl

	-- 4 pontos cintilantes de tesouros raros orbitando na superfície da água dentro do evento
	local glints: { BasePart } = {}
	for g = 1, 4 do
		local orb = Instance.new("Part")
		orb.Name = `TreasureGlint_{g}`
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.new(1.8, 1.8, 1.8)
		orb.Color = if g % 2 == 0 then Color3.fromRGB(250, 204, 21) else col
		orb.Material = Enum.Material.Neon
		orb.Transparency = 0.15
		orb.Anchored = true
		orb.CanCollide = false
		orb.CFrame = CFrame.new(ev.Position + Vector3.new(0, 0.5, 0))
		orb.Parent = model
		table.insert(glints, orb)
	end

	model.Parent = workspace
	return {
		Model = model,
		Ring = ring,
		TreasureGlints = glints,
		BasePos = ev.Position,
		State = ev,
		TimerLabel = lbl,
	}
end

function AreaEventVisualController.Init(): ()
	-- Sem dependências síncronas
end

function AreaEventVisualController.Start(): ()
	Remotes.Get("AreaEventUpdate").OnClientEvent:Connect(function(events: { AreaEventState })
		if type(events) ~= "table" then
			return
		end
		clearVisuals()
		for _, ev in ipairs(events) do
			table.insert(activeVisuals, createHotspotVisual(ev))
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for idx, v in ipairs(activeVisuals) do
			if v.Ring.Parent then
				local pulse = 1 + math.sin(now * 2.5 + idx) * 0.06
				local d = v.State.Radius * 1.45 * pulse
				v.Ring.Size = Vector3.new(0.4, d, d)
				for gIdx, orb in ipairs(v.TreasureGlints) do
					if orb.Parent then
						local ang = now * 1.15 + gIdx * (math.pi * 0.5) + idx
						local r = v.State.Radius * 0.45
						local bob = math.sin(now * 3.4 + gIdx * 1.7) * 0.55
						orb.Position = v.BasePos
							+ Vector3.new(math.cos(ang) * r, 0.75 + bob, math.sin(ang) * r)
					end
				end
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.time()
			for _, v in ipairs(activeVisuals) do
				local rem = math.max(0, v.State.EndsAt - now)
				v.TimerLabel.Text = string.format(
					"⚡ %s\n🌟 Itens Raros · %02d:%02d",
					v.State.Name,
					math.floor(rem / 60),
					rem % 60
				)
			end
		end
	end)
end

return AreaEventVisualController
