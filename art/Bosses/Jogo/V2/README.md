# Jogo V2 · Modelo y animación

La V2 se editó sobre una copia de Jogo.blend y conserva su esqueleto de 19 huesos. La pose de reposo es una T. El cuerpo mide 10 unidades, mira hacia −Y en Blender y tiene las suelas en Z = 0. El bastón conserva el pivote en la empuñadura.

[Editable](Jogo_V2.blend) · [Personaje FBX](Jogo_V2.fbx) · [Bastón FBX](Baston.fbx) · [Color del personaje](Jogo_Albedo.png) · [Color del bastón](Baston_Albedo.png)

![Jogo en tres cuartos](Tres%20cuartos.png)

[Frente](Frente.png) · [Perfil](Perfil.png) · [Espalda](Espalda.png) · [Rostro](Rostro.png)

## Animaciones en Blender 5.3

Selecciona el esqueleto **Jogo** y abre el **Editor de acciones** desde la hoja de tiempos. Selecciona la acción y ajusta el final del intervalo de reproducción al último fotograma de la tabla. Las cuatro acciones están guardadas en el archivo. La escena abre sin una acción activa para conservar la T. Para ver los huesos, activa las superposiciones con Mayús + Alt + Z.

| Acción | Intervalo a 30 fps | Uso | Vista |
| --- | --- | --- | --- |
| [Idle](Animaciones/Idle.fbx) | 1–91 | Respiración y oscilación de la capa en bucle | [Reposo](Idle.png) |
| [Caminar](Animaciones/Caminar.fbx) | 1–37 | Ciclo en el sitio. El juego controla el desplazamiento | [Paso](Caminar.png) |
| [Ataque](Animaciones/Ataque.fbx) | 1–43 | Puñetazo derecho. Extensión máxima alrededor del fotograma 19 | [Golpe](Ataque.png) |
| [Impacto](Animaciones/Impacto.fbx) | 1–25 | Retroceso al recibir daño y recuperación | [Reacción](Impacto.png) |

La acción de ataque funciona sin equipar el bastón. En Blender, mueve **Agarre** para colocar el accesorio de forma independiente. La articulación de cada extremidad es rígida por segmento. El paño de la espalda emplea pesos interpolados.

## Importación prevista en Roblox Studio

Descomprime todo el paquete. Importa **Jogo_V2.fbx** como personaje con esqueleto personalizado y comprueba en la vista previa una altura de 10 studs. Usa los cuatro archivos de **Animaciones** como clips sobre ese esqueleto. Conserva la carpeta junto a Jogo_Albedo.png para que las rutas relativas sigan funcionando. Importa **Baston.fbx** aparte cuando quieras equiparlo.

Se exportó con FBX Unit Scale, escala 1, Z Forward, Y Up y sin huesos terminales adicionales. El personaje y el bastón incluyen sus texturas. El color del personaje usa un atlas de 2048 × 2048 y el bastón una paleta de 128 × 128. Las caras de color uniforme reutilizan muestras de la paleta. Para pintarlas individualmente habrá que separar esas UV.

La configuración sigue las guías de [Blender y Studio](https://create.roblox.com/docs/art/blender), [exportación FBX](https://create.roblox.com/docs/art/modeling/export-requirements) y [animaciones en archivos separados](https://create.roblox.com/docs/art/modeling/specifications) de Roblox. La importación en Studio queda sin probar.

## Controles ejecutados en Blender

- El modelo original tenía 24 042 triángulos. La V2 exportada tiene 18 770 en ocho mallas. La mayor contiene 7088. El bastón pasó de 1646 a 1466 triángulos.
- Se revisaron las vistas frontal, lateral, trasera y de tres cuartos. Se comprobaron la T, las normales, la conectividad por pieza, el volumen orientado, los pesos y la respuesta de cada hueso.
- Se comprobaron los contactos geométricos entre las piezas en los 196 fotogramas de las acciones y en la pose T. El bastón se evaluó por separado. Este control detecta separaciones y no descarta todos los cruces posibles de ropa al animar.
- Se reimportaron los seis FBX en escenas limpias. Se comparó la geometría de la T y de tres fotogramas por acción con la del archivo editable. La desviación máxima fue inferior a 0,000006 unidades.

[Mediciones de las acciones](Controles.json) · [Resultados de reimportación](Reimportacion.json)
