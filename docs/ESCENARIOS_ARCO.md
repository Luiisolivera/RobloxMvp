# SalvandoDimensiones · Dirección de escenarios

Cada mapa conserva seis plantillas de combate, cuatro de evento y una arena. La ruta sigue eligiendo siete antesalas por partida.

## Kimimaro · Costillas de marfil entre flores y helechos

**Combate**  Claro de las Flores, Avenida de las Costillas, Santuario de los Fémures, Rotonda de los Colmillos, Barranco de las Espinas, Arboleda del Bambú Óseo

**Eventos**  Claro del Mercader, Refugio del Helecho, Santuario Silencioso, Claro de Reliquias

**Arena**  Altar del Helecho (Minijefe Kimimaro)

## Gaara · Gradas de arenisca, dunas y un sol de bronce

**Combate**  Patio de Arenisca, Gradas en Ruinas, Plaza de las Dunas, Columnata del Sol, Foso de la Arena, Umbral de la Tormenta

**Eventos**  Puesto del Desierto, Oasis de Arenisca, Santuario Solar, Depósito Chunin

**Arena**  Estadio Chunin (Gaara / Shukaku)

## Deidara · Arcilla blanca alada sobre estratos de ocre

**Combate**  Boca del Cañón de Arcilla, Cráteres de Arcilla C1, Risco de los Prismas, Borde de la Mesa, Garganta Ocre, Anfiteatro de Arcilla

**Eventos**  Puesto del Cañón, Refugio Ocre, Santuario de Esculturas, Depósito Explosivo

**Arena**  Cráter de Deidara

## HidanKakuzu · Bosque de arces, hilos tensos y altares rojos

**Combate**  Sendero Sombrío de Pinos, Santuario del Ritual de Jashin, Ruinas Musgosas del Claro, Umbral de los Torii Carmesí, Bosque de los Hilos Negros, Claro de los Inmortales

**Eventos**  Puesto del Mercader, Refugio Shinobi, Altar Silencioso, Claro de Reliquias

**Arena**  Claro del Ritual de Jashin (Hidan y Kakuzu)

## Naruto · Tejados rotos y ondas concéntricas sobre el cráter

**Combate**  Puerta Principal de Konoha, Avenida de la Aldea Asediada, Plaza del Monumento Hokage, Campo Devastado por Shinra, Calle de Casas en Ruinas, Trinchera del Rinnegan

**Eventos**  Puesto del Mercader, Refugio de la Hoja, Santuario de la Hoja, Almacén de Reliquias

**Arena**  Cráter de Konoha (Pain)

## Kabuto · Serpientes de jade y cavidades de amatista

**Combate**  Vestíbulo de la Cueva Ryuchi, Estanques Esmeralda, Columnata del Sabio, Antesala del Santuario, Cámara de Cristales Sonoros, Acueducto de Jade

**Eventos**  Gruta del Mercader, Refugio Subterráneo, Santuario de Jade, Bóveda de Reliquias

**Arena**  Santuario Ryuchi (Kabuto)

## Obito · Prismas a la deriva y una espiral abisal

**Combate**  Losa Central de Kamui, Laberinto de Bloques, Pilares Escalonados, Mirador del Abismo, Pasarela de Concreto, Plaza de Prismas

**Eventos**  Plataforma del Mercader, Bloque Silencioso, Monolito Calmo, Bóveda de Concreto

**Arena**  Arena Central Kamui (Obito)

## Madara · Espadas, raíces calcinadas y un eclipse carmesí

**Combate**  Llanura Calcinada, Campo de Espadas Caídas, Cresta de los Meteoros, Borde del Tsukuyomi, Trinchera de Magma, Raíces del Árbol Divino

**Eventos**  Campamento del Mercader, Refugio de la Alianza, Santuario de Guerra, Reliquias de los Sabios

**Arena**  Cráter de la Guerra (Madara)

## Integración y pruebas

Los diseños de las ocho etapas comparten tres módulos en `src/server/Maps/Shared`. Las paletas y los monumentos están en `ArcLandmarks`. `ArcScenery` adapta las paredes, los huecos y los pasillos a la plantilla. `ArcEncounter` controla el encendido, el clima, el portal y el reinicio. Las variantes visuales se asocian a la posición de cada plantilla en `AllTemplateIds`, independiente del orden de las rondas.

El controlador de atmósfera conserva el nombre `ZabuzaAtmosphereController` por compatibilidad. `MapAmbientController` usa `ArcSight` para atenuar la geometría que queda entre la cámara y el jugador local. La altura del suelo de la plataforma del altar se conserva. Los sonidos siguen disponibles para configurar con IDs verificados.

### Resultados en una copia local de Roblox Studio

Cada fila registra los máximos de las once plantillas del escenario. Se usaron tres puertas en las antesalas y se probó por separado la salida única al jefe. Las cifras de luces y emisores se midieron al construir la sala. El clima de segunda fase y el portal de victoria se activan en momentos distintos.

| Mapa | Piezas con fondo | Piezas en cámara | Luces | Emisores | Colisiones en Props |
| --- | ---: | ---: | ---: | ---: | ---: |
| Kimimaro | 775 | 657 | 8 | 5 | 0 |
| Gaara | 599 | 548 | 8 | 6 | 0 |
| Deidara | 479 | 463 | 8 | 5 | 0 |
| HidanKakuzu | 660 | 620 | 8 | 5 | 0 |
| Naruto | 513 | 481 | 8 | 5 | 0 |
| Kabuto | 498 | 468 | 8 | 5 | 0 |
| Obito | 574 | 552 | 7 | 5 | 0 |
| Madara | 457 | 431 | 8 | 5 | 0 |

Se registraron 421 piezas de mediana dentro de la cámara. En 51 de las 88 plantillas se alcanzan o superan las 400 piezas recomendadas como objetivo. Todas quedan por debajo de 800 con el fondo incluido. Falta medir los tiempos de fotograma en dispositivos móviles.

- `python build_rbxlx.py` generó y validó el archivo local.
- `tools/AuditArcRooms.luau` se ejecutó en modo edición mediante RunScript sobre una copia aislada. Comprueba los presupuestos, el suelo de seguridad, el centro de los eventos, las líneas de visión desde las posiciones muestreadas y los reinicios de las ocho arenas. Compara el terreno alrededor de la zona jugable con el estado base del escenario. El aviso de estilo de Studio sobre `RoundedCorner8` no interrumpió la ejecución.
- En Play se probaron las ocho arenas con un servidor y un cliente, usando un modelo R6 de prueba. Se comprobó la segunda fase, la muerte, el registro de la victoria, la activación del portal y el despeje de la niebla.
- El servidor del juego mantiene las arenas en espera. Para conectar un jefe real cuando esté disponible, su sistema de aparición debe llamar a `NarutoArcRegistry.BindBossModel(stageId, stageModel, bossModel)`. La prueba aislada utiliza esa misma interfaz. No se modificaron ataques, vida, trampas, recompensas ni probabilidades de las puertas.
- Los proyectos de vista previa en `tools` incluyen los módulos compartidos. Sus rutas se validaron localmente. La prueba de Studio utilizó el compilado offline. No se publicó el lugar en la nube.
