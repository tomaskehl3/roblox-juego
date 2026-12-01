--!strict
-- Gestiona las parcelas de granja, estanques 3D, peces nadando, generación pasiva de monedas y desbloqueo de slots

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local FishDatabase = require(Shared.Config.FishDatabase)
local Remotes = require(Shared.Remotes)

local DataService = require(script.Parent.DataService)
local BuffService = require(script.Parent.BuffService)
local WorldBuilder = require(script.Parent.WorldBuilder)

type SwimmingEntry = {
	Model: Model,
	Center: Vector3,
	RadiusX: number,
	RadiusZ: number,
	Speed: number,
	Phase: number,
}

local FarmService = {}

local plotsFolder: Folder? = nil
local playerToPlot: { [Player]: Model } = {}
local plotToPlayer: { [Model]: Player } = {}
local swimmingByPlot: { [Model]: { [number]: SwimmingEntry } } = {}
local collectDebounce: { [Player]: number } = {}

local function updateSign(part: BasePart?, titleText: string, subtitleText: string, color: Color3?)
	if not part then
		return
	end
	local gui = part:FindFirstChild("SignGui")
	if not gui or not gui:IsA("BillboardGui") then
		return
	end
	local bg = gui:FindFirstChildOfClass("Frame")
	if not bg then
		return
	end
	local title = bg:FindFirstChild("Title")
	if title and title:IsA("TextLabel") then
		title.Text = titleText
	end
	local sub = bg:FindFirstChild("Subtitle")
	if sub and sub:IsA("TextLabel") then
		sub.Text = subtitleText
		if color then
			sub.TextColor3 = color
		end
	end
	local stroke = bg:FindFirstChildOfClass("UIStroke")
	if stroke and color then
		stroke.Color = color
	end
end

local function clearPlotFish(plot: Model)
	local entries = swimmingByPlot[plot]
	if entries then
		for _, entry in pairs(entries) do
			if entry.Model and entry.Model.Parent then
				entry.Model:Destroy()
			end
		end
	end
	swimmingByPlot[plot] = {}
end

function FarmService.RefreshPlotVisuals(player: Player)
	local plot = playerToPlot[player]
	local profile = DataService.GetProfile(player)
	if not plot or not profile then
		return
	end

	clearPlotFish(plot)

	local ownerSign = plot:FindFirstChild("OwnerSign") :: BasePart?
	updateSign(ownerSign, "🏡 Granja de " .. player.Name, tostring(profile.UnlockedPondSlots) .. "/" .. tostring(GameConfig.MaxPondSlots) .. " estanques", Color3.fromRGB(74, 222, 128))

	local collectPad = plot:FindFirstChild("CollectPad") :: BasePart?
	updateSign(collectPad, "💰 Cobrar Granja", "$" .. tostring(math.floor(profile.PendingFarmCoins)) .. " acumulados", Color3.fromRGB(250, 204, 21))

	local pondsFolder = plot:FindFirstChild("Ponds")
	if not pondsFolder then
		return
	end

	for slotIndex = 1, GameConfig.MaxPondSlots do
		local pondModel = pondsFolder:FindFirstChild("Pond_" .. tostring(slotIndex))
		if pondModel and pondModel:IsA("Model") then
			local water = pondModel:FindFirstChild("Water") :: BasePart?
			if water then
				local isUnlocked = slotIndex <= profile.UnlockedPondSlots
				local fish = profile.Ponds[tostring(slotIndex)]

				if not isUnlocked then
					water.Color = Color3.fromRGB(71, 85, 105)
					water.Transparency = 0.1
					local price = GameConfig.PondSlotPrices[slotIndex] or 9999
					updateSign(water, "🔒 Estanque #" .. tostring(slotIndex), "Desbloquear: $" .. tostring(price), Color3.fromRGB(148, 163, 184))
				elseif fish then
					local species = FishDatabase.ById[fish.SpeciesId]
					local rarityCfg = if species then GameConfig.Rarities[species.Rarity] else nil
					water.Color = Color3.fromRGB(34, 197, 238)
					water.Transparency = 0.25

					if species then
						local income = FishDatabase.GetIncomePerSec(fish)
						local shinyPrefix = if fish.IsShiny then "✨ " else ""
						updateSign(
							water,
							shinyPrefix .. species.Name,
							string.format("+$%.1f/s • %s", income, FishDatabase.FormatBuffs(species.PassiveBuffs)),
							if rarityCfg then rarityCfg.Color else Color3.fromRGB(56, 189, 248)
						)

						local fishModel = WorldBuilder.CreateFishVisual(species, fish.IsShiny)
						fishModel.Parent = pondModel
						local center = water.Position + Vector3.new(0, 0.25, 0)
						fishModel:PivotTo(CFrame.new(center))

						swimmingByPlot[plot][slotIndex] = {
							Model = fishModel,
							Center = center,
							RadiusX = 1.45,
							RadiusZ = 1.05,
							Speed = 1.3 + (slotIndex % 3) * 0.25,
							Phase = slotIndex * 1.1,
						}
					end
				else
					water.Color = Color3.fromRGB(56, 189, 248)
					water.Transparency = 0.28
					updateSign(water, "Estanque #" .. tostring(slotIndex), "Vacío (colocá un pez)", Color3.fromRGB(125, 211, 252))
				end
			end
		end
	end
