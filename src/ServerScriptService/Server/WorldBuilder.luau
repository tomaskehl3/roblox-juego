--!strict
-- Construye automáticamente un mapa jugable inicial (Isla, Muelle, Lago, Tienda y Parcelas de Granja)
-- Si ya existe una carpeta "AquaGranjaWorld" personalizada en Workspace, la reutiliza.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishDatabase = require(Shared.Config.FishDatabase)
local Remotes = require(Shared.Remotes)

local WorldBuilder = {}

WorldBuilder.ISLAND_TOP_Y = 12
WorldBuilder.WATER_SURFACE_Y = 10.2
WorldBuilder.LAKE_CENTER = Vector3.new(0, 10.2, 62)

local function makePart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(part :: any)[k] = v
	end
	return part
end

local function addBillboard(parent: BasePart, titleText: string, subtitleText: string?, offsetY: number?, color: Color3?): (BillboardGui, TextLabel, TextLabel?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "SignGui"
	gui.Size = UDim2.fromOffset(220, 62)
	gui.StudsOffset = Vector3.new(0, offsetY or 4, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 120
	gui.Adornee = parent
	gui.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	bg.BackgroundTransparency = 0.2
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Color3.fromRGB(56, 189, 248)
	stroke.Thickness = 2
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = if subtitleText then UDim2.new(1, -12, 0.56, 0) else UDim2.new(1, -12, 1, 0)
	title.Position = UDim2.fromOffset(6, 2)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(248, 250, 252)
	title.Text = titleText
	title.Parent = bg

	local subtitle: TextLabel? = nil
	if subtitleText then
		local sub = Instance.new("TextLabel")
		sub.Name = "Subtitle"
		sub.Size = UDim2.new(1, -12, 0.38, 0)
		sub.Position = UDim2.new(0, 6, 0.58, 0)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamMedium
		sub.TextScaled = true
		sub.TextColor3 = color or Color3.fromRGB(125, 211, 252)
		sub.Text = subtitleText
		sub.Parent = bg
		subtitle = sub
	end

	return gui, title, subtitle
end

local function buildStall(parent: Instance, name: string, center: Vector3, accentColor: Color3, title: string, promptText: string, uiTarget: string)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	local baseY = center.Y

	-- Piso del puesto
	makePart({
		Name = "Floor",
		Size = Vector3.new(14, 0.6, 10),
		Position = Vector3.new(center.X, baseY + 0.3, center.Z),
		Color = Color3.fromRGB(120, 86, 56),
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})

	-- Mostrador
	local counter = makePart({
		Name = "Counter",
		Size = Vector3.new(11, 3.2, 2.5),
		Position = Vector3.new(center.X, baseY + 2.2, center.Z + 2.2),
		Color = Color3.fromRGB(160, 112, 70),
		Material = Enum.Material.Wood,
		Parent = model,
	})

	-- Postes
	for _, xOff in ipairs({ -5.8, 5.8 }) do
		for _, zOff in ipairs({ -3.8, 3.8 }) do
			makePart({
				Name = "Post",
				Size = Vector3.new(0.8, 8.5, 0.8),
				Position = Vector3.new(center.X + xOff, baseY + 4.85, center.Z + zOff),
				Color = Color3.fromRGB(92, 64, 42),
				Material = Enum.Material.Wood,
				Parent = model,
			})
		end
	end

	-- Techo
	local roof = makePart({
		Name = "Roof",
		Size = Vector3.new(15.5, 1, 11.5),
		Position = Vector3.new(center.X, baseY + 9.4, center.Z),
		Color = accentColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})

	addBillboard(roof, title, "Presioná [E] para abrir", 3.2, accentColor)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = promptText
	prompt.ObjectText = title
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 12
	prompt.HoldDuration = 0
	prompt.Parent = counter

	prompt.Triggered:Connect(function(player)
		local openUI = Remotes.GetEvent("OpenUI")
		openUI:FireClient(player, uiTarget)
	end)
end

local function buildFarmPlot(parent: Instance, plotIndex: number, center: Vector3): Model
	local plot = Instance.new("Model")
	plot.Name = "FarmPlot_" .. tostring(plotIndex)
	plot:SetAttribute("PlotIndex", plotIndex)
	plot.Parent = parent

	local topY = center.Y

	-- Plataforma de parcela
	local pad = makePart({
		Name = "PlotGround",
		Size = Vector3.new(26, 0.6, 22),
		Position = Vector3.new(center.X, topY + 0.3, center.Z),
		Color = Color3.fromRGB(78, 134, 72),
		Material = Enum.Material.Grass,
		Parent = plot,
	})

	-- Borde decorativo de madera
	local borderColor = Color3.fromRGB(133, 94, 58)
	makePart({
		Name = "BorderBack",
		Size = Vector3.new(26.6, 1.2, 0.8),
		Position = Vector3.new(center.X, topY + 0.8, center.Z - 11.2),
		Color = borderColor,
		Material = Enum.Material.Wood,
		Parent = plot,
	})
	makePart({
		Name = "BorderLeft",
		Size = Vector3.new(0.8, 1.2, 22.8),
		Position = Vector3.new(center.X - 13.2, topY + 0.8, center.Z),
		Color = borderColor,
		Material = Enum.Material.Wood,
		Parent = plot,
	})
	makePart({
		Name = "BorderRight",
		Size = Vector3.new(0.8, 1.2, 22.8),
		Position = Vector3.new(center.X + 13.2, topY + 0.8, center.Z),
		Color = borderColor,
		Material = Enum.Material.Wood,
		Parent = plot,
	})

	-- Cartel del dueño de la granja
	local signPost = makePart({
		Name = "OwnerSign",
		Size = Vector3.new(1.2, 6, 1.2),
		Position = Vector3.new(center.X - 10, topY + 3.2, center.Z + 9.5),
		Color = Color3.fromRGB(102, 72, 46),
		Material = Enum.Material.Wood,
		Parent = plot,
	})
	addBillboard(signPost, "🏡 Parcela Libre #" .. tostring(plotIndex), "Disponible para un jugador", 4.5, Color3.fromRGB(74, 222, 128))

	-- Pad de Cobro (CollectPad)
	local collectPad = makePart({
		Name = "CollectPad",
		Size = Vector3.new(6, 0.8, 4),
		Position = Vector3.new(center.X, topY + 0.7, center.Z + 8.8),
		Color = Color3.fromRGB(34, 197, 94),
		Material = Enum.Material.Neon,
		Parent = plot,
	})
	addBillboard(collectPad, "💰 Cobrar Granja", "$0 acumulados", 3.6, Color3.fromRGB(250, 204, 21))

	local collectPrompt = Instance.new("ProximityPrompt")
	collectPrompt.Name = "CollectPrompt"
	collectPrompt.ActionText = "Cobrar Monedas"
	collectPrompt.ObjectText = "Estanques"
	collectPrompt.KeyboardKeyCode = Enum.KeyCode.E
	collectPrompt.MaxActivationDistance = 10
	collectPrompt.HoldDuration = 0
	collectPrompt.Parent = collectPad

	-- 6 Estanques organizados en 2 filas x 3 columnas
	local pondsFolder = Instance.new("Folder")
	pondsFolder.Name = "Ponds"
	pondsFolder.Parent = plot

	local colOffsets = { -7.5, 0, 7.5 }
	local rowOffsets = { -5.2, 1.8 }

	local slotNum = 1
	for _, zOff in ipairs(rowOffsets) do
		for _, xOff in ipairs(colOffsets) do
			local pondModel = Instance.new("Model")
			pondModel.Name = "Pond_" .. tostring(slotNum)
			pondModel:SetAttribute("SlotIndex", slotNum)
			pondModel.Parent = pondsFolder

			local px = center.X + xOff
			local pz = center.Z + zOff

			-- Borde de piedra del estanque
			makePart({
				Name = "Rim",
				Size = Vector3.new(6.2, 1.0, 5.4),
				Position = Vector3.new(px, topY + 0.9, pz),
				Color = Color3.fromRGB(148, 163, 184),
				Material = Enum.Material.Cobblestone,
				Parent = pondModel,
			})

			-- Agua del estanque
			local water = makePart({
				Name = "Water",
				Size = Vector3.new(5.2, 0.7, 4.4),
				Position = Vector3.new(px, topY + 1.15, pz),
				Color = Color3.fromRGB(56, 189, 248),
				Material = Enum.Material.Glass,
				Transparency = 0.25,
				CanCollide = false,
				Parent = pondModel,
			})
			addBillboard(water, "Estanque #" .. tostring(slotNum), "Vacío", 2.8, Color3.fromRGB(56, 189, 248))

			slotNum += 1
		end
	end

	plot.PrimaryPart = pad
	return plot
end

-- Construye un modelo 3D estilizado de pez para nadar en los estanques
function WorldBuilder.CreateFishVisual(species: FishDatabase.FishSpecies, isShiny: boolean): Model
	local model = Instance.new("Model")
	model.Name = "FishVisual_" .. species.Id

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(1.5, 0.9, 0.7)
	body.Color = species.PrimaryColor
	body.Material = if isShiny then Enum.Material.Neon else Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.Parent = model

	local tail = Instance.new("WedgePart")
	tail.Name = "Tail"
	tail.Size = Vector3.new(0.25, 0.8, 0.75)
	tail.Color = species.AccentColor
	tail.Material = Enum.Material.SmoothPlastic
	tail.Anchored = true
	tail.CanCollide = false
	tail.CFrame = body.CFrame * CFrame.new(-0.95, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
	tail.Parent = model

	local fin = Instance.new("Part")
	fin.Name = "DorsalFin"
	fin.Size = Vector3.new(0.65, 0.4, 0.16)
	fin.Color = species.AccentColor
	fin.Material = Enum.Material.SmoothPlastic
	fin.Anchored = true
	fin.CanCollide = false
	fin.CFrame = body.CFrame * CFrame.new(0, 0.45, 0)
	fin.Parent = model

	-- Ojos
	for _, zSide in ipairs({ -0.25, 0.25 }) do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.18, 0.18, 0.18)
		eye.Color = Color3.fromRGB(15, 23, 42)
		eye.Material = Enum.Material.SmoothPlastic
		eye.Anchored = true
		eye.CanCollide = false
		eye.CFrame = body.CFrame * CFrame.new(0.5, 0.12, zSide)
		eye.Parent = model
	end

	if isShiny then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(253, 224, 71)
		sparkles.Parent = body
	end

	model.PrimaryPart = body
	return model
end

function WorldBuilder.Build(): Folder
	local existing = Workspace:FindFirstChild("AquaGranjaWorld")
	if existing and existing:IsA("Folder") then
		return existing
	end

	-- Iluminación agradable de tarde soleada
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(100, 120, 140)
	Lighting.OutdoorAmbient = Color3.fromRGB(130, 150, 175)

	local world = Instance.new("Folder")
	world.Name = "AquaGranjaWorld"
	world.Parent = Workspace

	local topY = WorldBuilder.ISLAND_TOP_Y

	-- Isla principal (césped y base de roca)
	makePart({
		Name = "SpawnIsland",
		Size = Vector3.new(190, 12, 110),
		Position = Vector3.new(0, topY - 6, -30),
		Color = Color3.fromRGB(74, 160, 88),
		Material = Enum.Material.Grass,
		Parent = world,
	})

	-- Playa de arena bordeando el lago
	makePart({
		Name = "BeachShore",
		Size = Vector3.new(190, 2, 14),
		Position = Vector3.new(0, topY - 1.01, 28),
		Color = Color3.fromRGB(238, 214, 155),
		Material = Enum.Material.Sand,
		Parent = world,
	})

	-- Fondo arenoso del lago
	makePart({
		Name = "LakeBed",
		Size = Vector3.new(230, 2, 140),
		Position = Vector3.new(0, 2, 85),
		Color = Color3.fromRGB(186, 168, 124),
		Material = Enum.Material.Sand,
		Parent = world,
	})

	-- Agua del lago principal
	makePart({
		Name = "FishingLake",
		Size = Vector3.new(230, 8, 140),
		Position = Vector3.new(0, WorldBuilder.WATER_SURFACE_Y - 4, 85),
		Color = Color3.fromRGB(24, 154, 211),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		CanCollide = false,
		Parent = world,
	})

	-- Camino de piedra desde Spawn hacia el Muelle y las parcelas
	makePart({
		Name = "MainPath",
		Size = Vector3.new(10, 0.3, 56),
		Position = Vector3.new(0, topY + 0.15, -4),
		Color = Color3.fromRGB(190, 195, 204),
		Material = Enum.Material.Cobblestone,
		Parent = world,
	})

	-- Punto de Spawn
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "MainSpawn"
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(8, 0.5, 8)
	spawnLoc.CFrame = CFrame.new(0, topY + 0.25, -4) * CFrame.Angles(0, math.pi, 0)
	spawnLoc.Color = Color3.fromRGB(56, 189, 248)
	spawnLoc.Material = Enum.Material.SmoothPlastic
	spawnLoc.Neutral = true
	spawnLoc.Parent = world

	-- Muelle de pesca
	local pierFolder = Instance.new("Folder")
	pierFolder.Name = "FishingPier"
	pierFolder.Parent = world

	local pierDeck = makePart({
		Name = "PierDeck",
		Size = Vector3.new(14, 1.2, 44),
		Position = Vector3.new(0, topY + 0.1, 44),
		Color = Color3.fromRGB(145, 98, 60),
		Material = Enum.Material.WoodPlanks,
		Parent = pierFolder,
	})

	-- Plataforma frontal del muelle
	local pierTip = makePart({
		Name = "PierPlatform",
		Size = Vector3.new(24, 1.2, 12),
		Position = Vector3.new(0, topY + 0.1, 68),
		Color = Color3.fromRGB(154, 105, 65),
		Material = Enum.Material.WoodPlanks,
		Parent = pierFolder,
	})
	addBillboard(pierTip, "🎣 MUELLE DE PESCA", "Equipá tu caña y hacé click para lanzar", 6, Color3.fromRGB(56, 189, 248))

	-- Pilares y faroles del muelle
	for _, zPos in ipairs({ 28, 44, 60, 72 }) do
		for _, xPos in ipairs({ -6.5, 6.5 }) do
			makePart({
				Name = "PierPost",
				Size = Vector3.new(1.2, 14, 1.2),
				Position = Vector3.new(xPos, topY - 4, zPos),
				Color = Color3.fromRGB(88, 60, 38),
				Material = Enum.Material.Wood,
				Parent = pierFolder,
			})
			if zPos == 60 or zPos == 72 then
				local lantern = makePart({
					Name = "Lantern",
					Size = Vector3.new(1.4, 1.4, 1.4),
					Position = Vector3.new(xPos, topY + 3.6, zPos),
					Color = Color3.fromRGB(253, 224, 71),
					Material = Enum.Material.Neon,
					Parent = pierFolder,
				})
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 228, 130)
				light.Range = 22
				light.Brightness = 1.4
				light.Parent = lantern
			end
		end
	end

	-- Puestos de Tienda y Mercado de Peces
	buildStall(world, "ShopStall", Vector3.new(-22, topY, 6), Color3.fromRGB(56, 189, 248), "🛒 Tienda de Cañas", "Abrir Tienda", "Shop")
	buildStall(world, "SellStall", Vector3.new(22, topY, 6), Color3.fromRGB(250, 204, 21), "🐟 Mercado y Efectos", "Abrir Inventario", "Inventory")

	-- 6 Parcelas de Granja (la #1 justo detrás del spawn para acceso inmediato)
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "FarmPlots"
	plotsFolder.Parent = world

	local plotPositions = {
		Vector3.new(0, topY, -34),
		Vector3.new(-32, topY, -34),
		Vector3.new(32, topY, -34),
		Vector3.new(-64, topY, -34),
		Vector3.new(64, topY, -34),
		Vector3.new(0, topY, -64),
	}

	for i, pos in ipairs(plotPositions) do
		buildFarmPlot(plotsFolder, i, pos)
	end

	-- Ocultar el Baseplate por defecto de Studio si existe para un aspecto más limpio
	local defaultBaseplate = Workspace:FindFirstChild("Baseplate")
	if defaultBaseplate and defaultBaseplate:IsA("BasePart") then
		defaultBaseplate.Transparency = 1
		defaultBaseplate.CanCollide = false
	end

	-- Evitar warning por variable no usada
	local _ = pierDeck

	return world
end

return WorldBuilder
