--!strict
-- Aura de Vanica con 16 fotogramas transparentes y transición continua.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local VanicaVFX = {}

function VanicaVFX.Attach(anchor: BasePart, base: Vector3, source: Instance): () -> ()
	local image: EditableImage? = nil
	local panel: BillboardGui? = nil
	local connection: RBXScriptConnection? = nil
	local function stop()
		if connection then connection:Disconnect(); connection = nil end
		if panel then panel:Destroy(); panel = nil end
		if image then image:Destroy(); image = nil end
	end
	local ok, err = pcall(function()
		local count = (source:FindFirstChild("AuraSheetCount") :: IntValue).Value
		local chunks: {string} = {}
		for i = 0, count-1 do
			table.insert(chunks, (source:FindFirstChild("AuraSheet_" .. i) :: StringValue).Value)
		end
		local raw = EncodingService:DecompressBuffer(
			EncodingService:Base64Decode(buffer.fromstring(table.concat(chunks))),
			Enum.CompressionAlgorithm.Zstd
		)
		assert(buffer.len(raw) == 1024*1024*4)
		local sheet = assert(AssetService:CreateEditableImage({Size = Vector2.new(1024,1024)}))
		image = sheet
		sheet:WritePixelsBuffer(Vector2.zero, Vector2.new(1024,1024), raw)
		local gui = Instance.new("BillboardGui")
		panel = gui
		gui.Name = "VanicaFlow"
		gui.Adornee = anchor
		gui.AlwaysOnTop = false
		gui.LightInfluence = 0
		gui.Brightness = 1
		gui.MaxDistance = 95
		gui.Size = UDim2.fromScale(7.82, 9.87)
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		local layers: {ImageLabel} = {}
		for i = 1, 2 do
			local label = Instance.new("ImageLabel")
			label.BackgroundTransparency = 1
			label.BorderSizePixel = 0
			label.Size = UDim2.fromScale(1,1)
			label.ImageContent = Content.fromObject(sheet)
			label.ImageRectSize = Vector2.new(256,256)
			label.Parent = gui
			layers[i] = label
		end
		local t = 0
		connection = RunService.PreRender:Connect(function(dt)
			t += dt
			local camera = workspace.CurrentCamera
			if not camera then return end
			local direction = camera.CFrame.Position - (base + Vector3.new(0,4.3,0))
			local horizontal = Vector3.new(direction.X,0,direction.Z)
			if horizontal.Magnitude < .01 then horizontal = Vector3.zAxis end
			horizontal = horizontal.Unit
			-- El plano queda detrás de la estatua desde cualquier ángulo.
			gui.StudsOffsetWorldSpace = base + Vector3.new(0,4.31,0) - horizontal*1.55 - anchor.Position
			local side = math.abs(horizontal.X)
			gui.Size = UDim2.fromScale(7.82 - 2.0*side, 9.87)
			local frame = (t*8)%16
			local first = math.floor(frame)
			local nextFrame = (first+1)%16
			local function rect(i: number): Vector2
				return Vector2.new((i%4)*256, math.floor(i/4)*256)
			end
			layers[1].ImageRectOffset = rect(first)
			layers[2].ImageRectOffset = rect(nextFrame)
			layers[1].ImageTransparency = frame-first
			layers[2].ImageTransparency = 1 - (frame-first)
		end)
	end)
	if not ok then stop(); warn("[Vanica] No se pudo crear el aura", err) end
	return stop
end

return VanicaVFX

