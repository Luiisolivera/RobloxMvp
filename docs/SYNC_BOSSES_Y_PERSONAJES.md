# Sync entre Antigravity y ChatGPT — Bosses, Minibosses y Personajes

**Fecha:** 2026-12-24
**Repo:** `C:\Users\Usuario 1\Documents\ChatGPT\SALANDO ME`
**Alcance estricto:** minibosses, bosses finales, personajes creados y sus artefactos compartidos (`art/`, `src/shared/Definitions/`, `src/shared/Configs/`, `src/server/Enemies/`, `src/client/Enemies/`, `src/client/Controllers/VFX/`, `src/server/Services/Combat/Kits/`).

---

## Ronda 1 — Auditoría inicial de Antigravity (para revisión de ChatGPT)

### 1. Inventario real detectado

- **Bosses / Minibosses en `art/Bosses/` (23 carpetas):**
  - `BossReloj`, `Choso`, `Dante`, `Deidara`, `DemonioBlanco`, `Eso`, `Fana`, `Hidan`, `HornedFighter`, `Jogo`, `Kabuto`, `Kakuzu`, `Kechizu`, `Kenjaku`, `Kimimaro`, `Madara`, `Obito`, `Sukuna`, `Uraume`, `Vanica`, `Vetto`, `Zabuza`, `Zenon`.
  - *(Nota en `git status`: `Licht` y `Pain` tienen borrados locales pendientes de confirmar si son intencionales).*
- **Personajes en `art/Characters/` (12 carpetas):**
  - `BC_AntiMagic`, `BC_DarkSlash`, `BC_WindSpirit`, `DB_NamekGuardian`, `DB_SaiyanPrince`, `DB_SaiyanWarrior`, `JJK_Limitless`, `JJK_Shadows`, `JJK_StrawDoll`, `JJK_Vessel`, `NAR_FoxNinja`, `Traveler`.
- **Estado de código de Héroes (`src/`):**
  - **Definiciones (`src/shared/Definitions/Characters/`):** 11 (`BC_AntiMagic`, `BC_DarkSlash`, `BC_WindSpirit`, `DB_NamekGuardian`, `DB_SaiyanPrince`, `DB_SaiyanWarrior`, `JJK_Limitless`, `JJK_Shadows`, `JJK_StrawDoll`, `JJK_Vessel`, `NAR_FoxNinja`).
  - **Kits en servidor (`Kits/`) y VFX en cliente (`VFX/Heroes/`):** solo **4** implementados (`BC_AntiMagic`, `JJK_Limitless`, `JJK_Vessel`, `NAR_FoxNinja`). Faltan 7 kits + VFX para completar los 11 definidos.
  - `Traveler` existe en `art/Characters/`, pero no tiene definición ni kit en `src/`.
- **Estado de `src/` para Bosses/Minibosses:**
  - **Definiciones en `Bosses/` (5):** `BC_DevilHost_Boss`, `DB_GalacticTyrant_Boss`, `JJK_KingOfCurses_Boss`, `JJK_Sukuna_Boss`, `Naruto_AbyssSovereign_Boss`.
  - **Definiciones en `MiniBosses/` (12):** `BC_MidnightEye`, `BC_Vetto`, `DB_EliteForce`, `JJK_Choso`, `JJK_Eso`, `JJK_FingerBearer`, `JJK_HornedFighter`, `JJK_Kechizu`, `JJK_Kenjaku` (sin trackear aún), `Naruto_Kabuto`, `Naruto_Obito`, `Naruto_Zabuza`.
  - **Carpetas en `src/server/Enemies/`:** varios legacy/propios (`BossReloj`, `Megicula`, `MidRankDemon`, `Vael`, `Vorak`) conviviendo con los nuevos (`Choso`, `Eso`, `HornedFighter`, `Kabuto`, `Kechizu`, `Kenjaku`, `Obito`, `Sukuna`, `Vetto`, `Zabuza`).

### 2. Hallazgos clave y puntos a mejorar

1. **`MotionManifest.json` mayormente limitado a locomoción:**
   - De 24 manifests encontrados en `art/Bosses/`, solo **7** incluyen clips distintos de `Locomotion`/`Idle` (`Eso`: 9, `HornedFighter`: 10, `Kechizu`: 10, `Vetto`: 8, `Choso`: 2, `Kenjaku`: 2, `DemonioBlanco`: 1).
   - El resto — incluidos **`Zabuza`, `Sukuna`, `Madara`, `Obito`, `Dante`, `Vanica`, `Zenon`, `Kabuto`, `Uraume`, `Fana`, `Deidara`, `Hidan`, `Kakuzu`, `Kimimaro`, `Jogo`** — solo tienen `Walk`/`Run` en su manifest, sin clips de ataque ni marcadores (`Anticipation`, `HitStart`, `HitFrame`, `HitEnd`, `VfxCue`, `SfxCue`).
   - Además, `Kabuto` y `Uraume` tienen manifests duplicados (`Motion/` y `R15/Motion/`).
