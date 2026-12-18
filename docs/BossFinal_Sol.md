# Guía para Sol · Jefe final del reloj

Sol, construye en Roblox Studio un modelo 3D editable del personaje de la lámina adjunta. Usa el frente para medir, el retrato para el rostro, el perfil para separar las capas y la espalda para comprobar el pelo y las alas. Trabaja en modo edición. La entrega es una figura articulada en pose de reposo y un arma independiente. No cambies la IA, los ataques, la cámara de la partida ni los jefes existentes.

## 01 · Prepara la escena

1. Abre una copia de trabajo del lugar. Activa Explorer y Properties. En Windows, Ctrl+9 abre la Command Bar si vas a generar las piezas con Luau. Trabaja fuera de Play.
2. Crea en Workspace un Model llamado BossReloj_Estudio y otro llamado ArmaReloj. Usa un espacio vacío. Elige un punto O en el suelo entre los pies. Para probar en una base plana con superficie en Y = 0, usa O = (0, 0, 0).
3. El personaje mira hacia −Z. Desde la cámara frontal, +X se ve a la izquierda del dibujo. +Y es arriba y +Z va hacia la espalda. Todas las posiciones de esta guía se suman a O. Las medidas son finales en studs y los tamaños van en orden X × Y × Z. En los pares, usa s = +1 y s = −1. Por ejemplo, ±2,50 significa una pieza en X = 2,50 y otra en X = −2,50.
4. Crea HumanoidRootPart invisible de 2 × 2 × 1 en (0, 9, 0). Asígnalo como PrimaryPart y déjalo anclado para exhibición. Crea dentro del modelo las carpetas Rostro, Cuernos, Melena, Pecho, Manto, Alas y Relojeria. Mantén las partes móviles principales directamente bajo el Model.
5. Si usas código del proyecto, consulta las uniones y las funciones de construcción de src/server/VaelBuilder.luau. Su constructor ya aplica escala 3. Haz esta versión a escala 1 con las medidas siguientes. Evita escalarla otra vez o ejecutar el constructor de Vael encima de ella.

## 02 · Fija las proporciones antes de detallar

La lámina original mide 1672 × 941 px. Tomo 50 px por stud en la vista grande y el píxel (660, 920) como origen. Para calcar cualquier punto frontal usa X = (660 − px) / 50 e Y = (920 − py) / 50. El arma tiene su propio eje en px = 146. El retrato, el perfil y la espalda están a otras escalas. Las profundidades y las caras ocultas son estimaciones de modelado.

| Referencia frontal | Medida objetivo |
|---|---|
| Suelo a coronilla blanca | 16,00 |
| Suelo a puntas de cuernos | 17,50 |
| Suelo a aguja superior | 18,40 aprox. El borde recorta la punta |
| Extremos superiores de alas | X = +9,50 y −8,90 en la lámina. Usa ±9,20 para la base simétrica |
| Ancho de hombros con brazos | 6,50 aprox. |
| Centros de ojos, pecho y puños | Y = 15,08 / 12,60 / 8,32 |
| Ancho inferior de la capa | 15,60 aprox. |

Construye primero una maqueta gris con los volúmenes de la tabla. Usa Part de tipo Block, material SmoothPlastic, superficies lisas y bordes definidos. Orienta cada brazo en el plano XY siguiendo hombro, codo y puño. La posición de la tabla es el centro de cada pieza.

| Pieza | Centro local (X / Y / Z) | Tamaño (X × Y × Z) |
|---|---|---|
| Torso superior | 0 / 11,90 / 0 | 3,42 × 3,22 × 1,72 |
| Cintura | 0 / 9,66 / 0 | 2,46 × 1,50 × 1,40 |
| Cuello | 0 / 13,74 / 0 | 1,02 × 0,93 × 0,92 |
| Head | 0 / 14,98 / −0,12 | 1,26 × 1,62 × 1,22 |
| Brazo superior | ±2,38 / 12,05 / 0 | 1,68 × 2,48 × 1,66 |
| Antebrazo | ±2,98 / 9,72 / −0,18 | 2,04 × 2,46 × 1,90 |
| Puño cerrado | ±3,19 / 8,32 / −0,28 | 1,94 × 0,65 × 1,80 |
| Pierna oculta | ±1,04 / 4,85 / 0 | 1,65 × 8,40 × 1,44 |
| Pie | ±1,32 / 0,47 / −0,30 | 2,42 × 0,94 × 2,10 |

