# Parche Técnico - La Caída del Centinela (Fase 8.1: Fix Golem Fugado, Esqueleto +40% Vel. Ataque e IA de Intercepción)

## 1. Fix de Enemigos Saliendo de la Sala y Bloqueo de Oleadas (`dungeon_generator.gd` / `golem_solido.gd`)
1. **Límite estricto de velocidad (`clamp`) en todos los enemigos:**
   - En `_physics_process` de `golem_solido.gd`, `acaro_escoria.gd` y `esqueleto_hierro.gd`, limitar estrictamente la magnitud de `velocity` (`velocity = velocity.limit_length(950.0)`) antes de llamar a `move_and_slide()` para evitar que impulsos o colisiones disparen a un enemigo fuera de las paredes ("al sol").
2. **Spawn seguro sin solapamientos en Oleada 2:**
   - Al instanciar enemigos en cualquier oleada (incluyendo Oleada 2 de Sala Trampa), verificar que el punto de spawn esté libre de pilares (`StaticBody2D`) y dentro del rectángulo interior seguro de la sala (`room_bounds.grow(-96.0)`).
3. **Vigilancia de Límites en `dungeon_generator.gd` (Salvavidas Anti-Bloqueo):**
   - Mientras `is_in_lockdown == true`, comprobar en cada frame si algún enemigo activo de `enemies_arr` se salió fuera de los límites físicos (`room_bounds.grow(64.0)`) de la sala actual. Si alguno cruzó los muros hacia el vacío exterior, eliminarlo automáticamente (`e.queue_free()`) y removerlo de `enemies_arr` para garantizar que las puertas siempre se abran al terminar la pelea.

## 2. Aceleración del Ataque del Esqueleto de Hierro (`+40%` más rápido) (`esqueleto_hierro.gd`)
- Reducir tanto el tiempo de anticipación (`windup`) como la duración del tajo de espada del **Esqueleto de Hierro** en un **`40%`** (multiplicando sus tiempos de animación/ejecución de ataque por `0.60`), haciendo sus estocadas mucho más rápidas y exigentes sin alterar su ventana vulnerable posterior de `2.5 s`.

## 3. IA de Intercepción Predictiva y Velocidad (`+10%`) en Ácaros de Escoria (`acaro_escoria.gd`)
1. **Aumento de Velocidad (`+10%`):** Incrementar la velocidad base de movimiento de los Ácaros de Escoria un **`10%`**.
2. **Intercepción Predictiva y Rodeo (Caza en Manada):**
   - Dividir el comportamiento de los ácaros activos según su índice/rol en el grupo:
     - **Grupo Perseguidor (~50% de la manada):** Persigue directamente la posición actual de Rym (`player.global_position`).
     - **Grupo Interceptor / Flanqueador (~50% de la manada):** Calcula hacia dónde se está moviendo Rym usando su vector de velocidad actual (`var predicted_pos = player.global_position + player.velocity * 0.55`), sumando un desplazamiento perpendicular (`flank_side * 95.0`) para adelantarse a su trayectoria, cortarle el paso por delante/abajo y encerrarlo en pinza si intenta correr en línea recta o diagonal.