--!strict
-- Servicio de datos del jugador: carga, guardado seguro en DataStore y leaderstats

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local FishDatabase = require(Shared.Config.FishDatabase)

export type ActiveBuffEntry = {
	Id: string,
	Name: string,
	SourceSpeciesId: string,
	ExpiresAt: number, -- os.clock()
	Buffs: FishDatabase.BuffMap,
}

export type PlayerProfile = {
	Coins: number,
	TotalCaught: number,
	EquippedRod: string,
	OwnedRods: { [string]: boolean },
	UnlockedPondSlots: number,
	Inventory: { FishDatabase.FishInstance },
	Ponds: { [string]: FishDatabase.FishInstance }, -- claves "1".."6"
	PendingFarmCoins: number,
	Discovered: { [string]: boolean },
	ActiveBuffs: { ActiveBuffEntry },
}

local DataService = {}

local DATASTORE_NAME = "AquaGranja_PlayerData_v1"
local dataStore: GlobalDataStore? = nil
local storeReady, storeOrErr = pcall(function()
	return DataStoreService:GetDataStore(DATASTORE_NAME)
end)
if storeReady then
	dataStore = storeOrErr
else
	warn("[DataService] DataStore no disponible (normal en Studio sin API activada). Usando memoria temporal.")
end

local profiles: { [Player]: PlayerProfile } = {}

local function createDefaultProfile(): PlayerProfile
	return {
		Coins = GameConfig.StartingCoins,
		TotalCaught = 0,
		EquippedRod = "bambu",
		OwnedRods = { bambu = true },
		UnlockedPondSlots = GameConfig.StartingPondSlots,
		Inventory = {},
		Ponds = {},
		PendingFarmCoins = 0,
		Discovered = {},
		ActiveBuffs = {},
	}
end

local function createLeaderstats(player: Player, profile: PlayerProfile)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	stats.Parent = player

	local coins = Instance.new("IntValue")
	coins.Name = "Monedas"
	coins.Value = math.floor(profile.Coins)
	coins.Parent = stats

	local caught = Instance.new("IntValue")
	caught.Name = "Peces"
	caught.Value = profile.TotalCaught
	caught.Parent = stats
end

function DataService.SyncLeaderstats(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	local coins = stats:FindFirstChild("Monedas")
	if coins and coins:IsA("IntValue") then
		coins.Value = math.floor(profile.Coins)
	end
	local caught = stats:FindFirstChild("Peces")
	if caught and caught:IsA("IntValue") then
		caught.Value = profile.TotalCaught
	end
end

function DataService.GenerateUid(): string
	return HttpService:GenerateGUID(false)
end

function DataService.LoadPlayer(player: Player): PlayerProfile
	local profile = createDefaultProfile()

	if dataStore then
		local ok, saved = pcall(function()
			return dataStore:GetAsync("player_" .. tostring(player.UserId))
		end)
		if ok and type(saved) == "table" then
			profile.Coins = tonumber(saved.Coins) or profile.Coins
			profile.TotalCaught = tonumber(saved.TotalCaught) or 0
			profile.EquippedRod = if type(saved.EquippedRod) == "string" then saved.EquippedRod else "bambu"
			if type(saved.OwnedRods) == "table" then
				profile.OwnedRods = saved.OwnedRods
				profile.OwnedRods.bambu = true
			end
			profile.UnlockedPondSlots = math.clamp(
				tonumber(saved.UnlockedPondSlots) or GameConfig.StartingPondSlots,
				GameConfig.StartingPondSlots,
				GameConfig.MaxPondSlots
			)
			if type(saved.Inventory) == "table" then
				for _, item in ipairs(saved.Inventory) do
					if type(item) == "table" and FishDatabase.ById[item.SpeciesId] then
						table.insert(profile.Inventory, {
							Uid = tostring(item.Uid or DataService.GenerateUid()),
							SpeciesId = item.SpeciesId,
							Weight = tonumber(item.Weight) or 1,
							IsShiny = item.IsShiny == true,
						})
					end
				end
			end
			if type(saved.Ponds) == "table" then
				for slotKey, item in pairs(saved.Ponds) do
					if type(item) == "table" and FishDatabase.ById[item.SpeciesId] then
						profile.Ponds[tostring(slotKey)] = {
							Uid = tostring(item.Uid or DataService.GenerateUid()),
							SpeciesId = item.SpeciesId,
							Weight = tonumber(item.Weight) or 1,
							IsShiny = item.IsShiny == true,
						}
					end
				end
			end
			profile.PendingFarmCoins = tonumber(saved.PendingFarmCoins) or 0
			if type(saved.Discovered) == "table" then
				profile.Discovered = saved.Discovered
			end
			if type(saved.SavedBuffs) == "table" then
				local now = os.clock()
				for _, b in ipairs(saved.SavedBuffs) do
					if type(b) == "table" and tonumber(b.Remaining) and b.Remaining > 1 and type(b.Buffs) == "table" then
						table.insert(profile.ActiveBuffs, {
							Id = tostring(b.Id or DataService.GenerateUid()),
							Name = tostring(b.Name or "Efecto"),
							SourceSpeciesId = tostring(b.SourceSpeciesId or ""),
							ExpiresAt = now + b.Remaining,
							Buffs = b.Buffs,
						})
					end
				end
			end
		elseif not ok then
			warn("[DataService] No se pudo cargar DataStore para " .. player.Name .. ": " .. tostring(saved))
		end
	end

	profiles[player] = profile
	createLeaderstats(player, profile)
	return profile
end

function DataService.SavePlayer(player: Player)
	local profile = profiles[player]
	if not profile or not dataStore then
		return
	end

	local now = os.clock()
	local savedBuffs = {}
	for _, entry in ipairs(profile.ActiveBuffs) do
		local rem = entry.ExpiresAt - now
		if rem > 1 then
			table.insert(savedBuffs, {
				Id = entry.Id,
				Name = entry.Name,
				SourceSpeciesId = entry.SourceSpeciesId,
				Remaining = math.floor(rem),
				Buffs = entry.Buffs,
			})
		end
	end

	local payload = {
		Coins = math.floor(profile.Coins),
		TotalCaught = profile.TotalCaught,
		EquippedRod = profile.EquippedRod,
		OwnedRods = profile.OwnedRods,
		UnlockedPondSlots = profile.UnlockedPondSlots,
		Inventory = profile.Inventory,
		Ponds = profile.Ponds,
		PendingFarmCoins = math.floor(profile.PendingFarmCoins),
		Discovered = profile.Discovered,
		SavedBuffs = savedBuffs,
	}

	local ok, err = pcall(function()
		dataStore:SetAsync("player_" .. tostring(player.UserId), payload)
	end)
	if not ok then
		warn("[DataService] Error al guardar datos de " .. player.Name .. ": " .. tostring(err))
	end
end

function DataService.UnloadPlayer(player: Player)
	DataService.SavePlayer(player)
	profiles[player] = nil
end

function DataService.GetProfile(player: Player): PlayerProfile?
	return profiles[player]
end

function DataService.GetAllProfiles(): { [Player]: PlayerProfile }
	return profiles
end

function DataService.AddCoins(player: Player, amount: number)
	local profile = profiles[player]
	if not profile or amount <= 0 then
		return
	end
	profile.Coins += math.floor(amount + 0.5)
	DataService.SyncLeaderstats(player)
end

function DataService.SpendCoins(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile or amount < 0 or profile.Coins < amount then
		return false
	end
	profile.Coins -= math.floor(amount)
	DataService.SyncLeaderstats(player)
	return true
end

return DataService