En el lado +X gira el brazo superior +11° alrededor de Z y el antebrazo +14°. Invierte los signos en el lado −X. La parte baja debe quedar más alejada del cuerpo. Inclina el puño igual que el antebrazo. Deja una ranura oscura entre ambos pies y cubre las piernas con la túnica. Mira la silueta desde lejos antes de continuar.

## 03 · Aplica la paleta de la imagen

Usa estos RGB como punto de partida. Se han tomado muestras de la lámina y se han ajustado algunos tonos para separarlos en 3D. Comprueba el resultado con la iluminación del mapa.

| Zona | RGB | Aplicación |
|---|---|---|
| Piel | 126, 123, 154 | Plano frontal de brazos, cara y pies |
| Sombra de piel | 104, 97, 131 | Planos laterales y bajo la mandíbula |
| Grietas y juntas | 13, 9, 19 | Líneas afiladas, sin brillo |
| Núcleo | 1, 0, 1 | Negro sólido |
| Cabello | 177, 179, 208 | Mechones principales |
| Luz del cabello | 219, 220, 244 | Crestas estrechas y puntas |
| Sombra del cabello | 108, 111, 156 | Interior y capa trasera |
| Cuernos | 21, 20, 30 | Facetas con juntas casi negras |
| Alas y túnica | 5, 3, 7 | Masa oscura principal |
| Pliegues | 26, 22, 39 | Segunda capa de tela y membranas |
| Aristas | 49, 47, 69 | Bordes de alas y pliegues iluminados |
| Plata fría | 109, 119, 153 | Aros y engranajes con filos 188, 202, 237 |
| Ojo | 53, 9, 34 | Hendidura vino muy oscuro |
| Cristal del arma | 169, 191, 223 | Aristas 218, 240, 255 y sombra 82, 111, 158 |

Usa SmoothPlastic para piel, pelo, tela y cuernos. Prueba Metal en la relojería, con Reflectance = 0. Si se oscurece demasiado usa SmoothPlastic y un segundo filo claro. Reserva Neon para fragmentos mínimos del arma. El pecho se lee como un hueco negro y los ojos apenas tienen color. Mantén la escena sin aura, humo, llamas ni iluminación violeta añadida.

## 04 · Construye las alas y el manto

1. Crea un pivote WingRoot por lado en (±1,48 / 12,54 / 2,65). Traza el borde superior pasando por (±3,22 / 13,65 / 3,05), (±5,68 / 16,78 / 3,82) y (±9,20 / 17,44 / 4,36). La última sección es casi horizontal y termina en una punta larga. Haz la raíz gruesa y afina hacia fuera.
2. Para la membrana superior une esos puntos con el siguiente borde de vuelta. En cada par se indica distancia al eje y altura. Aplica el signo del lado a la primera cifra. Sigue (8,24 / 16,95), (7,70 / 14,00), (7,27 / 15,00), (6,55 / 12,65), (7,28 / 11,40), (8,95 / 9,00), (7,80 / 9,55), (6,12 / 10,65), (4,40 / 10,10) y vuelve a la raíz. Triangula por tramos con WedgePart. Mantén el centro de la membrana de 0,30 a 0,50 studs más atrás que las costillas. Deja muescas abiertas al fondo.
3. Añade en cada lado una caída inferior desgarrada que arranque en (±3,10 / 10,50 / 3,06), pase por (±6,00 / 8,75 / 3,70) y termine en tres picos a (±8,20 / 6,90), (±7,40 / 2,30) y (±5,68 / 4,32). Separa las puntas con cortes profundos. Desde atrás se debe ver un par de alas con varios lóbulos. Cambia dos o tres roturas en un solo lado para evitar una simetría perfecta.
4. Construye una falda central negra con paneles desde Y = 11,40 hasta el suelo. A Y = 10 / 6 / 3 / 0 usa semianchos de 1,30 / 2,70 / 4,60 / 7,80. Separa el borde frontal en Z = −1,20 a −1,70 y la cola trasera en Z = +1,20 a +4,50. El perfil debe ensancharse hacia atrás a ras del suelo.
5. Superpón tres capas de jirones, con 6 a 8 paneles por capa. Alterna acabados en Y = 0,05 / 0,80 / 2,10 / 3,40. Haz dos aberturas sobre los pies. Añade una franja violeta apagada en un lado de cada tercer pliegue. Conserva la zona negra central continua del pecho hasta los pies.

## 05 · Modela el pecho y los brazos de piedra

