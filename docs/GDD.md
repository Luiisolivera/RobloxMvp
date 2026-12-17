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
3. **Incursión de 10 Rondas (Pisos):**
   - **Pisos 1–3:** Salas procedurales de combate contra enemigos comunes/élites del universo + posibles misiones secundarias.
   - **Piso 4:** **Primer Minijefe** + Tienda Entre Salas.
   - **Pisos 5–6:** Salas procedurales con mayor densidad de élites y misiones secundarias.
   - **Piso 7:** **Segundo Minijefe** + Tienda Entre Salas.
   - **Pisos 8–9:** Salas de alta intensidad previas al clímax + última Tienda Entre Salas.
   - **Piso 10:** **Jefe Final del Universo** con mecánicas únicas de su personaje.
4. **Resolución de la Run:**
   - Al morir todo el equipo o derrotar al Jefe Final, se reinician el nivel de run, el `Oro` y los ítems temporales, pero todos los jugadores **conservan sus `Fragmentos Dimensionales`** para gastar en el Lobby.

---

## 3. Sistema de Personajes y Combate

### Estructura de Kit por Personaje
Cada héroe cuenta con:
- **Pasiva (`Passive`):** Efecto automático que define su estilo de juego.
- **Habilidad Normal 1 (`Skill1` — Click Izquierdo / `Q`):** Herramienta principal de daño constante y bajo enfriamiento.
- **Habilidad Normal 2 (`Skill2` — `E`):** Control de masas, movilidad táctica o daño en área de enfriamiento medio.
- **Definitiva (`Ultimate` — `R`):** Técnica icónica de alto impacto y enfriamiento largo.
- **Subida de Nivel en Run:** En cada piso superado el personaje sube de nivel (Nivel 1 → Nivel 10), incrementando su Vida Máxima y Poder de Ataque base.

### Plantel Base del MVP (10 Personajes — >= 3 por Universo)
Definidos en `src/shared/Definitions/Characters.luau`:
- **Jujutsu Kaisen (4):**
  1. `JJK_Vessel` — *Recipiente Maldito* (Pasiva: Destello Negro | Puño Divergente | Onda de Impacto | Ráfaga de Destello Negro).
  2. `JJK_Limitless` — *Hechicero del Infinito* (Pasiva: Barrera del Infinito | Atracción Azul | Repulsión Roja | Vacío Púrpura).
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
