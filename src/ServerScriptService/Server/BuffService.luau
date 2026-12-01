--!strict
-- Calcula bonificaciones acumuladas de: Caña equipada + Peces en estanques (pasivos) + Efectos consumibles (temporales)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local FishDatabase = require(Shared.Config.FishDatabase)
local RodDatabase = require(Shared.Config.RodDatabase)
local Remotes = require(Shared.Remotes)

local DataService = require(script.Parent.DataService)

export type ComputedStats = {
	Luck: number, -- 0 = base (100%), 0.5 = +50%
	CoinMultiplier: number, -- 1.0 = base
	FarmMultiplier: number, -- 1.0 = base
	CastSpeed: number, -- 0 = base
	BarSizeBonus: number, -- ancho adicional
	WalkSpeedBonus: number, -- 0 = base
	WeightBonus: number, -- 0 = base
	BasePondIncomePerSec: number,
	TotalPondIncomePerSec: number,
}

local BuffService = {}

local function accumulateBuffMap(totals: { [string]: number }, buffs: FishDatabase.BuffMap?)
	if not buffs then
		return
	end
	for key, value in pairs(buffs) do
		if typeof(value) == "number" then
			totals[key] = (totals[key] or 0) + value
		end
	end
end

function BuffService.PruneExpiredBuffs(player: Player): boolean
	local profile = DataService.GetProfile(player)
	if not profile then
		return false
	end

	local now = os.clock()
	local removed = false
	for i = #profile.ActiveBuffs, 1, -1 do
		if profile.ActiveBuffs[i].ExpiresAt <= now then
			table.remove(profile.ActiveBuffs, i)
			removed = true
		end
	end
	return removed
end

function BuffService.ComputeStats(player: Player): ComputedStats
	local profile = DataService.GetProfile(player)
	local totals: { [string]: number } = {
		Luck = 0,
		CoinMultiplier = 0,
		FarmMultiplier = 0,
		CastSpeed = 0,
		BarSizeBonus = 0,
		WalkSpeedBonus = 0,
		WeightBonus = 0,
	}

	local basePondIncome = 0

	if profile then
		BuffService.PruneExpiredBuffs(player)

		-- 1. Caña equipada
		local rod = RodDatabase.ById[profile.EquippedRod] or RodDatabase.ById.bambu
		if rod then
			totals.Luck += rod.Luck
			totals.CastSpeed += rod.CastSpeed
			totals.BarSizeBonus += rod.BarSizeBonus
			totals.WeightBonus += rod.WeightBonus
		end

		-- 2. Efectos pasivos de peces en los estanques
		for _, fish in pairs(profile.Ponds) do
			local species = FishDatabase.ById[fish.SpeciesId]
			if species then
				basePondIncome += FishDatabase.GetIncomePerSec(fish)
				-- Los peces Brillantes dan un +25% extra en sus buffs pasivos
				if fish.IsShiny then
					for key, val in pairs(species.PassiveBuffs) do
						if typeof(val) == "number" then
							totals[key] = (totals[key] or 0) + val * 1.25
						end
					end
				else
					accumulateBuffMap(totals, species.PassiveBuffs)
				end
			end
		end

		-- 3. Efectos temporales por peces consumidos
		for _, entry in ipairs(profile.ActiveBuffs) do
			accumulateBuffMap(totals, entry.Buffs)
		end
	end

	local farmMultiplier = 1 + totals.FarmMultiplier
	local totalPondIncome = math.floor(basePondIncome * farmMultiplier * 10 + 0.5) / 10

	return {
		Luck = totals.Luck,
		CoinMultiplier = 1 + totals.CoinMultiplier,
		FarmMultiplier = farmMultiplier,
		CastSpeed = totals.CastSpeed,
		BarSizeBonus = math.min(totals.BarSizeBonus, 0.25),
		WalkSpeedBonus = totals.WalkSpeedBonus,
		WeightBonus = totals.WeightBonus,
		BasePondIncomePerSec = math.floor(basePondIncome * 10 + 0.5) / 10,
		TotalPondIncomePerSec = totalPondIncome,
	}
end

function BuffService.ApplyCharacterStats(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	local stats = BuffService.ComputeStats(player)
	local targetSpeed = math.clamp(
		GameConfig.Fishing.BaseWalkSpeed * (1 + stats.WalkSpeedBonus),
		GameConfig.Fishing.BaseWalkSpeed,
		GameConfig.Fishing.MaxWalkSpeed
	)
	humanoid.WalkSpeed = targetSpeed
end

function BuffService.ActivateConsumable(player: Player, species: FishDatabase.FishSpecies, isShiny: boolean)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end

	local now = os.clock()
	local duration = species.Consumable.Duration * (if isShiny then 1.35 else 1)

	-- Si ya tiene el mismo buff activo, renueva y extiende su duración
	for _, existing in ipairs(profile.ActiveBuffs) do
		if existing.SourceSpeciesId == species.Id then
			existing.ExpiresAt = math.max(existing.ExpiresAt, now) + duration
			BuffService.ApplyCharacterStats(player)
			return
		end
	end

	local clonedBuffs: FishDatabase.BuffMap = {}
	for k, v in pairs(species.Consumable.Buffs) do
		(clonedBuffs :: any)[k] = v
	end

	table.insert(profile.ActiveBuffs, {
		Id = DataService.GenerateUid(),
		Name = species.Consumable.Name,
		SourceSpeciesId = species.Id,
		ExpiresAt = now + duration,
		Buffs = clonedBuffs,
	})

	BuffService.ApplyCharacterStats(player)
end

-- Construye el paquete completo de estado que se envía al cliente para actualizar la UI
function BuffService.BuildClientState(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return nil
	end

	local stats = BuffService.ComputeStats(player)
	local now = os.clock()

	local activeBuffsPayload = {}
	for _, entry in ipairs(profile.ActiveBuffs) do
		local rem = math.max(0, math.ceil(entry.ExpiresAt - now))
		if rem > 0 then
			table.insert(activeBuffsPayload, {
				Id = entry.Id,
				Name = entry.Name,
				SourceSpeciesId = entry.SourceSpeciesId,
				Remaining = rem,
				Summary = FishDatabase.FormatBuffs(entry.Buffs),
			})
		end
	end

	return {
		Coins = math.floor(profile.Coins),
		TotalCaught = profile.TotalCaught,
		EquippedRod = profile.EquippedRod,
		OwnedRods = profile.OwnedRods,
		UnlockedPondSlots = profile.UnlockedPondSlots,
		Inventory = profile.Inventory,
		Ponds = profile.Ponds,
		PendingFarmCoins = math.floor(profile.PendingFarmCoins),
		Discovered = profile.Discovered,
		Stats = stats,
		ActiveBuffs = activeBuffsPayload,
	}
end

function BuffService.PushState(player: Player)
	local state = BuffService.BuildClientState(player)
	if state then
		local stateEvent = Remotes.GetEvent("StateUpdated")
		stateEvent:FireClient(player, state)
	end
end

function BuffService.Notify(player: Player, title: string, message: string, color: Color3?)
	local notifyEvent = Remotes.GetEvent("Notify")
	notifyEvent:FireClient(player, {
		Title = title,
		Message = message,
		Color = color or Color3.fromRGB(56, 189, 248),
	})
end

return BuffService