1. Coloca en el pecho un disco negro de diámetro 0,76 y grosor 0,10, centrado en (0 / 12,60 / −0,98). Para un Cylinder de Roblox usa Size = (0.10, 0.76, 0.76) y rota 90° en Y. La cara circular se debe ver de frente.
2. Rodea el disco con 14 a 18 cuñas irregulares de piel clara. Alterna radios de 0,46 y 0,68 en el borde interior. Alarga las superiores hasta las clavículas, las laterales hasta las axilas y las inferiores hasta Y = 9,72–11,12. Deja pequeñas separaciones negras entre ellas. El punto más bajo debe parecer una astilla larga.
3. Traza unas 24 grietas desde el círculo hacia fuera. Divide cada línea en 2 o 3 tramos angulosos. Reduce el ancho de 0,065 a 0,018 y bifurca una de cada tres. Sigue la superficie de cada placa, dejando 0,012 studs sobre ella para evitar parpadeos. Repite el patrón vertical en el cuello.
4. Rodea hombros, codos y puños con bandas negras de 0,10–0,16 de alto. Añade 3 o 4 fisuras oblicuas por cara frontal y continúa algunas por los costados. En la parte inferior de los puños usa dos ranuras negras transversales. Conserva las manos macizas y cerradas. No añadas dedos abiertos ni guantes de caballero.

## 06 · Ajusta cara, expresión y cuernos

1. Conserva la mandíbula cuadrada y eleva la barbilla unos 5°. Usa el retrato como referencia de expresión. Trabaja en coordenadas locales de Head para que todos los rasgos sigan al cráneo. Su frente está en Z local = −0,61.
2. Cada cuenca es una cuña negra ancha de 0,50 × 0,19 × 0,04 centrada en (±0,32 / 0,10 / −0,63). Gira +12° en Z el lado +X y −12° el opuesto. Los extremos interiores quedan más bajos, cerca de la nariz. Inserta en cada cuenca una línea color vino de 0,27 × 0,035 × 0,02 en Z = −0,66. Evita esclerótica blanca y pupilas redondas.
3. Dibuja dos grietas descendentes bajo cada ojo, una corta de 0,23 y otra quebrada de 0,45. Forma la nariz con una arista mínima. Para la boca usa dos trazos negros de 0,15 unidos en el centro a Y local = −0,27 y con las comisuras 0,025 más abajo. Deja la expresión fría y cerrada.
4. Construye los cuernos con esta línea central en coordenadas del modelo, desde la sien hasta la punta. Refleja X. El último valor es el diámetro, no el radio.

| X absoluto | Y | Z | Diámetro |
|---|---|---|---|
| 0,47 | 15,45 | −0,06 | 0,58 |
| 0,91 | 15,72 | −0,10 | 0,61 |
| 1,20 | 16,09 | −0,06 | 0,52 |
| 1,24 | 16,46 | 0,04 | 0,40 |
| 1,06 | 16,81 | 0,12 | 0,26 |
| 0,89 | 17,13 | 0,14 | 0,15 |
| 0,99 | 17,50 | 0,08 | 0,025 |

Divide cada recorrido en 9 a 12 segmentos facetados. Usa cuñas para afinar el extremo y una junta estrecha casi negra entre segmentos. El perfil frontal abre hacia fuera, gira hacia dentro y termina apuntando arriba. Deja visible la aguja del halo en el espacio entre ambos cuernos.

## 07 · Construye la melena por capas

1. Haz una coronilla de 1,58 × 0,44 × 1,55 con la parte más alta en Y = 16,00. Marca una raya central en V. Deja libres la frente central, ambos ojos y el hueco del pecho.
2. Usa los recorridos de la tabla como ejes de mechones. Cada punto se expresa como (X absoluto / Y / Z). Refleja X, luego varía la última punta de cada lado entre 0,15 y 0,35. Usa 4 a 6 tramos por mechón y une las secciones con cuñas. Los extremos deben afinarse en punta.

