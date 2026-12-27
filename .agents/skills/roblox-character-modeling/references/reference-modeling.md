# Modelar desde una lámina de vistas

## Interpretar las referencias

Inspeccionar la imagen completa antes de recortarla o medirla. Distinguir vistas del cuerpo, detalles de accesorios y variantes de vestuario. Verificar qué perfil muestra cada lado: un arma o una hombrera pueden ser asimétricos. No reflejar automáticamente los detalles.

Tomar la altura del personaje como unidad relativa. Comparar línea del suelo, coronilla, barbilla, hombros, codos, cintura, cadera, rodillas y tobillos entre vistas. Para cabello, cuernos o sombreros registrar también la altura del cuerpo sin esos elementos.

Si las vistas son ortográficas y compatibles, alinearlas por suelo y altura y fijar una escala común. Mantener la proporción de cada imagen; no estirarla para forzar coincidencias. Si son perspectivas o dibujos inconsistentes, documentarlo y priorizar silueta y rasgos característicos. Una zona oculta se registra como inferida; preguntar cuando determine una parte importante del diseño.

Elegir una convención de ejes y anotarla. Confirmar la convención de exportación cuando exista un destino concreto; no aplicar rotaciones arbitrarias a una escena ya trabajada. Si no hay medida real, trabajar con escala relativa explícita en lugar de afirmar una altura real.

## Escoger la construcción

- **Cuerpo orgánico:** adaptar una malla base autorizada y apropiada a las proporciones, o construir secciones conectadas con volumen anatómico coherente. Evitar extremidades hechas únicamente con cilindros superpuestos en la entrega final, salvo que el diseño sea así.
- **Ropa:** dar espesor y separación suficientes donde se vean bordes; controlar cuellos, mangas y pliegues que definan la silueta. Modelar en geometría los detalles que cambien el contorno; reservar detalles finos de superficie para materiales si entran en alcance.
- **Cabello estilizado:** priorizar masas y mechones principales, dirección y perfil. Comprobar la nuca y la vista superior cuando sean relevantes. Mantener curvas o modificadores editables y convertir copias si la exportación lo exige.
- **Accesorios rígidos:** usar perfiles, extrusiones, curvas, biseles y simetría según la forma. Mantener componentes independientes cuando deban poder quitarse, cambiarse o colocarse después.

El objetivo de una base reutilizable es ahorrar construcción repetida, conservando las proporciones del personaje nuevo. No transformar todos los diseños en la misma anatomía. Evitar prometer que un script genérico produce escultura detallada automáticamente.

## Diseñar los scripts bpy

Inspeccionar escena, modo, unidades, nombres y datos compartidos antes de mutar. Usar acceso directo a datos cuando sea práctico; comprobar el contexto y `poll()` de los operadores necesarios.

Separar parámetros de proporciones de las operaciones geométricas. Dar nombres estables a los objetos y trabajar dentro de una colección propia. Al volver a ejecutar una etapa, actualizar o reemplazar únicamente sus objetos identificados; no borrar globalmente la escena ni duplicar accesorios en cada pasada. Si esa etapa ya tiene retoques manuales, trabajar sobre una copia y conservarlos.

Guardar checkpoints con nombres como `AssetId_Blockout_v001.blend` y `AssetId_Detail_v002.blend`. Resolver rutas desde el proyecto o argumentos explícitos, sin incrustar el directorio personal de una máquina. Conservar modificadores útiles sin aplicar y guardar una copia separada si se necesita una operación destructiva.

No crear un generador universal vacío para cumplir el flujo: escribir y reutilizar helpers cuando las formas concretas lo justifiquen. Las herramientas ya disponibles en `blender-core` deben inspeccionarse con `--list` y su ayuda antes de usarlas.

## Revisar el resultado

Usar encuadres comparables y una iluminación neutra. Revisar silueta con un material uniforme y luego colores básicos. Incluir vistas ortográficas frontal, trasera y laterales, más una perspectiva de tres cuartos; recortar detalles del rostro o accesorios cuando sea necesario.

Comprobar:

- Proporciones, profundidad, perfil facial, masas de cabello y asimetrías frente a las referencias.
- Inventario completo de accesorios y colocación en el lado correcto.
- Intersecciones visibles de ropa, manos, cabello y accesorios.
- Normales, caras degeneradas, geometría duplicada y zonas abiertas accidentales. Las superficies abiertas intencionales se documentan; no exigir que todo objeto sea cerrado.
- Densidad de malla donde cambie la silueta y superficies sin irregularidades involuntarias. Evitar eliminar detalle solo para reducir un conteo sin presupuesto acordado.
- Datos de materiales y texturas disponibles tras reabrir el archivo; empacar recursos o entregar rutas relativas resolubles según corresponda.

Priorizar correcciones por su impacto: silueta y proporciones, ubicación de accesorios, formas secundarias y detalles pequeños. Tras corregir una causa, repetir las vistas afectadas. Si una exportación forma parte del encargo, comprobarla en una escena nueva y no modificar la sesión principal para hacer esa prueba.
