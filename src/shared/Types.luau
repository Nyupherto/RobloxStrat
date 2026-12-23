--!strict

export type RelicOrigin = "Gameplay" | "Paid"
export type CurrencyKind = "Coins" | "Pearls"
export type BroadcastCategory = "MythicCatch" | "GlobalWeather" | "ServerBoost" | "System"
export type FeedbackKind =
	"Cast"
	| "CatchCommon"
	| "CatchRare"
	| "CatchMythic"
	| "Purchase"
	| "CargoTransfer"
	| "Error"

export type RelicInstance = {
	Guid: string,
	RelicId: string,
	MutationId: string?,
	WeightKg: number,
	CaughtAt: number,
	Origin: RelicOrigin,
	Locked: boolean,
}

export type PolicyFlags = {
	ArePaidRandomItemsRestricted: boolean,
	IsPaidItemTradingAllowed: boolean,
	AllowedExternalLinks: { [string]: boolean },
}

export type WeatherState = {
	WeatherId: string,
	StartedAt: number,
	EndsAt: number,
	SummonedByUserId: number?,
}

export type AreaEventState = {
	EventId: string,
	ZoneId: string,
	Name: string,
	Position: Vector3,
	Radius: number,
	LuckMultiplier: number,
	BoostedMutationId: string?,
	ColorHex: string,
	EndsAt: number,
}

export type SystemBroadcastPayload = {
	Message: string,
	Category: BroadcastCategory,
	ColorHex: string?,
}

export type FeedbackEventPayload = {
	Kind: FeedbackKind,
	Intensity: number?,
}

export type PlayerProfile = {
	SchemaVersion: number,
	Currency: {
		Coins: number,
		Pearls: number,
	},
	Inventory: {
		Relics: { [string]: RelicInstance },
		BoatCargo: { [string]: RelicInstance }, -- Relíquias guardadas no Baú do Barco!
		Rods: { [string]: boolean },
		RodEnchants: { [string]: string }, -- RodId -> EnchantId (Coin Sink)
		EquippedRod: string,
		Boats: { [string]: boolean },
		EquippedBoat: string,
		EquippedRelicGuid: string?, -- Hold Relic nas mãos do avatar (showcase viral)
		MaxRelics: number,
	},
	ActiveBoosts: { [string]: number }, -- BoostId -> Unix expiry timestamp (Coin Sinks / Poções)
	Gallery: {
		Pedestals: { [string]: string },
		UnclaimedIncome: number,
		LastIncomeTick: number,
		RaftSkin: string,
	},
	Catalog: {
		DiscoveredRelics: { [string]: boolean },
		DiscoveredMutations: { [string]: boolean },
		DiscoveredSecrets: { [string]: boolean },
	},
	Progression: {
		UnlockedZones: { [string]: boolean },
		UnlockedSkills: { [string]: boolean },
		Level: number,
		XP: number,
		TutorialStep: number,
	},
	Entitlements: {
		GiftedPasses: { [string]: boolean },
		ProcessedReceipts: { [string]: number },
		Flags: { [string]: boolean },
		ForeverPackStep: number,
		ForeverPackDay: number,
	},
	Retention: {
		LoginStreak: number,
		LastLoginDay: number,
		LastDailyClaimDay: number,
		LastGroupClaimDay: number,
		LastVipClaimDay: number,
		RedeemedCodes: { [string]: boolean },
		AttributedSource: string?, -- Código de campanha/criador de entrada (sem PII)
		SeasonId: number,
		SeasonXP: number,
		PremiumSeasons: { [string]: boolean },
		ClaimedFreeTiers: { [string]: boolean },
		ClaimedPremiumTiers: { [string]: boolean },
	},
}

export type ClientStateSnapshot = {
	Profile: PlayerProfile,
	Policy: PolicyFlags,
}

return {}
