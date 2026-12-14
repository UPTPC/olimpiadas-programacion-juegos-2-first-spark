# Tarea: Ajustes Escena 3D de El Serafín y Soporte de Mando 3D

Ejecuta estos 3 cambios puntuales en la escena/script del reino 3D (`test_3d_realm` / `serafin_cosmico_3d` o el script que controla el modo `[PODER PROHIBIDO - ALTERACIÓN DE REALIDAD 3D]`):

## 1. Eliminar la esfera roja placeholder del Núcleo/Serafín
- Localiza el `MeshInstance3D` (o `CSGSphere3D` / malla procedural roja/rosa) que renderiza la esfera sólida en el centro del jefe 3D (`NÚCLEO DE PLASMA/SERAFÍN`).
- Elimínalo o pon `visible = false` definitivamente para que solo se renderice el modelo 3D `.glb` de **El Serafín** sin la bola roja atravesándolo.

## 2. Escalar el modelo 3D de El Serafín ×3.0
- Multiplica por **`3.0`** la escala del nodo raíz del modelo `.glb` de El Serafín (`scale *= 3.0` o `Vector3(3.0, 3.0, 3.0)` respecto a su escala actual).
- Ajusta proporcionalmente su altura flotante (`position.y`) para que las alas inferiores no atraviesen el piso de neón, y amplía el radio de su `Area3D` / `CollisionShape3D` de impacto y del ataque `PULSO DE PLASMA` para que los cortes de `K-Setsúna` registren bien frente al tamaño ×3.0.

## 3. Habilitar soporte completo de Mando (Gamepad) en la zona 3D
- En `_physics_process` / `_unhandled_input` del controlador en primera persona 3D:
  - **Movimiento:** lee tanto teclado (`WASD` / flechas) como el **stick izquierdo** (`JOY_AXIS_LEFT_X`, `JOY_AXIS_LEFT_Y` con deadzone `0.20`).
  - **Cámara:** además del movimiento de ratón, permite rotar yaw/pitch con el **stick derecho** (`JOY_AXIS_RIGHT_X`, `JOY_AXIS_RIGHT_Y` con deadzone `0.20` y sensibilidad suave por `delta`).
  - **Acciones:** mapea el corte de `K-Setsúna` al botón principal de ataque del mando (`JOY_BUTTON_X` / `JOY_BUTTON_RIGHT_SHOULDER` / acción `attack`), Salto/Dash a `JOY_BUTTON_A` / acción `dash`, y salir al 2D a `JOY_BUTTON_B` / `JOY_BUTTON_START` (además de `ESC`).
  - **HUD inferior:** si hay un mando conectado (`Input.get_connected_joypads().size() > 0`), muestra los botones de mando equivalentes en la barra inferior de ayuda.

## Verificación
- Comprueba que no queden errores ni warnings nuevos en consola y confirma en 3 líneas los archivos modificados.