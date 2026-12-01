--!strict
-- Gestiona compra/equipamiento de cañas, venta de peces (con multiplicador de monedas) y consumo de peces para buffs temporales

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local FishDatabase = require(Shared.Config.FishDatabase)
local RodDatabase = require(Shared.Config.RodDatabase)
local Remotes = require(Shared.Remotes)

local DataService = require(script.Parent.DataService)
local BuffService = require(script.Parent.BuffService)
local FishingService = require(script.Parent.FishingService)

local ShopService = {}

function ShopService.BuyRod(player: Player, rodId: string): (boolean, string)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Perfil no encontrado"
	end

	local rod = RodDatabase.ById[rodId]
	if not rod then
		return false, "Caña inválida"
	end

	if profile.OwnedRods[rodId] then
		return ShopService.EquipRod(player, rodId)
	end

	if not DataService.SpendCoins(player, rod.Price) then
		return false, "Te faltan monedas. Precio: $" .. tostring(rod.Price)
	end

	profile.OwnedRods[rodId] = true
	profile.EquippedRod = rodId

	FishingService.GiveEquippedRod(player)
	BuffService.ApplyCharacterStats(player)
	BuffService.PushState(player)
	BuffService.Notify(player, "🎣 ¡Nueva Caña!", "Compraste y equipaste: " .. rod.Name, rod.Color)
	return true, "Compraste y equipaste " .. rod.Name
end

function ShopService.EquipRod(player: Player, rodId: string): (boolean, string)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Perfil no encontrado"
	end

	local rod = RodDatabase.ById[rodId]
	if not rod or not profile.OwnedRods[rodId] then
		return false, "No tenés esa caña."
	end

	profile.EquippedRod = rodId
	FishingService.GiveEquippedRod(player)
	BuffService.ApplyCharacterStats(player)
	BuffService.PushState(player)
	return true, "Equipaste " .. rod.Name
end

function ShopService.SellFish(player: Player, fishUid: string): (boolean, string)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Perfil no encontrado"
	end

	local idx: number? = nil
	for i, item in ipairs(profile.Inventory) do
		if item.Uid == fishUid then
			idx = i
			break
		end
	end
	if not idx then
		return false, "Pez no encontrado en tu inventario."
	end

	local fish = table.remove(profile.Inventory, idx) :: FishDatabase.FishInstance
	local stats = BuffService.ComputeStats(player)
	local baseVal = FishDatabase.GetSellValue(fish)
	local finalVal = math.max(1, math.floor(baseVal * stats.CoinMultiplier + 0.5))

	DataService.AddCoins(player, finalVal)
	BuffService.PushState(player)

	local species = FishDatabase.ById[fish.SpeciesId]
	local name = if species then species.Name else "Pez"
	BuffService.Notify(player, "💰 Pez Vendido", string.format("Vendiste %s por $%d.", name, finalVal), Color3.fromRGB(250, 204, 21))
	return true, "Vendido por $" .. tostring(finalVal)
end

function ShopService.SellByRarity(player: Player, maxRarityOrder: number): (boolean, string)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Perfil no encontrado"
	end

	local stats = BuffService.ComputeStats(player)
	local totalCoins = 0
	local soldCount = 0

	for i = #profile.Inventory, 1, -1 do
		local fish = profile.Inventory[i]
		local species = FishDatabase.ById[fish.SpeciesId]
		local rarityCfg = if species then GameConfig.Rarities[species.Rarity] else nil
		if rarityCfg and rarityCfg.Order <= maxRarityOrder and not fish.IsShiny then
			local val = math.max(1, math.floor(FishDatabase.GetSellValue(fish) * stats.CoinMultiplier + 0.5))
			totalCoins += val
			soldCount += 1
			table.remove(profile.Inventory, i)
		end
	end

	if soldCount == 0 then
		return false, "No tenés peces elegibles para venta rápida (los Brillantes se conservan)."
	end

	DataService.AddCoins(player, totalCoins)
	BuffService.PushState(player)
	BuffService.Notify(
		player,
		"💰 Venta Rápida",
		string.format("Vendiste %d peces por $%d (se conservaron los Brillantes).", soldCount, totalCoins),
		Color3.fromRGB(250, 204, 21)
	)
	return true, string.format("Vendiste %d peces por $%d", soldCount, totalCoins)
end

function ShopService.ConsumeFish(player: Player, fishUid: string): (boolean, string)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Perfil no encontrado"
	end

	local idx: number? = nil
	for i, item in ipairs(profile.Inventory) do
		if item.Uid == fishUid then
			idx = i
			break
		end
	end
	if not idx then
		return false, "Pez no encontrado en tu inventario."
	end

	local fish = table.remove(profile.Inventory, idx) :: FishDatabase.FishInstance
	local species = FishDatabase.ById[fish.SpeciesId]
	if not species then
		return false, "Especie inválida."
	end

	BuffService.ActivateConsumable(player, species, fish.IsShiny)
	BuffService.PushState(player)

	local dur = math.floor(species.Consumable.Duration * (if fish.IsShiny then 1.35 else 1))
	BuffService.Notify(
		player,
		"⚡ ¡Efecto Activado: " .. species.Consumable.Name .. "!",
		string.format("%s durante %ds", FishDatabase.FormatBuffs(species.Consumable.Buffs), dur),
		Color3.fromRGB(192, 132, 252)
	)
	return true, "Efecto " .. species.Consumable.Name .. " activado"
end

function ShopService.Init()
	local shopRemote = Remotes.GetFunction("ShopAction")
	shopRemote.OnServerInvoke = function(player: Player, action: string, arg1: any)
		if action == "BuyRod" then
			return ShopService.BuyRod(player, tostring(arg1))
		elseif action == "EquipRod" then
			return ShopService.EquipRod(player, tostring(arg1))
		end
		return false, "Acción de tienda desconocida"
	end

	local invRemote = Remotes.GetFunction("InventoryAction")
	invRemote.OnServerInvoke = function(player: Player, action: string, arg1: any)
		if action == "SellFish" then
			return ShopService.SellFish(player, tostring(arg1))
		elseif action == "SellByRarity" then
			return ShopService.SellByRarity(player, tonumber(arg1) or 2)
		elseif action == "ConsumeFish" then
			return ShopService.ConsumeFish(player, tostring(arg1))
		elseif action == "GetState" then
			return BuffService.BuildClientState(player)
		end
		return false, "Acción de inventario desconocida"
	end
end

return ShopService