| Capa | Recorrido de un mechón guía |
|---|---|
| Flequillo | (0,08 / 15,96 / −0,63) → (0,65 / 15,35 / −0,77) → (0,84 / 14,38 / −0,67) → (1,58 / 13,34 / −0,45) |
| Lateral | (0,50 / 15,65 / 0) → (1,53 / 13,99 / 0,17) → (4,42 / 12,97 / 0,72) → (5,14 / 11,80 / 0,82) → (4,78 / 11,21 / 0,68) |
| Exterior | (0,83 / 14,68 / 0,39) → (2,82 / 12,56 / 1,30) → (5,72 / 10,86 / 1,35) → (6,88 / 8,25 / 1,12) → (6,25 / 7,60 / 1,03) |
| Interior | (0,65 / 15,06 / 0,65) → (2,87 / 12,34 / 1,45) → (4,78 / 9,16 / 1,60) → (4,10 / 6,44 / 1,95) → (4,52 / 4,90 / 1,87) |
| Espalda | (0,24 / 15,84 / 0,62) → (0,84 / 13,10 / 1,72) → (1,32 / 9,14 / 2,53) → (1,00 / 5,78 / 2,95) → (0,40 / 3,08 / 3,20) |

3. Construye 2 flequillos, 4 mechones laterales por lado y 9 a 13 mechones traseros en abanico. Da anchos de 0,22–0,40 en la raíz, 0,55–1,10 en la zona media y 0,03 en la punta. En la espalda alterna terminaciones a Y = 3,08 / 4,20 / 5,50 / 6,60. El central es el más largo.
4. Añade un plano claro estrecho sobre las curvas que miran arriba y uno lavanda en la cara inferior. Deja huecos entre los bucles laterales. En vista posterior el pelo tapa casi todo el torso, pero se ven los engranajes exteriores, los extremos de las alas y el manto por debajo.

## 08 · Arma el halo y la relojería

1. Crea el centro del halo en (0 / 14,87 / 2,20). Debe quedar detrás de la cabeza, por delante de las alas y casi paralelo al plano de la cara. Haz un aro de radio 2,88 con ancho 0,20 y otro de radio 2,02 con ancho 0,075. Déjalos huecos. Añade al aro mayor dos filos claros finos.
2. Para un aro de radio r y N segmentos usa bloques tangentes. Para i desde 0 hasta N−1 aplica a = 2πi/N. Cada bloque mide (2r × tan(π/N) + 0,01) × ancho × fondo. Colócalo con centro + (r cos a / r sin a / 0) y rotación Z = a + 90°. Usa 48 segmentos para el principal y 32 para el interior.
3. Distribuye 12 marcas radiales cada 30°. Alarga las cuatro cardinales y coloca una lanza vertical arriba hasta Y = 18,40. El radio inferior y parte de los aros quedan ocultos por la melena. Conserva esa oclusión.
4. Crea las ruedas de la tabla. Las posiciones corresponden al centro. El radio corresponde al aro sin contar los dientes. Usa un aro abierto, un cubo central oscuro con borde plateado, radios finos y dientes rectangulares exteriores. No rellenes los huecos entre radios.

| Par | Centros (X / Y / Z) | Radio | Radios / dientes |
|---|---|---|---|
| Satélites junto al halo | ±3,58 / 15,18 / 2,52 | 0,73 | 6 / 8 puntas |
| Ruedas grandes sobre las alas | ±6,16 / 10,90 / 2,32 | 1,04 | 8 / 16 |
| Ruedas bajas | +7,92 / 8,50 / 2,60 y −5,94 / 7,80 / 2,60 | 0,72 y 0,57 | 6 / 12 |

5. Añade a cada satélite una varilla vertical con dos rombos y una estrella de cuatro puntas en Y = 17,44. Para las ruedas grandes usa dientes de 0,20 × 0,24 × 0,15 con el eje largo radial. Distingue los dientes con un filo frío en una sola cara. Alterna el metal claro del halo con gris oscuro en las ruedas de las alas.

## 09 · Construye el arma por separado

La ilustración muestra el arma vertical aislada a la izquierda. Guarda la pose del personaje con las manos vacías. Para la vista de conjunto sitúa el eje del arma en X = +10,28 y Z = 0. Usa el mismo suelo. Las alturas siguientes se miden desde ese suelo.

