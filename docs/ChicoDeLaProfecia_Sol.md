# Chico de la Profecía

**Guía de modelado para Sol · SalvandoDimensiones · Jefe en reposo**

Sol, trabaja con la lámina de seis vistas adjunta. Conserva la cabeza pequeña entre los hombros anchos, los ojos violetas apenas por encima del cuello, el pelo naranja en picos y la túnica cerrada con dos mangas completas. Detrás de la cabeza se ven cinco orbes negros. Comprueba estos rasgos antes de añadir el aura.

![Lámina original del Chico de la Profecía](../art/Characters/ChicoDeLaProfecia/Referencia.png)

**Primera entrega.** Guarda la pose en T para comparar con el dibujo y un segundo estado de reposo con los brazos bajos. El objetivo es aprobar el parecido desde las seis vistas y la cámara del juego. Deja la IA, los ataques y la integración en rondas para otra etapa.

## 01 · Calibra las vistas

1. En una copia local de Roblox Studio abre Explorer y Properties. Crea el modelo `ProphecyBoy`. Coloca el origen O en el suelo entre las sandalias, con la mirada hacia −Z. El eje +Y sube y +Z apunta hacia la espalda. Desde la cámara frontal, +X queda a la izquierda de la imagen.
2. Usa el frente para fijar alturas y anchuras, la espalda para comprobar la caída de la tela, los perfiles para estimar la profundidad y las vistas superior e inferior para revisar solapes. Las seis ilustraciones tienen escalas distintas. Si dos detalles difieren, conserva las proporciones del frente y el detalle de la vista donde se vea mejor.
3. La imagen mide 1254 × 1254 px. En el frente toma el suelo en y = 626 y el eje del torso en x = 330. Usa **35 px por stud**. Así obtienes X = (330 − x) / 35 e Y = (626 − y) / 35. Para la espalda usa X = (x − 936) / 35. En los perfiles usa unos 27,5 px por stud y el suelo en y = 1171.
4. La figura mide aproximadamente **15,9 studs hasta el pelo**, 17,4 hasta el borde superior del halo y 16,6 de mano a mano en T. Esta escala de jefe es una propuesta. Si necesitas cambiarla, aplica un único factor a todo el conjunto, incluidos los anclajes de efectos.

**Control visual.** Alinea las plantas de los pies y superpón mentalmente tres horizontales. El borde superior del cuello queda en Y = 12,4, el eje de los brazos en 10,0 y la unión de los faldones en 7,0. Si algo falla aquí, corrige el bloque antes de perfilar la cara.

## 02 · Monta el cuerpo en T

Empieza con bloques grises de `SmoothPlastic`. Los centros están referidos a O y los tamaños siguen el orden X × Y × Z. El signo ± indica un par de piezas. Las profundidades, los volúmenes ocultos bajo la ropa y los pivotes son estimaciones para que Sol pueda articular el modelo.

| Pieza | Centro X / Y / Z | Tamaño en studs |
|---|---|---|
| HumanoidRootPart invisible | 0 / 7,50 / 0 | 2,00 × 2,00 × 1,00 |
| Pecho con túnica | 0 / 9,85 / 0 | 4,55 × 3,00 × 2,70 |
| Cintura | 0 / 7,68 / 0 | 4,80 × 1,45 × 2,65 |
| Cabeza bajo el pelo | 0 / 12,98 / −0,12 | 2,52 × 2,30 × 2,16 |
| Cuello alto exterior | 0 / 11,85 / 0 | 4,25 × 1,12 × 3,02 |
| Manga superior | ±3,39 / 10,01 / 0 | 2,30 × 2,95 × 2,62 |
| Manga inferior | ±5,63 / 10,01 / 0 | 2,22 × 2,85 × 2,55 |
| Mano en bloque | ±7,38 / 10,01 / 0 | 1,28 × 2,65 × 2,30 |
| Placa exterior de mano | ±8,16 / 10,01 / 0 | 0,28 × 2,51 × 2,32 |
| Muslo oculto | ±1,30 / 5,58 / 0 | 2,30 × 3,00 × 2,12 |
| Pantalón bajo la rodilla | ±1,43 / 3,32 / 0 | 2,35 × 1,56 × 2,20 |
| Venda de espinilla | ±1,49 / 2,10 / 0 | 2,31 × 0,97 × 2,24 |
| Sandalia completa | ±1,65 / 0,81 / −0,28 | 2,78 × 1,62 × 3,20 |

