--!strict
-- Gestiona las cañas de pescar 3D, lanzamiento, boya visual, cálculo de suerte/rareza y validación de capturas

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local FishDatabase = require(Shared.Config.FishDatabase)
local RodDatabase = require(Shared.Config.RodDatabase)
local Remotes = require(Shared.Remotes)

local DataService = require(script.Parent.DataService)
local BuffService = require(script.Parent.BuffService)
local WorldBuilder = require(script.Parent.WorldBuilder)

type FishingSession = {
	State: "Casting" | "Biting",
	SessionId: number,
	RolledFish: FishDatabase.FishInstance?,
	BiteTimestamp: number?,
	Bobber: BasePart?,
	Line: Beam?,
	Attachments: { Attachment },
}

local FishingService = {}

local lakePart: BasePart? = nil
local sessions: { [Player]: FishingSession } = {}
local nextSessionId = 0

local function cleanupSession(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	if session.Line and session.Line.Parent then
		session.Line:Destroy()
	end
	if session.Bobber and session.Bobber.Parent then
		session.Bobber:Destroy()
	end
	for _, att in ipairs(session.Attachments) do
		if att and att.Parent then
			att:Destroy()
		end
	end
	sessions[player] = nil
end

-- Construye una herramienta Tool 3D para la caña equipada
local function createRodTool(rod: RodDatabase.RodConfig): Tool
	local tool = Instance.new("Tool")
	tool.Name = rod.Name
	tool:SetAttribute("IsFishingRod", true)
	tool:SetAttribute("RodId", rod.Id)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.4, 0) * CFrame.Angles(math.rad(-20), 0, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.35, 1.4, 0.35)
	handle.Color = rod.AccentColor
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local shaft = Instance.new("Part")
	shaft.Name = "Shaft"
	shaft.Size = Vector3.new(0.16, 4.8, 0.16)
	shaft.Color = rod.Color
	shaft.Material = Enum.Material.SmoothPlastic
	shaft.CanCollide = false
	shaft.Massless = true
	shaft.CFrame = handle.CFrame * CFrame.new(0, 3.0, 0)
	shaft.Parent = tool

	local weld1 = Instance.new("WeldConstraint")
	weld1.Part0 = handle
	weld1.Part1 = shaft
	weld1.Parent = shaft

	local tip = Instance.new("Part")
	tip.Name = "Tip"
	tip.Shape = Enum.PartType.Ball
	tip.Size = Vector3.new(0.26, 0.26, 0.26)
	tip.Color = rod.AccentColor
	tip.Material = Enum.Material.Neon
	tip.CanCollide = false
	tip.Massless = true
	tip.CFrame = shaft.CFrame * CFrame.new(0, 2.45, 0)
	tip.Parent = tool

	local weld2 = Instance.new("WeldConstraint")
	weld2.Part0 = shaft
	weld2.Part1 = tip
	weld2.Parent = tip

	return tool
end