1. Crea una raíz invisible llamada Grip en (10,28 / 10,80 / 0) y asígnala como PrimaryPart de ArmaReloj. Crea un asta oscura de diámetro 0,24 desde Y = 5,82 hasta 16,82. Añade dos filos plateados longitudinales, abrazaderas en Y = 8,50 y 9,90 y un remate triangular arriba. Conserva libre el tramo largo entre las dos ruedas. Suelda las piezas del arma a Grip.
2. Centra la rueda superior en Y = 14,76, con radio 1,12, 8 radios y puntas hasta radio 1,42. Interrumpe el asta en la parte hueca para ver el fondo entre radios. Añade una rueda de unión de radio 0,50 a Y = 6,26 y un rombo hueco encima.
3. Centra el reloj grande en Y = 4,12. Usa una esfera circular negra plana de radio 1,43 dentro de un bisel doble de radio exterior 1,65. Pon 12 marcas horarias plateadas, pequeñas divisiones intermedias y un remache central. La aguja larga apunta a las 12 y la corta hacia las 4. Adelanta cada capa 0,025 en dirección −Z para que no parpadee.
4. Forma dos hojas de cristal azul pálido alrededor de los lados y la mitad inferior. En coordenadas relativas al eje del arma coloca las puntas en (±1,32 / 6,55), (±2,30 / 3,90), (±1,82 / 2,62), (±1,12 / 1,75) y (0 / 0,10). Usa cuñas superpuestas con caras azules, sombras frías y filos casi blancos. Mantén visible la esfera completa. Ancho máximo 4,60 y altura total aproximada 16,72.

## 10 · Une las piezas y comprueba la réplica

1. Durante el montaje puedes anclar las piezas. Al terminar deja anclada solo la raíz de cada modelo de exposición. Une con WeldConstraint los detalles rígidos a su soporte. Para adornos usa Massless = true, CanCollide = false, CanTouch = false y CanQuery = false. Mantén seleccionables las piezas principales.
2. Usa Motor6D de raíz a torso, de torso a cabeza, brazos, piernas, raíces de alas, melena trasera y halo. Une cada antebrazo a su brazo y el puño al antebrazo. Los cuernos y el flequillo siguen a Head. Las ruedas grandes siguen a sus alas y los satélites al halo. No pongas un WeldConstraint cruzando una articulación móvil.
3. Para conservar la pose al colocar un Motor6D, elige un CFrame mundial P en la articulación. Usa Part0 = padre, Part1 = hijo, C0 = padre.CFrame:ToObjectSpace(P) y C1 = hijo.CFrame:ToObjectSpace(P). En los hombros usa P en (±1,68 / 13,02 / 0) y en los codos en (±2,66 / 10,84 / −0,10). Al rotar el brazo 10° el puño y sus grietas deben acompañarlo.
4. Revisa el modelo con cámara frontal desde −Z, perfil desde +X y espalda desde +Z, apuntando a (0 / 9,20 / 0) respecto de O. Para reducir perspectiva prueba una distancia de 85 studs y FOV vertical de 14° en un visor horizontal. Para el retrato apunta a (0 / 15 / 0) desde 22 studs. En la cámara del juego revisa también el desplazamiento (42 / 58 / 42) y FOV 32° de CameraController. Restaura cualquier cambio local del visor.
5. De frente verifica que el hueco del pecho, las dos líneas de ojos, el espacio entre los cuernos y las aberturas de los pies sigan visibles. De lado comprueba que la cara quede por delante del pelo y las alas detrás de los engranajes. Desde atrás revisa la cascada central de pelo y la cola del manto. Si una capa atraviesa otra, corrige primero Z.
6. Reduce la vista hasta que la figura mida unos 200 px de alto. Deben distinguirse la melena blanca, la corona circular, la silueta rota de las alas, el pecho negro y los dos puños. Si se pierde una forma, corrige su contorno y el contraste antes de añadir detalle. Ajusta las alturas principales con una tolerancia de 0,15 studs y los extremos de las alas de 0,35.
7. Guarda los dos modelos separados en ReplicatedStorage.Assets.Bosses, con nombres nuevos. Conserva una copia de trabajo en un lugar de prueba para inspección. Entrega capturas de frente, perfil, espalda, retrato y vista del juego, además de una del arma aislada. Indica qué piezas se simplificaron. No sustituyas Vael ni conectes el modelo a una ronda sin una tarea de integración aparte.

## Referencias técnicas

El patrón de articulaciones del proyecto está en src/server/VaelBuilder.luau. La ubicación de los modelos está definida en src/shared/AssetRegistry.luau. La vista de juego se consulta en src/client/Controllers/CameraController.luau.

- [Interfaz y Command Bar de Studio](https://create.roblox.com/docs/studio/overview)
- [Formas de Part](https://create.roblox.com/docs/reference/engine/enums/PartType)
- [Uniones rígidas con WeldConstraint](https://create.roblox.com/docs/reference/engine/classes/WeldConstraint)
- [Articulaciones Motor6D](https://create.roblox.com/docs/reference/engine/classes/Motor6D)
