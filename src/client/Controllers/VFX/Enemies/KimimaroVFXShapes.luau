--!strict
-- Generador en cliente de mallas 3D anime nítidas (EditableMesh + caché) para "Danza del Sauce".
-- Doble cara con normales limpias; funciona 100% offline y online sin depender de subidas externas.

local AssetService = game:GetService("AssetService")

local Shapes = {}

export type ShapeName = "Starburst10" | "CrescentSlash" | "CamelliaCrescent" | "JaggedBurst" | "CycloneRing" | "BonePetal" | "FlatRing" | "BoneBullet" | "BoneBulletOutline" | "BoneSpiral" | "BoneFlameShell" | "BoneSpire" | "BoneSpireOutline" | "BoneStalk" | "BoneStalkOutline" | "GroundCracks"

local meshCache: { [string]: MeshPart } = {}
local boneTextureAttempted = false
local boneTextureCache: Content? = nil
local spireTextureAttempted = false
local spireTextureCache: Content? = nil
local warnedFallbacks: { [string]: boolean } = {}

-- Respaldo ligero cuando EditableMesh alcanza el límite de presupuesto en memoria/disco.
local function makeFallbackMeshPart(name: string, verts: { Vector3 }, center: Vector3, invisible: boolean): MeshPart
	if not warnedFallbacks[name] then
		warnedFallbacks[name] = true
		warn("[KimimaroVFXShapes] Presupuesto EditableMesh agotado; usando respaldo ligero para " .. name)
	end
	local lo = Vector3.one * math.huge
	local hi = -lo
	for _, v in verts do
		lo = lo:Min(v)
		hi = hi:Max(v)
	end
	if lo.X == math.huge then
		lo = Vector3.zero
		hi = Vector3.zero
	end
	local part = Instance.new("MeshPart")
	part.Name = name
	part.Size = Vector3.new(
		math.max(0.08, hi.X - lo.X),
		math.max(0.08, hi.Y - lo.Y),
		math.max(0.08, hi.Z - lo.Z)
	)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.DoubleSided = false
	part.Transparency = if invisible then 1 else 0
	part:SetAttribute("ShapeCenterOffset", center)
	part:SetAttribute("FallbackShape", true)
	part:SetAttribute("FallbackInvisible", invisible)
	return part
end

local function tryCreateEditableMesh(name: string, verts: { Vector3 }, center: Vector3, invisible: boolean): (EditableMesh?, MeshPart?)
	local ok, em = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not ok or not em then
		return nil, makeFallbackMeshPart(name, verts, center, invisible)
	end
	return em, nil
end

local function finalizeEditableMesh(em: EditableMesh, name: string, verts: { Vector3 }, center: Vector3, invisible: boolean): (MeshPart, boolean)
	local okBake, content = pcall(function()
		local res, baked = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
		assert(res == Enum.CreateContentResult.Success, tostring(res))
		return baked
	end)
	local finalContent: Content = if okBake then content else Content.fromObject(em)
	local okPart, part = pcall(function()
		return AssetService:CreateMeshPartAsync(finalContent, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Precise,
		})
	end)
	if okBake or not okPart then
		em:Destroy()
	end
	if not okPart or not part then
		return makeFallbackMeshPart(name, verts, center, invisible), true
	end
	return part, false
end

-- Genera y cachea una textura anime de hueso (128x256 RGBA) alineada a la falange con 5 vértebras.
local function getBoneBulletTexture(): Content?
	if boneTextureAttempted then
		return boneTextureCache
	end
	boneTextureAttempted = true
	local ok, result = pcall(function(): Content
		local w, h = 128, 256
		local img = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
		assert(img, "No se pudo crear EditableImage para BoneBullet")
		local pixels = buffer.create(w * h * 4)

		-- Centros V de los 5 surcos intervertebrales y la hendidura del cóndilo trasero.
		local grooves = { 0.115, 0.245, 0.355, 0.465, 0.575, 0.685 }
		for y = 0, h - 1 do
			local v = y / (h - 1) -- 0 = cóndilo trasero (+Z), 1 = punta afilada (-Z)
			local grooveShade = 0
			for gi, gv in grooves do
				local halfW = if gi == 1 then 0.032 else 0.024
				local dist = math.abs(v - gv)
				if dist < halfW then
					local k = 1 - dist / halfW
					local s = k * k * (if gi == 1 then 0.92 else 0.86)
					if s > grooveShade then
						grooveShade = s
					end
				end
			end
			local tipBright = math.clamp((v - 0.74) / 0.24, 0, 1)

			for x = 0, w - 1 do
				local u = x / (w - 1)
				local flank = math.abs(math.sin(u * math.pi * 2)) -- sombra cálida en costados
				local spec = math.pow(math.max(0, math.cos((u - 0.25) * math.pi * 2)), 6)
				local grain = math.sin(u * math.pi * 22 + v * 12) * 0.5 + 0.5
				local fine = math.sin(u * math.pi * 46 - v * 28) * 0.5 + 0.5

				-- Base marfil pergamino (246, 238, 216) -> flanco ocre (210, 194, 166)
				local r = 246 - flank * 36 - grain * 10 - fine * 4
				local g = 238 - flank * 44 - grain * 11 - fine * 4
				local b = 216 - flank * 50 - grain * 12 - fine * 5

				-- Brillo especular suave longitudinal
				r += spec * 18
				g += spec * 17
				b += spec * 16

				-- Realce blanco puro hacia la punta perforante
				if tipBright > 0 then
					r += (255 - r) * tipBright * 0.92
					g += (255 - g) * tipBright * 0.92
					b += (255 - b) * tipBright * 0.92
				end

				-- Bandas oscuras de contorno entre vértebras/costillas y cóndilo (72, 62, 76)
				if grooveShade > 0 then
					r += (72 - r) * grooveShade
					g += (62 - g) * grooveShade
					b += (76 - b) * grooveShade
				end

				local off = (y * w + x) * 4
				buffer.writeu8(pixels, off, math.clamp(math.round(r), 0, 255))
				buffer.writeu8(pixels, off + 1, math.clamp(math.round(g), 0, 255))
				buffer.writeu8(pixels, off + 2, math.clamp(math.round(b), 0, 255))
				buffer.writeu8(pixels, off + 3, 255)
			end
		end

		img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
		local res, baked = AssetService:CreateDataModelContentAsync(Content.fromObject(img))
		img:Destroy()
		assert(res == Enum.CreateContentResult.Success, tostring(res))
		return baked
	end)
	if ok then
		boneTextureCache = result
	else
		warn("[KimimaroVFXShapes] No se pudo hornear textura de BoneBullet:", result)
		boneTextureCache = nil
	end
	return boneTextureCache