end

function FarmService.CollectCoins(player: Player): (boolean, string, number)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Perfil no cargado", 0
	end

	local amount = math.floor(profile.PendingFarmCoins)
	if amount <= 0 then
		return false, "Todavía no hay monedas acumuladas en tus estanques.", 0
	end

	profile.PendingFarmCoins -= amount
	DataService.AddCoins(player, amount)

	local plot = playerToPlot[player]
	if plot then
		local collectPad = plot:FindFirstChild("CollectPad") :: BasePart?
		updateSign(collectPad, "💰 Cobrar Granja", "$" .. tostring(math.floor(profile.PendingFarmCoins)) .. " acumulados", Color3.fromRGB(250, 204, 21))
	end

	BuffService.Notify(player, "💰 Granja Cobrada", "Cobraste $" .. tostring(amount) .. " de tus estanques.", Color3.fromRGB(74, 222, 128))
	BuffService.PushState(player)
	return true, "Cobraste $" .. tostring(amount), amount
end

function FarmService.PlaceFish(player: Player, fishUid: string, slotIndex: number): (boolean, string)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Perfil no encontrado"
	end

	slotIndex = math.floor(tonumber(slotIndex) or 0)
	if slotIndex < 1 or slotIndex > profile.UnlockedPondSlots then
		return false, "Ese estanque está bloqueado o no existe."
	end

	local invIdx: number? = nil
	for i, item in ipairs(profile.Inventory) do
		if item.Uid == fishUid then
			invIdx = i
			break
		end
	end
	if not invIdx then
		return false, "No se encontró ese pez en tu inventario."
	end

	local chosenFish = table.remove(profile.Inventory, invIdx) :: FishDatabase.FishInstance
	local slotKey = tostring(slotIndex)
	local previousFish = profile.Ponds[slotKey]
	if previousFish then
		table.insert(profile.Inventory, previousFish)
	end

	profile.Ponds[slotKey] = chosenFish
	BuffService.ApplyCharacterStats(player)
	FarmService.RefreshPlotVisuals(player)
	BuffService.PushState(player)

	local species = FishDatabase.ById[chosenFish.SpeciesId]
	local name = if species then species.Name else "Pez"
	BuffService.Notify(player, "🐟 Estanque #" .. slotKey, name .. " ahora produce monedas y otorga sus buffs pasivos.", Color3.fromRGB(56, 189, 248))
	return true, "Pez colocado en el estanque #" .. slotKey
end