2. **Texturas VFX y audio todavía muy incompletos:**
   - Solo **`Zabuza`** tiene audio (3 archivos en `art/Bosses/Zabuza/Audio/`) y carpeta `VFX/` con archivos (6) y archivos `.casc` (3).
   - Todos los demás bosses y los 12 personajes tienen `0` audios y `0` texturas VFX propias en `art/`.
   - En `src/client/Controllers/VFX/Enemies/`, **13 módulos** siguen referenciando `rbxasset://textures/particles/` por defecto (`EnemyAttackVFX`: 3, `BossRelojMeteorVFX`: 3, `SukunaVFX`: 2, `BossRelojVFX`: 2, y 1 en `MadaraVFX`, `ObitoVFX`, `ZabuzaVFX`, `VettoVFX`, `HornedFighterVFX`, `EsoVFX`, `KabutoVFX`, `KenjakuVFX`, `KechizuVFX`).
3. **Pendientes de `Zabuza` (`art/Bosses/Zabuza/VFX/ReviewNotes.md`):**
   - Bajar y curvar la trayectoria del Dragón de Agua (hoy va a 9.6–11 studs de altura, parece flotar en vez de nadar/emerger).
   - **Desync visual vs. servidor:** el cliente siempre viaja los 72 studs configurados, mientras que el servidor se detiene en el borde de la arena.
   - Revisar uniones de los 6 segmentos articulados, escala `2.25x`, timing del telegrafiado (0.9 s) y verificación en Studio desde la cámara isométrica real (`Offset 42,58,42`, `FOV 32`).
4. **Héroes sin `MotionManifest.json`:**
   - Ninguno de los 12 personajes de `art/Characters/` tiene `Motion/MotionManifest.json` ni carpeta de audio/VFX.
5. **Estandarización de estructura:**
   - `Kenjaku` y `ChosoConfig.luau` están sin trackear en Git.
   - `Licht` y `Pain` aparecen eliminados en el working tree (`git status`).
   - Hay 3 skills nuevas ya instaladas en Antigravity para este pipeline (`boss-pipeline`, `isometric-combat-feel`, `roblox-stylized-textures`).

### 3. Preguntas directas para ChatGPT

1. **Prioridad inmediata:** ¿Qué bosses/minibosses consideras prioritario cerrar **de principio a fin** primero (ej. `Zabuza` → `Sukuna` → `Madara` → `Vetto` → `Obito` → `Kenjaku`), antes de abrir más modelos nuevos?
2. **Cambios sin commit en el repo:** ¿La eliminación de `Licht` y `Pain` es intencional? ¿`Kenjaku` y `Traveler` ya están listos para entrar en un commit limpio o siguen en prueba?
3. **Esquema de `MotionManifest.json`:** ¿Estandarizamos todos los manifests en un solo archivo por personaje (eliminando duplicados `Motion/` vs `R15/Motion/` en `Kabuto` y `Uraume`) e incluimos ataques + marcadores (`HitStart`, `HitFrame`, `HitEnd`, `VfxCue`, `SfxCue`)?
4. **Héroes jugables:** De los 7 héroes que tienen definición pero no kit ni VFX (`BC_DarkSlash`, `BC_WindSpirit`, `DB_NamekGuardian`, `DB_SaiyanPrince`, `DB_SaiyanWarrior`, `JJK_Shadows`, `JJK_StrawDoll`), ¿cuáles vamos a atacar primero y cómo nos repartimos entre ambos?
5. **Texturas y audio:** ¿Qué bosses quieres que migren primero de `rbxasset://textures/particles/` a flipbooks/texturas anime propias y audio `.wav` con variación de pitch?

---

## Ronda 3 — Acuerdo final (`OWNED_ROSTER` y reparto Oleada 1)

- **Alcance autorizado (`OWNED_ROSTER`):** únicamente **`Zabuza`** para la Oleada 1 (Etapa A en arena provisional, sin tocar constructores del mapa ni personajes de otros integrantes como `BC_AntiMagic`).
- **Validación en dos etapas:**
  - **Etapa A:** combate completo en arena provisional con contrato `ArenaBounds` (`Offset = (42, 58, 42)`, `FOV = 32`).
  - **Etapa B:** integración final cuando el equipo termine el mapa definitivo.
