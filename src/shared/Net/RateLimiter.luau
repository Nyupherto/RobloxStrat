--!strict

local Players = game:GetService("Players")

local RateLimiter = {}

local lastCalls: { [number]: { [string]: number } } = {}

function RateLimiter.Check(player: Player, action: string, minIntervalSeconds: number): boolean
	local userId = player.UserId
	local playerCalls = lastCalls[userId]
	if not playerCalls then
		playerCalls = {}
		lastCalls[userId] = playerCalls
	end

	local now = os.clock()
	local previous = playerCalls[action]
	if previous and (now - previous) < minIntervalSeconds then
		return false
	end

	playerCalls[action] = now
	return true
end

Players.PlayerRemoving:Connect(function(player: Player)
	lastCalls[player.UserId] = nil
end)

return RateLimiter
