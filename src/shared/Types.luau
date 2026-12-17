--!strict

export type RelicOrigin = "Gameplay" | "Paid"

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

export type PlayerProfile = {
	SchemaVersion: number,
	Currency: {
		Coins: number,
		Pearls: number,
	},
	Inventory: {
		Relics: { [string]: RelicInstance },
		Rods: { [string]: boolean },
		EquippedRod: string,
		MaxRelics: number,
	},
	Gallery: {
		Pedestals: { [string]: string },
		UnclaimedIncome: number,
		LastIncomeTick: number,
		RaftSkin: string,
	},
	Catalog: {
		DiscoveredRelics: { [string]: boolean },
		DiscoveredMutations: { [string]: boolean },
	},
	Progression: {
		UnlockedZones: { [string]: boolean },
		Level: number,
		XP: number,
		TutorialStep: number,
	},
	Entitlements: {
		GiftedPasses: { [string]: boolean },
		ProcessedReceipts: { [string]: number },
		Flags: { [string]: boolean },
	},
	Retention: {
		LoginStreak: number,
		LastLoginDay: number,
		RedeemedCodes: { [string]: boolean },
		SeasonId: number,
		SeasonXP: number,
		ClaimedFreeTiers: { [string]: boolean },
		ClaimedPremiumTiers: { [string]: boolean },
	},
}

export type ClientStateSnapshot = {
	Profile: PlayerProfile,
	Policy: PolicyFlags,
}

return {}