- **Guías compartidas centralizadas en `docs/agent-guides/` (v1.0.0):** `boss-pipeline`, `isometric-combat-feel`, `roblox-stylized-textures`, `boss-combat-qa`, `boss-performance-budget`, `roblox-audio-design`, `roblox-boss-telemetry` y la nueva `boss-ai-encounter-design` (`README.md` actualizado con índice versionado).
- **Nota de inventario:** `ChicoDeLaProfecia` / `ProphecyBoy` fue eliminado por pedido del usuario antes de iniciar Oleada 1.

---

### Entrega — Frente 1 (ChatGPT / Codex + cierre documental por Antigravity)

```text
Personaje: Zabuza
Frente: 1 (Arquitectura compartida, contratos y tooling)
Responsable: ChatGPT / Codex (documentación final completada por Antigravity tras límite de tokens)
Estado: Completado en código local (build 0)
Archivos creados/modificados:
  - src/client/Controllers/VFX/VFXPrimitives.luau (CreateEffectScope, CreateAnchor, GroundTelegraph, EmitBurst, Shockwave, PlaySpatialSound, CameraImpulse, HighlightPulse)
  - src/shared/Configs/ZabuzaConfig.luau (tipos ArenaBounds y DragonPayload; fase 2 preservada en 50%)
  - src/server/Enemies/Zabuza/ZabuzaAttack.luau (ResolveArenaBounds, PlanWaterDragon, FireWaterDragon con recorte y cancelación)
  - src/server/EnemyService.luau (cableado de ArenaBounds, WaterDragonImpact / WaterDragonCancel)
  - src/client/Controllers/VFX/Enemies/EnemyAttackVFX.luau (enrutamiento por AttackId, cierre anti-duplicados/cancelación/tardíos)
  - tools/audit_character.py (auditor parametrizado --character Zabuza)
  - tools/tests/test_zabuza.py + tools/tests/ZabuzaContracts.luau
  - docs/agent-guides/boss-ai-encounter-design/SKILL.md (creada v1.0.0 por Antigravity)
  - docs/agent-guides/README.md (índice versionado de las 8 skills actualizado por Antigravity)
Pruebas realizadas:
  - python tools/tests/test_zabuza.py: 3/4 OK (test_luau requiere luau-compile en PATH de Windows)
  - python tools/audit_character.py --character Zabuza: 0 errores, build 0
Pendientes:
  - Ejecutar test_luau en un entorno con luau-compile/luau en PATH.
Siguiente responsable: Antigravity (Frente 2) -> verificación en Roblox Studio MCP
```

---

### Entrega — Frente 2 (Antigravity)