1. Asigna `HumanoidRootPart` como `PrimaryPart`. Ancla la raíz de exposición. Mantén los soportes de torso, pelvis, cabeza y extremidades separados para articularlos después.
2. Afina el torso a 4,30 de ancho bajo el cuello y ensánchalo hacia la cadera. Bisel corto en esquinas exteriores. Las mangas forman dos barras rectas con el canto superior casi a la altura de la base del cuello.
3. Comprueba el contorno a tamaño pequeño. La distancia de una punta de manga a la otra es casi tres veces la anchura del pecho. Los pies son anchos y quedan separados por una ranura central de unos 0,5 studs. Mantén la frente baja, la mandíbula escondida y la expresión severa.

## 03 · Ajusta la paleta bajo luz neutra

Los tonos de partida se tomaron de la imagen o se aproximaron para separar sombras y bordes. Haz la primera comparación con el aura apagada. La luz de color puede convertir la piel en magenta y borrar la separación entre el cuello y la cara.

| Zona | Base | Acento o sombra |
|---|---|---|
| Pelo | #F54604 | Cresta #FF8719 · raíz #A22601 |
| Piel fría | #B6979F | Mano #B2959A · sombra #806672 |
| Iris | #B351DB | Aros #54236F · reflejo #E8C4FF |
| Túnica | #1A1024 | Pliegue #110C18 · arista #2C1D38 |
| Borde central | #A6032D | Interior #520921 |
| Nubes | #85072B | Sombra #740727 · línea #E5DCE9 |
| Vendas | #B9ADC3 | Pliegue #9D8DA7 |
| Sandalias | #21133A | Suela #100D19 |
| Orbes | #050406 | Filo #C152FF |
| Energía | #EF073D | Núcleo #FFAAC7 · vapor #7520B0 |

## 04 · Modela el cuello, la túnica y las nubes

1. **Cuello.** Construye una abertura hueca con cuatro paneles trapezoidales. El borde superior mide 4,40 de ancho a Y = 12,41 y la base mide 3,94 a Y = 11,29. Inclina el frente ligeramente hacia fuera. El vivo carmesí rodea el borde y baja por el centro. Deja a la vista los seis puntos de la nariz. La boca queda oculta.
2. **Frente.** Traza una franja vertical de 0,18 studs en X = 0 desde el cuello hasta Y = 7,0. Divídela allí en dos ribetes que siguen el corte de los faldones. Mantén el pecho cubierto de lado a lado y dibuja los pliegues con planos oscuros triangulares grandes.
3. **Faldones.** Para cada mitad usa estos vértices (X absoluto / Y / Z) en orden. Refleja X para la otra mitad. Une los puntos con una malla o con triángulos de `WedgePart`. Desde el vértice exterior forma un panel lateral que regrese hacia la espalda. Evita que una pieza rígida una las dos piernas.

| Punto | X absoluto / Y / Z | Función |
|---|---|---|
| A | 0,00 / 7,00 / −1,38 | Inicio del corte |
| B | 2,48 / 7,12 / −1,09 | Cadera exterior |
| C | 4,43 / 5,03 / −0,84 | Pliegue lateral |
| D | 6,69 / 2,14 / +0,30 | Punta exterior levantada |
| E | 5,02 / 2,66 / −0,66 | Arco del bajo |
| F | 3,60 / 2,06 / −1,29 | Esquina interior |
| G | 1,26 / 5,00 / −1,51 | Retorno hacia la cintura |

