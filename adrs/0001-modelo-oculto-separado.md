# 0001. El infectado oculto usa un modelo propio, no una skin invisible

- **Estado:** aceptada
- **Fecha:** 2026-12-28
- **Issues:** #8 (descartado por ahora), #2 (lo tiene en cuenta)

## Contexto

Cada soldado tiene un infectado común oculto (`u.ent`) que lleva la IA, la vida y los impactos ([docs/modelo_animaciones.md](../docs/modelo_animaciones.md#cómo-se-compone-un-soldado)). No debe verse nunca: el desvanecido por distancia no basta, porque con la cámara a menos de ~25 u el motor lo dibuja igualmente.

Para eso usa `fs_soldier_oculto.mdl`: el mismo QC que `fs_soldier.mdl` (huesos, hitboxes, secuencias y grupos de cuerpo idénticos), pero con todos los materiales cambiados por `fs_invisible.vmt` (`$no_draw`). `generar_soldado.py` saca los dos modelos de ese QC.

El issue #8 proponía quitar el segundo modelo: el infectado oculto usaría `fs_soldier.mdl` con una skin extra (la 16) que tuviera todos los materiales en `fs_invisible`, y al morir pasaría a la skin 0 en lugar de cambiar de modelo. Así habría un modelo menos en el addon (unos 2,3 MB) y una compilación menos.

## Qué se comprobó

La versión con skin se implementó y se probó en el juego:

- Con daño normal, fuego y muerte por fuego funcionaba: el común aparecía con la skin 16, no se veía de cerca y al morir pasaba a la skin 0.
- Con golpes reales de hacha (bots solo con hacha contra un francotirador), la skin del común siguió en 16 en el servidor durante todo el combate. Al primer golpe fuerte el juego le puso heridas (`m_iRequestedWound1/2`) y le cortó un brazo, **y el brazo cortado se veía en el suelo con los materiales normales**. Jugando, el golpe con hacha también dejó ver al infectado oculto de pie.

Los trozos que arranca el cuerpo a cuerpo y las heridas los crea el cliente a partir del modelo del común, y no heredan la skin. Con el modelo antiguo no pasa, porque el modelo no tiene ningún material que se dibuje, se use la skin que se use.

El problema no se puede arreglar por script: el servidor ya tiene la skin correcta, y esas copias del cliente no la leen.

## Decisión

El infectado oculto sigue usando su propio modelo, `fs_soldier_oculto.mdl`, con todos los materiales sin dibujar. `Reveal` cambia el modelo a `fs_soldier.mdl` al mostrar la muerte. El issue #8 queda descartado mientras no haya otra forma de ocultar el común que también valga para lo que dibuja el cliente.

## Alternativas descartadas

- **Skin invisible en el modelo del soldado (#8):** deja ver los trozos cortados y el cuerpo herido.
- **Volver a poner la skin 16 en cada tick:** no cambia nada, porque la skin no llega a cambiar en el servidor.
- **Una sola entidad** (el común con las animaciones de superviviente, sin esqueleto ni cuerpo aparte): quitaría el problema de raíz, pero quedan por resolver la velocidad de las piernas, la puntería, las animaciones propias del común y el arma ([docs/modelo_animaciones.md](../docs/modelo_animaciones.md#una-sola-entidad)).

## Consecuencias

- El addon lleva dos modelos del soldado. Ocupan unos 2,3 MB más que uno, pero salen del mismo QC, así que un cambio de aspecto o de animaciones se hace una sola vez.
- Lo que se añada para el infectado oculto (por ejemplo, las secuencias de superviviente agachado de #2) va en el QC común y llega a los dos modelos.
- `Reveal` vuelve a usar `SetModel`. Funcionaba así antes de #8, sin problemas conocidos.
- Si en algún momento se pasa a una sola entidad, esta decisión deja de aplicar: el común sería el cuerpo visible.
