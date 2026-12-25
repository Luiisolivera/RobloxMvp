# Guía de Optimización y Calidad de Mapas (Minijefes y Jefes)

Referencia obligatoria al **crear un nuevo mapa** o **optimizar uno existente** en `SalvandoDimensiones` (cámara isométrica 2.5D, PC + móvil, escenarios generados por código).

---

## 1. Carga, Streaming y Transición entre Mapas
- **Nunca depender solo de `Terrain` debajo del spawn:** en el juego publicado (`StreamingEnabled` activo), el `Terrain` remoto tarda más en replicarse que el teletransporte del personaje y el jugador cae al vacío (como pasó en `Kimimaro`).
  - Añade siempre una `Part` de respaldo sólida (`SafetyFloor`, `Anchored = true`, `CanCollide = true`, `Transparency = 1`, `CanQuery = false`, `CanTouch = false`, `CastShadow = false`) alineada a `GROUND_Y` / `DECK_Y`.
- **Usar pantalla de carga + teletransporte seguro (`safeTeleportPlayers`):**
  - Mantener la pantalla de carga activa (`keepOverlayIfNil = true`) mientras se construye el mapa, se llama a `RequestStreamAroundAsync`, se valida suelo con `Raycast`, corre `startRound(1)` (incluyendo `ApplyZoneLighting`) y termina `ContentProvider.RequestQueueSize`.
  - Anclar temporalmente `HumanoidRootPart` con `AssemblyLinearVelocity = Vector3.zero` y `AssemblyAngularVelocity = Vector3.zero` antes de soltar al jugador.
- **Proteger el ciclo de vida de los escenarios:**
  - En `GameServer`, al avanzar de mapa, destruir el `stageModel` anterior (y limpiar su `Terrain` por chunks en segundo plano) para no mantener varios mapas completos cargados simultáneamente.
  - En mapas con múltiples salas, preferir el patrón de `Zabuza` (`LoadChamber` intercambiando solo la sala activa sobre el mismo entorno base) en lugar de construir todas las cámaras y pasillos de golpe.
- **Proteger cambios de cámara con `pcall`:** envolver `LoadChamber` / `Build` en `pcall` y liberar siempre los locks de transición (`DoorTransitionLock`) si ocurre algún error para evitar softlocks permanentes.

## 2. Geometría, `Part`s y Sombras
- **Desactivar propiedades innecesarias en todo prop decorativo:**
  - `CastShadow = false` (ahorro inmediato en GPU/móvil).
  - `CanQuery = false` (evita que raycasts de combate y cámara evalúen props decorativos).
  - `CanTouch = false` (solo en `true` para triggers reales).
- **Consolidar piezas repetidas:** usar **1 pieza continua** en lugar de muchos segmentos (ej. `TopRailFull` en barandillas sanas y modo `simplified = true` en puentes/zonas exteriores).
- **Cero caras coplanares (evitar z-fighting / parpadeo):**
  - Dejar holgura real `>= 0.12` studs entre superficies paralelas que se vean desde arriba.
  - No colocar placas/tiras finas (`0.05–0.08` studs) encima o a `0.005` studs de otra pieza (ej. evitar clavos planos `NailHead` o bordes neón superpuestos sobre tablas).
  - En marcos alrededor de huecos (`BridgeDeckWithHoles`), envolver el borde sin empatar caras verticales, superiores ni inferiores con `DeckSlabCell` ni entre las esquinas de los marcos.
  - Preferir materiales limpios como `Wood`, `Slate` o `Concrete` frente a texturas con juntas muy finas repetidas (`WoodPlanks`) en superficies delgadas que generan moiré en vista isométrica.
- **Simplificar todo lo que está fuera del encuadre principal** (puentes conectores, fondos lejanos, bases sumergidas).
- **Validar `Enum.Material` y assets antes de cerrar:** evitar typos en enums (ej. `Enum.Material.WoodDark` no existe; usar `Enum.Material.Wood`) y no hardcodear `SoundId` sin verificar.