function FishingService.GiveEquippedRod(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end

	local rodCfg = RodDatabase.ById[profile.EquippedRod] or RodDatabase.ById.bambu
	if not rodCfg then
		return
	end

	-- Quitar cañas previas del Backpack y Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, child in ipairs(backpack:GetChildren()) do
			if child:IsA("Tool") and child:GetAttribute("IsFishingRod") then
				child:Destroy()
			end
		end
	end

	local character = player.Character
	local hadEquipped = false
	if character then
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Tool") and child:GetAttribute("IsFishingRod") then
				hadEquipped = true
				child:Destroy()
			end
		end
	end

	local newTool = createRodTool(rodCfg)
	if hadEquipped and character then
		newTool.Parent = character
	elseif backpack then
		newTool.Parent = backpack
	end
end

-- Calcula distancia del jugador al borde más cercano del lago
local function getClosestWaterPoint(playerPos: Vector3): (Vector3, number)
	if not lakePart then
		local fallback = WorldBuilder.LAKE_CENTER
		return fallback, (playerPos - fallback).Magnitude
	end

	local pos = lakePart.Position
	local half = lakePart.Size * 0.5
	local clampedX = math.clamp(playerPos.X, pos.X - half.X + 4, pos.X + half.X - 4)
	local clampedZ = math.clamp(playerPos.Z, pos.Z - half.Z + 4, pos.Z + half.Z - 4)
	local surfaceY = pos.Y + half.Y
	local closest = Vector3.new(clampedX, surfaceY, clampedZ)
	local flatDist = Vector3.new(playerPos.X - closest.X, 0, playerPos.Z - closest.Z).Magnitude
	return closest, flatDist
end

local function rollFish(stats: BuffService.ComputedStats): FishDatabase.FishInstance
	-- Calcular pesos de rareza modificados por la Suerte
	local weighted: { { RarityId: string, Weight: number } } = {}
	local totalWeight = 0

	for _, rarityId in ipairs(GameConfig.RarityOrder) do
		local cfg = GameConfig.Rarities[rarityId]
		local luckBoost = 1
		if cfg.Order >= 2 then
			luckBoost = 1 + math.max(0, stats.Luck) * (cfg.Order - 1) * 0.65
		end
		local w = cfg.Weight * luckBoost
		totalWeight += w
		table.insert(weighted, { RarityId = rarityId, Weight = w })
	end

	local roll = math.random() * totalWeight
	local chosenRarity = "Comun"
	local acc = 0
	for _, entry in ipairs(weighted) do
		acc += entry.Weight
		if roll <= acc then
			chosenRarity = entry.RarityId
			break
		end
	end

	local pool = FishDatabase.ByRarity[chosenRarity]
	if not pool or #pool == 0 then
		pool = FishDatabase.All
	end
	local species = pool[math.random(1, #pool)]

	-- Peso influenciado por WeightBonus
	local rawT = math.random() ^ (1 / (1 + math.max(0, stats.WeightBonus) * 0.8))
	local weight = species.MinWeight + rawT * (species.MaxWeight - species.MinWeight)
	weight = math.floor(weight * (1 + math.max(0, stats.WeightBonus) * 0.25) * 10 + 0.5) / 10

	local shinyChance = math.min(0.45, GameConfig.ShinyChance * (1 + math.max(0, stats.Luck) * 0.35))
	local isShiny = math.random() < shinyChance

	return {
		Uid = DataService.GenerateUid(),
		SpeciesId = species.Id,
		Weight = math.max(0.1, weight),
		IsShiny = isShiny,
	}
end

local function spawnBobberVisual(player: Player, targetWaterPos: Vector3): (BasePart, Beam?, { Attachment })
	local bobber = Instance.new("Part")
	bobber.Name = "Bobber_" .. player.Name
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(0.85, 0.85, 0.85)
	bobber.Color = Color3.fromRGB(239, 68, 68)
	bobber.Material = Enum.Material.Neon
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.Position = targetWaterPos + Vector3.new(0, 0.2, 0)
	bobber.Parent = Workspace

	local attachments: { Attachment } = {}
	local beam: Beam? = nil

	local character = player.Character
	if character then
		local originPart: BasePart? = nil
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Tool") and child:GetAttribute("IsFishingRod") then
				originPart = child:FindFirstChild("Tip") :: BasePart?
				break
			end
		end
		if not originPart then
			originPart = character:FindFirstChild("RightHand") :: BasePart?
				or character:FindFirstChild("Right Arm") :: BasePart?
				or character:FindFirstChild("HumanoidRootPart") :: BasePart?
		end

		if originPart then
			local att0 = Instance.new("Attachment")
			att0.Parent = originPart
			local att1 = Instance.new("Attachment")
			att1.Parent = bobber

			local line = Instance.new("Beam")
			line.Attachment0 = att0
			line.Attachment1 = att1
			line.Width0 = 0.05
			line.Width1 = 0.05
			line.Color = ColorSequence.new(Color3.fromRGB(241, 245, 249))
			line.CurveSize0 = -1.5
			line.CurveSize1 = 1.5
			line.FaceCamera = true
			line.Parent = bobber

			table.insert(attachments, att0)
			table.insert(attachments, att1)
			beam = line
		end
	end

	return bobber, beam, attachments
end

function FishingService.HandleStartCast(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end

	if sessions[player] then
		return
	end

	if #profile.Inventory >= GameConfig.MaxInventorySize then
		BuffService.Notify(player, "🎒 Inventario Lleno", "Vendé o consumí algunos peces antes de seguir pescando.", Color3.fromRGB(248, 113, 113))
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return
	end

	local closestWater, flatDist = getClosestWaterPoint(root.Position)
	if flatDist > 26 then
		BuffService.Notify(player, "🌊 Muy lejos del agua", "Acercate al Muelle de Pesca o a la orilla del lago para lanzar la caña.", Color3.fromRGB(251, 191, 36))
		return
	end

	-- Posición de lanzamiento frente al jugador sobre el lago
	local lookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if lookFlat.Magnitude < 0.01 then
		lookFlat = Vector3.new(0, 0, 1)
	else
		lookFlat = lookFlat.Unit
	end
	local castSpot = root.Position + lookFlat * 16
	local bobberPos = getClosestWaterPoint(castSpot)
	-- Si quedó demasiado cerca del jugador, empujarla hacia el centro del lago
	if (Vector3.new(bobberPos.X, 0, bobberPos.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude < 6 then
		bobberPos = closestWater + Vector3.new(0, 0, 10)
	end

	local bobber, line, attachments = spawnBobberVisual(player, bobberPos)
	nextSessionId += 1
	local currentId = nextSessionId

	local session: FishingSession = {
		State = "Casting",
		SessionId = currentId,
		RolledFish = nil,
		BiteTimestamp = nil,
		Bobber = bobber,
		Line = line,
		Attachments = attachments,
	}
	sessions[player] = session

	local stats = BuffService.ComputeStats(player)
	local speedFactor = 1 + math.max(0, stats.CastSpeed)
	local minWait = math.max(GameConfig.Fishing.MinBiteTime, GameConfig.Fishing.BaseBiteTimeMin / speedFactor)
	local maxWait = math.max(minWait + 0.4, GameConfig.Fishing.BaseBiteTimeMax / speedFactor)
	local waitDuration = minWait + math.random() * (maxWait - minWait)

	local fishingRemote = Remotes.GetEvent("FishingAction")
	fishingRemote:FireClient(player, "CastStarted", { WaitTime = waitDuration })

	task.delay(waitDuration, function()
		local active = sessions[player]
		if not active or active.SessionId ~= currentId or active.State ~= "Casting" then
			return
		end

		local latestStats = BuffService.ComputeStats(player)
		local fish = rollFish(latestStats)
		local species = FishDatabase.ById[fish.SpeciesId]
		local rarityCfg = GameConfig.Rarities[species.Rarity]

		active.State = "Biting"
		active.RolledFish = fish
		active.BiteTimestamp = os.clock()

		if active.Bobber and active.Bobber.Parent then
			active.Bobber.Color = rarityCfg.Color
			active.Bobber.Position -= Vector3.new(0, 0.35, 0)
		end

		local finalBarWidth = math.clamp(rarityCfg.MinigameBarWidth + latestStats.BarSizeBonus, 0.12, 0.46)

		fishingRemote:FireClient(player, "BiteStarted", {
			RarityId = rarityCfg.Id,
			RarityName = rarityCfg.DisplayName,
			RarityColor = rarityCfg.Color,
			BarWidth = finalBarWidth,
			FishSpeed = rarityCfg.FishSpeed,
			FishMoveInterval = rarityCfg.FishMoveInterval,
			IsShinyHint = fish.IsShiny,
		})
	end)
end

function FishingService.HandleCompleteMinigame(player: Player, success: boolean)
	local session = sessions[player]
	if not session or session.State ~= "Biting" or not session.RolledFish then
		cleanupSession(player)
		return
	end

	local elapsed = os.clock() - (session.BiteTimestamp or 0)
	local rolledFish = session.RolledFish
	cleanupSession(player)

	local fishingRemote = Remotes.GetEvent("FishingAction")

	-- Anti-cheat básico: el minijuego requiere al menos 0.9 segundos para llenarse
	if not success or elapsed < 0.9 then
		fishingRemote:FireClient(player, "CatchResult", { Success = false })
		BuffService.Notify(player, "💨 ¡Se escapó!", "El pez logró soltarse del anzuelo. ¡Intentá de nuevo!", Color3.fromRGB(248, 113, 113))
		return
	end

	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end

	table.insert(profile.Inventory, rolledFish)
	profile.TotalCaught += 1
	local isNewDiscovery = not profile.Discovered[rolledFish.SpeciesId]
	profile.Discovered[rolledFish.SpeciesId] = true
	DataService.SyncLeaderstats(player)

	local species = FishDatabase.ById[rolledFish.SpeciesId]
	local rarityCfg = GameConfig.Rarities[species.Rarity]

	fishingRemote:FireClient(player, "CatchResult", {
		Success = true,
		Fish = rolledFish,
		IsNewDiscovery = isNewDiscovery,
	})

	local shinyText = if rolledFish.IsShiny then "✨ BRILLANTE " else ""
	local newText = if isNewDiscovery then " (¡NUEVO!)" else ""
	BuffService.Notify(
		player,
		"🎣 ¡Captura " .. rarityCfg.DisplayName .. "!" .. newText,
		string.format("%s%s (%.1f kg) — +$%.1f/s en estanque", shinyText, species.Name, rolledFish.Weight, FishDatabase.GetIncomePerSec(rolledFish)),
		rarityCfg.Color
	)

	BuffService.PushState(player)
end

function FishingService.CleanupPlayer(player: Player)
	cleanupSession(player)
end

function FishingService.Init(world: Folder)
	lakePart = world:FindFirstChild("FishingLake") :: BasePart?

	local fishingRemote = Remotes.GetEvent("FishingAction")
	fishingRemote.OnServerEvent:Connect(function(player: Player, action: string, payload: any)
		if action == "StartCast" then
			FishingService.HandleStartCast(player)
		elseif action == "CompleteMinigame" then
			local success = type(payload) == "table" and payload.Success == true
			FishingService.HandleCompleteMinigame(player, success)
		elseif action == "CancelCast" then
			cleanupSession(player)
		end
	end)
end

return FishingService
