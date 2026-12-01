--!strict
-- HUD principal, notificaciones toast y ventanas modales (Inventario, Granja, Tienda, Efectos y Bestiario)

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local FishDatabase = require(Shared.Config.FishDatabase)
local RodDatabase = require(Shared.Config.RodDatabase)
local Remotes = require(Shared.Remotes)

local UIHelpers = require(script.Parent.UIHelpers)
local FishingMinigame = require(script.Parent.FishingMinigame)

local HudController = {}

local fishingRemote = Remotes.GetEvent("FishingAction")
local farmRemote = Remotes.GetFunction("FarmAction")
local invRemote = Remotes.GetFunction("InventoryAction")
local shopRemote = Remotes.GetFunction("ShopAction")

local currentState: any = nil
local activeTab: string? = nil
local lastRenderedHash = ""

-- Referencias UI
local rootGui: ScreenGui
local coinsLabel: TextLabel
local incomeLabel: TextLabel
local quickCollectBtn: TextButton
local buffBar: Frame
local toastContainer: Frame
local modalFrame: Frame
local modalTitle: TextLabel
local modalScroll: ScrollingFrame
local modalFooter: Frame
local slotPickerOverlay: Frame

local function clearChildrenExceptLayout(parent: Instance)
	for _, child in ipairs(parent:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") and not child:IsA("UICorner") and not child:IsA("UIStroke") then
			child:Destroy()
		end
	end
end

local function computeStateFingerprint(state: any, tab: string?): string
	if not state or not tab then
		return ""
	end
	if tab == "Inventory" then
		local parts = { "INV", tostring(#state.Inventory), tostring(state.Stats and state.Stats.CoinMultiplier or 1) }
		for _, f in ipairs(state.Inventory) do
			table.insert(parts, f.Uid)
		end
		return table.concat(parts, "|")
	elseif tab == "Farm" then
		local parts = { "FARM", tostring(state.UnlockedPondSlots), tostring(state.Coins) }
		for i = 1, GameConfig.MaxPondSlots do
			local f = state.Ponds[tostring(i)]
			table.insert(parts, if f then f.Uid else "empty")
		end
		return table.concat(parts, "|")
	elseif tab == "Shop" then
		local parts = { "SHOP", tostring(state.EquippedRod), tostring(state.Coins) }
		for rodId in pairs(state.OwnedRods) do
			table.insert(parts, rodId)
		end
		table.sort(parts)
		return table.concat(parts, "|")
	elseif tab == "Stats" then
		local s = state.Stats or {}
		local parts = {
			"STATS",
			tostring(state.TotalCaught),
			string.format("%.2f:%.2f:%.2f:%.2f:%.2f", s.Luck or 0, s.CoinMultiplier or 1, s.FarmMultiplier or 1, s.CastSpeed or 0, s.WalkSpeedBonus or 0),
		}
		for _, b in ipairs(state.ActiveBuffs or {}) do
			table.insert(parts, b.Id .. ":" .. tostring(b.Remaining))
		end
		return table.concat(parts, "|")
	end
	return tab
end

function HudController.ShowToast(title: string, message: string, color: Color3?)
	if not toastContainer then
		return
	end

	local toast = Instance.new("Frame")
	toast.Size = UDim2.new(1, 0, 0, 62)
	toast.BackgroundColor3 = UIHelpers.Theme.BgDark
	toast.BackgroundTransparency = 0.08
	toast.Parent = toastContainer
	UIHelpers.AddCorner(toast, 10)
	UIHelpers.AddStroke(toast, color or UIHelpers.Theme.Accent, 2)
	UIHelpers.AddPadding(toast, 8, 12, 6)

	local tLbl = UIHelpers.MakeLabel(toast, title, 14, color or UIHelpers.Theme.Accent, Enum.Font.GothamBold)
	tLbl.Size = UDim2.new(1, 0, 0, 20)

	local mLbl = UIHelpers.MakeLabel(toast, message, 12, UIHelpers.Theme.TextMain, Enum.Font.Gotham)
	mLbl.Size = UDim2.new(1, 0, 0, 28)
	mLbl.Position = UDim2.fromOffset(0, 20)
	mLbl.TextWrapped = true

	task.delay(4.2, function()
		if not toast.Parent then
			return
		end
		local tween = TweenService:Create(toast, TweenInfo.new(0.35), { BackgroundTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		if toast.Parent then
			toast:Destroy()
		end
	end)
end

local function closeSlotPicker()
	if slotPickerOverlay then
		slotPickerOverlay.Visible = false
	end
end

local function openSlotPicker(fish: FishDatabase.FishInstance)
	if not currentState then
		return
	end

	-- Si hay algún estanque desbloqueado vacío, colocar directamente ahí para mayor agilidad
	for i = 1, currentState.UnlockedPondSlots do
		if not currentState.Ponds[tostring(i)] then
			local ok, msg = farmRemote:InvokeServer("PlaceFish", fish.Uid, i)
			if not ok and msg then
				HudController.ShowToast("Aviso", msg, UIHelpers.Theme.Red)
			end
			return
		end
	end

	-- Si todos están llenos, mostrar selector rápido para reemplazar
	clearChildrenExceptLayout(slotPickerOverlay)
	slotPickerOverlay.Visible = true

	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(340, 290)
	box.Position = UDim2.new(0.5, -170, 0.5, -145)
	box.BackgroundColor3 = UIHelpers.Theme.BgDark
	box.Parent = slotPickerOverlay
	UIHelpers.AddCorner(box, 12)
	UIHelpers.AddStroke(box, UIHelpers.Theme.Accent, 2)
	UIHelpers.AddPadding(box, 14)

	local header = UIHelpers.MakeLabel(box, "Elegí qué estanque reemplazar:", 15, UIHelpers.Theme.TextMain, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	header.Size = UDim2.new(1, 0, 0, 26)

	local list = Instance.new("Frame")
	list.Size = UDim2.new(1, 0, 1, -72)
	list.Position = UDim2.fromOffset(0, 32)
	list.BackgroundTransparency = 1
	list.Parent = box

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = list

	for i = 1, currentState.UnlockedPondSlots do
		local existing = currentState.Ponds[tostring(i)]
		local existingName = "Vacío"
		if existing then
			local sp = FishDatabase.ById[existing.SpeciesId]
			existingName = if sp then sp.Name else "Pez"
		end
		UIHelpers.MakeButton(
			list,
			string.format("Estanque #%d — %s", i, existingName),
			UIHelpers.Theme.BgCard,
			UDim2.new(1, 0, 0, 32),
			function()
				closeSlotPicker()
				local ok, msg = farmRemote:InvokeServer("PlaceFish", fish.Uid, i)
				if not ok and msg then
					HudController.ShowToast("Aviso", msg, UIHelpers.Theme.Red)
				end
			end
		)
	end

	local cancel = UIHelpers.MakeButton(box, "Cancelar", UIHelpers.Theme.Red, UDim2.new(1, 0, 0, 32), closeSlotPicker)
	cancel.Position = UDim2.new(0, 0, 1, -32)
end

local function renderInventory(state: any)
	modalTitle.Text = string.format("🎒 Inventario de Peces (%d / %d)", #state.Inventory, GameConfig.MaxInventorySize)
	clearChildrenExceptLayout(modalScroll)
	clearChildrenExceptLayout(modalFooter)

	-- Pie de página con botón de venta rápida
	local quickSellBtn = UIHelpers.MakeButton(
		modalFooter,
		"💰 Vender Comunes y Poco Comunes (conserva Brillantes)",
		UIHelpers.Theme.Gold,
		UDim2.new(1, 0, 1, 0),
		function()
			local ok, msg = invRemote:InvokeServer("SellByRarity", 2)
			if not ok and msg then
				HudController.ShowToast("Venta Rápida", msg, UIHelpers.Theme.Gold)
			end
		end
	)
	quickSellBtn.TextColor3 = Color3.fromRGB(15, 23, 42)

	if #state.Inventory == 0 then
		local empty = UIHelpers.MakeLabel(
			modalScroll,
			"Todavía no atrapaste peces.\n¡Acercate al Muelle de Pesca y hacé click para lanzar tu caña!",
			15,
			UIHelpers.Theme.TextMuted,
			Enum.Font.GothamMedium,
			Enum.TextXAlignment.Center
		)
		empty.Size = UDim2.new(1, 0, 0, 90)
		empty.TextWrapped = true
		return
	end

	-- Ordenar por rareza descendente y luego valor
	local sorted = table.clone(state.Inventory)
	table.sort(sorted, function(a, b)
		local spA = FishDatabase.ById[a.SpeciesId]
		local spB = FishDatabase.ById[b.SpeciesId]
		local ordA = if spA then GameConfig.Rarities[spA.Rarity].Order else 0
		local ordB = if spB then GameConfig.Rarities[spB.Rarity].Order else 0
		if ordA ~= ordB then
			return ordA > ordB
		end
		return FishDatabase.GetSellValue(a) > FishDatabase.GetSellValue(b)
	end)

	local coinMult = (state.Stats and state.Stats.CoinMultiplier) or 1

	for _, fish in ipairs(sorted) do
		local species = FishDatabase.ById[fish.SpeciesId]
		if species then
			local rarityCfg = GameConfig.Rarities[species.Rarity]
			local sellVal = math.max(1, math.floor(FishDatabase.GetSellValue(fish) * coinMult + 0.5))
			local income = FishDatabase.GetIncomePerSec(fish)
			local shinyTag = if fish.IsShiny then " ✨ BRILLANTE" else ""

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -6, 0, 96)
			card.BackgroundColor3 = UIHelpers.Theme.BgCard
			card.Parent = modalScroll
			UIHelpers.AddCorner(card, 10)
			UIHelpers.AddStroke(card, rarityCfg.Color, 1.5)
			UIHelpers.AddPadding(card, 10)

			local nameLbl = UIHelpers.MakeLabel(
				card,
				string.format("%s%s  [%s] • %.1f kg", species.Name, shinyTag, rarityCfg.DisplayName, fish.Weight),
				15,
				rarityCfg.Color,
				Enum.Font.GothamBold
			)
			nameLbl.Size = UDim2.new(1, 0, 0, 20)

			local passiveLbl = UIHelpers.MakeLabel(
				card,
				string.format("🏡 Estanque: +$%.1f/s  |  Pasivo: %s", income, FishDatabase.FormatBuffs(species.PassiveBuffs)),
				12,
				UIHelpers.Theme.TextMain
			)
			passiveLbl.Size = UDim2.new(1, 0, 0, 18)
			passiveLbl.Position = UDim2.fromOffset(0, 21)

			local consLbl = UIHelpers.MakeLabel(
				card,
				string.format("⚡ Consumir (%s, %ds): %s", species.Consumable.Name, species.Consumable.Duration, FishDatabase.FormatBuffs(species.Consumable.Buffs)),
				12,
				Color3.fromRGB(216, 180, 254)
			)
			consLbl.Size = UDim2.new(1, 0, 0, 18)
			consLbl.Position = UDim2.fromOffset(0, 39)

			-- Fila de botones de acción
			local btnRow = Instance.new("Frame")
			btnRow.Size = UDim2.new(1, 0, 0, 28)
			btnRow.Position = UDim2.fromOffset(0, 58)
			btnRow.BackgroundTransparency = 1
			btnRow.Parent = card

			local rowLayout = Instance.new("UIListLayout")
			rowLayout.FillDirection = Enum.FillDirection.Horizontal
			rowLayout.Padding = UDim.new(0, 8)
			rowLayout.Parent = btnRow

			UIHelpers.MakeButton(btnRow, "🏡 Poner en Estanque", UIHelpers.Theme.Accent, UDim2.new(0.36, -6, 1, 0), function()
				openSlotPicker(fish)
			end)

			UIHelpers.MakeButton(btnRow, "⚡ Consumir Buff", UIHelpers.Theme.Purple, UDim2.new(0.34, -6, 1, 0), function()
				local ok, msg = invRemote:InvokeServer("ConsumeFish", fish.Uid)
				if not ok and msg then
					HudController.ShowToast("Error", msg, UIHelpers.Theme.Red)
				end
			end)

			local sellBtn = UIHelpers.MakeButton(btnRow, "💰 Vender $" .. tostring(sellVal), UIHelpers.Theme.Gold, UDim2.new(0.30, -4, 1, 0), function()
				local ok, msg = invRemote:InvokeServer("SellFish", fish.Uid)
				if not ok and msg then
					HudController.ShowToast("Error", msg, UIHelpers.Theme.Red)
				end
			end)
			sellBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
		end
	end
end

local function renderFarm(state: any)
	local totalIncome = (state.Stats and state.Stats.TotalPondIncomePerSec) or 0
	modalTitle.Text = string.format("🏡 Tu Granja de Estanques (+$%.1f/s)", totalIncome)
	clearChildrenExceptLayout(modalScroll)
	clearChildrenExceptLayout(modalFooter)

	local collectBtn = UIHelpers.MakeButton(
		modalFooter,
		"💰 Cobrar Monedas Acumuladas ($" .. tostring(state.PendingFarmCoins or 0) .. ")",
		UIHelpers.Theme.Green,
		UDim2.new(1, 0, 1, 0),
		function()
			local ok, msg = farmRemote:InvokeServer("CollectCoins")
			if not ok and msg then
				HudController.ShowToast("Granja", msg, UIHelpers.Theme.Gold)
			end
		end
	)
	collectBtn.Name = "FarmFooterCollect"

	for slotIndex = 1, GameConfig.MaxPondSlots do
		local isUnlocked = slotIndex <= state.UnlockedPondSlots
		local fish = state.Ponds[tostring(slotIndex)]

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -6, 0, 76)
		card.BackgroundColor3 = UIHelpers.Theme.BgCard
		card.Parent = modalScroll
		UIHelpers.AddCorner(card, 10)
		UIHelpers.AddPadding(card, 10)

		if not isUnlocked then
			UIHelpers.AddStroke(card, UIHelpers.Theme.Border, 1.5)
			local price = GameConfig.PondSlotPrices[slotIndex] or 9999
			local lbl = UIHelpers.MakeLabel(card, "🔒 Estanque #" .. tostring(slotIndex) .. " (Bloqueado)", 15, UIHelpers.Theme.TextMuted, Enum.Font.GothamBold)
			lbl.Size = UDim2.new(0.65, 0, 0, 24)
			local sub = UIHelpers.MakeLabel(card, "Desbloqueá más estanques para sumar ingresos y buffs pasivos.", 12, UIHelpers.Theme.TextMuted)
			sub.Size = UDim2.new(0.65, 0, 0, 24)
			sub.Position = UDim2.fromOffset(0, 26)

			local canBuy = slotIndex == state.UnlockedPondSlots + 1
			local buyBtn = UIHelpers.MakeButton(
				card,
				if canBuy then "🔓 Desbloquear $" .. tostring(price) else "Bloqueado",
				if canBuy then UIHelpers.Theme.Gold else UIHelpers.Theme.Border,
				UDim2.new(0.32, 0, 0, 38),
				function()
					if not canBuy then
						return
					end
					local ok, msg = farmRemote:InvokeServer("UnlockSlot")
					if not ok and msg then
						HudController.ShowToast("Granja", msg, UIHelpers.Theme.Red)
					end
				end
			)
			buyBtn.Position = UDim2.new(0.68, 0, 0.5, -19)
			if canBuy then
				buyBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
			end
		elseif fish then
			local species = FishDatabase.ById[fish.SpeciesId]
			local rarityCfg = if species then GameConfig.Rarities[species.Rarity] else GameConfig.Rarities.Comun
			UIHelpers.AddStroke(card, rarityCfg.Color, 1.8)

			local shinyTag = if fish.IsShiny then "✨ " else ""
			local nameLbl = UIHelpers.MakeLabel(
				card,
				string.format("Estanque #%d — %s%s (%.1f kg)", slotIndex, shinyTag, if species then species.Name else "Pez", fish.Weight),
				15,
				rarityCfg.Color,
				Enum.Font.GothamBold
			)
			nameLbl.Size = UDim2.new(0.72, 0, 0, 22)

			local income = FishDatabase.GetIncomePerSec(fish)
			local buffTxt = if species then FishDatabase.FormatBuffs(species.PassiveBuffs) else ""
			local infoLbl = UIHelpers.MakeLabel(card, string.format("+$%.1f/s base • Pasivo: %s", income, buffTxt), 12, UIHelpers.Theme.TextMain)
			infoLbl.Size = UDim2.new(0.72, 0, 0, 24)
			infoLbl.Position = UDim2.fromOffset(0, 26)

			local removeBtn = UIHelpers.MakeButton(card, "Retirar", UIHelpers.Theme.Red, UDim2.new(0.24, 0, 0, 36), function()
				local ok, msg = farmRemote:InvokeServer("RemoveFish", slotIndex)
				if not ok and msg then
					HudController.ShowToast("Granja", msg, UIHelpers.Theme.Red)
				end
			end)
			removeBtn.Position = UDim2.new(0.76, 0, 0.5, -18)
		else
			UIHelpers.AddStroke(card, UIHelpers.Theme.Accent, 1.5)
			local lbl = UIHelpers.MakeLabel(card, "💧 Estanque #" .. tostring(slotIndex) .. " — Vacío", 15, UIHelpers.Theme.Accent, Enum.Font.GothamBold)
			lbl.Size = UDim2.new(0.68, 0, 0, 24)
			local sub = UIHelpers.MakeLabel(card, "Abrí tu Inventario y tocá 'Poner en Estanque' en cualquier pez.", 12, UIHelpers.Theme.TextMuted)
			sub.Size = UDim2.new(0.68, 0, 0, 24)
			sub.Position = UDim2.fromOffset(0, 26)

			local goInv = UIHelpers.MakeButton(card, "Ir al Inventario", UIHelpers.Theme.Accent, UDim2.new(0.28, 0, 0, 36), function()
				HudController.OpenTab("Inventory")
			end)
			goInv.Position = UDim2.new(0.72, 0, 0.5, -18)
		end
	end
end

local function renderShop(state: any)
	modalTitle.Text = "🛒 Tienda de Cañas de Pescar"
	clearChildrenExceptLayout(modalScroll)
	clearChildrenExceptLayout(modalFooter)

	local tip = UIHelpers.MakeLabel(modalFooter, "Mejores cañas aumentan tu Suerte, Velocidad de Pesca y el tamaño de la barra del minijuego.", 12, UIHelpers.Theme.TextMuted, Enum.Font.Gotham, Enum.TextXAlignment.Center)
	tip.Size = UDim2.fromScale(1, 1)

	for _, rod in ipairs(RodDatabase.All) do
		local owned = state.OwnedRods[rod.Id] == true
		local equipped = state.EquippedRod == rod.Id

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -6, 0, 84)
		card.BackgroundColor3 = UIHelpers.Theme.BgCard
		card.Parent = modalScroll
		UIHelpers.AddCorner(card, 10)
		UIHelpers.AddStroke(card, if equipped then UIHelpers.Theme.Green else rod.Color, if equipped then 2.2 else 1.5)
		UIHelpers.AddPadding(card, 10)

		local nameLbl = UIHelpers.MakeLabel(card, "🎣 " .. rod.Name, 16, rod.Color, Enum.Font.GothamBold)
		nameLbl.Size = UDim2.new(0.68, 0, 0, 22)

		local descLbl = UIHelpers.MakeLabel(card, rod.Description, 12, UIHelpers.Theme.TextMuted)
		descLbl.Size = UDim2.new(0.68, 0, 0, 18)
		descLbl.Position = UDim2.fromOffset(0, 22)

		local statStr = string.format(
			"+%d%% Suerte • +%d%% Vel. Pesca • +%d%% Barra • +%d%% Peso",
			math.floor(rod.Luck * 100),
			math.floor(rod.CastSpeed * 100),
			math.floor(rod.BarSizeBonus * 100),
			math.floor(rod.WeightBonus * 100)
		)
		local statLbl = UIHelpers.MakeLabel(card, statStr, 12, UIHelpers.Theme.TextMain, Enum.Font.GothamMedium)
		statLbl.Size = UDim2.new(0.68, 0, 0, 20)
		statLbl.Position = UDim2.fromOffset(0, 42)

		local btnText = if equipped then "✅ Equipada" elseif owned then "Equipar" else "Comprar $" .. tostring(rod.Price)
		local btnColor = if equipped then UIHelpers.Theme.Green elseif owned then UIHelpers.Theme.Accent else UIHelpers.Theme.Gold

		local actionBtn = UIHelpers.MakeButton(card, btnText, btnColor, UDim2.new(0.28, 0, 0, 40), function()
			if equipped then
				return
			end
			local action = if owned then "EquipRod" else "BuyRod"
			local ok, msg = shopRemote:InvokeServer(action, rod.Id)
			if not ok and msg then
				HudController.ShowToast("Tienda", msg, UIHelpers.Theme.Red)
			end
		end)
		actionBtn.Position = UDim2.new(0.72, 0, 0.5, -20)
		if not owned then
			actionBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
		end
	end
end

local function renderStatsAndBestiary(state: any)
	modalTitle.Text = "⚡ Tus Efectos, Estadísticas y Bestiario"
	clearChildrenExceptLayout(modalScroll)
	clearChildrenExceptLayout(modalFooter)

	local discoveredCount = 0
	for _ in pairs(state.Discovered or {}) do
		discoveredCount += 1
	end
	local footerLbl = UIHelpers.MakeLabel(
		modalFooter,
		string.format("📖 Especies descubiertas: %d / %d  •  Total capturados: %d", discoveredCount, #FishDatabase.All, state.TotalCaught or 0),
		13,
		UIHelpers.Theme.Accent,
		Enum.Font.GothamBold,
		Enum.TextXAlignment.Center
	)
	footerLbl.Size = UDim2.fromScale(1, 1)

	-- Tarjeta de estadísticas acumuladas
	local stats = state.Stats or {}
	local statsCard = Instance.new("Frame")
	statsCard.Size = UDim2.new(1, -6, 0, 122)
	statsCard.BackgroundColor3 = UIHelpers.Theme.BgCard
	statsCard.Parent = modalScroll
	UIHelpers.AddCorner(statsCard, 10)
	UIHelpers.AddStroke(statsCard, UIHelpers.Theme.Accent, 1.5)
	UIHelpers.AddPadding(statsCard, 10)

	local sHeader = UIHelpers.MakeLabel(statsCard, "📊 Bonificaciones Totales Activas (Caña + Estanques + Consumibles)", 14, UIHelpers.Theme.Accent, Enum.Font.GothamBold)
	sHeader.Size = UDim2.new(1, 0, 0, 20)

	local lines = {
		string.format("🍀 Suerte: +%d%%   |   💰 Multiplicador Monedas: x%.2f", math.floor((stats.Luck or 0) * 100), stats.CoinMultiplier or 1),
		string.format("🏡 Multiplicador Granja: x%.2f (+$%.1f/s)   |   🎣 Vel. Pesca: +%d%%", stats.FarmMultiplier or 1, stats.TotalPondIncomePerSec or 0, math.floor((stats.CastSpeed or 0) * 100)),
		string.format("🎯 Barra Minijuego: +%d%%   |   🏃 Vel. Movimiento: +%d%%   |   ⚖️ Peso: +%d%%", math.floor((stats.BarSizeBonus or 0) * 100), math.floor((stats.WalkSpeedBonus or 0) * 100), math.floor((stats.WeightBonus or 0) * 100)),
	}
	for idx, line in ipairs(lines) do
		local l = UIHelpers.MakeLabel(statsCard, line, 13, UIHelpers.Theme.TextMain)
		l.Size = UDim2.new(1, 0, 0, 24)
		l.Position = UDim2.fromOffset(0, 24 + (idx - 1) * 25)
	end

	-- Efectos consumibles activos
	if state.ActiveBuffs and #state.ActiveBuffs > 0 then
		for _, buff in ipairs(state.ActiveBuffs) do
			local bCard = Instance.new("Frame")
			bCard.Size = UDim2.new(1, -6, 0, 46)
			bCard.BackgroundColor3 = Color3.fromRGB(46, 28, 74)
			bCard.Parent = modalScroll
			UIHelpers.AddCorner(bCard, 8)
			UIHelpers.AddStroke(bCard, UIHelpers.Theme.Purple, 1.5)
			UIHelpers.AddPadding(bCard, 8, 12, 6)

			local bLbl = UIHelpers.MakeLabel(
				bCard,
				string.format("⚡ %s (%ds restantes) — %s", buff.Name, buff.Remaining, buff.Summary),
				13,
				Color3.fromRGB(233, 213, 255),
				Enum.Font.GothamBold
			)
			bLbl.Size = UDim2.fromScale(1, 1)
		end
	end

	-- Bestiario de especies
	local bestHeader = UIHelpers.MakeLabel(modalScroll, "📖 Bestiario de Peces", 15, UIHelpers.Theme.Gold, Enum.Font.GothamBold)
	bestHeader.Size = UDim2.new(1, -6, 0, 26)

	for _, species in ipairs(FishDatabase.All) do
		local found = state.Discovered and state.Discovered[species.Id] == true
		local rarityCfg = GameConfig.Rarities[species.Rarity]

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -6, 0, 62)
		card.BackgroundColor3 = UIHelpers.Theme.BgCard
		card.Parent = modalScroll
		UIHelpers.AddCorner(card, 8)
		UIHelpers.AddStroke(card, if found then rarityCfg.Color else UIHelpers.Theme.Border, 1.2)
		UIHelpers.AddPadding(card, 8, 10, 6)

		if found then
			local title = UIHelpers.MakeLabel(card, string.format("%s  [%s]", species.Name, rarityCfg.DisplayName), 14, rarityCfg.Color, Enum.Font.GothamBold)
			title.Size = UDim2.new(1, 0, 0, 20)
			local info = UIHelpers.MakeLabel(
				card,
				string.format("Pasivo: %s  |  Consumir: %s (%ds)", FishDatabase.FormatBuffs(species.PassiveBuffs), FishDatabase.FormatBuffs(species.Consumable.Buffs), species.Consumable.Duration),
				12,
				UIHelpers.Theme.TextMain
			)
			info.Size = UDim2.new(1, 0, 0, 22)
			info.Position = UDim2.fromOffset(0, 22)
		else
			local title = UIHelpers.MakeLabel(card, string.format("???  [%s]", rarityCfg.DisplayName), 14, UIHelpers.Theme.TextMuted, Enum.Font.GothamBold)
			title.Size = UDim2.new(1, 0, 0, 20)
			local info = UIHelpers.MakeLabel(card, "Todavía no descubriste esta especie. ¡Seguí pescando!", 12, UIHelpers.Theme.TextMuted)
			info.Size = UDim2.new(1, 0, 0, 22)
			info.Position = UDim2.fromOffset(0, 22)
		end
	end
end

local function refreshActiveModal(force: boolean?)
	if not activeTab or not currentState then
		return
	end

	-- Si estamos en la pestaña Granja, actualizar el botón de cobro sin recrear todo el scroll
	if activeTab == "Farm" then
		local footerCollect = modalFooter:FindFirstChild("FarmFooterCollect")
		if footerCollect and footerCollect:IsA("TextButton") then
			footerCollect.Text = "💰 Cobrar Monedas Acumuladas ($" .. tostring(currentState.PendingFarmCoins or 0) .. ")"
		end
	end

	local fp = computeStateFingerprint(currentState, activeTab)
	if not force and fp == lastRenderedHash then
		return
	end
	lastRenderedHash = fp

	if activeTab == "Inventory" then
		renderInventory(currentState)
	elseif activeTab == "Farm" then
		renderFarm(currentState)
	elseif activeTab == "Shop" then
		renderShop(currentState)
	elseif activeTab == "Stats" then
		renderStatsAndBestiary(currentState)
	end
end

function HudController.CloseModal()
	activeTab = nil
	lastRenderedHash = ""
	if modalFrame then
		modalFrame.Visible = false
	end
	closeSlotPicker()
end

function HudController.OpenTab(tabName: string)
	if activeTab == tabName and modalFrame.Visible then
		HudController.CloseModal()
		return
	end
	activeTab = tabName
	modalFrame.Visible = true
	refreshActiveModal(true)
end

function HudController.UpdateState(state: any)
	currentState = state
	if not coinsLabel then
		return
	end

	coinsLabel.Text = "💰 $" .. tostring(state.Coins or 0)
	local inc = (state.Stats and state.Stats.TotalPondIncomePerSec) or 0
	incomeLabel.Text = string.format("🏡 +$%.1f/s", inc)

	local pending = state.PendingFarmCoins or 0
	quickCollectBtn.Text = "Cobrar $" .. tostring(pending)
	quickCollectBtn.BackgroundColor3 = if pending > 0 then UIHelpers.Theme.Green else UIHelpers.Theme.Border

	-- Actualizar barra de buffs temporales activos
	clearChildrenExceptLayout(buffBar)
	for _, buff in ipairs(state.ActiveBuffs or {}) do
		local pill = Instance.new("Frame")
		pill.Size = UDim2.fromOffset(220, 28)
		pill.BackgroundColor3 = Color3.fromRGB(46, 28, 74)
		pill.Parent = buffBar
		UIHelpers.AddCorner(pill, 14)
		UIHelpers.AddStroke(pill, UIHelpers.Theme.Purple, 1.5)

		local lbl = UIHelpers.MakeLabel(pill, string.format("⚡ %s (%ds)", buff.Name, buff.Remaining), 12, Color3.fromRGB(243, 232, 255), Enum.Font.GothamBold, Enum.TextXAlignment.Center)
		lbl.Size = UDim2.fromScale(1, 1)
	end

	refreshActiveModal(false)
end

function HudController.Init(screenGui: ScreenGui)
	rootGui = screenGui

	-- Barra superior (Monedas, Ingreso/s, Cobrar Granja)
	local topBar = Instance.new("Frame")
	topBar.Name = "TopHudBar"
	topBar.Size = UDim2.fromOffset(440, 50)
	topBar.Position = UDim2.new(0.5, -220, 0, 12)
	topBar.BackgroundColor3 = UIHelpers.Theme.BgDark
	topBar.BackgroundTransparency = 0.08
	topBar.Parent = rootGui
	UIHelpers.AddCorner(topBar, 14)
	UIHelpers.AddStroke(topBar, UIHelpers.Theme.Accent, 1.8)
	UIHelpers.AddPadding(topBar, 8, 14, 6)

	coinsLabel = UIHelpers.MakeLabel(topBar, "💰 $0", 17, UIHelpers.Theme.Gold, Enum.Font.GothamBold)
	coinsLabel.Size = UDim2.new(0.35, 0, 1, 0)

	incomeLabel = UIHelpers.MakeLabel(topBar, "🏡 +$0.0/s", 15, UIHelpers.Theme.Accent, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	incomeLabel.Size = UDim2.new(0.32, 0, 1, 0)
	incomeLabel.Position = UDim2.new(0.35, 0, 0, 0)

	quickCollectBtn = UIHelpers.MakeButton(topBar, "Cobrar $0", UIHelpers.Theme.Border, UDim2.new(0.31, 0, 1, 0), function()
		local ok, msg = farmRemote:InvokeServer("CollectCoins")
		if not ok and msg then
			HudController.ShowToast("Granja", msg, UIHelpers.Theme.Gold)
		end
	end)
	quickCollectBtn.Position = UDim2.new(0.69, 0, 0, 0)

	-- Barra horizontal de buffs activos justo debajo del TopBar
	buffBar = Instance.new("Frame")
	buffBar.Name = "ActiveBuffsBar"
	buffBar.Size = UDim2.new(0.8, 0, 0, 32)
	buffBar.Position = UDim2.new(0.1, 0, 0, 68)
	buffBar.BackgroundTransparency = 1
	buffBar.Parent = rootGui

	local buffLayout = Instance.new("UIListLayout")
	buffLayout.FillDirection = Enum.FillDirection.Horizontal
	buffLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	buffLayout.Padding = UDim.new(0, 8)
	buffLayout.Parent = buffBar

	-- Dock lateral izquierdo de navegación rápida
	local dock = Instance.new("Frame")
	dock.Name = "SideDock"
	dock.Size = UDim2.fromOffset(146, 260)
	dock.Position = UDim2.new(0, 14, 0.5, -130)
	dock.BackgroundColor3 = UIHelpers.Theme.BgDark
	dock.BackgroundTransparency = 0.1
	dock.Parent = rootGui
	UIHelpers.AddCorner(dock, 14)
	UIHelpers.AddStroke(dock, UIHelpers.Theme.Border, 1.5)
	UIHelpers.AddPadding(dock, 10)

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.Padding = UDim.new(0, 8)
	dockLayout.Parent = dock

	UIHelpers.MakeButton(dock, "🎣 Lanzar Caña", UIHelpers.Theme.Accent, UDim2.new(1, 0, 0, 42), function()
		if not FishingMinigame.IsBusy() then
			fishingRemote:FireServer("StartCast")
		end
	end)
	UIHelpers.MakeButton(dock, "🎒 Inventario", UIHelpers.Theme.BgCard, UDim2.new(1, 0, 0, 40), function()
		HudController.OpenTab("Inventory")
	end)
	UIHelpers.MakeButton(dock, "🏡 Granja", UIHelpers.Theme.BgCard, UDim2.new(1, 0, 0, 40), function()
		HudController.OpenTab("Farm")
	end)
	UIHelpers.MakeButton(dock, "🛒 Tienda", UIHelpers.Theme.BgCard, UDim2.new(1, 0, 0, 40), function()
		HudController.OpenTab("Shop")
	end)
	UIHelpers.MakeButton(dock, "⚡ Efectos", UIHelpers.Theme.BgCard, UDim2.new(1, 0, 0, 40), function()
		HudController.OpenTab("Stats")
	end)

	-- Contenedor de notificaciones Toast (arriba a la derecha)
	toastContainer = Instance.new("Frame")
	toastContainer.Name = "ToastContainer"
	toastContainer.Size = UDim2.fromOffset(330, 320)
	toastContainer.Position = UDim2.new(1, -346, 0, 14)
	toastContainer.BackgroundTransparency = 1
	toastContainer.Parent = rootGui

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.Padding = UDim.new(0, 8)
	toastLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	toastLayout.Parent = toastContainer

	-- Ventana Modal central reutilizable
	modalFrame = Instance.new("Frame")
	modalFrame.Name = "ModalWindow"
	modalFrame.Size = UDim2.fromOffset(620, 440)
	modalFrame.Position = UDim2.new(0.5, -310, 0.5, -220)
	modalFrame.BackgroundColor3 = UIHelpers.Theme.BgPanel
	modalFrame.Visible = false
	modalFrame.Parent = rootGui
	UIHelpers.AddCorner(modalFrame, 16)
	UIHelpers.AddStroke(modalFrame, UIHelpers.Theme.Accent, 2)
	UIHelpers.AddPadding(modalFrame, 14)

	local headerBar = Instance.new("Frame")
	headerBar.Size = UDim2.new(1, 0, 0, 36)
	headerBar.BackgroundTransparency = 1
	headerBar.Parent = modalFrame

	modalTitle = UIHelpers.MakeLabel(headerBar, "Panel", 18, UIHelpers.Theme.TextMain, Enum.Font.GothamBold)
	modalTitle.Size = UDim2.new(1, -44, 1, 0)

	local closeBtn = UIHelpers.MakeButton(headerBar, "✕", UIHelpers.Theme.Red, UDim2.fromOffset(34, 34), HudController.CloseModal)
	closeBtn.Position = UDim2.new(1, -34, 0, 0)

	modalScroll = Instance.new("ScrollingFrame")
	modalScroll.Size = UDim2.new(1, 0, 1, -92)
	modalScroll.Position = UDim2.fromOffset(0, 44)
	modalScroll.BackgroundTransparency = 1
	modalScroll.BorderSizePixel = 0
	modalScroll.ScrollBarThickness = 6
	modalScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	modalScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	modalScroll.Parent = modalFrame

	local scrollLayout = Instance.new("UIListLayout")
	scrollLayout.Padding = UDim.new(0, 8)
	scrollLayout.Parent = modalScroll

	modalFooter = Instance.new("Frame")
	modalFooter.Size = UDim2.new(1, 0, 0, 38)
	modalFooter.Position = UDim2.new(0, 0, 1, -38)
	modalFooter.BackgroundTransparency = 1
	modalFooter.Parent = modalFrame

	-- Overlay selector de estanque cuando todos están ocupados
	slotPickerOverlay = Instance.new("Frame")
	slotPickerOverlay.Name = "SlotPickerOverlay"
	slotPickerOverlay.Size = UDim2.fromScale(1, 1)
	slotPickerOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	slotPickerOverlay.BackgroundTransparency = 0.45
	slotPickerOverlay.Visible = false
	slotPickerOverlay.ZIndex = 20
	slotPickerOverlay.Parent = rootGui
end

return HudController