function FarmService.RemoveFish(player: Player, slotIndex: number): (boolean, string)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Perfil no encontrado"
	end

	local slotKey = tostring(math.floor(tonumber(slotIndex) or 0))
	local fish = profile.Ponds[slotKey]
	if not fish then
		return false, "Ese estanque ya está vacío."
	end

	if #profile.Inventory >= GameConfig.MaxInventorySize then
		return false, "Tu inventario está lleno. Vendé o consumí algún pez primero."
	end

	profile.Ponds[slotKey] = nil
	table.insert(profile.Inventory, fish)

	BuffService.ApplyCharacterStats(player)
	FarmService.RefreshPlotVisuals(player)
	BuffService.PushState(player)
	return true, "Pez devuelto al inventario."
end

function FarmService.UnlockSlot(player: Player): (boolean, string)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Perfil no encontrado"
	end

	if profile.UnlockedPondSlots >= GameConfig.MaxPondSlots then
		return false, "Ya desbloqueaste todos los estanques disponibles."
	end

	local nextSlot = profile.UnlockedPondSlots + 1
	local price = GameConfig.PondSlotPrices[nextSlot]
	if not price then
		return false, "No hay precio configurado para este slot."
	end

	if not DataService.SpendCoins(player, price) then
		return false, "Necesitás $" .. tostring(price) .. " para desbloquear el estanque #" .. tostring(nextSlot) .. "."
	end

	profile.UnlockedPondSlots = nextSlot
	FarmService.RefreshPlotVisuals(player)
	BuffService.PushState(player)
	BuffService.Notify(player, "🎉 Nuevo Estanque", "¡Desbloqueaste el Estanque #" .. tostring(nextSlot) .. "!", Color3.fromRGB(250, 204, 21))
	return true, "Estanque #" .. tostring(nextSlot) .. " desbloqueado."
end

function FarmService.AssignPlot(player: Player)
	if not plotsFolder then
		return
	end

	for i = 1, 6 do
		local plot = plotsFolder:FindFirstChild("FarmPlot_" .. tostring(i))
		if plot and plot:IsA("Model") and not plotToPlayer[plot] then
			plotToPlayer[plot] = player
			playerToPlot[player] = plot
			FarmService.RefreshPlotVisuals(player)
			return
		end
	end
end

function FarmService.ReleasePlot(player: Player)
	local plot = playerToPlot[player]
	if not plot then
		return
	end

	clearPlotFish(plot)
	plotToPlayer[plot] = nil
	playerToPlot[player] = nil
	collectDebounce[player] = nil

	local idx = plot:GetAttribute("PlotIndex") or "?"
	updateSign(plot:FindFirstChild("OwnerSign") :: BasePart?, "🏡 Parcela Libre #" .. tostring(idx), "Disponible para un jugador", Color3.fromRGB(74, 222, 128))
	updateSign(plot:FindFirstChild("CollectPad") :: BasePart?, "💰 Cobrar Granja", "$0 acumulados", Color3.fromRGB(250, 204, 21))

	local pondsFolder = plot:FindFirstChild("Ponds")
	if pondsFolder then
		for slotIndex = 1, GameConfig.MaxPondSlots do
			local pondModel = pondsFolder:FindFirstChild("Pond_" .. tostring(slotIndex))
			if pondModel and pondModel:IsA("Model") then
				local water = pondModel:FindFirstChild("Water") :: BasePart?
				if water then
					water.Color = Color3.fromRGB(56, 189, 248)
					water.Transparency = 0.25
					updateSign(water, "Estanque #" .. tostring(slotIndex), "Vacío", Color3.fromRGB(56, 189, 248))
				end
			end
		end
	end
end

