# Corrección de Parse Errors (`SlimePuddle` / `SlimeLiquido`) y Ajustes de Gameplay

## 1. Resolución de Parse Errors en Cadena

### Problema detectado en consola
```text
ERROR: res://scripts/slime_liquido.gd:307 - Parse Error: Could not find type "SlimePuddle" in the current scope.
ERROR: res://scripts/slime_liquido.gd:307 - Parse Error: Identifier "SlimePuddle" not declared in the current scope.
ERROR: res://scripts/slime_liquido.gd:309 - Parse Error: Could not find type "SlimePuddle" in the current scope.
ERROR: res://scripts/slime_liquido.gd:309 - Parse Error: Identifier "SlimePuddle" not declared in the current scope.
ERROR: modules/gdscript/gdscript_resource_format.cpp:46 - Failed to load script "res://scripts/slime_liquido.gd" with error "Parse error".
ERROR: res://scripts/dungeon_generator.gd:1387 - Parse Error: Could not find type "SlimeLiquido" in the current scope.
```

### Solución técnica en GDScript
1. **Declaración de `class_name` o `preload` seguro en `slime_puddle.gd` y `slime_liquido.gd`:**
   - Asegurar que el script del charco (ej. `res://scripts/slime_puddle.gd`) tenga `class_name SlimePuddle` en su cabecera (`extends Area2D`) y no contenga referencias circulares a `SlimeLiquido`.
   - En `res://scripts/slime_liquido.gd` (líneas `307`–`309`), si `SlimePuddle` se instancia dinámicamente o mediante escena, usar `preload` explícito para evitar problemas de orden de escaneo de clases en Godot 4:
   ```gdscript
   const SlimePuddleScript = preload("res://scripts/slime_puddle.gd")
   # Al instanciar:
   var puddle := Area2D.new()
   puddle.set_script(SlimePuddleScript)
   ```
   *(O bien `preload("res://scenes/slime_puddle.tscn").instantiate()` si existe escena `.tscn` dedicada).*
2. **Validación en `res://scripts/dungeon_generator.gd` (líneas `1387` y `1396`):**
   - Una vez que `res://scripts/slime_liquido.gd` compila sin errores, `class_name SlimeLiquido` queda registrado globalmente y `dungeon_generator.gd` vuelve a reconocer el tipo sin fallos.

---

## 2. Corrección de Colisión con Paredes en `player.gd`

### Problema
Al caminar perpendicularmente contra un muro (por ejemplo, hacia la izquierda contra una pared vertical, o hacia abajo contra una pared horizontal), Rym se desvía 90° deslizándose hacia otra dirección en vez de detenerse contra el muro.

### Solución en `player.gd` (`CharacterBody2D`)
- Configurar el `CharacterBody2D` en modo top-down (`MOTION_MODE_FLOATING`) para que `move_and_slide()` no trate las paredes como suelo/pendiente lateral:
  ```gdscript
  motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
  ```
- Eliminar cualquier lógica manual que rote o redirija `velocity` 90° al detectar `is_on_wall()`, dejando que el deslizamiento ocurra únicamente cuando el jugador presiona una componente diagonal válida.

---

## 3. Eliminar Barreras Destructibles en Túneles del Piso 1 (`dungeon_generator.gd`)

### Problema
En los túneles/pasillos del **Piso 1** aparecen rejas/barreras destructibles que muestran `REQUIERE 20% MANANITA` (diseñadas para el **Destello Negro mejorado** que se obtiene recién al bajar al Piso 2+), bloqueando el paso en el Piso 1.

### Solución en `dungeon_generator.gd`
- Condicionar la generación de barreras destructibles de túneles para que **nunca se generen en `current_floor == 1`** (reservarlas para pisos posteriores, como el Piso 3):
  ```gdscript
  if current_floor >= 3 and should_spawn_tunnel_barrier:
      _spawn_destructible_barrier(tunnel_pos)
  ```

---

## 4. Restaurar Únicamente los Círculos de Dash bajo Rym (`player.gd`)

### Problema
Al limpiar las figuras geométricas viejas del prototipo se ocultaron también los pequeños círculos de cargas de dash bajo los pies de Rym.

### Solución en `player.gd` (`_draw()` o nodos indicadores)
- Volver a dibujar/mostrar **únicamente** los pequeños círculos celestes debajo de los pies de Rym que representan las cargas de dash disponibles y en recarga (`max_dashes` / `current_dashes`).
- Mantener **eliminados** el anillo morado grande y los arcos curvos rojo/azul del prototipo antiguo.

---

## 5. Restringir Animación de Ataque Lateral (`ataque_east` / `ataque_west`) solo a Izquierda y Derecha (`player.gd`)

### Problema
Al atacar mirando hacia arriba, abajo o en diagonales se dispara la animación horizontal (`ataque_east` / `ataque_west`).

### Solución en `player.gd`
- Verificar la dirección cardinal exacta antes de reproducir la animación lateral:
  ```gdscript
  # Solo reproducir animación lateral cuando la mirada es estrictamente izquierda o derecha
  if facing_dir == "east" or facing_dir == "west":
      anim_sprite.flip_h = (facing_dir == "west")
      anim_sprite.play("attack_e")
  else:
      # Para norte, sur y diagonales, mantener animación/pose sin forzar corte horizontal
      _play_non_horizontal_attack(facing_dir)
  ```