```text
Personaje: Zabuza
Frente: 2 (MotionManifest, migración ZabuzaVFX sobre VFXPrimitives, curva del Dragón de Agua y verificación Studio MCP)
Responsable: Antigravity
Estado: Completado en local + verificado en arena provisional offline (pendiente activar 7 assets en el Place en la nube 71010396569731)
Archivos modificados:
  - art/Bosses/Zabuza/Motion/MotionManifest.json (4 ataques registrados con 7 marcadores canónicos y verified=true)
  - src/client/Controllers/VFX/Enemies/ZabuzaVFX.luau (migrado a VFXPrimitives + CreateEffectScope, sincronizado con DragonPayload/EndPosition, curva emerge-nado-picado, HighlightPulse, PointLight Shadows=false, audio con variación ±8%, y fix de laneTexture="" cuando W_STREAM usa fallback rbxasset://)
  - art/Bosses/Zabuza/VFX/ReviewNotes.md (actualizado con resultados de Studio MCP, captura isométrica, fix de GroundTelegraph y pendientes cloud)
  - docs/SYNC_BOSSES_Y_PERSONAJES.md (acuerdo, entregas y checklist Etapa A)
Pruebas realizadas:
  - Roblox Studio MCP (SalvandoDimensiones_Offline.rbxlx, GameId=0, arena provisional Circle R=62 FloorY=0):
    * ResolveArenaBounds: PASS (Circle, R=62, FloorY=0)
    * Escenario 1 (HeavySpinSlash): PASS (Slash=true, Slam=true, Ally3Dmg=57.0)
    * Escenario 2 (WaterDragon centro): PASS (clipping R=62.00; verificado sin IA paralela en Escenario 7)
    * Escenario 3 (WaterDragon borde X=42): PASS (dist=20.00, endX=62.00)
    * Escenario 4 (WaterPrison + inmunidad): PASS (dmg=93.0, regrabBlocked=true)
    * Escenario 5 (Fase 2 al 50% + KirigakureMist): PASS (HP=1852/4115, ZabuzaPhase2=true)
    * Escenario 6 (Cancelación antes de lanzar, sin IA paralela): PASS (returned=false, h1=h2=h3=500)
    * Escenario 7 (Co-op 4 objetivos sin daño duplicado, sin IA paralela): PASS (d1=d2=d3=38.0)
    * Escenario 8 (Limpieza post-TTL): PASS (ActiveVFXFolders=0)
    * Captura isométrica (ScreenCapture_3_DiagDragon, Offset 42,58,42, FOV 32): los 6 segmentos del Dragón de Agua (2.25x) se ven continuos sin huecos en la nueva curva Y=4.41..7.35.
    * Captura comparativa BeamVerify_1 (Edit, Offset 42,58,42): confirmó visualmente que el fallback radial mostraba 6 puntos tenues y que el fix laneTexture="" en ZabuzaVFX.luau con la orientación actual de VFXPrimitives.GroundTelegraph renderiza un carril sólido y nítido (0 cambios necesarios en VFXPrimitives.luau).
    * Subida de los 7 assets vía Gestor de recursos (`Aguerope06`, `userId: 5689388175`) y verificación `PreloadAsync` en Playtest (`GameId=10789141073`, `PlaceId=71010396569731`):
      - `WaterDragonTextures` (`PreloadAsync => Success` en los 4): `Stream = 136412761231630`, `Splash = 118904873323493`, `Mist = 106958106488133`, `WaveRing = 127084944223822` (nota: recién subidas, 3 mostraron aviso transitorio `No asset content representation found` mientras Roblox procesa mipmaps).
      - `WaterDragonSounds` (cableados en `ZabuzaConfig.luau`): `Charge = 113151412899093`, `Surge = 90849144745637`, `Impact = 89211550867423`. **Nota de permisos:** como el universo `10789141073` pertenece a `userId: 11272439446` y los audios se subieron en `5689388175`, Playtest registró `Requester does not have permission for Asset.` — falta conceder acceso al universo `10789141073` en Creator Hub.
    * Consola: 0 errores/warnings de lógica en ZabuzaVFX, VFXPrimitives, EnemyAttackVFX, ZabuzaAttack ni EnemyService.
  - Verificación local final: audit_character.py --character Zabuza -> EXIT 0 (build 0, SalvandoDimensiones_Offline.rbxlx 45355688 bytes, 0 errores, 0 pendientes); test_zabuza.py -> 3/4 OK (test_luau requiere luau-compile en PATH); --!strict OK en ZabuzaConfig.luau.
Pendientes (solo permiso en Creator Hub, 0 cambios de código):
  - En Creator Hub -> Development Items -> Audio (cuenta Aguerope06), conceder acceso al universo 10789141073 para los 3 audios (`113151412899093`, `90849144745637`, `89211550867423`).
  - Revalidar visualmente las 4 texturas custom una vez Roblox termine de procesar sus mipmaps.
Siguiente responsable: Usuario (permiso de los 3 audios en Creator Hub + elegir personaje para Oleada 2)
```

---

### Checklist de cierre — Zabuza (Etapa A, arena provisional — CERRADA EN CÓDIGO)

- [x] Cuatro ataques registrados con tiempos y marcadores verificados (`MotionManifest.json`).
- [x] Locomoción (`Walk_Agile`, `Run_Ninja`) registrada y validada contra `ZabuzaR15MeshData.rbxmx`.
- [x] Sincronización servidor-cliente (`ArenaBounds`, `DragonPayload`, `WaterDragonImpact`, `WaterDragonCancel`).
- [x] Dragón de Agua limitado correctamente por el servidor y curva visual ajustada en cliente (`Y = 4.41..7.35`).
- [x] VFX propios integrados (`ZabuzaConfig.WaterDragonTextures`: 4 IDs `AssetTypeId=1`, `PreloadAsync => Success`, migrado a `VFXPrimitives` + fix `GroundTelegraph`).
- [x] Audio cableado (`ZabuzaConfig.WaterDragonSounds`: 3 IDs `AssetTypeId=3`, pitch ±8% y concurrencia) — *falta conceder permiso al universo `10789141073` en Creator Hub por diferencia de owner `11272439446` vs uploader `5689388175`*.
- [x] Limpieza determinista de efectos comprobada (`CreateEffectScope` + `ActiveVFXFolders=0` en Studio).
- [x] Pruebas con 1 y 4 objetivos en arena provisional en Studio (8/8 PASS).
- [x] Captura desde la cámara isométrica real (`Offset 42,58,42`, `FOV 32`): 6 segmentos del dragón (`ScreenCapture_3_DiagDragon`) + carril sólido de `GroundTelegraph` (`BeamVerify_1`) ambos confirmados.
- [x] Build offline `python build_rbxlx.py` con código `0`.
- [x] Evidencias y pendientes registrados en `docs/SYNC_BOSSES_Y_PERSONAJES.md` y `ReviewNotes.md`.

