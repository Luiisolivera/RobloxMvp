--!strict
-- Ejecutar en la barra de comandos de Studio, en modo edición.
-- El origen está entre las sandalias. El personaje mira hacia -Z.
local MODEL_NAME = "Pain_R6_Etapa1"
local ORIGIN = Vector3.zero
local T_POSE = true
local ANCHOR_ROOT = true

local PALETTE = {
	Skin = Color3.fromHex("D9BCB6"), SkinShade = Color3.fromHex("B89595"),
	Cloth = Color3.fromHex("1A1726"), Fold = Color3.fromHex("100E19"),
	Rim = Color3.fromHex("8F1936"), Lining = Color3.fromHex("631028"), LiningShade = Color3.fromHex("2B121E"),
	Cloud = Color3.fromHex("960F36"), Thread = Color3.fromHex("DED3DA"),
	Ink = Color3.fromHex("111017"), Metal = Color3.fromHex("4B424F"),
	Pants = Color3.fromHex("282342"), PantsShade = Color3.fromHex("1C192D"),
	Wrap = Color3.fromHex("E1DCE1"), WrapShade = Color3.fromHex("B9AFBE"),
	Sandal = Color3.fromHex("191721"), Sole = Color3.fromHex("100F16"),
	Brow = Color3.fromHex("8F2C08"),
	Iris = Color3.fromHex("BD74F5"), EyeRing = Color3.fromHex("5F3097"),
	EyeWhite = Color3.fromHex("DCC9EA"), EyeGlint = Color3.fromHex("F2DCFF"),
}

local V = Vector3.new
local P = Vector2.new
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local FRONT = Enum.NormalId.Front
local character = Instance.new("Model")
character.Name = MODEL_NAME
character:SetAttribute("ReferenceStage", 1)

local function folder(name: string, parent: Instance): Folder
	local result = Instance.new("Folder")
	result.Name, result.Parent = name, parent
	return result
end

local function weld(support: BasePart, detail: BasePart)
	local joint = Instance.new("WeldConstraint")
	joint.Name = "DetailWeld"
	joint.Part0, joint.Part1 = support, detail
	joint.Parent = detail
end

local function configure(part: BasePart, name: string, cf: CFrame, size: Vector3, color: Color3,
	parent: Instance, support: BasePart?): BasePart
	part.Name, part.CFrame, part.Size = name, cf, size
	part.Color, part.Material = color, Enum.Material.SmoothPlastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CanCollide, part.CanTouch = false, false
	part.Massless = support ~= nil
	part.CanQuery = support == nil
	part.Parent = parent
	if support then
		weld(support, part)
	end
	return part
end

local function block(name: string, center: Vector3, size: Vector3, color: Color3,
	parent: Instance, support: BasePart?): BasePart
	return configure(Instance.new("Part"), name, CFrame.new(center), size, color, parent, support)
end

local function motor(name: string, parent: BasePart, child: BasePart, pivot: CFrame,
	rest: CFrame?): Motor6D
	local joint = Instance.new("Motor6D")
	joint.Name, joint.Part0, joint.Part1 = name, parent, child
	joint.C0 = parent.CFrame:ToObjectSpace(pivot)
	joint.C1 = child.CFrame:ToObjectSpace(pivot)
	if rest then
		joint:SetAttribute("RestC0", parent.CFrame:ToObjectSpace(rest))
		joint:SetAttribute("TPoseC0", joint.C0)
	end
	joint.Parent = parent
	return joint
end

-- Dos cuñas delgadas forman un triángulo con vértices editables en el generador.
local function triangle(parent: Instance, name: string, a: Vector3, b: Vector3, c: Vector3,
	color: Color3, support: BasePart)
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Dot(ab) >= ac:Dot(ac) and ab:Dot(ab) >= bc:Dot(bc) then
		a, c = c, a
	elseif ac:Dot(ac) >= bc:Dot(bc) then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up, back = bc:Cross(right).Unit, bc.Unit
	local height = math.abs(ab:Dot(up))
	local widthA, widthB = math.abs(ab:Dot(back)), math.abs(ac:Dot(back))
	if height < 0.003 then
		return
	end
	if widthA >= 0.003 then
		configure(Instance.new("WedgePart"), name .. "A", CFrame.fromMatrix((a + b) / 2, right, up, back),
			V(0.002, height, widthA), color, parent, support)
	end
	if widthB >= 0.003 then
		configure(Instance.new("WedgePart"), name .. "B", CFrame.fromMatrix((a + c) / 2, -right, up, -back),
			V(0.002, height, widthB), color, parent, support)
	end
end

local function quad(parent: Instance, name: string, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	color: Color3, support: BasePart)
	triangle(parent, name .. "1", a, b, c, color, support)
	triangle(parent, name .. "2", a, c, d, color, support)
end

local function rod(parent: Instance, name: string, midpoint: Vector3, axis: Vector3,
	length: number, diameter: number, color: Color3, support: BasePart)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	local zAxis = axis:Cross(Y).Unit
	configure(part, name, CFrame.fromMatrix(midpoint, axis, zAxis:Cross(axis), zAxis),
		V(length, diameter, diameter), color, parent, support)
end

type Canvas = { Gui: SurfaceGui, Width: number, Height: number }

local function canvas(part: BasePart, name: string, face: Enum.NormalId, w: number, h: number): Canvas
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face = name, face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = P(math.ceil(w * 100), math.ceil(h * 100))
	gui.LightInfluence = 0.7
	gui.AlwaysOnTop = false
	gui.Parent = part
	return { Gui = gui, Width = w, Height = h }
