--!strict

local WeightedRandom = {}

function WeightedRandom.Pick<T>(items: { T }, getWeight: (T) -> number, rng: Random?): T?
	local totalWeight = 0
	for _, item in ipairs(items) do
		local w = math.max(0, getWeight(item))
		totalWeight += w
	end

	if totalWeight <= 0 then
		return items[1]
	end

	local roll = if rng then rng:NextNumber(0, totalWeight) else math.random() * totalWeight
	local cumulative = 0

	for _, item in ipairs(items) do
		cumulative += math.max(0, getWeight(item))
		if roll <= cumulative then
			return item
		end
	end

	return items[#items]
end

return WeightedRandom