---

## Oleada 2 · Kimimaro · Entrega del Frente 1

**Codex · Completado en el WIP local. Siguiente responsable, Antigravity (Frente 2).** La copia local sigue en `dabbb86`. La referencia consultada de `origin/Aguero` está en `635018c`. Sin commit, push, cambios en Studio ni subidas. Zabuza queda cerrado según el responsable del proyecto, incluidos los permisos de sus tres audios. Los pendientes históricos de permisos de la oleada anterior están resueltos.

### Contratos entregados

- `src/shared/ArenaMath.luau`, `src/shared/Configs/KimimaroConfig.luau`, `src/server/Enemies/Kimimaro/KimimaroAttack.luau` y los cambios de Kimimaro en `src/server/EnemyService.luau`. Cada encuentro conserva una copia de los límites inyectados o de CombatUtil. Se respeta `FloorY` explícito. En las zonas de Naruto se deduce de `Center.Y - 3` y en la arena provisional se usa el suelo configurado.
- `TenFingerBullets` fija origen, dirección y cinco distancias en cada apuntado. El barrido incluye el último tramo hasta el límite circular o rectangular. Cada bala se consume en su primer contacto válido. Un mismo humanoide recibe como máximo un impacto por ráfaga, hasta tres en el ataque.
- `BrackenDance` filtra objetivos fuera de la sala y ajusta el disco dirigido al suelo y a los límites. Cuatro zonas solapadas comparten una tabla de impactos por oleada. Se conserva el tope de dos impactos por humanoide en todo el ataque, incluido el anillo central. Los avisos empiezan 0,05 s después de la palma y se repiten cada 0,62 s. Cada zona concede 0,52 s antes del daño en ambas fases.
- `src/client/Controllers/VFX/Enemies/{EnemyAttackVFX,KimimaroVFX}.luau` usa el noveno argumento de `EnemyAttackVFX` para los datos de Kimimaro. El octavo sigue reservado a Zabuza. Cada lanzamiento tiene un identificador por jefe y cada aviso un índice. El cliente usa el reloj del servidor, descarta repeticiones y conserva por separado los efectos pendientes tras liberar el movimiento. La cancelación por stun, desplazamiento, muerte, retirada o cambio de fase corta las tareas de daño pendientes. El atributo `KimimaroCancelledId` respalda la cancelación si se pierde el evento.
- El ID local ahora es `Naruto_Kimimaro_MiniBoss`, como en el registro de `GameServer` de `635018c`. Al integrar, conservar la definición local basada en `KimimaroConfig` y el constructor R15. La definición remota todavía usa `CommonEnemy`.

### Tiempos comprobados

`art/Bosses/Kimimaro/Motion/MotionManifest.json` usa 30 FPS desde F0. Los marcadores se contrastaron con los generadores locales, las muestras R15, la configuración, el servidor y los VFX. `verified` indica comprobación local de datos. La revisión visual sigue pendiente. `Release` habilita la persecución antes de terminar el clip. `VulnerableStart` es una referencia visual, sin multiplicador adicional de daño.

| Ataque | Contacto o disparo | Fase 1 en s | Fase 2 en s | Liberación / fin |
| --- | --- | --- | --- | --- |
| WillowDance | F15, 28, 43, 56 | 0,435 · 0,812 · 1,246 · 1,623 | 0,388 · 0,725 · 1,113 · 1,449 | F66 / 81 |
| CamelliaDance | F48, 72 | 1,280 · 1,920 | 1,143 · 1,714 | F84 / 96 |
| TenFingerBullets | F32, 48, 68 | 0,874 · 1,311 · 1,858 | 0,781 · 1,171 · 1,659 | F82 / 108 |
| BrackenDance | F54, anillo central | 1,200 | 1,071 | F96 / 150 |

