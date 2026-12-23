--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local UITheme = require(script.Parent.Parent.Util.UITheme)
local DeviceController = require(script.Parent.DeviceController)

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
local hudEventTitle: TextLabel? = nil
local hudEventBarFill: Frame? = nil
local hudEventCard: Frame? = nil

local function buildEventTimerHud(): ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "AreaEventTimerUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(gui)

	local isTouch = DeviceController.IsTouchDevice()
	local card = Instance.new("Frame")
	card.Name = "EventCountdownCard"
	card.Size = UDim2.fromOffset(204, 48)
	card.AnchorPoint = Vector2.new(1, if isTouch then 0 else 1)
	-- Em celulares fica no topo-direito (100% longe do botão de Pulo!); no Desktop no canto inferior direito!
	card.Position = if isTouch then UDim2.new(1, -12, 0, 10) else UDim2.new(1, -14, 1, -16)
	card.BackgroundColor3 = UITheme.Colors.SurfaceDark
	card.BackgroundTransparency = 0.08
	card.Parent = gui
	UITheme.ApplyGlossyFrame(card, 12, UITheme.Colors.GoldTop, 2.2)
	hudEventCard = card

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -16, 0, 22)
	title.Position = UDim2.fromOffset(8, 4)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 13
	title.TextColor3 = UITheme.Colors.GoldTop
	title.Text = "⚡ Evento Raro Ativo!"
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Parent = card
	UITheme.ApplyTextStroke(title, 1.5)
	hudEventTitle = title

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, -16, 0, 10)
	barBg.Position = UDim2.fromOffset(8, 30)
	barBg.BackgroundColor3 = UITheme.Colors.SurfaceDeep
	barBg.Parent = card
	UITheme.ApplyGlossyFrame(barBg, 6, UITheme.Colors.BorderInk, 1.4)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0.65, 1)
	fill.BackgroundColor3 = UITheme.Colors.White
	fill.Parent = barBg
	UITheme.ApplyGradient(fill, UITheme.Colors.GoldTop, UITheme.Colors.PinkTop, 0)
	local fCorner = Instance.new("UICorner")
	fCorner.CornerRadius = UDim.new(0, 6)
	fCorner.Parent = fill
	hudEventBarFill = fill
end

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
	lbl.BackgroundColor3 = UITheme.Colors.SurfaceDark
	lbl.BackgroundTransparency = 0.14
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.TextColor3 = col
	lbl.Text = `⚡ {ev.Name}\n{string.format("%.1fx", ev.LuckMultiplier)} Sorte`
	lbl.Parent = bb
	UITheme.ApplyTextStroke(lbl, 1.8)
	UITheme.ApplyGlossyFrame(lbl, 10, col, 2.2)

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

