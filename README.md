# SalvandoDimensiones

Roguelike cooperativo de acción isométrico 2.5D en Roblox (hasta **4 jugadores**), inspirado en **Hades** y **Soul Knight**, donde héroes de distintos universos del anime (*Jujutsu Kaisen*, *Dragon Ball*, *Black Clover*) atraviesan grietas dimensionales de 10 rondas para detener colapsos multiversales.

## Documentación Principal
- **[GEMINI.md](./GEMINI.md)** — **Contexto Maestro para Antigravity** (se carga automáticamente en cada sesión de IA).
- **[docs/GDD.md](./docs/GDD.md)** — Diseño de juego: 10 rondas, 3 universos, 10 personajes iniciales, ítems anime, economía y Gacha.
- **[docs/TEAM_WORKFLOW.md](./docs/TEAM_WORKFLOW.md)** — **División de roles para las 4 personas**, flujo con GitHub, Rojo, Team Create y MCP de Roblox Studio.
- **[docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md)** — Arquitectura Cliente/Servidor/Shared, red y protección de assets 3D (`ReplicatedStorage.Assets`).
- **[docs/OPTIMIZACION_MAPAS.md](./docs/OPTIMIZACION_MAPAS.md)** — Guía y checklist de optimización, streaming, trampas y calidad visual para mapas de minijefes y jefes.

## Estructura Rápida
- `src/shared/` — Tipos estrictos (`Types.luau`), registro de assets (`AssetRegistry.luau`), `Config.luau` y catálogos (`Definitions/`).
- `src/server/` — `GameServer.server.luau`, `MapBuilder.luau`, `EnemyService.luau` y servicios modulares (`Services/`).
- `src/client/` — `ClientController.client.luau` y controladores modulares (`Controllers/`).
- `default.project.json` — Configuración de Rojo con `$ignoreUnknownInstances: true` para proteger todos los modelos 3D del Place en la nube (`placeId: 71010396569731`).
