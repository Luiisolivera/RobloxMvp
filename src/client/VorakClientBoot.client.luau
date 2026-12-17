--!strict
-- LocalScript de arranque en StarterPlayerScripts.Client para inicializar
-- los efectos visuales, corona, advertencias, sonidos, cámara y HUD de Vorak.

local Controllers = script.Parent:WaitForChild("Controllers")
local VorakClient = require(Controllers:WaitForChild("VorakClient"))

VorakClient.Init()
