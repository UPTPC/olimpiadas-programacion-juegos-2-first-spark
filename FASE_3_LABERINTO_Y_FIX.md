# GDD Técnico - La Caída del Centinela (Fase 3: Fix de Clics del Ratón, Persistencia y Laberinto Procedural)

## 1. Objetivo de esta Actualización
1. **Desbloquear los clics del ratón:** Corregir el fallo donde los clics izquierdo y derecho dejaron de responder en combate.
2. **Persistencia Global (`GameState.gd`):** Implementar un Autoload para mantener la vida, la mananita, la estamina y el mapa del piso intactos al cruzar de una sala a otra.
3. **Laberinto Procedural (Estilo *The Binding of Isaac*):** Generar un mapa en cuadrícula ramificado con escalado de enemigos según la distancia desde el punto de inicio (`0`).

## 2. Solución Obligatoria al Bloqueo de Clics (`hud.tscn` y `player.gd`)
1. **Filtro de ratón en el HUD:** En `hud.tscn` (y cualquier contenedor `Control` dentro del `CanvasLayer`), establecer estrictamente `mouse_filter = Control.MOUSE_FILTER_IGNORE` para que la interfaz no intercepte ni bloquee los clics del jugador en la pantalla de juego.
2. **Verificación de InputMap y Eventos:**
   - Asegurar en `project.godot` que la acción `attack_basic` tenga asignado `MouseButton.MOUSE_BUTTON_LEFT` (clic izquierdo) y `skill_black_flash` tenga asignado tanto la tecla `Q` como `MouseButton.MOUSE_BUTTON_RIGHT` (clic derecho).
   - Mantener intacta la dirección actual de **Destello Negro** hacia `get_global_mouse_position()`, ya que su desplazamiento hacia el cursor funciona correctamente.

## 3. Persistencia de Estadísticas con Autoload (`game_state.gd`)
- Registrar `GameState` en `project.godot` bajo `[autoload]`: `GameState="*res://scripts/game_state.gd"`.
- Variables persistentes:
  - `player_max_hp: float = 100.0`
  - `player_hp: float = 100.0`
  - `player_mananita: float = 0.0`
  - `void_reflect_charges: int = 4`
- **Comportamiento al cambiar de sala:**
  - Al salir de una sala, guardar los valores actuales en `GameState`.
  - Al entrar a la nueva sala, `player.gd` lee sus datos de `GameState` sin resetear la mananita a cero. Si la sala es nueva (no visitada previamente), curar un `10%` de `player_max_hp`.

## 4. Generador de Laberinto Estilo Isaac (`game_state.gd` y `dungeon_room.gd`)
1. **Estructura del Grafo del Piso:**
   - Generar una cuadrícula lógica de `7x7` con `Vector2i(3, 3)` como **Sala Inicial (`distance = 0`)**.
   - Expandir salas conectadas mediante caminata aleatoria ramificada (entre `9` y `12` salas en total), garantizando bifurcaciones, callejones sin salida y al menos un camino con **distancia >= 5 pasos** hasta la **Sala del Jefe / Salida del Piso** (evitando avanzar en línea recta trivial).
2. **Puertas Selladas por Combate (`dungeon_room.gd`):**
   - Plantilla `dungeon_room.tscn` con 4 puertas (Norte, Sur, Este, Oeste) que solo se activan si hay conexión en el mapa.
   - Mientras haya enemigos vivos en la sala (`cleared == false`), todas las puertas activas permanecen cerradas con un campo de fuerza (`StaticBody2D`). Al matar a todos los enemigos, las puertas se desbloquean y permiten cruzar a la sala adyacente.
3. **Escalado de Enemigos por Distancia (`distance` desde la sala inicial):**
   - **`distance == 0` (Inicio):** `3` Ácaros de Escoria.
   - **`distance == 1`:** `5` Ácaros de Escoria.
   - **`distance == 2`:** `6` Ácaros de Escoria + `1` Golem Sólido.
   - **`distance == 3`:** `5` Ácaros de Escoria + `2` Golems Sólidos.
   - **`distance == 4`:** `4` Ácaros de Escoria + `3` Golems Sólidos.
   - **`distance >= 5` (Pre-Jefe):** `4` Golems Sólidos + puerta especial de salida.
   - Incrementar la vida máxima de los enemigos un **`+10%` por cada nivel de distancia**.
4. **Minimapa en el HUD (`hud.gd`):**
   - Dibujar un minimapa compacto en la esquina superior derecha (con `mouse_filter = IGNORE`) mostrando las salas descubiertas, la sala actual en cian y la sala final en dorado/rojo.