function FarmService.Init(world: Folder)
	plotsFolder = world:FindFirstChild("FarmPlots") :: Folder?

	-- Conectar CollectPads de cada parcela
	if plotsFolder then
		for _, plot in ipairs(plotsFolder:GetChildren()) do
			if plot:IsA("Model") then
				local collectPad = plot:FindFirstChild("CollectPad") :: BasePart?
				if collectPad then
					local prompt = collectPad:FindFirstChild("CollectPrompt")
					if prompt and prompt:IsA("ProximityPrompt") then
						prompt.Triggered:Connect(function(player)
							if plotToPlayer[plot] == player then
								FarmService.CollectCoins(player)
							else
								BuffService.Notify(player, "🏡 Granja Ajena", "Solo el dueño de esta parcela puede cobrar aquí.", Color3.fromRGB(248, 113, 113))
							end
						end)
					end

					collectPad.Touched:Connect(function(hit)
						local character = hit.Parent
						if not character then
							return
						end
						local player = Players:GetPlayerFromCharacter(character)
						if not player or plotToPlayer[plot] ~= player then
							return
						end
						local now = os.clock()
						if (collectDebounce[player] or 0) > now then
							return
						end
						collectDebounce[player] = now + 1.5
						local profile = DataService.GetProfile(player)
						if profile and profile.PendingFarmCoins >= 1 then
							FarmService.CollectCoins(player)
						end
					end)
				end
			end
		end
	end

	-- RemoteFunction para acciones de granja desde la UI
	local farmRemote = Remotes.GetFunction("FarmAction")
	farmRemote.OnServerInvoke = function(player: Player, action: string, arg1: any, arg2: any)
		if action == "PlaceFish" then
			return FarmService.PlaceFish(player, tostring(arg1), tonumber(arg2) or 1)
		elseif action == "RemoveFish" then
			return FarmService.RemoveFish(player, tonumber(arg1) or 1)
		elseif action == "CollectCoins" then
			return FarmService.CollectCoins(player)
		elseif action == "UnlockSlot" then
			return FarmService.UnlockSlot(player)
		end
		return false, "Acción de granja desconocida"
	end

	-- Animación fluida de peces nadando en los estanques
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for _, entries in pairs(swimmingByPlot) do
			for _, entry in pairs(entries) do
				if entry.Model and entry.Model.PrimaryPart then
					local angle = t * entry.Speed + entry.Phase
					local x = math.cos(angle) * entry.RadiusX
					local z = math.sin(angle) * entry.RadiusZ
					local y = math.sin(t * 3 + entry.Phase) * 0.12

					local nextAngle = angle + 0.08
					local nx = math.cos(nextAngle) * entry.RadiusX
					local nz = math.sin(nextAngle) * entry.RadiusZ

					local pos = entry.Center + Vector3.new(x, y, z)
					local lookPos = entry.Center + Vector3.new(nx, y, nz)
					-- El frente del modelo de pez apunta en +X, ajustamos +90° respecto a CFrame.lookAt (-Z)
					local cf = CFrame.lookAt(pos, lookPos) * CFrame.Angles(0, math.pi / 2, 0)
					entry.Model:PivotTo(cf)
				end
			end
		end
	end)

	-- Loop de producción pasiva de monedas y expiración de buffs (cada 1 segundo)
	task.spawn(function()
		while true do
			task.wait(GameConfig.Fishing.FarmTickSeconds)
			for player, profile in pairs(DataService.GetAllProfiles()) do
				if player.Parent == Players then
					local expired = BuffService.PruneExpiredBuffs(player)
					if expired then
						BuffService.ApplyCharacterStats(player)
					end

					local stats = BuffService.ComputeStats(player)
					local produced = stats.TotalPondIncomePerSec * GameConfig.Fishing.FarmTickSeconds
					if produced > 0 then
						profile.PendingFarmCoins += produced
						local plot = playerToPlot[player]
						if plot then
							local collectPad = plot:FindFirstChild("CollectPad") :: BasePart?
							updateSign(collectPad, "💰 Cobrar Granja", "$" .. tostring(math.floor(profile.PendingFarmCoins)) .. " acumulados", Color3.fromRGB(250, 204, 21))
						end
					end

					if produced > 0 or expired or #profile.ActiveBuffs > 0 then
						BuffService.PushState(player)
					end
				end
			end
		end
	end)
end

return FarmService