local function spawnFallingMagmaBoulder(centerPos: Vector3, radius: number): ()
	local offsetX = (math.random() - 0.5) * radius * 1.3
	local offsetZ = (math.random() - 0.5) * radius * 1.3
	local targetPos = Vector3.new(centerPos.X + offsetX, 0.2, centerPos.Z + offsetZ)
	local startPos = targetPos
		+ Vector3.new(
			(math.random() - 0.5) * 42,
			68 + math.random() * 24,
			(math.random() - 0.5) * 42
		)

	local boulder = Instance.new("Part")
	boulder.Name = "FallingMagmaBoulder"
	boulder.Shape = Enum.PartType.Ball
	boulder.Size = Vector3.new(3.2, 3.2, 3.2)
	boulder.Color = Color3.fromRGB(249, 115, 22)
	boulder.Material = Enum.Material.CrackedLava
	boulder.Anchored = true
	boulder.CanCollide = false
	boulder.CFrame = CFrame.new(startPos)
	boulder.Parent = workspace

	local trail = Instance.new("ParticleEmitter")
	trail.Color = ColorSequence.new(Color3.fromRGB(251, 146, 60), Color3.fromRGB(64, 58, 56))
	trail.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Lifetime = NumberRange.new(0.45, 0.85)
	trail.Rate = 22
	trail.Speed = NumberRange.new(1, 3)
	trail.Parent = boulder

	task.spawn(function()
		local elapsed = 0
		local dur = 1.35
		while elapsed < dur and boulder.Parent do
			elapsed += RunService.RenderStepped:Wait()
			local a = math.clamp(elapsed / dur, 0, 1)
			local pos = startPos:Lerp(targetPos, a)
			local arc = math.sin(a * math.pi) * 9
			boulder.Position = Vector3.new(pos.X, pos.Y + arc, pos.Z)
		end
		if boulder.Parent then
			-- Splash de vapor termal ao atingir o mar!
			local splash = Instance.new("Part")
			splash.Size = Vector3.new(2, 1, 2)
			splash.Position = targetPos + Vector3.new(0, 0.5, 0)
			splash.Anchored = true
			splash.CanCollide = false
			splash.Transparency = 1
			splash.Parent = workspace
			local steam = Instance.new("ParticleEmitter")
			steam.Color =
				ColorSequence.new(Color3.fromRGB(248, 240, 232), Color3.fromRGB(251, 146, 60))
			steam.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.5),
				NumberSequenceKeypoint.new(1, 6.5),
			})
			steam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.3),
				NumberSequenceKeypoint.new(1, 1),
			})
			steam.Lifetime = NumberRange.new(0.8, 1.4)
			steam.Speed = NumberRange.new(6, 15)
			steam.SpreadAngle = Vector2.new(55, 55)
			steam.Rate = 0
			steam.Parent = splash
			steam:Emit(18)
			boulder:Destroy()
			task.delay(1.8, function()
				if splash.Parent then
					splash:Destroy()
				end
			end)
		end
	end)
end

function AreaEventVisualController.Init(): ()
	-- Sem dependências síncronas
end

function AreaEventVisualController.Start(): ()
	buildEventTimerHud()

	Remotes.Get("AreaEventUpdate").OnClientEvent:Connect(function(events: { AreaEventState })
		if type(events) ~= "table" then
			return
		end
		clearVisuals()
		for _, ev in ipairs(events) do
			table.insert(activeVisuals, createHotspotVisual(ev))
		end
	end)

	-- Efeitos ambientais exclusivos por evento (Chuva de Magma na Caldeira, Estrelas no Santuário!)
	task.spawn(function()
		while true do
			task.wait(2.4)
			local char = Players.LocalPlayer.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				for _, v in ipairs(activeVisuals) do
					if
						v.State.ZoneId == "VolcanicCaldera"
						and (root.Position - v.BasePos).Magnitude < 320
					then
						spawnFallingMagmaBoulder(v.BasePos, v.State.Radius)
					end
				end
			end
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
			local bestRem = 0
			local bestName = ""
			for _, v in ipairs(activeVisuals) do
				local rem = math.max(0, v.State.EndsAt - now)
				if rem > bestRem then
					bestRem = rem
					bestName = v.State.Name
				end
				v.TimerLabel.Text = string.format(
					"⚡ %s\n🌟 Itens Raros · %02d:%02d",
					v.State.Name,
					math.floor(rem / 60),
					rem % 60
				)
			end
			if hudEventCard and hudEventTitle and hudEventBarFill then
				if bestRem > 0 then
					hudEventCard.Visible = true
					hudEventTitle.Text = string.format(
						"⚡ %s · %02d:%02d",
						bestName,
						math.floor(bestRem / 60),
						bestRem % 60
					)
					hudEventBarFill.Size = UDim2.fromScale(math.clamp(bestRem / 480, 0.06, 1), 1)
				else
					hudEventTitle.Text = "⚡ Novo Evento em breve..."
					hudEventBarFill.Size = UDim2.fromScale(0.15, 1)
				end
			end
		end
	end)
end

return AreaEventVisualController
