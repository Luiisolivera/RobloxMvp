--!strict
-- Catálogo declarativo de Mascotas (Pets) cosméticas desbloqueables con Fragmentos Dimensionales.
-- Propietario: Rol 1 / Rol 4.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Pets = {}

local orderedList: { Types.PetDef } = {
	{
		Id = "Pet_ManaWisp",
		Name = "Espíritu de Maná",
		Rarity = "Rare",
		FragmentCost = 120,
		Description = "Un pequeño orbe rúnico de maná puro que flota junto a ti.",
		PrimaryColor = Color3.fromRGB(90, 195, 255),
		AccentColor = Color3.fromRGB(205, 240, 255),
	},
	{
		Id = "Pet_FoxSpark",
		Name = "Chispa de Nueve Colas",
		Rarity = "Epic",
		FragmentCost = 220,
		Description = "Llama dorada imbuida de chakra ancestral del zorro.",
		PrimaryColor = Color3.fromRGB(255, 145, 38),
		AccentColor = Color3.fromRGB(255, 224, 110),
	},
	{
		Id = "Pet_CursedEye",
		Name = "Orbe Maldito",
		Rarity = "Epic",
		FragmentCost = 240,
		Description = "Manifestación compacta de energía maldita violeta.",
		PrimaryColor = Color3.fromRGB(162, 68, 255),
		AccentColor = Color3.fromRGB(228, 178, 255),
	},
	{
		Id = "Pet_AntiMagicGrimoire",
		Name = "Mini Grimorio de Cinco Hojas",
		Rarity = "Legendary",
		FragmentCost = 360,
		Description = "Reliquia flotante de trébol de cinco hojas rodeada de antimagia.",
		PrimaryColor = Color3.fromRGB(28, 22, 34),
		AccentColor = Color3.fromRGB(235, 45, 78),
	},
}

Pets.Ordered = orderedList
Pets.ById = {} :: { [string]: Types.PetDef }

for _, def in ipairs(orderedList) do
	Pets.ById[def.Id] = def
end

function Pets.GetById(petId: string?): Types.PetDef?
	if not petId or petId == "" then
		return nil
	end
	return Pets.ById[petId]
end

return Pets
