# Game Design Document (GDD) — SalvandoDimensiones

## 1. Concepto General
- **Nombre:** SalvandoDimensiones
- **Género:** Action Roguelike / Dungeon Crawler Cooperativo (1–4 jugadores).
- **Vista:** Cámara cenital isométrica 2.5D fija con apuntado al cursor.
- **Referencias:** *Hades* (ritmo de combate, progresión entre salas, hub narrativo/funcional) + *Soul Knight* (co-op ágil de 4 jugadores, héroes con habilidades distintivas, objetos/armas locos en tiendas y salas dinámicas).
- **Sinopsis:** Una anomalía está provocando colapsos simultáneos en múltiples dimensiones del anime. Guerreros de distintos mundos convergen en un santuario interdimensional (el **Lobby**) y forman escuadrones de hasta 4 héroes para cruzar grietas, estabilizar mazmorras de 10 pisos y derrotar al villano detrás de cada fractura.

---

## 2. Bucle Principal de Juego (Core Loop)

1. **Lobby Interdimensional:**
   - El jugador selecciona su personaje desbloqueado, equipa cosméticos/skin/mascota y busca partida (**Sala Pública con Matchmaking de 4 jugadores** o **Sala Privada con código**).
2. **Entrada a la Grieta:**
   - El escuadrón cruza la Grieta Dimensional y aterriza en uno de los **3 Universos del MVP**:
     1. **Dominio Maldito (*Jujutsu Kaisen*)**
     2. **Planeta Devastado (*Dragon Ball*)**
     3. **Mazmorra de Maná (*Black Clover*)**
3. **Incursión de 5 Salas (4 Antesalas + Sala del Jefe Final):**
   - **Antesala 1:** Sala procedural de combate contra enemigos comunes/élites (nivelación natural a **Nivel 4**) + Tienda Entre Salas.
   - **Antesala 2:** Sala procedural + **Primer Minijefe** (nivelación natural a **Nivel 8**) + Tienda Entre Salas.
   - **Antesala 3:** Sala procedural con mayor densidad de enemigos (nivelación natural a **Nivel 11**) + Tienda Entre Salas.
   - **Antesala 4:** Sala procedural de alta intensidad + **Segundo Minijefe** (calibrada para alcanzar **Nivel 15** con todas las habilidades maxeadas) + última Tienda Entre Salas.
   - **Sala 5 (Jefe Final):** **Jefe Final del Universo** contra el escuadrón en **Nivel 15** con su kit completo y Aumentos comprados.
4. **Resolución de la Run:**
   - Al morir todo el equipo o derrotar al Jefe Final, se reinician el nivel de run, el `Oro` y los ítems temporales, pero todos los jugadores **conservan sus `Fragmentos Dimensionales`** para gastar en el Lobby.

---

## 3. Sistema de Personajes y Combate

### Estructura de Kit por Personaje (Sistema Estilo Dota 2)
Cada héroe cuenta con:
- **Habilidad Innata (`Innate`):** Activa desde el Nivel 1 sin gastar puntos y **mejora automáticamente con cada nivel de héroe** (ej. *Seis Ojos*: reduce el coste de maná de 10% en Nv. 1 hasta 34.5% en Nv. 15).
- **Ataque Básico (`BasicAttack` — Click Izquierdo):** Disparo/golpe base sin coste de maná disponible desde el inicio.
- **Pasiva (`Passive` — 4 rangos, sube con `Ctrl+F`):** Efecto automático que escala por rangos (ej. *Infinito*: ralentiza movimiento y ataque en radio creciente).
- **Habilidad Normal 1 (`Skill1` — `Q`, 4 rangos, sube con `Ctrl+Q`):** Herramienta principal de control o daño constante.
- **Habilidad Normal 2 (`Skill2` — `E`, 4 rangos, sube con `Ctrl+E`):** Control de masas, repulsión/movilidad o explosión táctica.
- **Definitiva (`Ultimate` — `R`, 3 rangos en niveles 4/8/12, sube con `Ctrl+R`):** Técnica icónica de alto impacto.
- **Progresión en Run (Nivel 1 → Nivel 15):** Matar enemigos y despejar cada una de las 4 Antesalas otorga XP; cada nivel concede **1 Punto de Habilidad** (15 puntos totales = `4 + 4 + 4 + 3`, permitiendo enfrentar al Jefe Final con todo el kit maxeado), además de escalar Vida Máxima, Maná Máximo, Regeneración de Maná y Poder de Habilidad.
- **Aumentos del Héroe (`Definitions/Augments.luau`):** Mejoras exclusivas de cada personaje estilo *Dota 2* compradas con `Oro` en la Tienda Entre Salas (ej. *Seis Ojos: Claridad*, *Seis Ojos: Eficiencia*, *Convergencia Azul-Rojo*).

