# GDD Técnico - La Caída del Centinela (Fase 5: Grutas Variadas, Balance de Recursos y Combate Dirigido)

## 1. Objetivo de esta Actualización
1. Sustituir las salas rectangulares uniformes por **plantillas de grutas con formas variadas** (1x1 base en inicio, pasillos largos, salas en L y corredores diagonales escalonados) y permitir **múltiples Salas Chill** separadas por piso.
2. Reajustar todo el sistema de salud de Rym a una escala de **`20 HP` máximos** (preparado para interfaz de 20 corazones) con curación estrictamente limitada al `50%` del daño recibido por el enemigo derrotado.
3. Actualizar la IA del **Golem Sólido** para que dirija su ataque hacia la posición actual del jugador y aumentar un `+50%` la distancia del **Dash**.
4. Estandarizar los nombres oficiales de las habilidades (**Destello Negro**[cite: 1], **Reflejo del Vacío**[cite: 1], **Mirada del Prisma**[cite: 2]) con sus costes exactos de **Mananita** y **Estamina**, duración de estela y escalado de daño.

## 2. Arquitectura de Grutas y Salas Chill (`game_state.gd` / `dungeon_room.gd`)
1. **Variedad Geométrica de Grutas:**
   - La **Sala 0** conserva el formato estándar `1x1` con 4 salidas.
   - Al generar el resto de salas del laberinto, asignar a cada coordenada un `room_shape` aleatorio entre 4 geometrías de cueva (construyendo sus muros interiores `StaticBody2D` y suelos dinámicamente según las puertas activas):
     - `STANDARD_CAVE`: Caverna irregular estándar.
     - `L_SHAPE`: Gruta en forma de `L` con un bloque rocoso sólido ocupando una esquina interior.
     - `LONG_CORRIDOR`: Pasillo estrecho y alargado (`horizontal` o `vertical` según sus conexiones).
     - `DIAGONAL_CAVERN`: Gruta con muros escalonados en diagonal que obligan a desplazarse en ángulo.
2. **Múltiples Salas Chill (Santuarios / Checkpoints):**
   - Generar entre **`2` y `3` Salas Chill** por piso, exigiendo una distancia mínima de **`3` pasos** entre una Sala Chill y otra (nunca adyacentes).
   - Cada Sala Chill cuenta con una fuente luminosa/brasero en el centro que restaura vida al acercarse y actualiza el **Checkpoint** activo del piso actual.

## 3. Sistema de Salud (Base 20) y Curación Estricta (`player.gd` / `orbe_curacion.gd`)
1. **Escala de 20 Puntos de Vida:**
   - Establecer `player_max_hp = 20.0` (mantener la barra visual actual por ahora, pero usando la escala numérica exacta de 20 puntos para futura conversión a 20 corazones).
   - **Daño de enemigos:**
     - **Ácaro de Escoria:** `1.0` de daño por golpe.
     - **Golem Sólido:** `3.0` de daño por golpe.
2. **Regla Anti-Abuso en Orbes de Curación:**
   - Cada enemigo debe llevar una variable interna `damage_inflicted_to_player: float = 0.0` que suma cuánto daño le hizo específicamente a Rym durante el combate.
   - Al morir el enemigo, si suelta un orbe de curación, la cantidad curada debe calcularse estrictamente como:
     ```gdscript
     var max_heal: float = enemy.damage_inflicted_to_player * 0.5
     ```
   - Si el enemigo no llegó a golpear a Rym (`damage_inflicted_to_player == 0`), **no suelta orbe de curación** (o el orbe no otorga vida). Nunca puede curar más del `50%` del daño que ese enemigo te quitó.

## 4. Movilidad de Rym e IA del Golem Sólido (`player.gd` / `golem_solido.gd`)
1. **Dash Mejorado (+50% Distancia):**
   - Incrementar la distancia/velocidad del Dash en un **`+50%`** respecto a la configuración anterior (pasando de `475 px/s` a `712 px/s` manteniendo las `2` cargas y el enfriamiento de `2.5 s`).
2. **Ataque Dirigido del Golem Sólido:**
   - Durante la fase `TELEGRAPH`, el Golem actualiza continuamente su `facing_direction` apuntando hacia `player.global_position`.
   - Al ejecutar el `ATTACK`, lanza una embestida corta y golpe pesado directamente en esa dirección hacia donde estaba Rym al terminar la carga (en lugar de atacar fijo hacia un eje cardinal), obligando al jugador a usar el Dash para esquivar lateralmente y rodearlo hacia su punto débil trasero.

## 5. Nombres Oficiales, Costes y Daño de K-Setsúna (`player.gd` / `hud.gd`)
1. **Ataque Básico (Corte de K-Setsúna):**
   - **Coste:** `0%` Mananita | `8` de Estamina.
   - **Ganancia de Mananita:** Cada golpe conectado otorga **`+5%` de Mananita**; cada enemigo derrotado otorga **`+10%` de Mananita**.
2. **Habilidad 1 — *Destello Negro* (`Q` / Clic Derecho)[cite: 1]:**
   - **Nombre en código y UI:** `Destello Negro`[cite: 1].
   - **Coste:** **`20%` de Mananita** y **`20%` de Estamina**.
   - **Duración de estela:** Aumentar en **`+1.0 segundo`** la permanencia de la llama negra/azul oscura en el suelo (duración total `1.6 s`) infligiendo daño continuo a los enemigos que la pisen[cite: 1].
3. **Habilidad 2 — *Reflejo del Vacío* (`E`)[cite: 1]:**
   - **Nombre en código y UI:** `Reflejo del Vacío`[cite: 1].
   - **Coste:** **`40%` de Mananita** y **`60%` de Estamina**.
   - **Empuje:** Aumentar un **`+50%`** la fuerza de repulsión de la onda de choque circular al anular ataques o dispersar enemigos cercanos[cite: 1].
4. **Habilidad 3 (Definitiva) — *Mirada del Prisma* (`R`)[cite: 2]:**
   - **Nombre en código y UI:** `Mirada del Prisma`[cite: 2].
   - **Coste:** **`100%` de Mananita** y **`80%` de Estamina**.
   - **Tabla de Daño Exacta (ignorando blindaje frontal):**
     - **Enemigos básicos (Ácaros de Escoria):** **`90%`** de su vida máxima[cite: 2].
     - **Enemigos de élite (Golems Sólidos — NO son jefes):** **`60%`** de su vida máxima (exactamente `2/3` del daño aplicado a enemigos básicos).
     - **Jefes (Rey Golem / El Serafín):** **`18%`** de su vida máxima.