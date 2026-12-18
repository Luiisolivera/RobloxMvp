# Megicula en Roblox Studio

Al jugar la Mazmorra de Maná, el servidor crea una instancia en `Workspace.ActiveEnemies.Megicula` al entrar a la ronda 3. Para inspeccionarla o guardarla como modelo durante la edición, ejecuta este bloque en la Command Bar del lugar local y cambia las coordenadas si usas otro mapa. Elige una posición encima de un suelo horizontal con colisión, con espacio libre para las alas.

```luau
local factory = require(game.ServerScriptService.Server.Megicula.Model)
local boss = factory.build(Vector3.new(0, 14, 148))
boss.Parent = workspace
game:GetService("Selection"):Set({boss})
```

La copia creada en edición sirve para probarla de forma aislada con Play. Para probar la progresión completa usa el lugar generado y entra por la Grieta. Crear una copia en edición y luego jugar la mazmorra en ese mismo lugar genera dos encuentros independientes.

## Árbol del modelo

La figura mide aproximadamente 12,5 studs en reposo. Las botas flotan alrededor de 3 studs sobre el suelo. Cada pieza visible es hija directa del modelo. Las piezas rígidas contienen un WeldConstraint y las articuladas un Motor6D llamado como la pieza con el sufijo Motor.

```text
Megicula (Model, etiqueta CurseQueen)
├── HumanoidRootPart (Part invisible 4 × 6 × 3, PrimaryPart)
│   ├── Hover, Cast (Attachment)
│   ├── Death (Attachment) → Burst (ParticleEmitter)
│   ├── Levitation (AlignPosition)
│   └── Facing (AlignOrientation)
├── Humanoid, Brain (Script), Settings (ModuleScript)
├── Bodice, Hair, WingL, WingR, Layer1…3 (Part con Motor6D)
├── TailL1_1…TailL1_4, TailL2_1…TailL2_4 y equivalentes R (Part con Motor6D)
├── Head, Neck, Corset, CorsetV, Lace, Brooch (Part)
├── ThirdEye (Part) → PointLight
├── Eye, Iris, Brow, Pupil, Lash, Bang, Lock, Horn, HornJoint (Part)
├── Arm, UpperSleeve, Bell, Cuff, Hand, Boot, Pleat, Hem (Part)
├── WingRib, Claw, Vein (Part)
├── Ear, Membrane, Toe, Torn (WedgePart)
└── AttackEffects (Folder durante el combate)
    ├── DecadentWorld → ActiveZone (cilindro)
    ├── ZoneLimit, SwarmAim, WingCone (Part con Attachments y Beams)
    ├── CurseBolt (Part con dos Attachments y un Trail)
    └── BloodCore (Part)
```

StarterPlayerScripts.Client.MegiculaMotion anima las articulaciones y crea Workspace.CurseAura con partículas. Para exportar a otro lugar, copia también ese LocalScript a StarterPlayerScripts y conserva la etiqueta CurseQueen. En este juego PlayerMovement combina la lentitud con los demás efectos de movimiento.

El HUD de la mazmorra y las recompensas viven en GameServer.

## Ajustes y comprobación

Edita Settings en ServerScriptService.Server.Megicula antes de iniciar la partida. HeroDamageScale multiplica el daño de los kits de este juego contra Megicula. Con el valor 500, un golpe de 20 puntos quita 10.000 PV. Con 1 se usa el daño nominal.

1. Completa las dos primeras salas, pasa por la tienda y entra a la tercera. Comprueba el nombre, los 2.500.000 PV y la oscilación vertical.
2. Entra y sal del anillo. Aparece el disco tras 1,5 segundos. Dentro aplica daño cada 0,5 s durante 4 s y limita la velocidad a 9 studs/s. Salir libera la lentitud.
3. Observa el abanico de cinco líneas y esquiva la ráfaga de cinco proyectiles. Coloca una pared con CanQuery activo para comprobar que intercepta el ataque.
4. Durante el cono, cruza el borde antes del impacto. Dentro del sector se aplican daño y empuje.
5. En Studio, con dos clientes y latencia simulada, acerca a un jugador y deja al otro en el lobby. Comprueba objetivo, daño y exclusión del lobby. Repite con ambos en la arena.
6. Para verificar la muerte sin agotar toda la barra, en la Command Bar del servidor durante Play ejecuta `workspace.ActiveEnemies.Megicula.Humanoid:TakeDamage(2500000)`. Comprueba el desvanecimiento, la entrega única por participante y el botón de regreso al lobby.