4. **Espalda.** Cierra la superficie trasera desde la cintura hasta un arco que pase por Y = 3,40 en el centro y termine en las puntas D. Da a la tela una profundidad posterior de +1,38 arriba y +2,25 abajo. En el perfil se ve una cuña de forro granate. Desde abajo quedan visibles las dos suelas y el arco negro posterior.
5. **Nubes.** Calca en la textura de cada panel los lóbulos rojos y el borde claro de 0,09–0,13 studs. En el pecho sigue la diagonal ascendente hacia la derecha del dibujo. Corta el motivo en dos al llegar a la cremallera. En la espalda usa una única nube centrada y horizontal. Reparte los motivos restantes por la parte alta de ambas mangas y las caderas. Revisa la continuidad en las costuras desde los dos perfiles.

| Motivo | Centro aproximado en píxeles de la lámina | Ancho × alto en studs |
|---|---|---|
| Pecho, conjunto | 349 / 299 | 3,30 × 2,48 |
| Espalda | 936 / 308 | 3,12 × 2,14 |
| Caderas frontales | 235 / 447 y 446 / 447 | 1,70 × 2,16 cada una |
| Mangas frontales | 177 / 232 y 491 / 233 | 1,65 × 0,86 visibles |

## 05 · Reproduce el rostro y el cabello

1. Traza los rasgos en el espacio local de `Head`. Su plano frontal está en Z local = −1,08. Centra los ojos en X = ±0,63 e Y = +0,11. Cada abertura mide unos 0,62 × 0,29. Recorta el iris violeta con los párpados y dibuja dos o tres círculos concéntricos finos. Baja los extremos interiores de las cejas. Comprueba que la mirada mantenga su dureza sin brillo.
2. Coloca dos hileras de tres receptores negros cerca de la nariz. Usa X local = ±0,18, alturas locales −0,06 / −0,22 / −0,38 y diámetro de 0,11. Añade los puntos de las orejas junto a las sienes. Usa una textura facial para los trazos finos y relieve discreto en los receptores.
3. Crea el casquete naranja con un volumen de 3,10 × 1,22 × 2,70 centrado en (0 / 14,18 / +0,08). Abre la línea del pelo en V sobre la frente. Haz dos mechones que bajen junto a las orejas y deja despejado el centro de los ojos.
4. Modela la corona con cuñas de raíz ancha y punta afilada. Para el borde superior, sigue las puntas del frente en píxeles (248 / 133), (261 / 102), (283 / 106), (296 / 76), (316 / 92), (325 / 70), (337 / 91), (356 / 76), (356 / 101), (380 / 88) y (394 / 109). Introduce entrantes entre crestas. Usa naranja oscuro debajo de cada mechón y un plano claro sobre la arista superior.
5. Desde atrás añade tres filas escalonadas de mechones que terminan hacia abajo y cubren la nuca hasta el cuello. Desde arriba deben formar una estrella irregular de unos 4,5 studs de ancho. Gira la cabeza 8° a ambos lados para detectar roces con el cuello.

## 06 · Termina las manos y los pies

1. Al mirar el personaje de perfil debe verse una mano rectangular con una placa oscura fina y tres remaches en triángulo. Coloca dos arriba y uno abajo, con el eje perpendicular a la cara exterior. Une la placa y sus remaches a la mano para que roten juntos.
2. En cada espinilla superpón tres bandas de tela clara, con costuras oblicuas y una línea oscura vertical cerca del borde interior. Termina el pantalón morado sobre la venda con un pliegue grueso.
3. Separa suela, empeine y abertura delantera. La suela oscura mide unos 0,30 studs de alto. Deja cuatro grupos de dedos rectangulares visibles por pie, tal como se leen en el frente. Usa la vista inferior para igualar el largo de las dos plantas.

## 07 · Construye el halo detrás de la cabeza

Crea `HaloRoot` unido al torso. Coloca los centros de los cinco orbes respecto a O. La lámina muestra la pareja inferior más cerca del cuello que la pareja central. Conserva esa disposición. Las posiciones Z son de ensayo para dejar la cara libre desde ambos perfiles.

