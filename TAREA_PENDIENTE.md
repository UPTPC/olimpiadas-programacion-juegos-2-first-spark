# SOPORTE COMPLETO DE MANDO (GAMEPAD) — LA CAÍDA DEL CENTINELA

> **Instrucción para el agente:** Implementa soporte nativo completo para **mando/gamepad** (compatible con controles Xbox, PlayStation y genéricos USB/Bluetooth en Godot 4) coexistiendo de forma fluida con **teclado y ratón**. Haz cambios quirúrgicos únicamente en los scripts de entrada, jugador, cámara/HUD y menús UI. No modifiques `stats_referencia.md` en este paso (se actualizará en el siguiente bloque). Al finalizar, valida que todos los `.gd` compilen con `0` errores.

---

## 1. Registro Centralizado de Acciones (`InputMap` en AutoLoad / `game_state.gd`)
* Crea o actualiza en el AutoLoad principal (`game_state.gd` o un helper limpio llamado desde `_ready()`) la configuración automática de `InputMap` con **deadzone `0.20`** para que funcione en cualquier mando sin depender solo de editar `project.godot` manualmente:
  * **Movimiento (`move_left`, `move_right`, `move_up`, `move_down`):** Teclas `WASD` + Flechas + **Joystick Izquierdo (`JOY_AXIS_LEFT_X / LEFT_Y`)** + **Cruceta D-Pad (`JOY_BUTTON_DPAD_*`)**.
  * **Apuntado (`aim_left`, `aim_right`, `aim_up`, `aim_down`):** **Joystick Derecho (`JOY_AXIS_RIGHT_X / RIGHT_Y`)** con deadzone `0.22`.
  * **Ataque básico (`attack_basic`):** Clic Izquierdo / `J` / `Z` + **Botón Sur (`JOY_BUTTON_A` — `X` en PS / `A` en Xbox)** o **Gatillo Derecho (`JOY_AXIS_TRIGGER_RIGHT > 0.5`)**.
  * **Dash (`dash`):** `Shift` / `Espacio` / `K` + **Botón Este (`JOY_BUTTON_B` — `○` en PS / `B` en Xbox)** o **Bumper Derecho (`JOY_BUTTON_RIGHT_SHOULDER` — `R1`/`RB`)**.
  * **Destello Negro (`black_flash`):** Clic Derecho / `E` / `L` + **Botón Oeste (`JOY_BUTTON_X` — `□` en PS / `X` en Xbox)** o **Gatillo Izquierdo (`JOY_AXIS_TRIGGER_LEFT > 0.5`)**.
  * **Reflejo del Vacío / Habilidad Especial (`void_reflection`):** `Q` / `R` + **Botón Norte (`JOY_BUTTON_Y` — `△` en PS / `Y` en Xbox)**.
  * **Mirada del Prisma / Defensa (`prism_gaze`):** `F` / `C` + **Bumper Izquierdo (`JOY_BUTTON_LEFT_SHOULDER` — `L1`/`LB`)**.
  * **Interactuar / Confirmar (`interact` / `ui_accept`):** `E` / `Enter` + **Botón Sur (`JOY_BUTTON_A`)**.
  * **Pausa / Volver (`pause` / `ui_cancel`):** `Esc` + **Start (`JOY_BUTTON_START`)** para pausar y **Botón Este (`JOY_BUTTON_B`)** para cerrar submenús.

---

## 2. Control Híbrido Inteligente en Rym (`player.gd`)
* **Detección automática de dispositivo activo (`active_input_device`):**
  * Si se mueve el ratón o se pulsa una tecla, el modo activo pasa a `KEYBOARD_MOUSE` (apuntando hacia `get_global_mouse_position()`).
  * Si se mueve un joystick (`abs(value) > 0.20`) o se pulsa un botón del mando, el modo activo pasa a `GAMEPAD`.
* **Movimiento analógico suave:** Usa `Input.get_vector("move_left", "move_right", "move_up", "move_down")` para permitir caminar despacio o correr al máximo según cuánto se incline el stick izquierdo.
* **Sistema de apuntado en modo `GAMEPAD`:**
  1. Si el **Joystick Derecho** supera la deadzone (`aim_vec.length() > 0.22`), Rym apunta sus cortes, proyectiles y dashes en la dirección exacta de `aim_vec` (mostrando además un discreto indicador/retícula direccional alrededor de Rym para que el jugador vea hacia dónde apunta).
  2. Si el Joystick Derecho está en reposo, Rym apunta automáticamente en la **última dirección de movimiento** (`last_facing_dir`), permitiendo jugar cómodamente solo con el stick izquierdo y los botones frontales.
* **Vibración háptica sutil (`Input.start_joy_vibration`):**
  * Pulso corto suave (`weak = 0.25, strong = 0.0, duration = 0.08`) al acertar golpes básicos.
  * Pulso intenso (`weak = 0.6, strong = 0.85, duration = 0.18`) al ejecutar **Destello Negro**, recibir daño fuerte o activar cambio de fase.

---

## 3. Navegación por Menús, HUD e Invocador (`main_menu.gd`, `pause_menu.gd`, `hud.gd`, `test_combat_arena.gd`)
* Asegura que **todos los botones de menús** (Menú Principal, Pausa, Selección de Mejoras/Cartas entre pisos, Game Over y panel `F3`) tengan `focus_mode = Control.FOCUS_ALL` y llamen a `grab_focus()` automáticamente en el primer botón visible cuando se abre el panel o se detecta un mando conectado (`Input.joy_connection_changed`).
* En el **HUD**, muestra un pequeño indicador dinámico según el dispositivo activo (por ejemplo `[Mando Conectado]` o los iconos de botones `[A/X] Atacar · [B/○] Dash · [X/□] Destello` cuando se juega con control) para que sea intuitivo en la presentación.