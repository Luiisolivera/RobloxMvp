--!strict
export type Pattern = "Sweep" | "Volley" | "Threads" | "Vortex" | "Pillars" | "Cage" | "Bombardment" | "Burst" | "Fangs" | "Wings"
export type Profile = {
	Name: string,
	Pattern: Pattern,
	Primary: Color3,
	Accent: Color3,
	Count: number,
	Size: number,
	Fire: boolean,
}

local function profile(name: string, pattern: Pattern, primary: number, accent: number, count: number, size: number, fire: boolean?): Profile
	return {
		Name = name,
		Pattern = pattern,
		Primary = Color3.fromHex(string.format("%06X", primary)),
		Accent = Color3.fromHex(string.format("%06X", accent)),
		Count = count,
		Size = size,
		Fire = fire == true,
	}
end

local profiles: { [string]: Profile } = {
	Choso = profile("Sangre perforante / Supernova", "Burst", 0xBB092C, 0xFF6C68, 6, 1),
	HornedFighter = profile("Zarpazo de astas / Golpe sísmico", "Sweep", 0xBD7734, 0xFFE8B7, 3, 1.15),
	Jogo = profile("Erupción volcánica", "Burst", 0xE74712, 0xFFC365, 1, 1.3, true),
	DemonioBlanco = profile("Zarpazo espectral", "Sweep", 0xAE92FF, 0xEDE5FF, 3, 1.15),
	Madara = profile("Frente de llamas", "Volley", 0xE84012, 0xFFB454, 5, 1.2, true),
	Fana = profile("Llamarada de salamandra", "Vortex", 0xF06520, 0xFFE477, 3, 1.15, true),
	Vanica = profile("Agujas carmesí", "Volley", 0xB60946, 0xFF7C9F, 7, 0.75),
	Licht = profile("Ráfaga de espadas de luz", "Volley", 0xFFD764, 0xFFFBDB, 5, 0.9),
	Zenon = profile("Prisión de hueso", "Cage", 0xB7A9C9, 0xFFF0DF, 6, 1.05),
	Obito = profile("Kamui / Katon", "Vortex", 0x6135A0, 0xD6B0FF, 3, 1.25),
	Zabuza = profile("Tajo entre la niebla", "Sweep", 0x81CEE9, 0xDDFAFF, 1, 1.35),
	Kimimaro = profile("Danza de hueso", "Pillars", 0xDDD1B8, 0xFFFAE9, 4, 0.85),
	Kakuzu = profile("Hilos de captura", "Threads", 0x302438, 0xD5A8ED, 5, 0.9),
	Hidan = profile("Tajo de tres hojas", "Sweep", 0xC71946, 0xFF91A1, 3, 1.1),
	Eso = profile("Rey de las alas", "Wings", 0xB30D46, 0xFF899F, 4, 1.0),
	Kechizu = profile("Mordida corrosiva / Zarpazo", "Sweep", 0x9C163C, 0x77F3DF, 3, 1.0),
	Kabuto = profile("Mordida de la serpiente blanca", "Fangs", 0x9854CC, 0xFFF3E5, 2, 1.15),
	Deidara = profile("Estallido de arcilla", "Bombardment", 0xE89D40, 0xFFF1C5, 3, 1.2),
}

return profiles
