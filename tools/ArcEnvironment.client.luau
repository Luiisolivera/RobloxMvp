--!strict
-- Solo en los proyectos de vista previa. Cada uno monta un único escenario del arco.
local ambient = require(script.Parent:WaitForChild("MapAmbientController"))
local atmosphere = require(script.Parent:WaitForChild("ZabuzaAtmosphereController"))
ambient.Start()
atmosphere.Start()

local function watch(stage: Instance)
	if not stage:IsA("Model") then return end
	local id = string.match(stage.Name, "^(%a+)Stage$")
	if not id then return end
	local function update()
		atmosphere.ApplyServerState({
			UniverseId = "Naruto",
			ArcStageId = id,
			InRun = true,
			Phase = "Preview",
			Round = stage:GetAttribute("ActiveRound"),
			TotalRounds = stage:GetAttribute("BossRound"),
		})
	end
	stage:GetAttributeChangedSignal("ActiveRound"):Connect(update)
	update()
end
workspace.ChildAdded:Connect(watch)
for _,stage in workspace:GetChildren() do watch(stage) end