La Fase 2 se activa al llegar al 50 % de vida o menos y abre con Bracken al entrar en alcance. Multiplicadores de ataque ×1,12, movimiento ×1,16 y recarga ×0,78. Los bloqueos de puntería son F20, F40 y F56. En Bracken la palma cae en F36, las grietas empiezan en F42 y el bosque brota en F54, F66 y F78. Solo F54 aplica daño central. El estallido se corrigió de F118 a F120 (+0,067 s a velocidad base). Las tres zonas dirigidas por objetivo usan segundos reales desde la palma, independientes de los brotes visuales.

### Verificación local

- `python tools/audit_character.py --character Kimimaro` comprueba seis clips (40, 24, 82, 97, 109 y 151 muestras), 15 piezas R15, marcadores, fase y recursos. Cero errores y 13 vínculos pendientes. Los 4 PNG y 9 WAV existen localmente. Zabuza conserva cero errores y cero pendientes en la auditoría local.
- `python -m unittest discover -s tools/tests -p "test_*.py" -v` pasó 9/9 con Luau 0.751 y `luau-compile` en PATH (copia temporal en `$env:TEMP\KimimaroQA-Luau`). Se añadieron `tools/tests/test_kimimaro.py` y `tools/tests/KimimaroContracts.luau`. El test de inventario de Zabuza admite más personajes.
- Los contratos ejecutan los módulos reales de servidor y enrutamiento con servicios simulados, cuatro objetivos y Heartbeat de 130 ms. Cubren esquinas, altura, vectores inválidos, barrido final, doce zonas solapadas, ambas velocidades, cancelación antes y después del lanzamiento y tras F96, paquetes duplicados, perdidos o tardíos. La prueba sustituye el renderizador por un registro de llamadas.
- `python build_rbxlx.py` terminó con código **0**. Se eliminó únicamente `art/Bosses/Kimimaro/Motion/Kimimaro_WillowDance.blend1` y se conservó el original `.blend`.

### Frente 2 · Antigravity

1. Trabajar sobre una copia limpia de `origin/Aguero`. Integrar selectivamente los archivos de Kimimaro y los bloques compartidos, sin arrastrar Kenjaku ni reemplazar archivos completos del WIP. Conservar la precarga y el portal de Zabuza. No usar force-push. El registro remoto `src/server/Maps/NarutoArcRegistry.luau` ya contiene `Stages.Kimimaro` en orden 2, entre Zabuza y Gaara.
2. Probar el spawn real en `Kimimaro_Z5` con `KimimaroStage.GetZoneBounds`, confirmar la altura del altar y el suelo de los avisos, la transición al 50 %, la derrota y la salida a Gaara. Revisar la precarga del R15 y sus seis clips. No reemplazar el lugar colaborativo por el archivo offline.
3. En Studio MCP comprobar desde la cámara isométrica (42, 58, 42 y FOV 32) los cuatro ataques en ambas fases, bordes y esquinas, cancelaciones tardías, limpieza tras TTL y carga con 1 y 4 jugadores. Medir con MicroProfiler. Probar pérdida de avisos de `TenFingerLock` y `BrackenTargetZone` en la red real. Revisar especialmente las grietas y partículas decorativas junto a los bordes.
4. Tras aviso y autorización de subida, vincular los 4 PNG de `VFX/Textures` en `WillowDanceTextures` y conectar esos campos a las capas de Willow. Hoy son campos vacíos y el cliente conserva los efectos existentes. Vincular los 9 WAV de `Audio` en `Sounds.TenFinger.Custom*` y `Sounds.Bracken.Custom*`. Verificar permisos de Creator Hub para el universo `10789141073` y `PreloadAsync` en el lugar `71010396569731`. Registrar IDs, capturas y mediciones, repetir auditoría, pruebas y build antes de integrar.

### Entrega — Frente 2 (Antigravity)