### Plantel Base del MVP (10 Personajes — >= 3 por Universo)
Definidos en `src/shared/Definitions/Characters.luau`:
- **Jujutsu Kaisen (4):**
  1. `JJK_Vessel` — *Recipiente Maldito* (Pasiva: Destello Negro | Puño Divergente | Onda de Impacto | Ráfaga de Destello Negro).
  2. `JJK_Limitless` — *Hechicero del Infinito* (**Implementado completo** — Innata: Seis Ojos | Básico: Pulso Maldito | Pasiva: Infinito | Skill1: Azul | Skill2: Rojo | Ultimate: Púrpura).
  3. `JJK_Shadows` — *Domador de Diez Sombras* (Pasiva: Paso Sombrío | Lobos de Jade | Descarga de Nue | Jardín Quimera Sombrío).
  4. `JJK_StrawDoll` — *Hechicera de Resonancia* (Pasiva: Clavos Malditos | Ráfaga de Clavos | Horquilla Explosiva | Resonancia Letal).
- **Dragon Ball (3):**
  5. `DB_SaiyanWarrior` — *Guerrero Saiyajin* (Pasiva: Espíritu Saiyajin | Ráfaga de Ki | Impacto Meteoro | Onda Tortuga Suprema).
  6. `DB_SaiyanPrince` — *Príncipe Orgulloso* (Pasiva: Orgullo Real | Cañón Púrpura | Esfera Explosiva | Destello Final).
  7. `DB_NamekGuardian` — *Guardián Namekiano* (Pasiva: Regeneración Namekiana | Golpe Elástico | Onda Explosiva | Taladro de Luz).
- **Black Clover (3):**
  8. `BC_AntiMagic` — *Caballero de Antimagia* (Pasiva: Determinación Sin Maná | Corte de Antimagia | Embestida del Toro Negro | Divisor Negro).
  9. `BC_WindSpirit` — *Elegido del Viento* (Pasiva: Bendición de Bell | Hoz de Viento | Tornado Ascendente | Tormenta Espiritual).
  10. `BC_DarkSlash` — *Capitán de la Oscuridad* (Pasiva: Lectura de Ki | Tajo Oscuro | Agujero Negro | Corte Dimensional: Equinoccio).
