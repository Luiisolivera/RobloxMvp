---
name: roblox-ability-video
description: Redacta prompts para Google Flow con tiempos y referencias visuales de los modelos 3D de personajes jugables de SalvandoDimensiones. Úsala cuando el usuario pregunte cómo debería verse en video una ulti, habilidad, pasiva o ataque básico, por ejemplo «¿Cómo se vería la ulti de JJK_Limitless?».
---

# Prompts de habilidades de Roblox para Google Flow

Entrega por defecto un prompt en español listo para pegar en Google Flow. Describe una demostración desde la cámara del jugador salvo que el usuario pida otro encuadre, orientación o idioma.

## Identifica la habilidad y su ejecución

1. Lee `docs/agent-guides/README.md`. Resuelve el nombre visible o ID del héroe en `src/shared/Definitions/Characters/` y confirma el nombre, el ID y el slot de la habilidad. «Ulti» corresponde a `Ultimate`. Si hay rangos con diferencias visibles y el usuario no indica uno, usa el rango 1 como referencia y decláralo.
2. Sigue `KitModule` hasta `src/server/Services/Combat/Kits/` para comprobar cómo sucede la habilidad. Busca su ID y los eventos del kit en `src/client/Controllers/VFXController.luau` y sigue los módulos de VFX, animación o cámara conectados allí. Usa las definiciones para los parámetros, el kit para la lógica y el cliente para lo que se dibuja en pantalla. Si hay discrepancias, describe lo que ejecuta el código aplicable y señala la diferencia cuando afecte al guion.
3. Extrae carga, lanzamiento, viaje, impactos, duración y disipación cuando existan. Si el tiempo depende de distancia, rango o contacto, declara el supuesto y distingue un cálculo aproximado de un valor explícito. Usa `alcance / velocidad` solo si el proyectil viaja a velocidad constante y se muestra todo su recorrido. Si faltan datos, marca los tiempos y elementos inventados como propuestas. Pregunta solo si no puedes resolver la identidad de la habilidad o si falta una decisión que cambie sustancialmente el video.
4. Para proponer VFX nuevos, consulta `docs/agent-guides/roblox-vfx/LESSONS.md` y las referencias pertinentes de esa guía. Usa esa lectura para orientar la descripción visual.

## Usa el personaje existente en Flow

- Indica qué personaje o skin seleccionar en el proyecto de Flow. Si conoces el nombre exacto allí, usa `@NombreDelRecurso` en el prompt. Si solo conoces el ID de Roblox, da el nombre y el ID fuera del prompt e indica que se seleccione el personaje o ingrediente correspondiente. En ese caso escribe «el personaje de referencia adjunto» dentro del prompt.
- Prioriza el personaje que ya está guardado en Flow. Si allí hay imágenes o videos del modelo 3D, úsalos como ingredientes visuales. Si el usuario solo dispone del archivo del modelo, un render o una captura del personaje entero sobre fondo sencillo sirve como ingrediente. Consulta la [guía de referencias de Flow](https://support.google.com/flow/answer/16353334) si necesitas comprobar la interfaz.
- Pide conservar la silueta, las proporciones, la cara, el pelo, la ropa, los colores y el estilo 3D de la referencia a lo largo del clip. Coloca la luz del efecto y las partículas de modo que el personaje y la dirección del ataque sigan siendo legibles.

## Escribe el prompt

- Antes del bloque copiable, indica qué referencia seleccionar y la duración objetivo. Declara el rango y los supuestos de grabación que afecten a la escena. Dentro del bloque, describe el sujeto, el entorno, el encuadre, el movimiento de cámara y la acción en orden cronológico con tiempos desde `0,00 s`.
- Para cada fase visible, indica qué hace el personaje, la forma y el color del efecto, dónde nace, cómo se mueve y qué ocurre al final. Para una pasiva, muestra una ventana representativa. Identifica fuera del prompt qué poses, encuadres o reacciones son propuestas.
- Trata los tiempos del prompt como objetivos de dirección. Si la duración disponible en Flow es mayor que la habilidad, añade una pausa de entrada o de salida y conserva el ritmo del ataque salvo indicación del usuario. Revisa las [duraciones compatibles](https://support.google.com/flow/answer/16352836) si importa una duración específica. Explica fuera del prompt cualquier margen o ajuste de montaje.
- Cierra con enlaces a los archivos del juego que sustentan los tiempos y el comportamiento.

## Ejemplo para Google Flow

**Referencia en Flow** — Selecciona el personaje o ingrediente del modelo 3D del Hechicero del Infinito (`JJK_Limitless`). **Duración objetivo** — 3 s. Ejemplo de rango 1 con cámara isométrica y dos enemigos alineados como puesta en escena.

```text
Demostración de la ulti Púrpura en una toma continua, con cámara isométrica desde detrás y a un lado. Usa el personaje de referencia adjunto y conserva su silueta, proporciones, rostro, pelo, vestuario y acabado 3D durante todo el clip. Encuadra al héroe y el corredor de una arena sencilla, con dos enemigos alineados hacia el fondo.
0,00–0,75 s. Una esfera azul y una roja aparecen delante del héroe, a ambos lados de un pequeño núcleo violeta. Las dos se contraen al converger mientras el núcleo crece.
0,75–2,04 s. Una sacudida breve de cámara marca el lanzamiento. Una gran esfera violeta con centro lila avanza recto, atraviesa a los dos enemigos y deja pulsos violetas que se expanden a su paso.
2,04–3,00 s. La esfera se desvanece al llegar al fondo, la estela se apaga alrededor de los 2,4 s y el encuadre sostiene al héroe y el corredor hasta el final.
```

La carga es de 0,75 s y el vuelo a alcance máximo dura aproximadamente 1,29 s (90 studs a 70 studs/s). Los últimos 0,6 s son margen de montaje. Verifica los valores en el código vigente al responder.