| Orbe | Centro en la imagen | X / Y / Z en studs | Diámetro |
|---|---|---|---|
| Superior | 325 / 42 | +0,14 / 16,69 / +1,90 | 1,44 |
| Medio, izquierda de la imagen | 195 / 119 | +3,86 / 14,49 / +1,56 | 1,50 |
| Medio, derecha de la imagen | 448 / 119 | −3,37 / 14,49 / +1,56 | 1,50 |
| Bajo, izquierda de la imagen | 219 / 194 | +3,17 / 12,34 / +1,34 | 1,44 |
| Bajo, derecha de la imagen | 428 / 195 | −2,80 / 12,31 / +1,34 | 1,44 |

1. Construye dos arcos oscuros detrás de los orbes. Usa como guía el centro (0,15 / 13,05 / 2,08) y radios aproximados de 3,66 y 3,07. Ajusta los extremos para unir visualmente los orbes bajos. El pelo tapa el tramo central inferior. Deja visible el espacio entre el aro exterior y la coronilla.
2. Traza dos varillas negras finas de 0,22 studs de grosor desde (±1,55 / 14,35 / +1,85) hasta (±3,02 / 17,38 / +2,03). Añade radios cortos tras los orbes laterales. En el perfil, las varillas deben quedar detrás del pelo y el cuello.
3. Para medir puedes poner cinco marcadores temporales. En la versión visual sustituye cada marcador por un `Attachment` con un disco negro texturizado orientado a cámara y un segundo emisor de borde violeta. Mantén el centro opaco y el filo estrecho. Prueba `LockedToPart = true`, velocidad 0,001, vida 1,5 s y 2 partículas/s por capa con fundido cruzado. Comprueba que sigan viéndose cinco centros al cambiar de cámara.

## 08 · Guarda la pose de referencia y el reposo

1. Conecta raíz → pelvis → torso → cabeza. Desde el torso articula hombro → codo → mano y desde la pelvis cadera → rodilla → pie. Separa los dos faldones y el panel posterior. Usa `Motor6D` en las articulaciones y `WeldConstraint` para los detalles rígidos de cada segmento.
2. Sitúa los hombros en (±2,25 / 10,01 / 0), codos en (±4,54 / 10,01 / 0), muñecas en (±6,74 / 10,01 / 0), caderas en (±1,30 / 7,00 / 0), rodillas en (±1,43 / 4,08 / 0) y tobillos en (±1,60 / 1,62 / −0,12). Escoge un marco mundial P en cada pivote. Calcula `C0 = Part0.CFrame:ToObjectSpace(P)` y `C1 = Part1.CFrame:ToObjectSpace(P)`.
3. Guarda `ReferenceT` con las manos a la altura del eje de las mangas. Desactiva colisión, contacto y consulta en los adornos. Comprueba que al doblar el codo 15° se muevan el remache y la manga inferior juntos.
4. **Reposo propuesto.** La lámina muestra brazos extendidos. Para el reposo crea una pose aparte. Con ejes de pivote paralelos a los del modelo, gira el hombro +X unos −63° en Z y el opuesto +63°. Adelanta ligeramente los codos y deja las manos libres de la falda. Si se cruzan con las puntas, acerca la tela al cuerpo y abre unos grados los brazos. Conserva siempre la pose en T original.
5. Crea un ciclo de 5 s. En 0 / 2,5 / 5 s coloca el torso en 0 / +0,06 / 0 studs y ajusta la cabeza en 0 / −0,8° / 0 de inclinación. Aplica interpolación suave. Los faldones pueden retrasarse 0,15 s y oscilar 1°. Usa `ReplicatedStorage.ThirdParty.spr` sobre un valor local que controle esa oscilación. Empieza con amortiguación 0,9 y frecuencia 1,5. Mantén quietas las plantas.

## 09 · Añade el aura roja y violeta

