# Parche Técnico - La Caída del Centinela (Fase 7.1: Fix Sala Trampa, Manadas de Escoria, Santuarios Previos y Coste de Estamina)

## 1. Fix del Bloqueo en Sala Trampa Tras la Ronda 2 (`dungeon_generator.gd`)
- **Problema:** Al derrotar la oleada 2 de una Sala Trampa, la variable de estado del combate no finaliza el `lockdown` y las puertas permanecen cerradas.
- **Solución obligatoria:**
  - Llevar un contador explícito `trap_wave: int` (`1` o `2`) dentro de los datos runtime de cada Sala Trampa.
  - Cuando `enemies_arr` queda vacío (`enemies_arr.is_empty()`):
    - Si `trap_wave == 1`: incrementar `trap_wave = 2` e instanciar inmediatamente la **Oleada 2** dentro de los puntos seguros de la sala (manteniendo `is_in_lockdown = true`).
    - Si `trap_wave >= 2`: marcar `room["cleared"] = true`, establecer `is_in_lockdown = false`, destruir/desactivar todos los colisionadores y visuales de las rejas de esa habitación (`_unlock_room_doors(active_locked_room)`) y limpiar `active_locked_room`.

## 2. Incremento de Ácaros de Escoria (`x1.75`) y Aparición en Manada (`dungeon_generator.gd` / `acaro_escoria.gd`)
- **Multiplicador de cantidad (`x1.75`):** En todas las salas de combate y oleadas de Sala Trampa, multiplicar la cantidad base de **Ácaros de Escoria** por **`1.75`** (redondeando hacia arriba con `ceil()`, por ejemplo: `3 -> 6`, `5 -> 9`, `6 -> 11`).
- **Comportamiento en Manada (Pack Spawn & Aggro):**
  - En lugar de dispersar los ácaros aleatoriamente por toda la sala, instanciarlos agrupados en **clusters/manadas** (grupos compactos de `4` a `6` ácaros separados unos `28-40 px` entre sí en un mismo punto de spawn).
  - **Aggro grupal:** Cuando un ácaro de la manada detecta a Rym dentro de su radio de visión (`220 px`), alerta automáticamente a los demás ácaros cercanos en un radio de `180 px` para que toda la manada embista junta.

## 3. Generación Forzada de Sala Chill Antes de Cada Sala Trampa (`dungeon_generator.gd`)
- Modificar el generador del laberinto para garantizar una curva justa antes de las emboscadas:
  - Siempre que el generador asigne una habitación como **Sala Trampa (`TRAP`)**, verificar el camino desde la Cámara 0 hacia esa sala.
  - Asegurar que exista al menos una **Sala Chill (`CHILL` / Santuario con fuente de curación y checkpoint)** ubicada directamente en la rama previa (entre `1` y `2` salas antes de entrar a la Sala Trampa), forzando al RNG a convertir una sala intermedia previa en `CHILL` si no existía ninguna en ese trayecto.

## 4. Reajuste de Consumo de Estamina (`player.gd`)
- **Ataque Básico (Corte de K-Setsúna):** Reducir el consumo de estamina de `8` puntos a **`5.0` puntos** por corte.
- **Dash (Esquiva rápida):** Establecer el consumo de estamina en **`1.0` punto** por uso (manteniendo el sistema de cargas/enfriamiento).