- **Naruto (Héroe #2 Implementado):**
  11. `NAR_FoxNinja` — *Shinobi del Zorro* (**Implementado completo** — Innata: Vitalidad del Zorro `+2.0 → +9.7 HP/s` | Básico: Kunai de Chakra | Pasiva: Sustitución `5%/10%/12%/16%` esquiva | Skill1: Clones de Sombra `1/2/3/4` al `20%` daño y `10%` vida | Skill2: Rasengan con carga/arrastre y explosión | Ultimate: Modo Kurama `+35%/+55%/+80%` potencia total).

---

## 4. Tienda Entre Salas e Ítems Comunes Anime
Todos los personajes pueden comprar objetos universales inspirados en distintos animes usando `Oro` de la run (`src/shared/Definitions/Items.luau`):
- **Equipo de Maniobras 3D (*Shingeki no Kyojin*):** Otorga habilidad activa de **Dash** con gas comprimido (`LeftShift`) + velocidad ligera.
- **Semilla del Ermitaño (*Dragon Ball*):** Curación completa instantánea y aumento de Vida Máxima por el resto de la run.
- **Reliquia de Dedo Sellado (*Jujutsu Kaisen*):** Incremento porcentual de daño de habilidades.
- **Separador de Cuatro Hojas (*Black Clover*):** Reducción porcentual de enfriamientos.
- **Capa de Entrenamiento Liberada (*Dragon Ball*):** Aumento de velocidad de desplazamiento y agilidad.

---

## 5. Economía y Progresión Permanente (Lobby)

| Moneda | Persistencia | Cómo se Gana | En qué se Gasta |
| :--- | :--- | :--- | :--- |
| **Oro** | Solo durante la run actual | Enemigos comunes, élites, misiones secundarias y jefes | Ítems anime y curación/mejoras en la Tienda Entre Salas |
| **Fragmentos Dimensionales** | Permanente (`DataStoreService`) | Minijefes, Jefe Final y misiones secundarias | **Gacha** de personajes, **Skins**, **Mascotas (Pets)** y **Cosméticos** |

---

## 6. Generación Procedural, Enemigos y Fases Futuras (Post-MVP)
- **MVP:** Salas generadas por código adaptadas a la paleta, iluminación y obstáculos del universo (`JJK`, `DragonBall`, `BlackClover`), con enemigos comunes temáticos, variantes de élite, eventos/misiones secundarias y jefes con patrones propios, optimizado para **PC**.
- **Fases Post-MVP:**
  1. **Soporte Multiplataforma completo:** Controles táctiles adaptativos para Móvil y soporte nativo de Gamepad para Consola.
  2. **Mazmorras Multi-Sala conectadas:** Generación procedural de grafos de habitaciones (salas de combate, sala de tesoro, altar de evento, tienda y sala del jefe) al estilo *Soul Knight*.
  3. **Nuevos Universos:** Expansión a universos adicionales (ej. *Naruto* con Zetsus / Ninjas del Sonido, *Shingeki no Kyojin*, *Bleach*, *One Piece*).

---

## 7. Modo Roguelike Oficial (9 Salas, Dominio, Vidas y Economía Regulada)

Especificación de diseño y balance implementada en `src/shared/Configs/RoguelikeConfig.luau`.

### 7.1 Estructura de la Run (9 Salas)
- **Tiempos límite:** `2 minutos` (`120 s`) en salas de combate normales y `5 minutos` (`300 s`) en salas de Minijefes y Jefe Final.
- **Presupuesto por oleadas:** Las cantidades `20 / 40 / 60 / 80 × Jugador` representan el total de enemigos de la sala, manteniendo un tope simultáneo activo (`20` enemigos máximo en pantalla) para preservar rendimiento y legibilidad en co-op.
- **Regla anti-farm de economía:** Los refuerzos invocados por Minijefes (cada `-15% HP`) **no otorgan Oro ni Puntos de Dominio**. El Oro por sala proviene de un presupuesto regulado + bono por Dominio + bono por misión secundaria.

| Sala | Tipo y Composición | Tiempo | Meta Puntos (S) | Oro Base | Bono Dominio *(C/B/A/S)* | Bono Misión | Total Oro posible |
| :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **1** | Combate (`20×J`: 15 melee, 5 distancia) | `2:00` | `1,000` | `70` | `+0 / +15 / +30 / +50` | `+30` | `70 – 150` |
| **2** | Combate (`40×J`: 20T, 10D, 5F, 5M) | `2:00` | `1,000` | `90` | `+0 / +20 / +40 / +60` | `+35` | `90 – 185` |
| **3** | **Tienda 1** | `60 s` co-op | — | — | — | — | *Llegada: `160–305`* |
| **4** | **Minijefe 1** (spawns cada `-15% HP`) | `5:00` | `2,000` | `120` | `+0 / +25 / +50 / +80` | — | `120 – 200` |
| **5** | Combate (`60×J`: 30T, 15D, 8F, 7M + **1 Élite**) | `2:00` | `1,000` | `100` | `+0 / +20 / +40 / +65` | — | `100 – 165` |
| **6** | Combate (`80×J`: 20T, 20D, 20F, 20M + **3 Élites**) | `2:00` | `1,000` | `120` | `+0 / +25 / +50 / +80` | — | `120 – 200` |
| **7** | **Minijefe 2** (`-15% HP` spawns + Fase 2 al `50%` + Aura) | `5:00` | `2,000` | `150` | `+0 / +30 / +60 / +95` | — | `150 – 245` |
| **8** | **Tienda 2** (Aumentos, Legendarios, efectos negativos) | `75 s` co-op | — | — | — | — | *Ganado S4–7: `490–810`* |
| **9** | **Boss Final** (`100% / 50% / 25%` + Aura de Batalla) | `5:00` | `2,000` | — | **Fragmentos Dimensionales** | — | *Premio final* |

*(Abreviaturas: `T` = Tanque Melee, `D` = DPS Melee, `F` = Distancia Físico, `M` = Distancia Mágico).*

### 7.2 Las 4 Dificultades

| Parámetro | Normal *(Grieta Estable)* | Difícil *(Fractura Activa)* | Caos *(Colapso)* | Dimensión Rota *(Pesadilla)* |
| :--- | :---: | :---: | :---: | :---: |
| **Vidas iniciales (Máx.)** | `3` (4) | `2` (3) | `2` (3) | `1` (2) |
| **HP / Daño enemigos** | `1.0×` / `1.0×` | `1.30×` / `1.20×` | `1.65×` / `1.45×` | `2.10×` / `1.75×` |
| **Prob. Misión Élite (S1–S2)** | `15%` | `30%` | `50%` | `75%` |
| **Auras en Élites (S5 / S6)** | `0` / `1` | `1` / `1` | `1` / `2` | `2` / `2` |
| **Prob. Efectos Negativos (T1 / T2)** | `0%` / `15%` | `25%` / `45%` | `45%` / `70%` | `65%` / `90%` |
| **Prob. Legendario en Tienda 2** | `20%` | `40%` | `65%` | `100%` |
| **Penalización al `0:00`** | Frenesí `+15%` | Frenesí `+25%`, sin A/S | Frenesí `+30%`, `-3% HP/s` | `-1 Vida` + `-5% HP/s` |
| **Multiplicador de Fragmentos** | `1.0×` | `1.4×` | `1.9×` | `2.6×` |

### 7.3 Dominio de Sala (Puntos y Recompensas)
- **Umbrales de Dominio:** **C** (`< 50%`), **B** (`50%–79%`), **A** (`80%–99%`), **S** (`100%+`).
- **Cálculo en Salas Normales (`1,000 pts`):** Limpiar sala (`+500`), tiempo sobrante (`+5 pts/s`), sin perder vidas (`+200`; `-150` por vida perdida), misión secundaria / racha (`+150`).
- **Cálculo en Salas de Jefes (`2,000 pts`):** Derrotar jefe (`+1,000`), tiempo sobrante (`+4 pts/s`), sin perder vidas (`+400`; `-250` por vida perdida), ruptura rápida de fases (`+200`).
- **Recompensas inmediatas:** Además del bono de Oro, **C** entrega 1 mejora común; **B** permite elegir 1 de 3 mejoras (Común/Rara); **A** 1 de 3 (Rara/Épica) + Fragmentos extra; **S** entrega un **Cofre de Dominio** (Aumento, ítem raro o descuento en tienda) + máximo de Fragmentos.

### 7.4 Sistema de Vidas y Precios Regulados de Tienda
- **Al llegar a 0 HP con vidas > 0:** Consume 1 vida, resta puntos al Dominio de la sala y revive tras `1.5 s` con `2.5 s` de invulnerabilidad + onda de empuje y `85%` de vida.
- **Al llegar a 0 Vidas:** Fin de run en solitario; en co-op pasa a espectador hasta ser rescatado en Tienda o revivido con `1 Vida` al vencer un Minijefe.

| Producto | Tienda 1 (Sala 3) | Tienda 2 (Sala 8) | Notas |
| :--- | :---: | :---: | :--- |
| **Ítem Común / Raro / Épico** | `60 / 80 / 120 Oro` | `65 / 85 / 125 Oro` | Versión corrupta (efecto negativo): `-25%` precio |
| **Ítem Legendario** | — | `220 Oro` *(Corrupto: `155`)* | Exclusivo Tienda 2 |
| **Aumento de Héroe** | `110 – 140 Oro` | `135 – 160 Oro` | Según catálogo de `Augments.luau` |
| **Núcleo Vital (`+1 Vida`)** | `130 Oro` | `220 Oro` | Máx. 1 por jugador por tienda |
| **Pacto de Sangre (`+1 Vida` corrupta)** | `75 Oro` | `120 Oro` | Aplica maldición (`-12% HP máx.` o `-10% Daño`) |
| **Sello de Rescate (Co-op)** | `140 Oro` | `200 Oro` | Revive con `1 Vida` a un aliado en `0 Vidas` |
| **Reroll de Tienda** | `35 Oro` | `60 Oro` | Máx. 2 por tienda |
