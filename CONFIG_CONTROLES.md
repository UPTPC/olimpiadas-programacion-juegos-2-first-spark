# CONFIGURACIÓN DE CONTROLES POR PESTAÑAS — LA CAÍDA DEL CENTINELA

> **Instrucción para el agente (Modo Ahorro de Tokens):** Implementa únicamente la interfaz tabulada de **Teclas y Controles** (accesible desde Pausa `Esc`/`Start` -> Opciones y desde el Menú Principal) con persistencia independiente por dispositivo, más la limpieza rápida de los 6 warnings amarillos listados al final. No leas archivos ajenos a esta lista. Al terminar, valida que todos los `.gd` compilen con `0` errores y `0` warnings.

---

## 1. Estructura de 3 Pestañas Superiores en Opciones -> Controles
En el panel de configuración de controles (`pause_menu.gd`, `options_menu.gd` o el script que gestione el submenú de *Teclas y Controles*):

* **Barra superior fija con 3 botones de pestaña bien alineados:**
  1. **`Teclado y Ratón`** (siempre habilitada y seleccionada por defecto si no hay mando activo).
  2. **`Mando`** (dinámica según hardware):
     * Si `Input.get_connected_joypads().size() > 0`, la pestaña está **visible y activa** (si el mando está en uso, puede abrirse directamente aquí).
     * Si `Input.get_connected_joypads().size() == 0`, la pestaña **no aparece** (se oculta con `visible = false`, o si se reconecta un mando en vivo mediante `Input.joy_connection_changed`, vuelve a aparecer automáticamente sin reiniciar el juego).
  3. **`Táctil`** (siempre visible como tercera pestaña a la derecha, pero **`disabled = true` en tono gris** y tooltip/subtexto `"Próximamente"`, manteniendo la estructura de 3 columnas lista para futuras actualizaciones).

---

## 2. Remapeo Independiente por Dispositivo y Guardado Persistente (`user://controls_config.cfg`)
* **Aislamiento total entre perfiles:**
  * **Pestaña `Teclado y Ratón`:** lista todas las acciones de juego (`move_up`, `move_down`, `move_left`, `move_right`, `attack_basic`, `dash`, `black_flash`, `void_reflection`, `prism_gaze`, `interact`, `pause`). Al pulsar sobre una acción, espera una tecla (`InputEventKey`) o clic de ratón (`InputEventMouseButton`) y actualiza **únicamente** los eventos de teclado/ratón de esa acción en `InputMap`, **sin borrar ni tocar** los botones del mando.
  * **Pestaña `Mando`:** muestra su propia lista independiente para reasignar cada acción (`attack_basic`, `dash`, `black_flash`, `void_reflection`, `prism_gaze`, `interact`, `pause`), escuchando únicamente `InputEventJoypadButton` o `InputEventJoypadMotion` (gatillos `L2`/`R2` con `abs(axis_value) > 0.5`) y actualizando **solo** la asignación del mando en `InputMap` sin tocar el teclado/ratón. Incluye también un control rápido de **Deadzone** (`0.10`–`0.40`, defecto `0.20`) y **Vibración** (`Activada / Desactivada`).
  * **Espacio reservado `Táctil`:** deja la estructura de datos separada (`[touch]` en `controls_config.cfg`) lista para futuras configuraciones propias sin mezclarlas con teclado ni mando.
* **Botón `"Restaurar por defecto"`:** restablece solo la pestaña activa (`Teclado y Ratón` o `Mando`) a sus valores originales y guarda el archivo.
* **Carga automática al iniciar:** en el AutoLoad (`game_state.gd`), carga `user://controls_config.cfg` al arrancar para que tu mapeo personalizado (por ejemplo, mover *Mirada del Prisma* a otro botón) se mantenga siempre entre sesiones.
* **Navegación con mando dentro del propio menú:** garantiza `focus_mode = Control.FOCUS_ALL` en las pestañas y filas de remapeo, usando un pequeño retardo (`0.15 s` o `await get_tree().process_frame`) al capturar un nuevo botón para que pulsar `A/X` para abrir el remapeo no se registre inmediatamente como la nueva tecla.

---

## 3. Limpieza de los 6 Warnings Amarillos del Depurador
Corrige estas advertencias exactas sin alterar la lógica del juego:
* `game_state.gd` (alrededor de línea `1833`): renombra la variable local que provoca `SHADOWED_VARIABLE_BASE_CLASS`.
* `acaro_escoria.gd` (alrededor de línea `603` y división entera): renombra la variable local con `SHADOWED_VARIABLE_BASE_CLASS` y convierte la división entera (`INTEGER_DIVISION`) a flotante (`.0`).
* `slime_liquido.gd` (alrededor de línea `1054`): renombra la variable local que provoca `SHADOWED_GLOBAL_IDENTIFIER`.
* `jefe_piso2_tulpa.gd` (alrededor de línea `409`): renombra la variable local que provoca `SHADOWED_VARIABLE_BASE_CLASS`.