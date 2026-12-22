--!strict
-- Modal modular de la Tienda Permanente del Lobby (Gacha de héroes, Skins y Mascotas con Fragmentos).
-- Propietario: Rol 4 en coordinación con Rol 1.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Characters = require(Shared:WaitForChild("Definitions"):WaitForChild("Characters"))
local Skins = require(Shared:WaitForChild("Definitions"):WaitForChild("Skins"))
local Pets = require(Shared:WaitForChild("Definitions"):WaitForChild("Pets"))

local LobbyStoreModal = {}

export type LobbyStoreHandle = {
	Open: () -> (),
	Close: () -> (),
	IsOpen: () -> boolean,
	Update: (profile: Types.PublicProfileSnapshot?, notice: { [string]: any }?) -> (),
}

type StoreTab = "Gacha" | "Skins" | "Pets"

local function addCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number, transparency: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency
	s.Parent = inst
end

function LobbyStoreModal.Mount(
	parent: Instance,
	onAction: (action: string, arg1: string?, arg2: string?) -> ()
): LobbyStoreHandle
	local backdrop = Instance.new("Frame")
	backdrop.Name = "LobbyStoreBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	backdrop.Visible = false
	backdrop.ZIndex = 26
	backdrop.Parent = parent

	local modal = Instance.new("Frame")
	modal.Name = "LobbyStoreModal"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromScale(0.86, 0.82)
	modal.BackgroundColor3 = Color3.fromRGB(18, 16, 30)
	modal.BorderSizePixel = 0
	modal.ZIndex = 27
	modal.Parent = backdrop
	addCorner(modal, 14)
	addStroke(modal, Color3.fromRGB(190, 120, 255), 1.5, 0.25)

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(300, 290)
	sizeConstraint.MaxSize = Vector2.new(640, 460)
	sizeConstraint.Parent = modal

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = modal

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -150, 0, 26)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "SANTUARIO DIMENSIONAL — Gacha y Cosméticos"
	title.TextColor3 = Color3.fromRGB(244, 232, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.ZIndex = 28
	title.Parent = modal

	local fragLbl = Instance.new("TextLabel")
	fragLbl.AnchorPoint = Vector2.new(1, 0)
	fragLbl.Position = UDim2.new(1, -44, 0, 2)
	fragLbl.Size = UDim2.fromOffset(104, 24)
	fragLbl.BackgroundColor3 = Color3.fromRGB(36, 26, 56)
	fragLbl.BorderSizePixel = 0
	fragLbl.Text = "Frag.: 0"
	fragLbl.TextColor3 = Color3.fromRGB(215, 165, 255)
	fragLbl.Font = Enum.Font.GothamBold
	fragLbl.TextSize = 12
	fragLbl.ZIndex = 28
	fragLbl.Parent = modal
	addCorner(fragLbl, 6)

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.fromScale(1, 0)
	closeBtn.Size = UDim2.fromOffset(36, 28)
	closeBtn.BackgroundColor3 = Color3.fromRGB(48, 42, 70)
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = "✕"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 14
	closeBtn.ZIndex = 28
	closeBtn.Parent = modal
	addCorner(closeBtn, 7)

	local tabRow = Instance.new("Frame")
	tabRow.Position = UDim2.fromOffset(0, 34)
	tabRow.Size = UDim2.new(1, 0, 0, 32)
	tabRow.BackgroundTransparency = 1
	tabRow.ZIndex = 28
	tabRow.Parent = modal

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabRow

	local body = Instance.new("ScrollingFrame")
	body.Position = UDim2.fromOffset(0, 74)
	body.Size = UDim2.new(1, 0, 1, -74)
	body.BackgroundColor3 = Color3.fromRGB(24, 22, 40)
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 4
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ZIndex = 28
	body.Parent = modal
	addCorner(body, 9)

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.Padding = UDim.new(0, 8)
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Parent = body

	local bodyPad = Instance.new("UIPadding")
	bodyPad.PaddingTop = UDim.new(0, 8)
	bodyPad.PaddingBottom = UDim.new(0, 8)
	bodyPad.PaddingLeft = UDim.new(0, 8)
	bodyPad.PaddingRight = UDim.new(0, 8)
	bodyPad.Parent = body

	local activeTab: StoreTab = "Gacha"
	local currentProfile: Types.PublicProfileSnapshot? = nil
	local lastGachaMsg = "Invoca héroes nuevos con tus Fragmentos Dimensionales permanentes."
	local tabBtns: { [StoreTab]: TextButton } = {}

	local function clearBody()
		for _, child in ipairs(body:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function render()
		for t, btn in pairs(tabBtns) do
			btn.BackgroundColor3 = if t == activeTab
				then Color3.fromRGB(115, 65, 195)
				else Color3.fromRGB(36, 32, 56)
		end

		clearBody()
		local profile = currentProfile
		local fragments = if profile then profile.Fragments else 0
		local gachaCost = if profile then profile.GachaCost else 100
		fragLbl.Text = string.format("Frag.: %d", fragments)

		if activeTab == "Gacha" then
			local card = Instance.new("Frame")
			card.LayoutOrder = 1
			card.Size = UDim2.new(1, 0, 0, 96)
			card.BackgroundColor3 = Color3.fromRGB(40, 28, 68)
			card.BorderSizePixel = 0
			card.ZIndex = 29
			card.Parent = body
			addCorner(card, 10)
			addStroke(card, Color3.fromRGB(205, 130, 255), 1.4, 0.3)

			local msgLbl = Instance.new("TextLabel")
			msgLbl.Position = UDim2.fromOffset(12, 8)
			msgLbl.Size = UDim2.new(1, -24, 0, 38)
			msgLbl.BackgroundTransparency = 1
			msgLbl.Text = lastGachaMsg
			msgLbl.TextWrapped = true
			msgLbl.TextColor3 = Color3.fromRGB(248, 232, 255)
			msgLbl.Font = Enum.Font.GothamBold
			msgLbl.TextSize = 12
			msgLbl.ZIndex = 30
			msgLbl.Parent = card

			local canPull = fragments >= gachaCost
			local pullBtn = Instance.new("TextButton")
			pullBtn.AnchorPoint = Vector2.new(0.5, 1)
			pullBtn.Position = UDim2.new(0.5, 0, 1, -10)
			pullBtn.Size = UDim2.new(0.7, 0, 0, 36)
			pullBtn.BackgroundColor3 = if canPull then Color3.fromRGB(145, 75, 245) else Color3.fromRGB(58, 52, 74)
			pullBtn.BorderSizePixel = 0
			pullBtn.Text = string.format("✦ Invocar Héroe (%d Fragmentos)", gachaCost)
			pullBtn.TextColor3 = Color3.new(1, 1, 1)
			pullBtn.Font = Enum.Font.GothamBold
			pullBtn.TextSize = 13
			pullBtn.ZIndex = 30
			pullBtn.Parent = card
			addCorner(pullBtn, 8)
			pullBtn.Activated:Connect(function()
				onAction("RollGacha", nil, nil)
			end)

			local unlocked = if profile then profile.UnlockedCharacters else {}
			local idx = 2
			for charId, cDef in pairs(Characters) do
				idx += 1
				local owned = unlocked[charId] == true
				local row = Instance.new("TextLabel")
				row.LayoutOrder = idx
				row.Size = UDim2.new(1, 0, 0, 28)
				row.BackgroundColor3 = if owned then Color3.fromRGB(32, 54, 46) else Color3.fromRGB(32, 28, 46)
				row.BorderSizePixel = 0
				row.TextXAlignment = Enum.TextXAlignment.Left
				row.Text = string.format("  %s %s (%s)", if owned then "✓" else "🔒", cDef.Name, cDef.Universe)
				row.TextColor3 = if owned then Color3.fromRGB(185, 250, 210) else Color3.fromRGB(170, 165, 195)
				row.Font = Enum.Font.GothamBold
				row.TextSize = 11
				row.ZIndex = 29
				row.Parent = body
				addCorner(row, 6)
			end
		elseif activeTab == "Skins" then
			local unlockedSkins = if profile then profile.UnlockedSkins else {}
			local equippedSkins = if profile then profile.EquippedSkins else {}
			local idx = 0
			for _, skinDef in pairs(Skins.ById) do
				if skinDef.IsDefault == true then
					continue
				end
				idx += 1
				local cost = skinDef.FragmentCost or 0
				local owned = cost <= 0 or unlockedSkins[skinDef.Id] == true
				local equipped = equippedSkins[skinDef.CharacterId] == skinDef.Id
				local cDef = Characters[skinDef.CharacterId]

				local row = Instance.new("Frame")
				row.LayoutOrder = idx
				row.Size = UDim2.new(1, 0, 0, 52)
				row.BackgroundColor3 = Color3.fromRGB(34, 30, 56)
				row.BorderSizePixel = 0
				row.ZIndex = 29
				row.Parent = body
				addCorner(row, 8)

				local info = Instance.new("TextLabel")
				info.Position = UDim2.fromOffset(10, 6)
				info.Size = UDim2.new(1, -130, 1, -12)
				info.BackgroundTransparency = 1
				info.TextXAlignment = Enum.TextXAlignment.Left
				info.TextWrapped = true
				info.Text = string.format("%s (%s)\n%s", skinDef.Name, skinDef.Rarity, if cDef then cDef.Name else skinDef.CharacterId)
				info.TextColor3 = Color3.fromRGB(240, 236, 255)
				info.Font = Enum.Font.GothamBold
				info.TextSize = 11
				info.ZIndex = 30
				info.Parent = row

				local btn = Instance.new("TextButton")
				btn.AnchorPoint = Vector2.new(1, 0.5)
				btn.Position = UDim2.new(1, -8, 0.5, 0)
				btn.Size = UDim2.fromOffset(108, 32)
				btn.BorderSizePixel = 0
				btn.Font = Enum.Font.GothamBold
				btn.TextSize = 11
				btn.TextColor3 = Color3.new(1, 1, 1)
				btn.ZIndex = 30
				btn.Parent = row
				addCorner(btn, 7)

				if equipped then
					btn.Text = "Equipada"
					btn.BackgroundColor3 = Color3.fromRGB(48, 128, 86)
					btn.Activated:Connect(function()
						onAction("EquipSkin", skinDef.CharacterId, "")
					end)
				elseif owned then
					btn.Text = "Equipar"
					btn.BackgroundColor3 = Color3.fromRGB(58, 118, 185)
					btn.Activated:Connect(function()
						onAction("EquipSkin", skinDef.CharacterId, skinDef.Id)
					end)
				else
					btn.Text = string.format("%d Frag.", cost)
					btn.BackgroundColor3 = if fragments >= cost
						then Color3.fromRGB(132, 72, 225)
						else Color3.fromRGB(58, 52, 74)
					btn.Activated:Connect(function()
						onAction("BuySkin", skinDef.Id, nil)
					end)
				end
			end
		else
			local unlockedPets = if profile then profile.UnlockedPets else {}
			local equippedPetId = if profile then profile.EquippedPetId else nil
			for idx, petDef in ipairs(Pets.Ordered) do
				local owned = unlockedPets[petDef.Id] == true
				local equipped = equippedPetId == petDef.Id

				local row = Instance.new("Frame")
				row.LayoutOrder = idx
				row.Size = UDim2.new(1, 0, 0, 58)
				row.BackgroundColor3 = Color3.fromRGB(34, 30, 56)
				row.BorderSizePixel = 0
				row.ZIndex = 29
				row.Parent = body
				addCorner(row, 8)

				local swatch = Instance.new("Frame")
				swatch.Position = UDim2.fromOffset(10, 14)
				swatch.Size = UDim2.fromOffset(28, 28)
				swatch.BackgroundColor3 = petDef.PrimaryColor
				swatch.BorderSizePixel = 0
				swatch.ZIndex = 30
				swatch.Parent = row
				addCorner(swatch, 14)
				addStroke(swatch, petDef.AccentColor, 2, 0.1)

				local info = Instance.new("TextLabel")
				info.Position = UDim2.fromOffset(48, 6)
				info.Size = UDim2.new(1, -168, 1, -12)
				info.BackgroundTransparency = 1
				info.TextXAlignment = Enum.TextXAlignment.Left
				info.TextWrapped = true
				info.Text = string.format("%s (%s)\n%s", petDef.Name, petDef.Rarity, petDef.Description)
				info.TextColor3 = Color3.fromRGB(238, 236, 255)
				info.Font = Enum.Font.GothamBold
				info.TextSize = 11
				info.ZIndex = 30
				info.Parent = row

				local btn = Instance.new("TextButton")
				btn.AnchorPoint = Vector2.new(1, 0.5)
				btn.Position = UDim2.new(1, -8, 0.5, 0)
				btn.Size = UDim2.fromOffset(108, 32)
				btn.BorderSizePixel = 0
				btn.Font = Enum.Font.GothamBold
				btn.TextSize = 11
				btn.TextColor3 = Color3.new(1, 1, 1)
				btn.ZIndex = 30
				btn.Parent = row
				addCorner(btn, 7)

				if equipped then
					btn.Text = "Quitar"
					btn.BackgroundColor3 = Color3.fromRGB(165, 62, 76)
					btn.Activated:Connect(function()
						onAction("EquipPet", "", nil)
					end)
				elseif owned then
					btn.Text = "Equipar"
					btn.BackgroundColor3 = Color3.fromRGB(58, 118, 185)
					btn.Activated:Connect(function()
						onAction("EquipPet", petDef.Id, nil)
					end)
				else
					btn.Text = string.format("%d Frag.", petDef.FragmentCost)
					btn.BackgroundColor3 = if fragments >= petDef.FragmentCost
						then Color3.fromRGB(132, 72, 225)
						else Color3.fromRGB(58, 52, 74)
					btn.Activated:Connect(function()
						onAction("BuyPet", petDef.Id, nil)
					end)
				end
			end
		end
	end

	local function makeTab(id: StoreTab, label: string)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1 / 3, -4, 1, 0)
		btn.BackgroundColor3 = Color3.fromRGB(36, 32, 56)
		btn.BorderSizePixel = 0
		btn.Text = label
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.ZIndex = 29
		btn.Parent = tabRow
		addCorner(btn, 7)
		btn.Activated:Connect(function()
			activeTab = id
			render()
		end)
		tabBtns[id] = btn
	end

	makeTab("Gacha", "✦ Gacha")
	makeTab("Skins", "Skins")
	makeTab("Pets", "Mascotas")

	local function close()
		backdrop.Visible = false
	end
	closeBtn.Activated:Connect(close)

	return {
		Open = function()
			backdrop.Visible = true
			onAction("SyncProfile", nil, nil)
			render()
		end,
		Close = close,
		IsOpen = function(): boolean
			return backdrop.Visible
		end,
		Update = function(profile: Types.PublicProfileSnapshot?, notice: { [string]: any }?)
			if profile then
				currentProfile = profile
			end
			if notice and notice.Kind == "Gacha" and typeof(notice.Message) == "string" then
				lastGachaMsg = notice.Message :: string
			end
			if backdrop.Visible then
				render()
			end
		end,
	}
end

return LobbyStoreModal