end

local function board(parent: Instance, support: BasePart, name: string, center: Vector3, right: Vector3,
	up: Vector3, width: number, height: number): Canvas
	local part = configure(Instance.new("Part"), name, CFrame.fromMatrix(center, right, up),
		V(width, height, 0.002), PALETTE.Cloth, parent, support)
	part.Transparency, part.CastShadow = 1, false
	return canvas(part, "Artwork", FRONT, width, height)
end

local function rectangle(parent: Instance, x: number, y: number, w: number, h: number,
	color: Color3, layer: number): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.Position, frame.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	frame.BackgroundColor3, frame.ZIndex = color, layer
	frame.Parent = parent
	return frame
end

local function artwork(surface: Canvas, name: string): Frame
	local group = Instance.new("Frame")
	group.Name, group.BackgroundTransparency, group.ClipsDescendants = name, 1, true
	group.Size = UDim2.fromScale(1, 1)
	group.Parent = surface.Gui
	return group
end

local function insideAtRow(points: {Vector2}, y: number): {number}
	local crossings = {}
	local a = points[#points]
	for _, b in points do
		if (a.Y > y) ~= (b.Y > y) then
			table.insert(crossings, a.X + (b.X - a.X) * (y - a.Y) / (b.Y - a.Y))
		end
		a = b
	end
	table.sort(crossings)
	return crossings
end

-- Rellena dibujos vectoriales con franjas, reuniendo las que tienen el mismo ancho.
-- Las coordenadas están en studs sobre cada cara, sin UVs compartidas entre piezas móviles.
local function paint(surface: Canvas, group: Frame, polygon: {Vector2}, color: Color3, layer: number,
	clip: {Vector2}?)
	local resolution = surface.Gui.CanvasSize
	local sx, sy = resolution.X / surface.Width, resolution.Y / surface.Height
	local top, bottom = surface.Height, 0
	for _, point in polygon do
		top, bottom = math.min(top, point.Y), math.max(bottom, point.Y)
	end
	local first = math.max(0, math.floor(top * sy))
	local last = math.min(resolution.Y - 1, math.ceil(bottom * sy) - 1)
	local runs: {[string]: Frame} = {}
	for row = first, last do
		local y = (row + 0.5) / sy
		local bounds = if clip then insideAtRow(clip, y) else {0, surface.Width}
		local crossings = insideAtRow(polygon, y)
		local nextRuns: {[string]: Frame} = {}
		for i = 1, #crossings, 2 do
			if #bounds < 2 then
				break
			end
			local left = math.max(0, math.round(math.max(crossings[i], bounds[1]) * sx))
			local right = math.min(resolution.X, math.round(math.min(crossings[i + 1], bounds[2]) * sx))
			if right > left then
				local key = left .. "/" .. right
				local run = runs[key]
				if run then
					run.Size = UDim2.fromOffset(right - left, run.Size.Y.Offset + 1)
				else
					run = rectangle(group, left, row, right - left, 1, color, layer)
				end
				nextRuns[key] = run
			end
		end
		runs = nextRuns
	end
end

local function ellipse(center: Vector2, rx: number, ry: number): {Vector2}
	local points = {}
	for index = 0, 27 do
		local theta = index * math.pi / 14
		table.insert(points, center + P(math.cos(theta) * rx, math.sin(theta) * ry))
	end
	return points
end

local function cubic(points: {Vector2}, b: Vector2, c: Vector2, d: Vector2)
	local a = points[#points]
	for i = 1, 8 do
		local t = i / 8
		local u = 1 - t
		table.insert(points, a * u^3 + b * (3 * u^2 * t) + c * (3 * u * t^2) + d * t^3)
	end
end

local cloudOutline = {P(-0.50, 0.35)}
cubic(cloudOutline, P(-0.38, 0.29), P(-0.52, 0.16), P(-0.50, 0.035))
cubic(cloudOutline, P(-0.49, -0.13), P(-0.37, -0.25), P(-0.24, -0.22))
cubic(cloudOutline, P(-0.23, -0.41), P(-0.04, -0.50), P(0.09, -0.35))
cubic(cloudOutline, P(0.23, -0.53), P(0.43, -0.40), P(0.43, -0.20))
cubic(cloudOutline, P(0.57, -0.14), P(0.58, 0.13), P(0.42, 0.23))
cubic(cloudOutline, P(0.40, 0.39), P(0.17, 0.46), P(0.04, 0.33))
cubic(cloudOutline, P(-0.08, 0.47), P(-0.21, 0.37), P(-0.27, 0.29))
cubic(cloudOutline, P(-0.33, 0.32), P(-0.42, 0.35), P(-0.50, 0.35))

local function cloud(surface: Canvas, group: Frame, center: Vector2, size: Vector2, degrees: number,
	map: ((Vector2) -> Vector2)?, limit: {Vector2}?)
	local angle = math.rad(degrees)
	local cs, sn = math.cos(angle), math.sin(angle)
	for layer, shrink in {1, 0.895} do
		local shape = {}
		for _, point in cloudOutline do
			local p = point * size * shrink
			local at = center + P(p.X * cs - p.Y * sn, p.X * sn + p.Y * cs)
			table.insert(shape, if map then map(at) else at)
		end
		paint(surface, group, shape, if layer == 1 then PALETTE.Thread else PALETTE.Cloud,
			layer + 2, limit)
	end
end

local body = folder("Costume", character)
local coat = folder("Coat", body)
local root = block("HumanoidRootPart", V(0, 3.52, 0), V(1.84, 1.64, 1.06), PALETTE.Cloth, character, nil)
root.Transparency, root.CastShadow, root.CanQuery, root.RootPriority = 1, false, false, 127
root.Anchored = ANCHOR_ROOT
character.PrimaryPart = root

local torso = block("Torso", V(0, 3.52, 0), V(1.84, 1.64, 1.27), PALETTE.Cloth, character, nil)
local head = block("Head", V(0, 5.055, -0.027), V(1.12, 0.95, 1.025), PALETTE.Skin, character, nil)
torso.CanCollide, head.CanCollide = true, true
local vertical = CFrame.Angles(-math.pi / 2, 0, math.pi)
motor("RootJoint", root, torso, root.CFrame * vertical, nil)
motor("Neck", torso, head, CFrame.new(0, 4.58, -0.027) * vertical, nil)
block("NeckUnderCollar", V(0, 4.51, -0.025), V(0.74, 0.35, 0.75), PALETTE.Skin, coat, head)

local front = canvas(torso, "ChestArtwork", FRONT, torso.Size.X, torso.Size.Y)
local back = canvas(torso, "BackArtwork", Enum.NormalId.Back, torso.Size.X, torso.Size.Y)
local frontFolds = artwork(front, "ChestFolds")
paint(front, frontFolds, {P(0, 0.06), P(0.88, 0.47), P(0.48, 0.12)}, PALETTE.Fold, 2)
paint(front, frontFolds, {P(0.05, 1.57), P(0.9, 1.21), P(0.83, 1.61)}, PALETTE.Fold, 2)
paint(front, frontFolds, {P(1.83, 1.48), P(0.94, 1.19), P(1.09, 1.60)}, PALETTE.Fold, 2)
cloud(front, artwork(front, "CloudChestRight"), P(0.68, 0.89), P(0.52, 0.66), -27, nil, nil)
cloud(front, artwork(front, "CloudChestLeft"), P(1.29, 0.66), P(0.75, 0.82), -19, nil, nil)
local closure = artwork(front, "BurgundyClosure")
rectangle(closure, 89, 0, 7, front.Gui.CanvasSize.Y, PALETTE.Rim, 5)
local backFolds = artwork(back, "BackFolds")
paint(back, backFolds, {P(0.01, 1.64), P(0.92, 1.35), P(0.39, 1.37)}, PALETTE.Fold, 2)
paint(back, backFolds, {P(1.83, 0.07), P(1.23, 0.24), P(1.63, 0.07)}, PALETTE.Fold, 2)
cloud(back, artwork(back, "CloudBackCenter"), P(0.92, 0.85), P(1.18, 0.96), -5, nil, nil)

local collar = folder("HighCollar", coat)
local collarTop = {V(-0.85, 4.74, -0.76), V(0.85, 4.74, -0.76), V(0.79, 4.76, 0.69), V(-0.79, 4.76, 0.69)}
local collarBase = {V(-0.68, 4.31, -0.615), V(0.68, 4.31, -0.615), V(0.63, 4.31, 0.61), V(-0.63, 4.31, 0.61)}
local insideTop, insideBase = {}, {}
for index, point in collarTop do
	insideTop[index] = V(point.X * 0.92, point.Y - 0.025, point.Z * 0.92)
	local base = collarBase[index]
	insideBase[index] = V(base.X * 0.92, base.Y, base.Z * 0.92)
end
for i = 1, #collarTop do
	local j = i % #collarTop + 1
	quad(collar, "Outer" .. i, collarBase[i], collarBase[j], collarTop[j], collarTop[i], PALETTE.Cloth, torso)
	quad(collar, "Inner" .. i, insideBase[i], insideTop[i], insideTop[j], insideBase[j], PALETTE.Lining, torso)
	quad(collar, "TopBinding" .. i, collarTop[i], collarTop[j], insideTop[j], insideTop[i], PALETTE.Rim, torso)
	local a, b = collarTop[i], collarTop[j]
	local offset = (a - collarBase[i]):Cross(b - a).Unit * 0.004
	quad(collar, "Rim" .. i, a + offset, b + offset, b:Lerp(collarBase[j], 0.12) + offset,
		a:Lerp(collarBase[i], 0.12) + offset,
		PALETTE.Rim, torso)
end
quad(collar, "FrontBinding", V(-0.035, 4.31, -0.639), V(0.035, 4.31, -0.639),
	V(0.035, 4.74, -0.764), V(-0.035, 4.74, -0.764), PALETTE.Rim, torso)

local face = folder("FaceDetails", body)
local faceFront = canvas(head, "FaceArtwork", FRONT, head.Size.X, head.Size.Y)
local eyeLine = artwork(faceFront, "Expression")
for _, sign in {-1, 1} do
	local function eyePoint(x: number, y: number): Vector2
		return P(0.56 + sign * x, y)
	end
	local silhouette = {eyePoint(0.087, 0.456), eyePoint(0.388, 0.397), eyePoint(0.402, 0.468),
		eyePoint(0.337, 0.535), eyePoint(0.193, 0.55), eyePoint(0.107, 0.519)}
	local white = {eyePoint(0.106, 0.467), eyePoint(0.379, 0.419), eyePoint(0.377, 0.47),
		eyePoint(0.326, 0.515), eyePoint(0.195, 0.528), eyePoint(0.125, 0.507)}
	paint(faceFront, eyeLine, silhouette, PALETTE.Ink, 2)
	paint(faceFront, eyeLine, white, PALETTE.EyeWhite, 3)
	local iris = eyePoint(0.245, 0.466)
	paint(faceFront, eyeLine, ellipse(iris, 0.083, 0.083), PALETTE.EyeRing, 4, white)
	paint(faceFront, eyeLine, ellipse(iris, 0.073, 0.073), PALETTE.Iris, 5, white)
	paint(faceFront, eyeLine, ellipse(iris, 0.057, 0.057), PALETTE.EyeRing, 6, white)
	paint(faceFront, eyeLine, ellipse(iris, 0.045, 0.045), PALETTE.Iris, 7, white)
	paint(faceFront, eyeLine, ellipse(iris, 0.031, 0.031), PALETTE.EyeRing, 8, white)
	paint(faceFront, eyeLine, ellipse(iris, 0.021, 0.021), PALETTE.Ink, 9, white)
	paint(faceFront, eyeLine, ellipse(iris - P(0.014, 0.016), 0.01, 0.01), PALETTE.EyeGlint, 10, white)
	paint(faceFront, eyeLine, {eyePoint(0.088, 0.416), eyePoint(0.392, 0.347),
		eyePoint(0.388, 0.376), eyePoint(0.103, 0.442)}, PALETTE.Brow, 4)
end

for _, side in {-1, 1} do
	local sideName = if side == 1 then "Right" else "Left"
	local ear = block(sideName .. "Ear", V(side * 0.568, 4.92, -0.10), V(0.115, 0.211, 0.24),
		PALETTE.SkinShade, face, head)
	for index, y in {4.918, 4.852, 4.784} do
		rod(face, sideName .. "BridgeStud" .. index, V(side * 0.079, y, -0.548), -Z,
			0.036, 0.045 - (index - 1) * 0.005, PALETTE.Ink, head)
	end
	for index, at in {V(0.408, 4.88, -0.546), V(0.454, 4.817, -0.546), V(0.493, 4.76, -0.546)} do
		rod(face, sideName .. "CheekStud" .. index, V(side * at.X, at.Y, at.Z), -Z,
			0.026, 0.036, PALETTE.Ink, head)
	end
	for index, y in {4.965, 4.89, 4.82} do
		rod(face, sideName .. "EarStud" .. index, V(side * 0.626, y, -0.147), side * X,
			0.022, 0.034, PALETTE.Ink, ear)
	end
end

local HAIR_SEED = 87213
local HAIR_BASE = Color3.fromHex("E8650F")
local HAIR_MEDIUM = Color3.fromHex("F5781A")
local HAIR_TIP_ROOT = Color3.fromHex("C9560C")
local HAIR_TIP_END = Color3.fromHex("FF8E2E")

type HairLock = {
	Zone: string,
	Position: Vector3,
	Direction: Vector3,
	SurfaceNormal: Vector3,
	Size: Vector3,
	RollDegrees: number,
	Color: Color3,
	TipColor: Color3?,
}

local function lock(zone: string, position: Vector3, direction: Vector3, surfaceNormal: Vector3,
	size: Vector3, rollDegrees: number, color: Color3, tipColor: Color3?): HairLock
	return {
		Zone = zone, Position = position, Direction = direction, SurfaceNormal = surfaceNormal,
		Size = size, RollDegrees = rollDegrees, Color = color, TipColor = tipColor,
	}
end

-- Coordenadas relativas a Head. Size = ancho, largo, grosor.
-- Ajusta Direction y RollDegrees para cambiar la rotación sin mover la raíz.
-- Las raíces de las filas contiguas se montan entre sí cerca de un tercio del ancho.
local mediumLocks = {
	lock("Fringe", V(-.463,.473,-.443), V(-.23,-.54,-.08), -Z, V(.425,.620,.413), -9, HAIR_MEDIUM),
	lock("Fringe", V(-.306,.524,-.462), V(-.26,-.48,-.10), -Z, V(.36,.529,.417), 6, HAIR_MEDIUM),
	lock("Fringe", V(-.108,.565,-.469), V(-.17,-.53,-.16), -Z, V(.36,.411,.415), -7, HAIR_MEDIUM),
	lock("Fringe", V(.081,.568,-.46), V(.19,-.51,-.19), -Z, V(.351,.434,.419), 8, HAIR_MEDIUM),
	lock("Fringe", V(.297,.521,-.466), V(.24,-.50,-.09), -Z, V(.371,.517,.409), -6, HAIR_MEDIUM),
	lock("Fringe", V(.458,.466,-.437), V(.25,-.53,-.08), -Z, V(.422,.628,.410), 9, HAIR_MEDIUM),

	lock("LeftTemple", V(-.486,.262,-.284), V(-.68,.28,-.04), V(-.45,0,-1), V(.42,.460,.34), 8, HAIR_MEDIUM),
	lock("LeftTemple", V(-.649,.258,-.035), V(-.37,.24,.72), -X, V(.422,.557,.32), -11, HAIR_MEDIUM),
	lock("LeftTemple", V(-.675,-.044,.239), V(-.32,.18,.73), -X, V(.46,.542,.32), 9, HAIR_MEDIUM),
	lock("RightTemple", V(.491,.263,-.281), V(.68,.26,-.06), V(.45,0,-1), V(.41,.451,.34), -9, HAIR_MEDIUM),
	lock("RightTemple", V(.642,.256,-.033), V(.39,.27,.67), X, V(.431,.563,.31), 14, HAIR_MEDIUM),
	lock("RightTemple", V(.672,-.044,.242), V(.32,.20,.75), X, V(.47,.534,.32), -6, HAIR_MEDIUM),

	lock("Crown", V(-.30,.531,-.257), V(-.25,.85,.14), -Z, V(.37,.396,.29), -9, HAIR_MEDIUM),
	lock("Crown", V(-.065,.601,-.29), V(-.08,.90,.20), -Z, V(.36,.386,.29), 8, HAIR_MEDIUM),
	lock("Crown", V(.192,.57,-.257), V(.17,.88,.17), -Z, V(.39,.406,.28), -14, HAIR_MEDIUM),
	lock("Crown", V(-.31,.601,.192), V(-.34,.64,.51), Z, V(.43,.459,.31), 9, HAIR_MEDIUM),
	lock("Crown", V(-.062,.721,.267), V(.035,.66,.59), Z, V(.42,.408,.29), -16, HAIR_MEDIUM),
	lock("Crown", V(.253,.598,.192), V(.33,.62,.53), Z, V(.46,.475,.30), 11, HAIR_MEDIUM),
	lock("Crown", V(-.194,.721,.333), V(-.58,.26,.50), Y, V(.43,.527,.32), -13, HAIR_MEDIUM),
	lock("Crown", V(.172,.742,.322), V(.51,.32,.53), Y, V(.42,.561,.33), 12, HAIR_MEDIUM),

	lock("Nape", V(-.428,.361,.623), V(-.38,-.44,.41), Z, V(.39,.543,.33), -12, HAIR_MEDIUM),
	lock("Nape", V(-.188,.418,.709), V(-.19,-.48,.49), Z, V(.37,.514,.31), 11, HAIR_MEDIUM),
	lock("Nape", V(.079,.428,.732), V(.09,-.47,.50), Z, V(.41,.493,.31), -9, HAIR_MEDIUM),
	lock("Nape", V(.366,.374,.656), V(.32,-.46,.43), Z, V(.43,.548,.32), 15, HAIR_MEDIUM),
	lock("Nape", V(-.449,.095,.678), V(-.22,-.55,.39), Z, V(.39,.447,.37), 10, HAIR_MEDIUM),
	lock("Nape", V(-.188,.103,.768), V(-.13,-.57,.44), Z, V(.39,.456,.32), -6, HAIR_MEDIUM),
	lock("Nape", V(.08,.109,.801), V(.09,-.61,.42), Z, V(.39,.460,.30), 7, HAIR_MEDIUM),
	lock("Nape", V(.369,.104,.723), V(.24,-.56,.37), Z, V(.42,.442,.34), -13, HAIR_MEDIUM),
	lock("Nape", V(-.185,.657,.513), V(-.30,-.21,.67), Y, V(.46,.583,.38), 14, HAIR_MEDIUM),
	lock("Nape", V(.184,.679,.506), V(.23,-.17,.73), Y, V(.48,.586,.38), -12, HAIR_MEDIUM),
}

local contourLocks = {
	lock("Crown", V(-.37,.467,-.043), V(-.43,.65,.14), -Z, V(.43,.626,.32), 8, HAIR_TIP_ROOT, HAIR_TIP_END),
	lock("Crown", V(-.182,.558,-.022), V(-.27,.89,.22), -Z, V(.38,.612,.34), -17, HAIR_TIP_ROOT, HAIR_TIP_END),
	lock("Crown", V(.014,.606,-.03), V(.035,.99,.19), -Z, V(.39,.618,.35), 9, HAIR_TIP_ROOT, HAIR_TIP_END),
	lock("Crown", V(.214,.539,-.045), V(.26,.87,.26), -Z, V(.40,.628,.35), -7, HAIR_TIP_ROOT, HAIR_TIP_END),
	lock("Crown", V(.384,.439,.025), V(.44,.71,.23), -Z, V(.43,.603,.34), 15, HAIR_TIP_ROOT, HAIR_TIP_END),

	lock("LeftTemple", V(-.499,.294,-.173), V(-.93,.30,-.16), V(-.17,0,-1), V(.39,.563,.35), 14, HAIR_TIP_ROOT, HAIR_TIP_END),
	lock("LeftTemple", V(-.484,.402,.401), V(-.78,.30,.49), Z, V(.42,.571,.37), -9, HAIR_TIP_ROOT, HAIR_TIP_END),
	lock("RightTemple", V(.501,.316,-.161), V(.95,.29,-.16), V(.17,0,-1), V(.41,.575,.34), -12, HAIR_TIP_ROOT, HAIR_TIP_END),
	lock("RightTemple", V(.484,.416,.404), V(.78,.32,.47), Z, V(.42,.555,.38), 11, HAIR_TIP_ROOT, HAIR_TIP_END),

	lock("Nape", V(-.348,.275,.681), V(-.31,-.41,.86), Y, V(.39,.574,.38), 16, HAIR_TIP_ROOT, HAIR_TIP_END),
	lock("Nape", V(-.056,.33,.769), V(-.06,-.24,.91), Y, V(.425,.569,.38), -11, HAIR_TIP_ROOT, HAIR_TIP_END),
	lock("Nape", V(.303,.244,.695), V(.34,-.40,.82), Y, V(.44,.559,.41), 8, HAIR_TIP_ROOT, HAIR_TIP_END),
}

local hair = Instance.new("Model")
hair.Name = "SpikedOrangeHair"
hair:SetAttribute("Seed", HAIR_SEED)
hair.Parent = character

local cap = configure(Instance.new("Part"), "HairBase", head.CFrame * CFrame.new(0,.148,.231),
	V(1.648,1.37,1.46), HAIR_BASE, hair, head)
cap.CastShadow = false
local capMesh = Instance.new("SpecialMesh")
capMesh.Name, capMesh.MeshType = "RoundedScalp", Enum.MeshType.Sphere
capMesh.Parent = cap

local function hairFrame(position: Vector3, axis: Vector3, normal: Vector3, roll: number): CFrame
	local front = (normal - axis * normal:Dot(axis)).Unit
	return CFrame.fromMatrix(position, axis:Cross(front), axis, front) * CFrame.Angles(0, roll, 0)
end

-- Cuatro cuñas macizas comparten la punta. Cada cuña llena un cuarto de la sección.
-- La esquina alta de CornerWedgePart está en +X/-Z, sobre el centro de la base común.
local function solidLock(parent: Instance, name: string, frame: CFrame, size: Vector3, color: Color3)
	for quadrant = 0, 3 do
		local corner = frame * CFrame.Angles(0, quadrant * math.pi / 2, 0)
		local width = if quadrant % 2 == 0 then size.X else size.Z
		local depth = if quadrant % 2 == 0 then size.Z else size.X
		local partName = if quadrant == 0 then name else name .. "_Quarter" .. (quadrant + 1)
		local segment = configure(Instance.new("CornerWedgePart"), partName,
			corner * CFrame.new(-width / 4, size.Y / 2, depth / 4),
			V(width / 2, size.Y, depth / 2), color, parent, head)
		segment.CastShadow = false
	end
end

local random = Random.new(HAIR_SEED)
local function buildHairLayer(prefix: string, layer: {HairLock})
	for index, entry in layer do
		local name = string.format("%s_%02d", prefix, index)
		local strand = folder(name, hair)
		strand:SetAttribute("Zone", entry.Zone)
		local roll = math.rad(entry.RollDegrees + random:NextNumber(-3, 3))
		local position = head.CFrame:PointToWorldSpace(entry.Position)
		local normal = head.CFrame:VectorToWorldSpace(entry.SurfaceNormal.Unit)
		local aim = (entry.Direction.Unit
			+ V(random:NextNumber(-.036,.036), random:NextNumber(-.036,.036), random:NextNumber(-.036,.036))).Unit
		local axis = head.CFrame:VectorToWorldSpace(aim)
		local size = entry.Size * V(random:NextNumber(.98,1.02), random:NextNumber(.94,1.06), 1)
		local rootFrame = hairFrame(position, axis, normal, roll)
		if entry.TipColor then
			local joint = position + axis * (size.Y * .52)
			local bend = (axis + rootFrame.ZVector * .18 + rootFrame.XVector * random:NextNumber(-.11,.11)).Unit
			solidLock(strand, name, rootFrame, V(size.X, size.Y * .88, size.Z), entry.Color)
			solidLock(strand, name .. "_Point", hairFrame(joint, bend, normal, roll),
				V(size.X * .45, size.Y * .49, size.Z * .45), entry.TipColor)
		else
			solidLock(strand, name, rootFrame, size, entry.Color)
		end
	end
end

buildHairLayer("HairMid", mediumLocks)
buildHairLayer("HairTip", contourLocks)

local optionJoints = {}
local legHeight = 2.135
for _, sign in {-1, 1} do
	local side = if sign == 1 then "Right" else "Left"
	local shoulder = V(sign * 0.889, 3.79, 0)
	local armCf = CFrame.new(shoulder + sign * X * 0.885) * CFrame.Angles(0, 0, sign * math.pi / 2)
	local arm = configure(Instance.new("Part"), side .. " Arm", armCf, V(1.11, 1.78, 1.13),
		PALETTE.Cloth, character, nil)
	local shoulderRest = CFrame.new(shoulder) * CFrame.Angles(0, sign * math.pi / 2, 0)
	local shoulderPose = CFrame.new(shoulder) * CFrame.Angles(0, 0, sign * math.pi / 2) * shoulderRest.Rotation
	table.insert(optionJoints, motor(side .. " Shoulder", torso, arm, shoulderPose, shoulderRest))
	local sleeve = folder(side .. "Sleeve", coat)
	local frontSleeve = board(sleeve, arm, "FrontArtwork", V(arm.Position.X, 3.79, -0.567), X, Y, 1.78, 1.11)
	local topSleeve = board(sleeve, arm, "TopArtwork", V(arm.Position.X, 4.347, 0), X, Z, 1.78, 1.13)
	local rearSleeve = board(sleeve, arm, "RearArtwork", V(arm.Position.X, 3.79, 0.567), -X, Y, 1.78, 1.11)
	local cloudX = 0.89 + sign * 0.22
	-- El diseño de cada manga aparece recortado por el canto en las tres vistas.
	local cloudCenter, cloudSize = P(cloudX, 0.037), P(0.65, 0.64)
	local cloudName = "CloudSleeve" .. side
	cloud(frontSleeve, artwork(frontSleeve, cloudName), cloudCenter, cloudSize, sign * 26, nil, nil)
	cloud(topSleeve, artwork(topSleeve, cloudName), cloudCenter, cloudSize, sign * 26, function(p)
		return P(p.X, p.Y + 1.13)
	end, nil)
	cloud(rearSleeve, artwork(rearSleeve, cloudName), P(1.78 - cloudX, -0.066), cloudSize, -sign * 26, nil, nil)
	paint(frontSleeve, artwork(frontSleeve, "SleeveFold"), {P(0.89 + sign * 0.7, 0.24), P(0.89 - sign * 0.82, 1.08),
		P(0.89 - sign * 0.38, 0.98)}, PALETTE.Fold, 2)
	paint(rearSleeve, artwork(rearSleeve, "SleeveFold"), {P(0.89 - sign * 0.72, 0.22), P(0.89 + sign * 0.86, 1.09),
		P(0.89 + sign * 0.39, 0.94)}, PALETTE.Fold, 2)
	block(side .. "PaleCuff", V(sign * 2.851, 3.79, 0), V(0.389, 1.016, 1.063), PALETTE.Skin, sleeve, arm)
	block(side .. "CuffRim", V(sign * 3.059, 3.79, 0), V(0.056, 1.05, 1.095), PALETTE.Ink, sleeve, arm)
	block(side .. "CuffEnd", V(sign * 3.089, 3.79, 0), V(0.033, 0.962, 1.012), PALETTE.Skin, sleeve, arm)
	for i, offset in {P(-0.28, 0.315), P(0.28, 0.315), P(0, -0.17)} do
		local pin = V(sign * 3.11, 3.79 + offset.Y, offset.X)
		rod(sleeve, "CuffPin" .. i, pin, sign * X, 0.069, 0.092, PALETTE.Ink, arm)
		rod(sleeve, "CuffPinCap" .. i, pin + sign * X * 0.037, sign * X, 0.01, 0.052, PALETTE.Metal, arm)
	end
	for i, z in {-0.535, 0.535} do
		rod(sleeve, "RimFastener" .. i, V(sign * 3.068, 3.307, z), sign * Z,
			0.039, 0.059, PALETTE.Ink, arm)
	end

	local x = sign * 0.644
	local leg = block(side .. " Leg", V(x, 0.285 + legHeight / 2, -0.02), V(1.074, legHeight, 1.19),
		PALETTE.Pants, character, nil)
	motor(side .. " Hip", torso, leg, CFrame.new(x, 2.67, -0.02) * CFrame.Angles(0, sign * math.pi / 2, 0), nil)
	local shoes = folder(side .. "Legwear", body)
	block(side .. "UpperTrousers", V(sign * 0.504, 2.528, -0.012), V(0.80, 0.325, 1.17), PALETTE.Pants, shoes, leg)
	local pants = canvas(leg, "TrouserFolds", FRONT, leg.Size.X, leg.Size.Y)
	paint(pants, artwork(pants, "TrouserFolds"), {P(0, 1.48), P(0.92, 1.17), P(0.69, 1.48)}, PALETTE.PantsShade, 2)
	local wraps = block(side .. "ShinWrap", V(x, 0.795, -0.02), V(1.09, 0.36, 1.217), PALETTE.Wrap, shoes, leg)
	for _, faceId in {FRONT, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right} do
		local width = if faceId == FRONT or faceId == Enum.NormalId.Back then wraps.Size.X else wraps.Size.Z
		local surface = canvas(wraps, "WrapWeave", faceId, width, 0.36)
		local fabric = artwork(surface, "BandageEdges")
		paint(surface, fabric, {P(0, 0.102), P(width * 0.61, 0.068), P(width, 0.1),
			P(width, 0.118), P(width * 0.62, 0.084), P(0, 0.128)}, PALETTE.WrapShade, 2)
		paint(surface, fabric, {P(0, 0.227), P(width * 0.45, 0.21), P(width, 0.245),
			P(width, 0.267), P(width * 0.45, 0.235), P(0, 0.252)}, PALETTE.WrapShade, 2)
	end
	local sole = block(side .. "SandalSole", V(x, 0.064, -0.148), V(1.109, 0.128, 1.54), PALETTE.Sole, shoes, leg)
	local tread = canvas(sole, "SoleArtwork", Enum.NormalId.Bottom, sole.Size.X, sole.Size.Z)
	local treadPanels = artwork(tread, "SoleTread")
	rectangle(treadPanels, 4, 4, tread.Gui.CanvasSize.X - 8, 69, PALETTE.Sandal, 2)
	rectangle(treadPanels, 4, 76, tread.Gui.CanvasSize.X - 8, tread.Gui.CanvasSize.Y - 80, PALETTE.Sandal, 2)
	block(side .. "SandalHeel", V(x, 0.276, 0.069), V(1.10, 0.38, 1.10), PALETTE.Sandal, shoes, leg)
	block(side .. "SandalStrap", V(x, 0.361, -0.473), V(1.10, 0.225, 0.34), PALETTE.Sandal, shoes, leg)
	for i, width in {0.21, 0.188, 0.17, 0.151, 0.133} do
		local toeX = ({-0.387, -0.176, 0.013, 0.182, 0.334})[i]
		local length = 0.315 - i * 0.018
		local point = V(x + sign * toeX, 0.207, -0.904 + length / 2 + i * 0.007)
		block(side .. "ExposedToe" .. i, point, V(width, 0.162 - i * 0.005, length), PALETTE.Skin, shoes, leg)
	end
end

-- Cada pieza del faldón usa coordenadas de tela. Un estampado puede atravesar una costura.
local skirt = folder("FlaredHem", coat)
local waist = {V(0.018, 2.71, -0.646), V(0.76, 2.70, -0.641), V(0.93, 2.70, -0.25),
	V(0.91, 2.70, 0.32), V(0.63, 2.70, 0.625), V(0, 2.70, 0.637)}
local hem = {V(1.40, 0.79, -0.967), V(1.95, 1.01, -0.83), V(2.54, 0.89, -0.34),
	V(2.37, 0.99, 0.55), V(1.54, 1.04, 1.005), V(0, 1.27, 1.04)}
local seamU = {0, 0.83, 1.52, 2.21, 2.78, 3.92}
local function inside(at: Vector3): Vector3
	return V(at.X * 0.971, at.Y + 0.014, at.Z * 0.946)
end

local function skirtArtwork(group: Folder, side: number, a: Vector3, b: Vector3, c: Vector3,
	uvA: Vector2, uvB: Vector2, uvC: Vector2, normal: Vector3, allowCloud: boolean)
	local up = (Y - normal * normal:Dot(Y)).Unit
	local right = up:Cross(-normal)
	local minX, maxX = math.min(a:Dot(right), b:Dot(right), c:Dot(right)), math.max(a:Dot(right), b:Dot(right), c:Dot(right))
	local minY, maxY = math.min(a:Dot(up), b:Dot(up), c:Dot(up)), math.max(a:Dot(up), b:Dot(up), c:Dot(up))
	local center = right * ((minX + maxX) / 2) + up * ((minY + maxY) / 2) + normal * (a:Dot(normal) + 0.004)
	local painting = board(group, torso, "ClothPrintSurface", center, right, up, maxX - minX, maxY - minY)
	local function project(p: Vector3): Vector2
		return P(maxX - p:Dot(right), maxY - p:Dot(up))
	end
	local clip = {project(a), project(b), project(c)}
	local v1, v2 = uvB - uvA, uvC - uvA
	local determinant = v1.X * v2.Y - v1.Y * v2.X
	local function map(uv: Vector2): Vector2
		local relative = uv - uvA
		local weightB = (relative.X * v2.Y - relative.Y * v2.X) / determinant
		local weightC = (v1.X * relative.Y - v1.Y * relative.X) / determinant
		return project(a + (b - a) * weightB + (c - a) * weightC)
	end
	local creases = artwork(painting, "HemFolds")
	paint(painting, creases, {map(P(0, -2.57)), map(P(1.91, -2.11)), map(P(0.53, -2.66))},
		PALETTE.Fold, 2, clip)
	paint(painting, creases, {map(P(0.38, -1.24)), map(P(2.65, -1.31)), map(P(1.19, -1.55))},
		PALETTE.Fold, 2, clip)
	paint(painting, creases, {map(P(2.39, -1.28)), map(P(3.92, -2.49)), map(P(3.02, -1.58))},
		PALETTE.Fold, 2, clip)
	if allowCloud then
		local name = if side == 1 then "CloudLowerRight" else "CloudLowerLeft"
		cloud(painting, artwork(painting, name), P(1.58, -1.94), P(2.22, 0.87), -5, map, clip)
	end
end

for _, side in {-1, 1} do
	local sideName = if side == 1 then "Right" else "Left"
	local function mirror(at: Vector3): Vector3
		return V(side * at.X, at.Y, at.Z)
	end
	for i = 1, #waist - 1 do
		local section = folder(sideName .. "HemPanel" .. i, skirt)
		local a, b = mirror(waist[i]), mirror(waist[i + 1])
		local d, c = mirror(hem[i]), mirror(hem[i + 1])
		local ia, ib, ic, id = inside(a), inside(b), inside(c), inside(d)
		local va, vb, vc, vd = P(seamU[i], -a.Y), P(seamU[i + 1], -b.Y), P(seamU[i + 1], -c.Y), P(seamU[i], -d.Y)
		quad(section, "OuterFabric", a, b, c, d, PALETTE.Cloth, torso)
		quad(section, "BurgundyLining", ia, ib, ic, id, if i <= 3 then PALETTE.Lining else PALETTE.LiningShade, torso)
		quad(section, "HemsBinding", d, c, ic, id, PALETTE.Lining, torso)
		local n1 = side * (b - a):Cross(c - a).Unit
		local n2 = side * (c - a):Cross(d - a).Unit
		skirtArtwork(section, side, a, b, c, va, vb, vc, n1, i <= 4)
		skirtArtwork(section, side, a, c, d, va, vc, vd, n2, i <= 4)
		if i == 1 then
			quad(section, "SplitBurgundyBinding", a, d, id, ia, PALETTE.Rim, torso)
			local topInset = a:Lerp(b, 0.082)
			local bottomInset = d:Lerp(c, 0.112)
			quad(section, "SplitBurgundyTrim", a + n2 * 0.005, d + n2 * 0.005,
				bottomInset + n2 * 0.005, topInset + n1 * 0.005, PALETTE.Rim, torso)
		end
	end
end

local humanoid = Instance.new("Humanoid")
humanoid.RigType = Enum.HumanoidRigType.R6
humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
humanoid.AutomaticScalingEnabled = false
humanoid.HipHeight = root.Position.Y - root.Size.Y / 2 - legHeight
humanoid.Parent = character
Instance.new("Animator").Parent = humanoid

-- Completar el modelo antes de insertarlo, manteniendo las versiones ya editadas.
local nameIndex = 2
while workspace:FindFirstChild(character.Name) do
	character.Name = MODEL_NAME .. "_" .. nameIndex
	nameIndex += 1
end
character:PivotTo(character:GetPivot() + ORIGIN)
character.Parent = workspace
if not T_POSE then
	for _, shoulderJoint in optionJoints do
		shoulderJoint.C0 = shoulderJoint:GetAttribute("RestC0") :: CFrame
	end
end

print("Etapa 1 · Modelo R6 creado en Workspace: " .. character.Name)
