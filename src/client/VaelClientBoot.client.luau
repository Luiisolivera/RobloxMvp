--!strict
-- LocalScript de arranque en StarterPlayerScripts.Client para inicializar
-- los VFX, corona gravitacional, aura, cámara y HUD de Vael, el Soberano del Abismo.

local Controllers = script.Parent:WaitForChild("Controllers")
local VaelClient = require(Controllers:WaitForChild("VaelClient"))

VaelClient.Init()