## 3. Luces, Partículas y Efectos Temporales
- **Presupuesto de `PointLight`:** máximo **`6–10` luces dinámicas activas** por sala, con `Range` ajustado (`18–26`). Para acentos visuales secundarios usar `Material = Neon` sin luz.
- **Presupuesto de `ParticleEmitter`:** priorizar `Rate = 0` + `:Emit(n)` para impactos, explosiones y polvo en lugar de emisores continuos con `Rate` alto.
- **Limpieza obligatoria de efectos temporales:** toda instancia creada para un `Tween` de fade-out (brasas, marcas, escombros, anillos, anclas de audio) debe destruirse en `Completed:Once(...)` o con `Debris:AddItem`. Nunca dejar partes en `Transparency = 1` acumulándose en `workspace`.
- **Reutilizar (pooling) en ataques frecuentes:** si un jefe o trampa lanza muchos proyectiles/cargas cada pocos segundos, considerar reutilizar modelos en lugar de instanciar y destruir decenas de `Part`s continuamente.
- **Mover lo puramente visual al cliente** siempre que sea posible (tweens de telegraphs, partículas, temblores), dejando en el servidor el daño, validaciones y tiempos.

## 4. Trampas, Enemigos y Jugabilidad Segura
- **Un solo loop por cámara/escenario** (cancelable mediante tokens al descargar la sala o limpiar el mapa), evitando múltiples `while` independientes por trampa.
- **No depender solo de `Terrain` / evitar `Ray` ciego en elevaciones:** si el mapa tiene plataformas elevadas (como `BossDais`), lanzar un `Raycast` hacia abajo filtrado a `Structures` para posicionar círculos telegrafiados y efectos justo encima de la superficie real.
- **Separación de impactos múltiples:** cuando una mecánica lance varias cargas/proyectiles simultáneos, reservar posiciones (`avoidPositions`) con separación mínima mayor al diámetro del aviso para que no se encimen.
- **Proteger la aparición del jugador:** garantizar una distancia mínima segura (`>= 30` studs) entre los puntos de spawn de enemigos y el punto de entrada de cada cámara o jugadores activos.
- **Evitar softlocks con trampas de caída:** si un enemigo puede caer fuera del mapa, asegurar que muera con daño letal para que la baja cuente hacia el progreso de la cámara; y si un hueco está abierto, desviar la IA alrededor (`PathfindingModifier` con `PassThrough = false` + steer suave).
- **Spawnear enemigos de la cámara al entrar** (bajo la pantalla de carga) cuando el diseño pida encuentro inmediato en vez de oleadas por tiempo.

## 5. Presupuesto y Checklist Rápido por Mapa Nuevo
Antes de dar por terminado un mapa nuevo (o una optimización), revisar:

- [ ] **Piso sólido `Part`** debajo de todos los spawns (`SafetyFloor` si usa `Terrain`).
- [ ] **Piezas por sala activa:** ideal `< 300–400` partes (`< 800` total visible).
- [ ] **Luces dinámicas (`PointLight`):** ideal `<= 10` activas simultáneamente.
- [ ] **Emisores continuos (`ParticleEmitter`):** ideal `<= 6` activos simultáneamente.
- [ ] **Props decorativos:** `CastShadow = false`, `CanQuery = false`, `CanTouch = false`.
- [ ] **Sin z-fighting:** holguras `>= 0.12` studs, sin marcos ni decals superpuestos.
- [ ] **Sin fugas de memoria:** todo efecto temporal y loop se destruye/cancela al cambiar de sala o mapa.
- [ ] **Sin errores de assets/enums:** Output limpio en Studio (sin `WoodDark`, `SoundId` rotos, etc.).
- [ ] **Transición segura:** probado con pantalla de carga + `RequestStreamAroundAsync` y spawn despejado (`>= 30` studs de enemigos).
- [ ] **Build offline actualizado:** ejecutar `uv run python build_rbxlx.py` (o `python build_rbxlx.py`) si se modificó `src/`.
