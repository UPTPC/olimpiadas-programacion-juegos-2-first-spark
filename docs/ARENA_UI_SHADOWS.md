# Tarea: Arreglo de Scroll en Arena de Pruebas y Botones de Jefes Shadow ×3

> **Instrucción para el agente (Modo Ahorro de Tokens):** Edita únicamente el script/escena de la Arena de Pruebas (`test_combat_arena.gd` / `test_combat_arena.tscn`). No leas archivos ajenos salvo verificar el nombre del script del Mini-Jefe Piso 3 Épico. Al finalizar, valida `0` errores en consola.

## 1. Contenedor con Scroll (`ScrollContainer`) en el Panel de Invocación
- En el menú/panel de invocación de la Arena de Pruebas, encierra el contenedor de botones de enemigos y jefes dentro de un **`ScrollContainer`** (con `vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO` y `horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED`).
- Ajusta su altura máxima (`custom_minimum_size.y` o anclas/márgenes inferiores) para que **se corte limpiamente unos `12–16 px` por encima de la fila de botones inferiores** (`Curar a Rym`, `Limpiar Mobs`, `Volver a la Mazmorra`, `Cerrar`), evitando cualquier superposición o colisión visual y permitiendo bajar con la rueda del ratón o el stick/cruceta del mando.

## 2. Botones de Invocación Faltantes (Shadows `×3` y Mini-Jefe Piso 3 Épico)
- Dentro de la lista desplazable de jefes en la Arena de Pruebas, añade:
  1. **Mini-Jefe Piso 3 (Épico)** (si aún no está listado en esa sección).
  2. **Shadow Rey Gólem (`×3`)**: instancia `guardian_piso1.gd` con `is_serafin_shadow_x3 = true` (tintado Plasma Rojo saturado y todas sus mecánicas Shadow activas).
  3. **Shadow Acuarium / Tulpa (`×3`)**: instancia `jefe_piso2_tulpa.gd` con `is_serafin_shadow_x3 = true` (tintado Plasma Azul/Cian saturado y sus mecánicas Shadow activas).
  4. **Shadow Céfira (`×3`)**: instancia `jefe_piso3_aire.gd` con `is_serafin_shadow_x3 = true` (tintado Plasma Violeta/Magenta saturado y sus mecánicas Shadow activas).
  5. **Invocar Trío Shadows (`×3` Simultáneos)**: botón opcional justo debajo que invoca a los 3 Shadows al mismo tiempo para probar el combate final.
- Asegúrate de que todos los botones nuevos tengan `focus_mode = Control.FOCUS_ALL` para poder seleccionarlos también con el mando.