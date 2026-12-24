# Apariencia de Unión

BC_AntiMagic activa la apariencia BC_AntiMagic_AlterForm cuando su kit establece ActiveBuffId en DevilUnion. AntiMagicUnionAppearance conserva el Humanoid, las piezas físicas, los Motor6D, la espada del cliente y el estado de combate. Las 15 mallas alternativas se sueldan a las partes existentes, alineadas respecto a sus pivotes. La apariencia anterior se oculta temporalmente y se restaura al terminar el estado, morir o retirar el modelo del mundo.

La duración se obtiene del poder existente, incluida Unión Verdadera. No se modifican daño, enfriamientos ni inmunidades. La plantilla se reconstruye y precarga desde art/Skins/BC_AntiMagic_AlterForm usando CharacterModelBuilder.

Prueba local reproducible mediante `python tools/test_antimagic_union.py`. Abrir el UnionTest.rbxlx generado en Studio y ejecutar Play. Comprueba las 15 mallas soldadas, vida y posición conservadas, restauración, segunda activación, muerte y cancelación inmediata. El generador normaliza el nombre raíz de MeshData igual que build_rbxlx.py.

Prueba ejecutada en Roblox Studio con resultado `UNION_TEST expired request PASS; ALL PASS`. Se confirmaron activación, restauración, segunda activación, conservación de vida y posición, limpieza al morir y cancelación inmediata.

Build local completado con `python build_rbxlx.py`, código 0. No se publicó ni sincronizó el lugar. Queda pendiente la prueba de combate multijugador en el lugar compartido tras sincronizar los cambios autorizados.