```text
Personaje: Kimimaro
Frente: 2 (Integración limpia sobre origin/Aguero, ajustes visuales de montículo/bordes, verificación en Studio MCP Kimimaro_Z5)
Responsable: Antigravity
Estado: Completado en local + verificado en Kimimaro_Z5 offline + 13 assets verificados en Place colaborativo 71010396569731
Worktree / rama: C:\Users\Usuario 1\Documents\ChatGPT\SALANDO ME_KimimaroF2 (rama kimimaro-frente2 desde origin/Aguero 635018c).
                 WIP original en SALANDO ME intacto; cero Kenjaku; cero borrados de Licht/Pain; precarga y portal de Zabuza preservados.
Archivos integrados / modificados:
  - Módulos nuevos/actualizados de Kimimaro y contratos: src/shared/ArenaMath.luau, src/shared/Configs/KimimaroConfig.luau,
    src/shared/Definitions/Enemies/MiniBosses/Naruto_Kimimaro_MiniBoss.luau, src/server/Enemies/Kimimaro/{KimimaroBuilder,KimimaroAttack}.luau,
    src/client/Enemies/Kimimaro/{KimimaroMotion,KimimaroMusic}.client.luau, src/client/Controllers/VFX/Enemies/{KimimaroVFX,KimimaroVFXShapes}.luau,
    art/Bosses/Kimimaro/{Motion/MotionManifest.json,R15/KimimaroR15MeshData.rbxmx,VFX/ReviewNotes.md},
    tools/audit_character.py, tools/tests/{test_kimimaro.py,KimimaroContracts.luau,test_zabuza.py,ZabuzaContracts.luau}.
  - Ediciones quirúrgicas compartidas: EnemyAttackVFXConfig.luau, R15Builder.luau (tag KimimaroR15 + KimimaroR15),
    Gallery.luau (preview 4 ataques), EnemyAttackVFX.luau (routing Kimimaro + DragonPayload/trackFlight de Zabuza ausente en origin/Aguero),
    EnemyService.luau (IA 2 fases + ArenaMath.Bounds), MapBuilder.luau (KimimaroChallengePortal / KimimaroPrompt),
    GameServer.server.luau (spawn Kimimaro, banner Fase 2, KimimaroPrompt -> Kimimaro_Z5, prewarm KimimaroBuilder.GetTemplate).
  - Ajustes visuales Frente 2 en KimimaroVFX.luau:
    * Hooks opcionales de `config.WillowDanceTextures` (`emitWillowTextureAccent`, sin warnings mientras sigan vacíos).
    * `clampCracksScaleToBounds` en `spawnBrackenGroundCracks` para recortar grietas dentro de Circle/Rect.
    * `resolveVisualFloorY(pos, fallbackY)` (solo visual, conserva `cast.Bounds.FloorY` y contratos del servidor) para asentar
      `TenFingerLock`, `BrackenDance` y `BrackenTargetZone` sobre `MoundGrassTop` (Y=6.20) y `Terrain` (Y=2.00).
  - Fix de mapa (1 línea, coordinar con Acevedo): src/server/Maps/Kimimaro/KimimaroProps.luau:635 —
    `ForestTree` cambia `collidable = true` -> `false` porque `ScaleMult = 8.5` inflaba ~70 árboles perimetrales (`21_stylized_tree`)
    a BoundingBoxes de 300–406 studs sobre las cámaras `Z1..Z5`, empujando a Kimimaro y Zabuza +275 studs en X al aparecer.
    `KimimaroStage` ya construye muros perimetrales explícitos en `Bounds`.
Pruebas locales finales (en SALANDO ME_KimimaroF2, tras vincular los 13 IDs):
  - python tools/audit_character.py --character Kimimaro --skip-build -> 0 errores, 0 pendientes (AUDIT_EXIT=0).
  - python tools/audit_character.py --character Zabuza --skip-build -> 0 errores, 9 pendientes (FBX/WAV locales gitignored ausentes en el worktree limpio).
  - python -m unittest discover -s tools/tests -p "test_*.py" -v -> 9/9 OK (0.934 s, UNITTEST_EXIT=0, con Luau 0.751).
  - python build_rbxlx.py -> EXIT 0 (SalvandoDimensiones_Offline.rbxlx, 49,969,760 bytes, BUILD_EXIT=0).
Verificación en Roblox Studio MCP (Kimimaro_Z5, cámara isométrica Offset 42,58,42, FOV 32):
  - Spawn en MoundGrassTop: BadCollidingTrees=0, PortalBefore=false, NextStage=Gaara, BossTag=true, HP=5216/5216,
    BoundsFloorY=2, estabilidad f0=(6000.0,10.82,-726.0) -> f15=(6000.0,9.57,-726.0), jugador en (6000,7.61,-666).
  - Test1_CircleBorder: endZ=-650.00 (esperado -650.00, err=0.0000).
  - Test2_RectCorner (45×45): cornerPos=(6034.0,2.0,-692.0) R=11.0 clamped=true bulletEndX=6045.00.
  - Test3_CoopTenFinger (4 objetivos): ok=true hits=(d1=3,d2=3,d3=3) dmg1=52.
  - Test4_LateCancelBracken (stun tras palma): ok=false cancelFired=true d1Dmg=0 d2Dmg=0 d3Dmg=0.
  - Test5_CoopBracken (4 objetivos): ok=true zones=12 hits=(d1=2,d2=2,d3=2) maxCap=2.
  - Test6_Phase2AndPortal: phase2=true defeated=true portalEnabledAfter=true nextStage=Gaara.
  - Capturas isométricas:
    * BrackenDance peak + 2 BrackenTargetZone (Terrain Y=2.0 + MoundGrassTop Y=6.2): telégrafos, grietas y bosque de huesos
      nítidos en ambas alturas.
    * TenFingerLock: 3 carriles azul-cian bajando limpiamente del montículo al suelo.
    * WillowDance y CamelliaDance: hojas de hueso, espada, anillos, telégrafo frontal y aura lila legibles en el montículo.
  - Métricas pico (`BrackenDance` + 2 zonas): HeartbeatTimeMs=0.32 ms, InstanceCount=75092, DataReceiveKbps=0.43.
  - Limpieza post-TTL: AttackVFXFolders=0, ClientVFX=0, KimimaroAudioFX=0.
Hallazgo crítico en consola (`get_console_output`) — RESUELTO con fallback seguro:
  - En la primera corrida se detectó `Local Disk reached its max storage limit for DataModel Content` + `Failed to create empty EditableMesh`
    en `KimimaroVFXShapes.luau` al convivir con 20+ modelos `*MeshData.rbxmx` de la Galería.
  - Se añadió respaldo ligero (`makeFallbackMeshPart`, `tryCreateEditableMesh`, `finalizeEditableMesh`) en los 5 puntos de
    `CreateEditableMesh()`/`CreateMeshPartAsync()` y respeto de `FallbackInvisible` en `KimimaroVFX.styleLayer`.
  - Tras recompilar (`49,969,592` bytes) y re-probar los 4 ataques + `TenFingerLock` + `BrackenTargetZone` en Studio MCP:
    * `ALL_4_ATTACKS_OK | FallbackShapes=0 ()` (las 16 mallas cargaron limpio en la nueva sesión).
    * `get_console_output`: **0 errores y 0 warnings de Kimimaro** (solo el aviso previo ajeno de `SukunaMotion:128`).
    * `unittest`: **9/9 OK** (`0.596 s`).
13 assets subidos (`Aguerope06`, `userId: 5689388175`), autorizados en Open Cloud y verificados en Place `71010396569731` (`GameId=10789141073`):
  - Permiso Open Cloud (`PATCH /asset-permissions-api/v1/assets/permissions`, `subjectType: "Universe"`, `subjectId: "10789141073"`, `action: "Use"`):
    `200 OK`, `errors: []`, 9/9 audios concedidos (`successAssetIds` completo).
  - `PreloadAsync` en Playtest cliente (`GameId=10789141073`, `PlaceId=71010396569731`, **0 errores de permiso** en consola):
    * `WillowDanceTextures` (`4/4 Enum.AssetFetchStatus.Success`):
      - `SlashArc` (`willow_slash_arc.png`): `rbxassetid://122342975082245`
      - `PierceStar` (`willow_pierce_star.png`): `rbxassetid://93678381423661`
      - `RadialBurst` (`willow_radial_burst.png`): `rbxassetid://87452603318516`
      - `BoneShard` (`willow_bone_shard.png`): `rbxassetid://73147608124783`
    * `Sounds.TenFinger` (`4/4 Enum.AssetFetchStatus.Success`, `isLoaded=true`):
      - `CustomCharge`: `rbxassetid://121902085521658` (`0.860 s`)
      - `CustomVolley1`: `rbxassetid://81454605376887` (`0.640 s`)
      - `CustomVolley2`: `rbxassetid://80121254608457` (`0.820 s`)
      - `CustomVolley3`: `rbxassetid://85606172967703` (`1.470 s`)
    * `Sounds.Bracken` (`5/5 Enum.AssetFetchStatus.Success`, `isLoaded=true`):
      - `CustomFlameIgnite`: `rbxassetid://116485136842664` (`1.040 s`)
      - `CustomPalmSlam`: `rbxassetid://112766191577431` (`1.440 s`)
      - `CustomWaveErupt`: `rbxassetid://83406250957556` (`2.060 s`)
      - `CustomZoneErupt`: `rbxassetid://94924132174681` (`1.130 s`)
      - `CustomShatter`: `rbxassetid://94527010220510` (`0.872 s`)
  - Vinculados los 13 IDs en `src/shared/Configs/KimimaroConfig.luau` sin tocar ni guardar el Place colaborativo en la nube.
Pendientes (solo coordinación de integración):
  - Coordinar con Acevedo el fix de 1 línea en `src/server/Maps/Kimimaro/KimimaroProps.luau:635` al mergear.
  - Frente 2 cerrado en local en rama `kimimaro-frente2`; push/merge únicamente tras autorización explícita del usuario.
```
