# Micro-Parche de Balance y Herramienta Tester (Fase 5.1)

## 1. Ajuste de Tiempo de Carga del Golem Sólido (`golem_solido.gd`)
- En la máquina de estados del **Golem Sólido**, incrementar la duración del estado `TELEGRAPH` (anticipación/carga antes de embestir o golpear) en **`+0.5 segundos`** (pasando de `0.65s` a `1.15s` totales).
- Mantener el seguimiento direccional hacia `player.global_position` durante esa carga para dar al jugador una ventana justa de reacción para esquivar con el Dash hacia su punto débil trasero.

## 2. Botón / Atajo Tester de Visión Total del Minimapa (`hud.gd` / `game_state.gd`)
- Añadir un modo de depuración rápido para pruebas de generación de mapa:
  - Crear un botón discreto en la esquina superior derecha junto al minimapa con el texto **`[TEST: REVELAR MAPA]`** (con `mouse_filter = Control.MOUSE_FILTER_STOP` solo en ese botón) y vincularlo también a la tecla **`F1`**.
  - Al activarlo/alternarlo (`debug_reveal_map = !debug_reveal_map`), el minimapa dibuja **todas las salas generadas del piso** aunque tengan `visited == false`, mostrando claramente:
    - La **Sala 0** (Cian/Blanco).
    - Las **Salas Normales** y sus conexiones/pasillos (Gris).
    - Las **Salas Chill** (Verde esmeralda).
    - La **Sala del Jefe** (Rojo/Dorado).
    - La **distancia (`distance`)** en número pequeño sobre cada cuadro del minimapa para verificar la ramificación y los callejones sin salida.