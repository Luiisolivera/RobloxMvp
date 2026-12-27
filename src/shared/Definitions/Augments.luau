--!strict
-- Catálogo de Aumentos (estilo Dota 2): mejoras exclusivas de cada héroe que modifican sus habilidades.
-- Se compran con Oro en la Tienda Entre Salas, solo aparecen para el héroe dueño y duran la run actual.
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local Types = require(script.Parent.Parent:WaitForChild("Types"))

local Augments: { [string]: Types.AugmentDef } = {
	-- Recipiente Maldito. Todos son opcionales y se compran una vez por partida.
	Vessel_Distortion = {
		Id = "Vessel_Distortion", CharacterId = "JJK_Vessel", Name = "Distorsión espacial",
		Description = "Aumenta un punto porcentual la probabilidad de Destello Negro.",
		ShopCostGold = 145,
	},
	Vessel_Endurance = {
		Id = "Vessel_Endurance", CharacterId = "JJK_Vessel", Name = "Cuerpo sobrehumano",
		Description = "Aumenta un 15 % tu vida máxima en ambas formas.",
		ShopCostGold = 150,
	},
	Vessel_Resonance = {
		Id = "Vessel_Resonance", CharacterId = "JJK_Vessel", Name = "Resonancia divergente",
		Description = "El segundo impacto de Puño divergente inflige un 25 % más de daño.",
		ShopCostGold = 160,
	},
	Vessel_Pact = {
		Id = "Vessel_Pact", CharacterId = "JJK_Vessel", Name = "Pacto vinculante",
		Description = "Reduce un 20 % el enfriamiento de Posesión en los próximos usos.",
		ShopCostGold = 180,
	},
	Vessel_Sanctuary = {
		Id = "Vessel_Sanctuary", CharacterId = "JJK_Vessel", Name = "Santuario profano",
		Description = "Prolonga Relicario 2 s sin sobrepasar el final de Posesión.",
		ShopCostGold = 200,
	},

	--------------------------------------------------------------------
	-- Hechicero del Infinito (JJK_Limitless)
	--------------------------------------------------------------------
	Limitless_SixEyesClarity = {
		Id = "Limitless_SixEyesClarity",
		CharacterId = "JJK_Limitless",
		Name = "Seis Ojos: Claridad",
		Description = "Tu percepción se agudiza: +25% de regeneración de maná.",
		ShopCostGold = 145,
		ManaRegenBonus = 0.25,
	},

	Limitless_SixEyesEfficiency = {
		Id = "Limitless_SixEyesEfficiency",
		CharacterId = "JJK_Limitless",
		Name = "Seis Ojos: Eficiencia",
		Description = "Si Azul, Rojo o Púrpura golpean a 3 o más enemigos, recuperas el 15% del maná gastado.",
		ShopCostGold = 180,
	},

	Limitless_Convergence = {
		Id = "Limitless_Convergence",
		CharacterId = "JJK_Limitless",
		Name = "Convergencia Azul-Rojo",
		Description = "Si Rojo explota dentro de un Azul activo, inflige +25% de daño y su radio aumenta un 20%.",
		ShopCostGold = 195,
	},

	--------------------------------------------------------------------
	-- Shinobi del Zorro (NAR_FoxNinja)
	--------------------------------------------------------------------
	FoxNinja_MultiClone = {
		Id = "FoxNinja_MultiClone",
		CharacterId = "NAR_FoxNinja",
		Name = "Multiclones de Sombra",
		Description = "Invocas +1 Clon de Sombra adicional en cualquier rango y todos tus clones duran +3 s.",
		ShopCostGold = 155,
	},

	FoxNinja_OdamaRasengan = {
		Id = "FoxNinja_OdamaRasengan",
		CharacterId = "NAR_FoxNinja",
		Name = "Gran Bola Rasengan",
		Description = "La explosión final del Rasengan inflige +25% de daño y aumenta su radio un 35%.",
		ShopCostGold = 185,
	},

	FoxNinja_KuramaLink = {
		Id = "FoxNinja_KuramaLink",
		CharacterId = "NAR_FoxNinja",
		Name = "Vínculo de Nueve Colas",
		Description = "Modo Kurama dura +4 s adicionales y duplica la regeneración de vida de Vitalidad del Zorro mientras está activo.",
		ShopCostGold = 195,
	},

	--------------------------------------------------------------------
	-- Anulador de Magia (BC_AntiMagic)
	--------------------------------------------------------------------
	AntiMagic_BlackHurricane = {
		Id = "AntiMagic_BlackHurricane",
		CharacterId = "BC_AntiMagic",
		Name = "Huracán Oscuro",
		Description = "Tornado de Antimagia dura +1.2 s adicionales y su radio aumenta un 25%.",
		ShopCostGold = 155,
	},

	AntiMagic_RelentlessHorn = {
		Id = "AntiMagic_RelentlessHorn",
		CharacterId = "BC_AntiMagic",
		Name = "Embestida Imparable",
		Description = "Cuerno de Toro inflige +25% de daño y aumenta en +0.8 s la incapacitación a enemigos comunes y de élite.",
		ShopCostGold = 180,
	},

	AntiMagic_TrueUnion = {
		Id = "AntiMagic_TrueUnion",
		CharacterId = "BC_AntiMagic",
		Name = "Unión Perfecta",
		Description = "Unión dura +4 s adicionales y otorga +20% de daño físico extra mientras está activa.",
		ShopCostGold = 200,
	},

	--------------------------------------------------------------------
	-- Elegido del Viento (BC_WindSpirit)
	--------------------------------------------------------------------
	WindSpirit_ManaTempest = {
		Id = "WindSpirit_ManaTempest",
		CharacterId = "BC_WindSpirit",
		Name = "Brisa de Cuatro Hojas",
		Description = "+30% de regeneración de maná adicional y la ráfaga de Bendición de Sylph inflige +25% de daño.",
		ShopCostGold = 150,
		ManaRegenBonus = 0.30,
	},

	WindSpirit_TwinCrescent = {
		Id = "WindSpirit_TwinCrescent",
		CharacterId = "BC_WindSpirit",
		Name = "Doble Kamaitachi",
		Description = "Media luna Kamaitachi aumenta su ancho un 25% e inflige +25% de daño.",
		ShopCostGold = 175,
	},

	WindSpirit_BoreasArrow = {
		Id = "WindSpirit_BoreasArrow",
		CharacterId = "BC_WindSpirit",
		Name = "Alabarda de Bóreas",
		Description = "Inmersión Espiritual dura +3 s adicionales y la gran flecha final inflige +30% de daño con mayor radio.",
		ShopCostGold = 200,
	},
}

-- Devuelve la lista de aumentos disponibles para un personaje, ordenada por precio
local function getForCharacter(characterId: string): { Types.AugmentDef }
	local list: { Types.AugmentDef } = {}
	for _, def in pairs(Augments) do
		if def.CharacterId == characterId then
			table.insert(list, def)
		end
	end
	table.sort(list, function(a: Types.AugmentDef, b: Types.AugmentDef)
		return a.ShopCostGold < b.ShopCostGold
	end)
	return list
end

return {
	ById = Augments,
	GetForCharacter = getForCharacter,
}