1. Aplica la skill **roblox-vfx de zriptic**. Lee `LESSONS.md` y las referencias `vfx-design`, `vfx-craft`, `vfx-motion` y `vfx-textures`. En **VFX Editor** ajusta por separado el borde de los orbes, las cintas rojas y los fragmentos. Deja un interruptor para comparar el mismo encuadre con el aura encendida y apagada.
2. Para las cintas usa `Beam` curvos con textura de pincel rasgado. Por cada lado empieza cerca de (±7,2 / 0,35 / +1,1), abre hasta (±7,8 / 5,8 / +0,6), recoge hacia (±5,0 / 8,8 / +1,5) y vuelve a salir detrás de los hombros a (±7,6 / 12,6 / +1,0). Haz que la última curva vuelva al aro. Refleja el recorrido con pequeñas diferencias de altura.
3. Superpón una franja carmesí de 0,28–0,52 studs, un hilo rosa de 0,05–0,09 y una capa violeta suave detrás. Prueba 20 segmentos por curva y una textura que avance lentamente. Deja despejados el rostro, el centro de la espalda y las suelas.
4. Dibuja fragmentos angulares negros con un solo filo rojo en varias orientaciones. Usa texturas de `ParticleEmitter` en grupos a ambos lados, tamaños de 0,35 a 1,25 studs y giro lento. Reparte unas 12–18 siluetas visibles como punto de partida. Reduce primero las partículas secundarias en móvil. Evita generar rocas físicas por fotograma.
5. Revisa un ciclo completo y congela el visor en 0 / 1,25 / 2,50 / 3,75 / 5 s. Si el brillo tapa un ojo o vuelve blanca una nube, baja primero la emisión. Mantén **RbxCameraShaker** desactivado durante el reposo para poder comparar vistas fijas. Renderiza el aura en cliente y limpia emisores y conexiones al retirar el modelo.

## 10 · Comprueba el parecido antes de entregar

Usa la misma altura de encuadre para frente y espalda. En un visor horizontal prueba una cámara a 78 studs del centro, FOV vertical de 14° y objetivo en (0 / 8,75 / 0). Para las tomas superior e inferior usa un vector vertical de cámara paralelo a Z y separa la plataforma temporalmente. En la cámara de juego prueba el desplazamiento (42 / 58 / 42) y FOV 32° de `CameraController`.

- [ ] **Frente.** Coinciden la mirada, el cuello, las dos mangas, la costura central y las puntas de tela. Los seis puntos nasales quedan visibles.
- [ ] **Espalda.** La nube está centrada, la nuca cubierta y el faldón trasero forma un arco. Se cuentan cinco orbes.
- [ ] **Ambos perfiles.** Las manos tienen tres remaches y la tela queda detrás de la pierna. El aro se separa de la cabeza.
- [ ] **Arriba y abajo.** Se reconoce la estrella naranja y la profundidad del halo. Ambas suelas quedan completas y paralelas.
- [ ] **Reposo.** Los puños evitan los faldones, las plantas permanecen apoyadas y el ciclo empalma sin saltos.
- [ ] **Cámara de juego.** A unos 200 px de altura siguen leyéndose cabello, ojos, cuello, nubes y arco. Prueba en PC y en el emulador móvil con el aura encendida y apagada.
- [ ] **Entrega.** Guarda el modelo editable, ambas poses, las seis capturas en T y una de reposo desde la cámara del juego. Indica qué simplificaciones hiciste y qué pruebas faltan.

**Archivos del proyecto.** Conserva `art/Characters/ChicoDeLaProfecia/Referencia.png` y exporta el modelo a `art/Characters/ChicoDeLaProfecia/ProphecyBoy.rbxmx`. Usa una escena local de ensayo. Sigue `AGENTS.md` y `GEMINI.md`, secciones 3 y 3.1. Si incorporas código al juego, el movimiento local corresponde a `src/client/Enemies/ProphecyBoy/` y el aura a `src/client/Controllers/VFX/Enemies/ProphecyBoyVFX.luau`. Mantén las pruebas de `tools/` fuera de los montajes de producción. Tras cambios en `src/` ejecuta `python build_rbxlx.py` y verifica salida 0.