end

-- Geometría compartida de falange/columna de 4.5 studs (Z=+2.10 cóndilo doble -> Z=-2.40 punta)
-- con winding CCW exterior verificado y costura UV duplicada (s = 0..segs).
local function buildBoneBulletGeometry(): ({ Vector3 }, { Vector2 }, { { number } }, Vector3)
	local verts: { Vector3 } = {}
	local uvs: { Vector2 } = {}
	local tris: { { number } } = {}
	local segs = 10

	local zBack = 2.10
	local zTip = -2.40
	local zSpan = zTip - zBack

	type ProfileRing = { z: number, r: number, sx: number, sy: number, condyle: number?, rib: number? }
	local profile: { ProfileRing } = {
		{ z = 2.10, r = 0.08, sx = 1.40, sy = 0.85, condyle = 0.10 },
		{ z = 2.00, r = 0.44, sx = 1.62, sy = 0.92, condyle = 0.24 }, -- cóndilo trasero doble
		{ z = 1.80, r = 0.48, sx = 1.65, sy = 0.94, condyle = 0.28 },
		{ z = 1.56, r = 0.34, sx = 1.42, sy = 0.90, condyle = 0.16 },
		{ z = 1.42, r = 0.24, sx = 1.00, sy = 1.00 }, -- cuello posterior
		{ z = 1.28, r = 0.26, sx = 1.00, sy = 1.00 },
		{ z = 1.15, r = 0.56, sx = 1.05, sy = 1.00, rib = 0.22 }, -- costilla 1
		{ z = 1.00, r = 0.25, sx = 1.00, sy = 1.00 },
		{ z = 0.80, r = 0.26, sx = 1.00, sy = 1.00 },
		{ z = 0.65, r = 0.55, sx = 1.05, sy = 1.00, rib = 0.22 }, -- costilla 2
		{ z = 0.50, r = 0.26, sx = 1.00, sy = 1.00 },
		{ z = 0.30, r = 0.27, sx = 1.00, sy = 1.00 },
		{ z = 0.15, r = 0.53, sx = 1.05, sy = 1.00, rib = 0.22 }, -- costilla 3
		{ z = 0.00, r = 0.26, sx = 1.00, sy = 1.00 },
		{ z = -0.20, r = 0.26, sx = 1.00, sy = 1.00 },
		{ z = -0.35, r = 0.50, sx = 1.05, sy = 1.00, rib = 0.22 }, -- costilla 4
		{ z = -0.50, r = 0.25, sx = 1.00, sy = 1.00 },
		{ z = -0.70, r = 0.25, sx = 1.00, sy = 1.00 },
		{ z = -0.85, r = 0.46, sx = 1.05, sy = 1.00, rib = 0.22 }, -- costilla 5
		{ z = -1.04, r = 0.24, sx = 1.00, sy = 1.00 },
		{ z = -1.55, r = 0.16, sx = 1.00, sy = 1.00 }, -- cono largo perforante
		{ z = -2.05, r = 0.08, sx = 1.00, sy = 1.00 },
		{ z = -2.40, r = 0.02, sx = 1.00, sy = 1.00 },
	}

	local rings: { { number } } = {}
	for _, ring in profile do
		local vCoord = math.clamp((ring.z - zBack) / zSpan, 0, 1)
		local row: { number } = {}
		for s = 0, segs do
			local uCoord = s / segs
			local ang = uCoord * math.pi * 2
			local rad = ring.r
			if ring.condyle then
				-- Hendidura central arriba/abajo para perfil de doble nudillo.
				rad *= 1 - ring.condyle * math.max(0, -math.cos(ang * 2))
			end
			if ring.rib then
				rad *= 1 + ring.rib * math.abs(math.cos(ang))
			end
			table.insert(verts, Vector3.new(math.cos(ang) * rad * ring.sx, math.sin(ang) * rad * ring.sy, ring.z))
			table.insert(uvs, Vector2.new(uCoord, vCoord))
			table.insert(row, #verts)
		end
		table.insert(rings, row)
	end

	-- Quads laterales con normal CCW exterior verified (+radial).
	for ri = 1, #rings - 1 do
		local aRow = rings[ri]
		local bRow = rings[ri + 1]
		for s = 1, segs do
			local i0 = aRow[s]
			local i1 = aRow[s + 1]
			local i2 = bRow[s]
			local i3 = bRow[s + 1]
			table.insert(tris, { i0, i2, i3 })
			table.insert(tris, { i0, i3, i1 })
		end
	end

	-- Tapa trasera (+Z exterior).
	local backCenter = #verts + 1
	table.insert(verts, Vector3.new(0, 0, 2.16))
	table.insert(uvs, Vector2.new(0.5, 0.0))
	for s = 1, segs do
		table.insert(tris, { backCenter, rings[1][s], rings[1][s + 1] })
	end

	-- Tapa frontal punta (-Z exterior).
	local tipCenter = #verts + 1
	table.insert(verts, Vector3.new(0, 0, -2.48))
	table.insert(uvs, Vector2.new(0.5, 1.0))
	local lastRow = rings[#rings]
	for s = 1, segs do
		table.insert(tris, { tipCenter, lastRow[s + 1], lastRow[s] })
	end

	local lo = Vector3.one * math.huge
	local hi = -lo
	for _, v in verts do
		lo = lo:Min(v)
		hi = hi:Max(v)
	end
	local center = (lo + hi) * 0.5
	return verts, uvs, tris, center
end

local function makeBoneBulletPart(): MeshPart
	local verts, uvs, tris, center = buildBoneBulletGeometry()
	local em, fallback = tryCreateEditableMesh("KimimaroShape_BoneBullet", verts, center, false)
	if fallback or not em then
		return fallback :: MeshPart
	end

	local vertIds: { number } = table.create(#verts)
	local uvIds: { number } = table.create(#uvs)
	for i, v in verts do
		vertIds[i] = em:AddVertex(v - center)
		uvIds[i] = em:AddUV(uvs[i])
	end
	for _, t in tris do
		local a, b, c = t[1], t[2], t[3]
		if (verts[b] - verts[a]):Cross(verts[c] - verts[a]).Magnitude > 1e-8 then
			local face = em:AddFace(vertIds[a], vertIds[b], vertIds[c])
			em:SetFaceUVs(face, { uvIds[a], uvIds[b], uvIds[c] })
		end
	end

	local part, isFallback = finalizeEditableMesh(em, "KimimaroShape_BoneBullet", verts, center, false)
	if isFallback then
		return part
	end
	local tex = getBoneBulletTexture()
	if tex then
		part.TextureContent = tex
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(255, 255, 255)
	else
		part.Material = Enum.Material.Limestone
		part.Color = Color3.fromRGB(246, 238, 216)
	end
	part.DoubleSided = false
	part.Name = "KimimaroShape_BoneBullet"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part:SetAttribute("ShapeCenterOffset", center)
	return part
end



-- Contorno tinta anime (inverted hull): infla normales suaves y voltea caras hacia adentro.
local function makeBoneBulletOutlinePart(): MeshPart
	local verts, _, tris, center = buildBoneBulletGeometry()
	local normals: { Vector3 } = table.create(#verts, Vector3.zero)
	for _, t in tris do
		local a, b, c = t[1], t[2], t[3]
		local fn = (verts[b] - verts[a]):Cross(verts[c] - verts[a])
		normals[a] += fn
		normals[b] += fn
		normals[c] += fn
	end

	-- Promediar normales de vértices coincidentes (costura UV s=0 y s=segs) para evitar grietas.
	local posAccum: { [string]: Vector3 } = {}
	local keys: { string } = table.create(#verts)
	for i, v in verts do
		local k = string.format("%.3f,%.3f,%.3f", v.X, v.Y, v.Z)
		keys[i] = k
		posAccum[k] = (posAccum[k] or Vector3.zero) + normals[i]
	end

	local em, fallback = tryCreateEditableMesh("KimimaroShape_BoneBulletOutline", verts, center, true)
	if fallback or not em then
		return fallback :: MeshPart
	end
	local inflate = 0.085
	local vertIds: { number } = table.create(#verts)
	for i, v in verts do
		local n = posAccum[keys[i]]
		local dir = if n and n.Magnitude > 1e-6 then n.Unit else Vector3.zero
		vertIds[i] = em:AddVertex((v + dir * inflate) - center)
	end
	for _, t in tris do
		local a, b, c = t[1], t[2], t[3]
		if (verts[b] - verts[a]):Cross(verts[c] - verts[a]).Magnitude > 1e-8 then
			em:AddTriangle(vertIds[a], vertIds[c], vertIds[b])
		end
	end

	local part, isFallback = finalizeEditableMesh(em, "KimimaroShape_BoneBulletOutline", verts, center, true)
	if isFallback then
		return part
	end
	part.DoubleSided = false
	part.Name = "KimimaroShape_BoneBulletOutline"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part:SetAttribute("ShapeCenterOffset", center)
	return part
end



local function makeDoubleSidedPart(
	verts: { Vector3 },
	tris: { { number } },
	name: string
): MeshPart
	local lo = Vector3.one * math.huge
	local hi = -lo
	for _, v in verts do
		lo = lo:Min(v)
		hi = hi:Max(v)
	end
	local center = (lo + hi) * 0.5

	local em, fallback = tryCreateEditableMesh(name, verts, center, false)
	if fallback or not em then
		return fallback :: MeshPart
	end

	local frontIds: { number } = table.create(#verts)
	local backIds: { number } = table.create(#verts)
	for i, v in verts do
		local p = v - center
		frontIds[i] = em:AddVertex(p)
		backIds[i] = em:AddVertex(p)
	end

	for _, t in tris do
		local a, b, c = t[1], t[2], t[3]
		local cross = (verts[a] - verts[b]):Cross(verts[a] - verts[c])
		if cross.Magnitude > 1e-8 then
			em:AddTriangle(frontIds[a], frontIds[b], frontIds[c])
			em:AddTriangle(backIds[a], backIds[c], backIds[b])
		end
	end

	local part, isFallback = finalizeEditableMesh(em, name, verts, center, false)
	if isFallback then
		return part
	end
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part:SetAttribute("ShapeCenterOffset", center)
	return part
end

-- Textura procedural vertical (128x256 RGBA) para las púas y tallos gigantes del Bosque de Huesos.
local function getBoneSpireTexture(): Content?
	if spireTextureAttempted then
		return spireTextureCache
	end
	spireTextureAttempted = true
	local ok, result = pcall(function(): Content
		local w, h = 128, 256
		local img = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
		assert(img, "No se pudo crear EditableImage para BoneSpire")
		local pixels = buffer.create(w * h * 4)
		for y = 0, h - 1 do
			local v = y / (h - 1) -- 0 = base en tierra, 1 = punta afilada
			local rootShadow = math.pow(math.clamp(1 - v / 0.24, 0, 1), 1.6)
			local tipBright = math.clamp((v - 0.72) / 0.26, 0, 1)
			for x = 0, w - 1 do
				local u = x / (w - 1)
				local flank = math.abs(math.sin(u * math.pi * 2))
				local grain = math.sin(u * math.pi * 18 + v * 6) * 0.5 + 0.5
				local fissure = math.pow(math.max(0, math.sin(u * math.pi * 10 + math.sin(v * 14) * 0.9)), 14)
				local r = 246 - flank * 34 - grain * 10 - fissure * 38
				local g = 238 - flank * 42 - grain * 11 - fissure * 40
				local b = 218 - flank * 48 - grain * 12 - fissure * 34
				if rootShadow > 0 then
					r += (92 - r) * rootShadow * 0.72
					g += (84 - g) * rootShadow * 0.72
					b += (78 - b) * rootShadow * 0.72
				end
				if tipBright > 0 then
					r += (255 - r) * tipBright * 0.88
					g += (255 - g) * tipBright * 0.88
					b += (255 - b) * tipBright * 0.88
				end
				local off = (y * w + x) * 4
				buffer.writeu8(pixels, off, math.clamp(math.round(r), 0, 255))
				buffer.writeu8(pixels, off + 1, math.clamp(math.round(g), 0, 255))
				buffer.writeu8(pixels, off + 2, math.clamp(math.round(b), 0, 255))
				buffer.writeu8(pixels, off + 3, 255)
			end
		end
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
		local res, baked = AssetService:CreateDataModelContentAsync(Content.fromObject(img))
		img:Destroy()
		assert(res == Enum.CreateContentResult.Success, tostring(res))
		return baked
	end)
	if ok then
		spireTextureCache = result
	else
		warn("[KimimaroVFXShapes] No se pudo hornear textura de BoneSpire:", result)
		spireTextureCache = nil
	end
	return spireTextureCache
end

local function makeTexturedShape(
	verts: { Vector3 },
	uvs: { Vector2 },
	tris: { { number } },
	center: Vector3,
	name: string,
	tex: Content?
): MeshPart
	local em, fallback = tryCreateEditableMesh(name, verts, center, false)
	if fallback or not em then
		return fallback :: MeshPart
	end
	local vertIds: { number } = table.create(#verts)
	local uvIds: { number } = table.create(#uvs)
	for i, v in verts do
		vertIds[i] = em:AddVertex(v - center)
		uvIds[i] = em:AddUV(uvs[i])
	end
	for _, t in tris do
		local a, b, c = t[1], t[2], t[3]
		if (verts[b] - verts[a]):Cross(verts[c] - verts[a]).Magnitude > 1e-8 then
			local face = em:AddFace(vertIds[a], vertIds[b], vertIds[c])
			em:SetFaceUVs(face, { uvIds[a], uvIds[b], uvIds[c] })
		end
	end
	local part, isFallback = finalizeEditableMesh(em, name, verts, center, false)
	if isFallback then
		return part
	end
	if tex then
		part.TextureContent = tex
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(255, 255, 255)
	else
		part.Material = Enum.Material.Limestone
		part.Color = Color3.fromRGB(246, 238, 218)
	end
	part.DoubleSided = false
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part:SetAttribute("ShapeCenterOffset", center)
	return part
end

local function makeInvertedOutlineShape(
	verts: { Vector3 },
	tris: { { number } },
	center: Vector3,
	inflate: number,
	name: string
): MeshPart
	local normals: { Vector3 } = table.create(#verts, Vector3.zero)
	for _, t in tris do
		local a, b, c = t[1], t[2], t[3]
		local fn = (verts[b] - verts[a]):Cross(verts[c] - verts[a])
		normals[a] += fn
		normals[b] += fn
		normals[c] += fn
	end
	local posAccum: { [string]: Vector3 } = {}
	local keys: { string } = table.create(#verts)
	for i, v in verts do
		local k = string.format("%.3f,%.3f,%.3f", v.X, v.Y, v.Z)
		keys[i] = k
		posAccum[k] = (posAccum[k] or Vector3.zero) + normals[i]
	end
	local em, fallback = tryCreateEditableMesh(name, verts, center, true)
	if fallback or not em then
		return fallback :: MeshPart
	end
	local vertIds: { number } = table.create(#verts)
	for i, v in verts do
		local n = posAccum[keys[i]]
		local dir = if n and n.Magnitude > 1e-6 then n.Unit else Vector3.zero
		vertIds[i] = em:AddVertex((v + dir * inflate) - center)
	end
	for _, t in tris do
		local a, b, c = t[1], t[2], t[3]
		if (verts[b] - verts[a]):Cross(verts[c] - verts[a]).Magnitude > 1e-8 then
			em:AddTriangle(vertIds[a], vertIds[c], vertIds[b])
		end
	end
	local part, isFallback = finalizeEditableMesh(em, name, verts, center, true)
	if isFallback then
		return part
	end
	part.DoubleSided = false
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part:SetAttribute("ShapeCenterOffset", center)
	return part
end

-- Púa curva gigante de hueso (12 studs de alto en +Y, curva orgánica hacia +X).
local function buildBoneSpireGeometry(): ({ Vector3 }, { Vector2 }, { { number } }, Vector3)
	local verts: { Vector3 } = {}
	local uvs: { Vector2 } = {}
	local tris: { { number } } = {}
	local segs = 8
	local steps = 11
	local height = 12.0
	local rings: { { number } } = {}

	for st = 0, steps do
		local t = st / steps
		local y = t * height
		local curveX = 1.25 * math.pow(t, 1.7)
		local baseR = 0.78 * math.pow(1 - t, 0.85) + 0.025
		if t > 0.12 and t < 0.78 then
			baseR *= 1 + 0.08 * math.sin(t * math.pi * 5)
		end
		local row: { number } = {}
		for s = 0, segs do
			local u = s / segs
			local ang = u * math.pi * 2
			local facet = 1 + 0.10 * math.cos(ang * 2)
			table.insert(verts, Vector3.new(curveX + math.cos(ang) * baseR * facet, y, math.sin(ang) * baseR))
			table.insert(uvs, Vector2.new(u, t))
			table.insert(row, #verts)
		end
		table.insert(rings, row)
	end

	-- Quads laterales CCW exterior en eje +Y.
	for ri = 1, #rings - 1 do
		local aRow = rings[ri]
		local bRow = rings[ri + 1]
		for s = 1, segs do
			local i0 = aRow[s]
			local i1 = aRow[s + 1]
			local i2 = bRow[s]
			local i3 = bRow[s + 1]
			table.insert(tris, { i0, i2, i3 })
			table.insert(tris, { i0, i3, i1 })
		end
	end

	local baseCenter = #verts + 1
	table.insert(verts, Vector3.new(0, -0.08, 0))
	table.insert(uvs, Vector2.new(0.5, 0.0))
	for s = 1, segs do
		table.insert(tris, { baseCenter, rings[1][s], rings[1][s + 1] })
	end

	local tipCenter = #verts + 1
	table.insert(verts, Vector3.new(1.28, height + 0.14, 0))
	table.insert(uvs, Vector2.new(0.5, 1.0))
	local lastRow = rings[#rings]
	for s = 1, segs do
		table.insert(tris, { tipCenter, lastRow[s + 1], lastRow[s] })
	end

	local lo = Vector3.one * math.huge
	local hi = -lo
	for _, v in verts do
		lo = lo:Min(v)
		hi = hi:Max(v)
	end
	return verts, uvs, tris, (lo + hi) * 0.5
end

-- Tallo de hueso con cabeza de doble nudillo (5.6 studs de alto en +Y, fiel a los huesos del video).
local function buildBoneStalkGeometry(): ({ Vector3 }, { Vector2 }, { { number } }, Vector3)
	local verts: { Vector3 } = {}
	local uvs: { Vector2 } = {}
	local tris: { { number } } = {}
	local segs = 10
	local profile = {
		{ y = 0.00, r = 0.54, sx = 1.05, sy = 1.00, condyle = 0.00 },
		{ y = 0.90, r = 0.42, sx = 1.00, sy = 1.00, condyle = 0.00 },
		{ y = 2.10, r = 0.34, sx = 1.00, sy = 1.00, condyle = 0.00 },
		{ y = 3.40, r = 0.37, sx = 1.05, sy = 0.96, condyle = 0.00 },
		{ y = 4.20, r = 0.42, sx = 1.22, sy = 0.92, condyle = 0.08 },
		{ y = 4.65, r = 0.66, sx = 1.62, sy = 0.90, condyle = 0.28 }, -- doble cóndilo ancho
		{ y = 5.15, r = 0.72, sx = 1.65, sy = 0.90, condyle = 0.32 },
		{ y = 5.50, r = 0.48, sx = 1.48, sy = 0.86, condyle = 0.24 },
		{ y = 5.64, r = 0.12, sx = 1.20, sy = 0.80, condyle = 0.12 },
	}
	local rings: { { number } } = {}
	for _, ring in profile do
		local t = ring.y / 5.64
		local swayX = 0.32 * math.pow(t, 1.5)
		local row: { number } = {}
		for s = 0, segs do
			local u = s / segs
			local ang = u * math.pi * 2
			local rad = ring.r * (1 - ring.condyle * math.max(0, -math.cos(ang * 2)))
			table.insert(verts, Vector3.new(swayX + math.cos(ang) * rad * ring.sx, ring.y, math.sin(ang) * rad * ring.sy))
			table.insert(uvs, Vector2.new(u, t))
			table.insert(row, #verts)
		end
		table.insert(rings, row)
	end

	for ri = 1, #rings - 1 do
		local aRow = rings[ri]
		local bRow = rings[ri + 1]
		for s = 1, segs do
			local i0 = aRow[s]
			local i1 = aRow[s + 1]
			local i2 = bRow[s]
			local i3 = bRow[s + 1]
			table.insert(tris, { i0, i2, i3 })
			table.insert(tris, { i0, i3, i1 })
		end
	end

	local baseCenter = #verts + 1
	table.insert(verts, Vector3.new(0, -0.08, 0))
	table.insert(uvs, Vector2.new(0.5, 0.0))
	for s = 1, segs do
		table.insert(tris, { baseCenter, rings[1][s], rings[1][s + 1] })
	end

	local topCenter = #verts + 1
	table.insert(verts, Vector3.new(0.32, 5.72, 0))
	table.insert(uvs, Vector2.new(0.5, 1.0))
	local lastRow = rings[#rings]
	for s = 1, segs do
		table.insert(tris, { topCenter, lastRow[s + 1], lastRow[s] })
	end

	local lo = Vector3.one * math.huge
	local hi = -lo
	for _, v in verts do
		lo = lo:Min(v)
		hi = hi:Max(v)
	end
	return verts, uvs, tris, (lo + hi) * 0.5
end

local function appendStrip(
	verts: { Vector3 },
	tris: { { number } },
	cols: number,
	pointFn: (number, number) -> Vector3
)
	local base = #verts
	for c = 0, cols do
		local u = c / cols
		table.insert(verts, pointFn(u, 0))
		table.insert(verts, pointFn(u, 1))
	end
	for c = 0, cols - 1 do
		local i0 = base + c * 2 + 1
		local i1 = i0 + 1
		local i2 = i0 + 2
		local i3 = i0 + 3
		table.insert(tris, { i0, i2, i3 })
		table.insert(tris, { i0, i3, i1 })
	end
end

local function aroundXZ(angle: number): Vector3
	return Vector3.new(math.sin(angle), 0, -math.cos(angle))
end

local function buildShape(name: ShapeName): MeshPart
	if name == "BoneBullet" then
		return makeBoneBulletPart()
	elseif name == "BoneBulletOutline" then
		return makeBoneBulletOutlinePart()
	elseif name == "BoneSpire" then
		local v, u, t, c = buildBoneSpireGeometry()
		return makeTexturedShape(v, u, t, c, "KimimaroShape_BoneSpire", getBoneSpireTexture())
	elseif name == "BoneSpireOutline" then
		local v, _, t, c = buildBoneSpireGeometry()
		return makeInvertedOutlineShape(v, t, c, 0.09, "KimimaroShape_BoneSpireOutline")
	elseif name == "BoneStalk" then
		local v, u, t, c = buildBoneStalkGeometry()
		return makeTexturedShape(v, u, t, c, "KimimaroShape_BoneStalk", getBoneSpireTexture())
	elseif name == "BoneStalkOutline" then
		local v, _, t, c = buildBoneStalkGeometry()
		return makeInvertedOutlineShape(v, t, c, 0.075, "KimimaroShape_BoneStalkOutline")
	end
	local verts: { Vector3 } = {}
	local tris: { { number } } = {}

	if name == "Starburst10" then
		-- Estrella anime de 10 puntas tipo aguja en el plano XY (5 largas + 5 medianas + núcleo sólido)
		local spikes = 10
		local step = (math.pi * 2) / spikes
		local centerIdx = 1
		table.insert(verts, Vector3.zero)
		for i = 0, spikes - 1 do
			local ang = i * step
			local rTip = if i % 2 == 0 then 1.0 else 0.64
			local rBase = 0.22
			local aL = ang - step * 0.22
			local aR = ang + step * 0.22
			local idxL = #verts + 1
			table.insert(verts, Vector3.new(math.cos(aL) * rBase, math.sin(aL) * rBase, 0))
			local idxTip = #verts + 1
			table.insert(verts, Vector3.new(math.cos(ang) * rTip, math.sin(ang) * rTip, 0))
			local idxR = #verts + 1
			table.insert(verts, Vector3.new(math.cos(aR) * rBase, math.sin(aR) * rBase, 0))
			table.insert(tris, { centerIdx, idxL, idxTip })
			table.insert(tris, { centerIdx, idxTip, idxR })
			-- Relleno hacia la siguiente base para evitar huecos en el núcleo central
			local nextAng = (i + 1) * step - step * 0.22
			local idxNext = #verts + 1
			table.insert(verts, Vector3.new(math.cos(nextAng) * rBase, math.sin(nextAng) * rBase, 0))
			table.insert(tris, { centerIdx, idxR, idxNext })
		end
	elseif name == "CrescentSlash" then
		-- 3 cintas arqueadas paralelas afiladas en puntas (fiel a 00:01.750 del video)
		local function addArc(radius: number, width: number, sweepDeg: number, offsetDeg: number, yOff: number)
			local half = math.rad(sweepDeg) * 0.5
			local shift = math.rad(offsetDeg)
			appendStrip(verts, tris, 36, function(u, v)
				local taper = math.sin(math.pi * u)
				local ang = shift + half - 2 * half * u
				local rIn = radius - width * math.max(taper, 0.02)
				local r = rIn + (radius - rIn) * v
				return aroundXZ(ang) * r + Vector3.new(0, yOff + (v - 0.5) * 0.08, 0)
			end)
		end
		addArc(7.0, 1.65, 185, 0, 0.0)
		addArc(5.65, 0.38, 155, -10, 0.05)
		addArc(7.72, 0.30, 142, 12, -0.05)
	elseif name == "CamelliaCrescent" then
		-- Gran media luna de 245° (8.4 studs) con 2 estrías paralelas finas para Danza de la Camelia
		local function addArc(radius: number, width: number, sweepDeg: number, offsetDeg: number, yOff: number)
			local half = math.rad(sweepDeg) * 0.5
			local shift = math.rad(offsetDeg)
			appendStrip(verts, tris, 44, function(u, v)
				local taper = math.sin(math.pi * u)
				local ang = shift + half - 2 * half * u
				local rIn = radius - width * math.max(taper, 0.02)
				local r = rIn + (radius - rIn) * v
				return aroundXZ(ang) * r + Vector3.new(0, yOff + (v - 0.5) * 0.09, 0)
			end)
		end
		addArc(8.4, 2.15, 245, 0, 0.0)
		addArc(6.95, 0.42, 205, -12, 0.06)
		addArc(9.05, 0.34, 190, 10, -0.06)
	elseif name == "JaggedBurst" then
		-- Onda de choque radial dentada tipo manga (20 picos irregulares en plano XY)
		local spikes = 20
		local cols = spikes * 2
		local innerBase = 0.34
		appendStrip(verts, tris, cols, function(u, v)
			local ang = u * math.pi * 2
			local idx = math.floor(u * cols) % cols
			local isPeak = (idx % 2 == 0)
			local seed = math.sin(idx * 2.71 + 0.4) * 0.5 + 0.5
			local rOut = if isPeak then (0.76 + 0.24 * seed) else (0.48 + 0.14 * seed)
			local rIn = innerBase + (if isPeak then 0.05 else -0.04) * seed
			local r = rIn + (rOut - rIn) * v
			return Vector3.new(math.cos(ang) * r, math.sin(ang) * r, 0)
		end)
	elseif name == "CycloneRing" then
		-- Anillo ciclón 325° con puntas afiladas + cinta fina exterior (fiel a 00:03.583)
		local function addRingArc(radius: number, width: number, sweepDeg: number, startDeg: number, yOff: number)
			local sweep = math.rad(sweepDeg)
			local start = math.rad(startDeg)
			appendStrip(verts, tris, 56, function(u, v)
				local taper = math.sin(math.pi * u)
				local ang = start + sweep * u
				local rIn = radius - width * math.max(taper, 0.04)
				local r = rIn + (radius - rIn) * v
				return aroundXZ(ang) * r + Vector3.new(0, yOff + math.sin(ang * 2) * 0.16, 0)
			end)
		end
		addRingArc(7.0, 1.48, 328, 0, 0.0)
		addRingArc(7.85, 0.34, 275, 24, 0.08)
	elseif name == "BonePetal" then
		-- Pétalo/astilla afilada apuntando en Z (diamante alargado 3D)
		local w = 0.16
		local h = 0.06
		local l = 0.85
		table.insert(verts, Vector3.new(0, 0, -l)) -- 1 punta frente
		table.insert(verts, Vector3.new(0, 0, l))  -- 2 punta cola
		table.insert(verts, Vector3.new(-w, 0, -l * 0.15)) -- 3 izq
		table.insert(verts, Vector3.new(w, 0, -l * 0.15))  -- 4 der
		table.insert(verts, Vector3.new(0, h, -l * 0.15))  -- 5 arriba
		table.insert(verts, Vector3.new(0, -h, -l * 0.15)) -- 6 abajo
		-- Caras frente
		table.insert(tris, { 1, 5, 3 })
		table.insert(tris, { 1, 4, 5 })
		table.insert(tris, { 1, 3, 6 })
		table.insert(tris, { 1, 6, 4 })
		-- Caras cola
		table.insert(tris, { 2, 3, 5 })
		table.insert(tris, { 2, 5, 4 })
		table.insert(tris, { 2, 6, 3 })
		table.insert(tris, { 2, 4, 6 })
	elseif name == "BoneSpiral" then
		-- 2 cintas helicoidales opuestas (1.6 vueltas) que envuelven la bala de hueso de 4.5 studs
		local turns = 1.6
		for arm = 0, 1 do
			local phase = arm * math.pi
			appendStrip(verts, tris, 32, function(u, v)
				local taper = math.sin(math.pi * u)
				local z = 1.45 - 2.90 * u
				local ang = phase + u * turns * math.pi * 2
				local baseR = 0.72 - 0.50 * u
				local halfW = (0.22 * math.max(taper, 0.08))
				local r = baseR + (v - 0.5) * halfW * 1.4
				local dz = (v - 0.5) * halfW * 2.2
				return Vector3.new(math.cos(ang) * r, math.sin(ang) * r, z + dz)
			end)
		end
	elseif name == "BoneFlameShell" then
		-- Manto orgánico de flama 3D orientado en -Z que envuelve la bala de hueso de 4.5 studs (cola +Z=+2.75 a punta -Z=-2.35)
		local segs = 12
		local steps = 10
		local rings: { { number } } = {}
		for si = 0, steps do
			local t = si / steps
			local z = 2.75 + (-2.35 - 2.75) * t
			local env = math.sin(math.pi * math.pow(t, 0.72))
			local twist = t * 2.1
			local row: { number } = {}
			for s = 0, segs - 1 do
				local rawAng = (s / segs) * math.pi * 2
				local ridge = 1.0 + 0.30 * math.sin(rawAng * 5 + t * 7.5) + 0.18 * math.cos(rawAng * 3 - t * 5.0)
				local r = (0.12 + 0.68 * env) * ridge
				local ang = rawAng + twist
				table.insert(verts, Vector3.new(math.cos(ang) * r, math.sin(ang) * r, z))
				table.insert(row, #verts)
			end
			table.insert(rings, row)
		end
		for ri = 1, #rings - 1 do
			local aRow = rings[ri]
			local bRow = rings[ri + 1]
			for s = 1, segs do
				local sNext = (s % segs) + 1
				local i0 = aRow[s]
				local i1 = aRow[sNext]
				local i2 = bRow[s]
				local i3 = bRow[sNext]
				table.insert(tris, { i0, i2, i3 })
				table.insert(tris, { i0, i3, i1 })
			end
		end
		local backCenter = #verts + 1
		table.insert(verts, Vector3.new(0, 0, 2.95))
		for s = 1, segs do
			local sNext = (s % segs) + 1
			table.insert(tris, { backCenter, rings[1][sNext], rings[1][s] })
		end
		local tipCenter = #verts + 1
		table.insert(verts, Vector3.new(0, 0, -2.50))
		local lastRow = rings[#rings]
		for s = 1, segs do
			local sNext = (s % segs) + 1
			table.insert(tris, { tipCenter, lastRow[s], lastRow[sNext] })
		end
	elseif name == "GroundCracks" then
		-- Red radial de 10 grietas quebradas con bifurcaciones + anillo central (radio 25 studs)
		local function addRibbon(pts: { Vector3 }, widths: { number })
			local base = #verts
			for i = 1, #pts do
				local prevP = pts[math.max(1, i - 1)]
				local nextP = pts[math.min(#pts, i + 1)]
				local tangent = nextP - prevP
				tangent = if tangent.Magnitude > 1e-4 then tangent.Unit else Vector3.xAxis
				local perp = Vector3.new(-tangent.Z, 0, tangent.X)
				local hw = widths[i] * 0.5
				table.insert(verts, pts[i] - perp * hw)
				table.insert(verts, pts[i] + perp * hw)
			end
			for i = 1, #pts - 1 do
				local i0 = base + (i - 1) * 2 + 1
				local i1 = i0 + 1
				local i2 = i0 + 2
				local i3 = i0 + 3
				table.insert(tris, { i0, i2, i3 })
				table.insert(tris, { i0, i3, i1 })
			end
		end

		-- Anillo interior alrededor del centro donde se arrodilla Kimimaro
		appendStrip(verts, tris, 36, function(u, v)
			local ang = u * math.pi * 2
			local r = 4.2 + 0.8 * v
			return aroundXZ(ang) * r
		end)

		local spokes = 10
		for i = 1, spokes do
			local baseAng = ((i - 1) / spokes) * math.pi * 2 + (math.sin(i * 3.7) * 0.14)
			local mainPts: { Vector3 } = {}
			local mainW: { number } = {}
			local segCount = 6
			for s = 0, segCount do
				local f = s / segCount
				local r = 1.6 + f * (21.5 + (i % 3) * 1.6)
				local jitter = if s == 0 then 0 else math.sin(i * 5.3 + s * 2.9) * 0.12
				local a = baseAng + jitter
				table.insert(mainPts, Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
				table.insert(mainW, 0.58 * (1 - f) + 0.06 * f)
			end
			addRibbon(mainPts, mainW)

			-- Bifurcación lateral tipo rayo saliendo desde el tramo medio
			local forkStart = mainPts[4]
			local forkSide = if i % 2 == 0 then 1 else -1
			local forkAng = baseAng + forkSide * 0.42
			local forkPts = {
				forkStart,
				forkStart + Vector3.new(math.cos(forkAng) * 4.2, 0, math.sin(forkAng) * 4.2),
				forkStart + Vector3.new(math.cos(forkAng + forkSide * 0.18) * 8.4, 0, math.sin(forkAng + forkSide * 0.18) * 8.4),
			}
			addRibbon(forkPts, { 0.30, 0.16, 0.05 })
		end
	else -- FlatRing
		appendStrip(verts, tris, 48, function(u, v)
			local ang = u * math.pi * 2
			local r = 6.55 + 0.45 * v
			return aroundXZ(ang) * r
		end)
	end

	return makeDoubleSidedPart(verts, tris, "KimimaroShape_" .. name)
end

function Shapes.Clone(name: ShapeName): MeshPart
	local cached = meshCache[name]
	if not cached then
		cached = buildShape(name)
		meshCache[name] = cached
	end
	return cached:Clone()
end

return Shapes
