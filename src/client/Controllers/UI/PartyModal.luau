--!strict
-- Modal modular de Salas / Party (Públicas, Privadas con código y Matchmaking de 4 jugadores).
-- Propietario: Rol 4 en coordinación con Rol 1.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))

local PartyModal = {}

export type PartyModalHandle = {
	Open: () -> (),
	Close: () -> (),
	IsOpen: () -> boolean,
	Update: (party: Types.PartySnapshot?, publicParties: { Types.PartySnapshot }?) -> (),
}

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

function PartyModal.Mount(
	parent: Instance,
	onAction: (action: string, arg1: string?) -> ()
): PartyModalHandle
	local backdrop = Instance.new("Frame")
	backdrop.Name = "PartyBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	backdrop.Visible = false
	backdrop.ZIndex = 26
	backdrop.Parent = parent

	local modal = Instance.new("Frame")
	modal.Name = "PartyModal"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromScale(0.84, 0.78)
	modal.BackgroundColor3 = Color3.fromRGB(18, 18, 32)
	modal.BorderSizePixel = 0
	modal.ZIndex = 27
	modal.Parent = backdrop
	addCorner(modal, 14)
	addStroke(modal, Color3.fromRGB(110, 175, 255), 1.5, 0.25)

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(300, 280)
	sizeConstraint.MaxSize = Vector2.new(560, 440)
	sizeConstraint.Parent = modal

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = modal

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -44, 0, 26)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "SALAS COOPERATIVAS (1–4 jugadores)"
	title.TextColor3 = Color3.fromRGB(235, 242, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 15
	title.ZIndex = 28
	title.Parent = modal

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.fromScale(1, 0)
	closeBtn.Size = UDim2.fromOffset(36, 30)
	closeBtn.BackgroundColor3 = Color3.fromRGB(46, 44, 70)
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = "✕"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 14
	closeBtn.ZIndex = 28
	closeBtn.Parent = modal
	addCorner(closeBtn, 7)

	-- Vista SIN party
	local lobbyView = Instance.new("Frame")
	lobbyView.Position = UDim2.fromOffset(0, 38)
	lobbyView.Size = UDim2.new(1, 0, 1, -38)
	lobbyView.BackgroundTransparency = 1
	lobbyView.ZIndex = 28
	lobbyView.Parent = modal

	local actionsRow = Instance.new("Frame")
	actionsRow.Size = UDim2.new(1, 0, 0, 38)
	actionsRow.BackgroundTransparency = 1
	actionsRow.ZIndex = 28
	actionsRow.Parent = lobbyView

	local actionsLayout = Instance.new("UIListLayout")
	actionsLayout.FillDirection = Enum.FillDirection.Horizontal
	actionsLayout.Padding = UDim.new(0, 6)
	actionsLayout.Parent = actionsRow

	local function makeActionBtn(text: string, color: Color3, widthScale: number, actionName: string): TextButton
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(widthScale, -4, 1, 0)
		btn.BackgroundColor3 = color
		btn.BorderSizePixel = 0
		btn.Text = text
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.TextWrapped = true
		btn.ZIndex = 29
		btn.Parent = actionsRow
		addCorner(btn, 8)
		btn.Activated:Connect(function()
			onAction(actionName, nil)
		end)
		return btn
	end

	makeActionBtn("Crear Pública", Color3.fromRGB(52, 132, 92), 0.33, "CreatePublic")
	makeActionBtn("Crear Privada", Color3.fromRGB(108, 66, 168), 0.33, "CreatePrivate")
	makeActionBtn("Matchmaking", Color3.fromRGB(48, 108, 185), 0.34, "QuickMatchmake")

	local codeRow = Instance.new("Frame")
	codeRow.Position = UDim2.fromOffset(0, 48)
	codeRow.Size = UDim2.new(1, 0, 0, 36)
	codeRow.BackgroundTransparency = 1
	codeRow.ZIndex = 28
	codeRow.Parent = lobbyView

	local codeBox = Instance.new("TextBox")
	codeBox.Size = UDim2.new(0.68, -6, 1, 0)
	codeBox.BackgroundColor3 = Color3.fromRGB(30, 30, 50)
	codeBox.BorderSizePixel = 0
	codeBox.PlaceholderText = "Código de sala privada (ej. AB12C)"
	codeBox.Text = ""
	codeBox.ClearTextOnFocus = false
	codeBox.TextColor3 = Color3.fromRGB(245, 245, 255)
	codeBox.PlaceholderColor3 = Color3.fromRGB(145, 152, 185)
	codeBox.Font = Enum.Font.GothamBold
	codeBox.TextSize = 12
	codeBox.ZIndex = 29
	codeBox.Parent = codeRow
	addCorner(codeBox, 8)
	addStroke(codeBox, Color3.fromRGB(85, 82, 130), 1, 0.45)

	local joinCodeBtn = Instance.new("TextButton")
	joinCodeBtn.AnchorPoint = Vector2.new(1, 0)
	joinCodeBtn.Position = UDim2.fromScale(1, 0)
	joinCodeBtn.Size = UDim2.new(0.32, 0, 1, 0)
	joinCodeBtn.BackgroundColor3 = Color3.fromRGB(72, 92, 165)
	joinCodeBtn.BorderSizePixel = 0
	joinCodeBtn.Text = "Unirse"
	joinCodeBtn.TextColor3 = Color3.new(1, 1, 1)
	joinCodeBtn.Font = Enum.Font.GothamBold
	joinCodeBtn.TextSize = 12
	joinCodeBtn.ZIndex = 29
	joinCodeBtn.Parent = codeRow
	addCorner(joinCodeBtn, 8)
	joinCodeBtn.Activated:Connect(function()
		local code = string.gsub(codeBox.Text, "%s+", "")
		if code ~= "" then
			onAction("JoinByCode", code)
		end
	end)

	local listHeader = Instance.new("TextLabel")
	listHeader.Position = UDim2.fromOffset(0, 96)
	listHeader.Size = UDim2.new(1, 0, 0, 20)
	listHeader.BackgroundTransparency = 1
	listHeader.TextXAlignment = Enum.TextXAlignment.Left
	listHeader.Text = "SALAS PÚBLICAS ABIERTAS"
	listHeader.TextColor3 = Color3.fromRGB(155, 210, 255)
	listHeader.Font = Enum.Font.GothamBold
	listHeader.TextSize = 11
	listHeader.ZIndex = 28
	listHeader.Parent = lobbyView

	local publicScroll = Instance.new("ScrollingFrame")
	publicScroll.Position = UDim2.fromOffset(0, 120)
	publicScroll.Size = UDim2.new(1, 0, 1, -120)
	publicScroll.BackgroundColor3 = Color3.fromRGB(24, 24, 42)
	publicScroll.BorderSizePixel = 0
	publicScroll.ScrollBarThickness = 4
	publicScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	publicScroll.CanvasSize = UDim2.new()
	publicScroll.ZIndex = 28
	publicScroll.Parent = lobbyView
	addCorner(publicScroll, 8)

	local publicLayout = Instance.new("UIListLayout")
	publicLayout.Padding = UDim.new(0, 6)
	publicLayout.SortOrder = Enum.SortOrder.LayoutOrder
	publicLayout.Parent = publicScroll

	local pubPad = Instance.new("UIPadding")
	pubPad.PaddingTop = UDim.new(0, 6)
	pubPad.PaddingBottom = UDim.new(0, 6)
	pubPad.PaddingLeft = UDim.new(0, 6)
	pubPad.PaddingRight = UDim.new(0, 6)
	pubPad.Parent = publicScroll

	-- Vista EN party
	local inPartyView = Instance.new("Frame")
	inPartyView.Position = UDim2.fromOffset(0, 38)
	inPartyView.Size = UDim2.new(1, 0, 1, -38)
	inPartyView.BackgroundTransparency = 1
	inPartyView.Visible = false
	inPartyView.ZIndex = 28
	inPartyView.Parent = modal

	local partyInfoLbl = Instance.new("TextLabel")
	partyInfoLbl.Size = UDim2.new(1, 0, 0, 42)
	partyInfoLbl.BackgroundColor3 = Color3.fromRGB(30, 34, 58)
	partyInfoLbl.BorderSizePixel = 0
	partyInfoLbl.TextColor3 = Color3.fromRGB(255, 226, 130)
	partyInfoLbl.Font = Enum.Font.GothamBold
	partyInfoLbl.TextSize = 13
	partyInfoLbl.TextWrapped = true
	partyInfoLbl.ZIndex = 29
	partyInfoLbl.Parent = inPartyView
	addCorner(partyInfoLbl, 8)

	local membersScroll = Instance.new("ScrollingFrame")
	membersScroll.Position = UDim2.fromOffset(0, 52)
	membersScroll.Size = UDim2.new(1, 0, 1, -104)
	membersScroll.BackgroundColor3 = Color3.fromRGB(24, 24, 42)
	membersScroll.BorderSizePixel = 0
	membersScroll.ScrollBarThickness = 4
	membersScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	membersScroll.CanvasSize = UDim2.new()
	membersScroll.ZIndex = 28
	membersScroll.Parent = inPartyView
	addCorner(membersScroll, 8)

	local membersLayout = Instance.new("UIListLayout")
	membersLayout.Padding = UDim.new(0, 6)
	membersLayout.Parent = membersScroll

	local memPad = Instance.new("UIPadding")
	memPad.PaddingTop = UDim.new(0, 6)
	memPad.PaddingBottom = UDim.new(0, 6)
	memPad.PaddingLeft = UDim.new(0, 8)
	memPad.PaddingRight = UDim.new(0, 8)
	memPad.Parent = membersScroll

	local leaveBtn = Instance.new("TextButton")
	leaveBtn.AnchorPoint = Vector2.new(0.5, 1)
	leaveBtn.Position = UDim2.fromScale(0.5, 1)
	leaveBtn.Size = UDim2.new(0.55, 0, 0, 38)
	leaveBtn.BackgroundColor3 = Color3.fromRGB(165, 52, 68)
	leaveBtn.BorderSizePixel = 0
	leaveBtn.Text = "Salir de la Sala"
	leaveBtn.TextColor3 = Color3.new(1, 1, 1)
	leaveBtn.Font = Enum.Font.GothamBold
	leaveBtn.TextSize = 13
	leaveBtn.ZIndex = 29
	leaveBtn.Parent = inPartyView
	addCorner(leaveBtn, 8)
	leaveBtn.Activated:Connect(function()
		onAction("Leave", nil)
	end)

	local function close()
		backdrop.Visible = false
	end

	closeBtn.Activated:Connect(close)

	local function update(party: Types.PartySnapshot?, publicParties: { Types.PartySnapshot }?)
		if party then
			lobbyView.Visible = false
			inPartyView.Visible = true
			local visLabel = if party.Visibility == "Private"
				then ("Sala Privada · Código: " .. tostring(party.InviteCode or "-----"))
				else "Sala Pública"
			partyInfoLbl.Text = string.format("%s  (%d / %d)\nEl líder inicia la run cruzando la Grieta.", visLabel, #party.Members, party.MaxPlayers)

			for _, child in ipairs(membersScroll:GetChildren()) do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			for _, m in ipairs(party.Members) do
				local row = Instance.new("TextLabel")
				row.Size = UDim2.new(1, 0, 0, 30)
				row.BackgroundColor3 = Color3.fromRGB(36, 38, 64)
				row.BorderSizePixel = 0
				row.TextXAlignment = Enum.TextXAlignment.Left
				row.Text = (if m.IsLeader then "  ★ " else "  • ") .. m.Name .. (if m.IsLeader then " (Líder)" else "")
				row.TextColor3 = if m.IsLeader then Color3.fromRGB(255, 224, 120) else Color3.fromRGB(235, 238, 255)
				row.Font = Enum.Font.GothamBold
				row.TextSize = 12
				row.ZIndex = 29
				row.Parent = membersScroll
				addCorner(row, 6)
			end
		else
			lobbyView.Visible = true
			inPartyView.Visible = false
			for _, child in ipairs(publicScroll:GetChildren()) do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			local list = publicParties or {}
			if #list == 0 then
				local empty = Instance.new("TextLabel")
				empty.Size = UDim2.new(1, 0, 0, 42)
				empty.BackgroundTransparency = 1
				empty.Text = "No hay salas públicas abiertas. ¡Crea una o usa Matchmaking!"
				empty.TextColor3 = Color3.fromRGB(165, 172, 200)
				empty.Font = Enum.Font.Gotham
				empty.TextSize = 12
				empty.TextWrapped = true
				empty.ZIndex = 29
				empty.Parent = publicScroll
			else
				for idx, p in ipairs(list) do
					local row = Instance.new("Frame")
					row.LayoutOrder = idx
					row.Size = UDim2.new(1, 0, 0, 40)
					row.BackgroundColor3 = Color3.fromRGB(34, 36, 62)
					row.BorderSizePixel = 0
					row.ZIndex = 29
					row.Parent = publicScroll
					addCorner(row, 7)

					local leaderName = if p.Members[1] then p.Members[1].Name else "Equipo"
					local lbl = Instance.new("TextLabel")
					lbl.Position = UDim2.fromOffset(10, 0)
					lbl.Size = UDim2.new(1, -96, 1, 0)
					lbl.BackgroundTransparency = 1
					lbl.TextXAlignment = Enum.TextXAlignment.Left
					lbl.Text = string.format("%s · %d/%d", leaderName, #p.Members, p.MaxPlayers)
					lbl.TextColor3 = Color3.fromRGB(240, 242, 255)
					lbl.Font = Enum.Font.GothamBold
					lbl.TextSize = 12
					lbl.ZIndex = 30
					lbl.Parent = row

					local joinBtn = Instance.new("TextButton")
					joinBtn.AnchorPoint = Vector2.new(1, 0.5)
					joinBtn.Position = UDim2.new(1, -6, 0.5, 0)
					joinBtn.Size = UDim2.fromOffset(78, 28)
					joinBtn.BackgroundColor3 = Color3.fromRGB(52, 148, 102)
					joinBtn.BorderSizePixel = 0
					joinBtn.Text = "Unirse"
					joinBtn.TextColor3 = Color3.new(1, 1, 1)
					joinBtn.Font = Enum.Font.GothamBold
					joinBtn.TextSize = 11
					joinBtn.ZIndex = 30
					joinBtn.Parent = row
					addCorner(joinBtn, 6)
					local targetPartyId = p.PartyId
					joinBtn.Activated:Connect(function()
						onAction("JoinPublic", targetPartyId)
					end)
				end
			end
		end
	end

	return {
		Open = function()
			backdrop.Visible = true
			onAction("ListPublic", nil)
		end,
		Close = close,
		IsOpen = function(): boolean
			return backdrop.Visible
		end,
		Update = update,
	}
end

return PartyModal
