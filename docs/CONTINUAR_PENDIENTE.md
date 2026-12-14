# CONTINUACIÓN DE TAREA PENDIENTE — LA CAÍDA DEL CENTINELA

> **Instrucción para el agente (Modo Ahorro de Tokens):** Una ejecución anterior quedó a medias. **Primero audita rápidamente los archivos mencionados abajo** para detectar qué puntos ya están aplicados y **ejecuta ÚNICAMENTE lo que falte** (sin reescribir archivos que ya estén completos y correctos). No leas archivos ajenos a esta lista. Al finalizar, valida que todos los `.gd` compilen con `0` errores y actualiza `stats_referencia.md`.

---

## Checklist de Verificación y Completado

### 1. Reversión de Jefes Base vs. Aislamiento exclusivo en Shadows `×3` (`is_serafin_shadow_x3`)
Verifica que cuando `is_serafin_shadow_x3 == false` (Pisos 1–3 normales y botones base en `F3`), los 3 jefes mantengan sus **valores base originales**, y que los buffs se activen **solo** cuando `is_serafin_shadow_x3 == true`:

* **Rey Gólem (`guardian_piso1.gd`):**
  * **Base (`false`):** `500.0 HP`, velocidad/cadencia original (`154 px/s` persecución, `670 px/s` embestida, `ACTION_COOLDOWN_BASE = 0.68 s`, Telúrica CD `3.2 s`) y `1–2` muros sueltos.
  * **Shadow `×3` (`true`, Plasma Rojo saturado):** `900.0 × 3 = 2700.0 HP`, daños `×3`, `+25%` velocidad en ataques y onda expansiva/Telúrica, mayor spam de acercamiento y **encierro en cuadro perfecto de 4 paredes** alrededor de Rym (rompibles con `Destello Negro Evo` + expiración temporal).

* **Acuarium / Tulpa Hidromorfa (`jefe_piso2_tulpa.gd`, `tulpa_water_wave.gd`):**
  * **Base (`false`):** `700.0 HP` (división al `<= 350.0 HP`), límite de **`6` charcos**, sin generación táctica extra de charcos, sin `33.33%` de charco al salir del río y disparo normal de **1 sola ráfaga de olas**.
  * **Shadow `×3` (`true`, Plasma Azul/Cian saturado):** `700.0 × 3 = 2100.0 HP`, daños `×3`, **`9` charcos máx.** (`+3`), generación táctica de charcos a sus pies / lejos / cerca de Rym para moverse y atacar, `33.33%` de charco al salir del río hacia el centro y **olas espejo** (`2` olas → espera `0.5 s` → `2` olas réplica en la misma dirección).

* **Céfira (`jefe_piso3_aire.gd`, `air_boss_whirlwind.gd`, `air_effect_cloud.gd`):**
  * **Base (`false`):** `900.0 HP`, velocidad original (`300 / 648 px/s`), **`3` flechas** por ráfaga, torbellino radio **`270.0 px`** y nubes de **`1` efecto inicial**.
  * **Shadow `×3` (`true`, Plasma Violeta/Magenta saturado):** `1200.0 × 3 = 3600.0 HP`, daños `×3`, `+20%` velocidad (`360.0 / 777.6 px/s`), **`5` flechas** por disparo, torbellino **`+35%` radio** (`364.5 px`) y **nubes fusionadas de `2` efectos desde el inicio**.

---

### 2. Rework del Ácaro de Escoria (`acaro_escoria.gd` y `dungeon_generator.gd`)
* **Vida base:** **`22.0 HP`** (`2` golpes de `12` en Sala 1–2, `3` golpes desde Sala 3+, `4` golpes en salas inferiores).
* **Daño randomizado por tramo de sala (máx. `3.0 HP`):**
  * `Salas 1–3`: **`1.0 HP`**.
  * `Salas 4–8`: **`randi_range(1, 2)` HP** (`1.0` o `2.0`).
  * `Sala 9+`: **`randi_range(1, 3)` HP** (`1.0`, `2.0` o `3.0`).
* **Spawn (`dungeon_generator.gd`):** aumentar ligeramente la generación de Ácaros (`+1` a `+2` extra por sala donde aparecen).
* **Detección (`+25%`):** subir de `220.0 px` a **`275.0 px`**.
* **IA subterránea:** cuando detecta a Rym y está lejos (`> 70.0 px`, fuera del alcance medio de espada), decide probabilísticamente entre **correr** o **enterrarse bajo tierra** (rastro visual en el suelo y sin colisión mientras viaja rápido) y **emerger saltando** para atacar. Cuando está cerca (`<= 70.0 px`), **no se entierra** y combate cuerpo a cuerpo.

---

### 3. Patrón Aleatorio de la Avispa de Aire (`avispa_aire.gd`)
* Mantener `80.0 HP`, `4.0` de daño, inmunidad `2.0 s` entre golpes, cadencia `+0.5 s` extra y embestidas rectilíneas estilo Destello Negro (`+250%` distancia, sin fuego ni charco en el suelo).
* **Secuencia aleatoria de `10` pasos (`5` reposiciones sin daño + `5` embestidas):** cada reposicionamiento debe elegir **un ángulo/posición orbital aleatorio alrededor de Rym** (evitando repetir el mismo ángulo consecutivo) para que las embestidas sean impredecibles en cada ciclo.

---

### 4. Arreglo de Parse Error + Integración 3D de El Serafín Cósmico
* Reubica `res://assets/raw_gifs/bosss final/serafin_cosmico_3d.gd` a `res://scripts/serafin_cosmico_3d.gd` y `res://assets/raw_gifs/bosss final/serafin_cosmico.glb` a `res://assets/models/serafin_cosmico.glb`, eliminando la carpeta duplicada `res://assets/raw_gifs/bosss final/`.
* En `res://scripts/serafin_cosmico_3d.gd` (líneas 90, 104 y 108), corrige los `preload("res://shaders/cosmic_*.gdshader")` inexistentes usando `ResourceLoader.exists(...)`, tipado explícito (`var sh: Shader = ...`) y fallback a `StandardMaterial3D` emisivo cósmico.
* Conecta `serafin_cosmico_3d.gd` + `serafin_cosmico.glb` en la escena/entidad de **El Serafín** (Piso 4 / `test_3d_realm.gd` / `SubViewport` 3D) conservando su estado pasivo en `FASE_1_TRONO` y su variante excepcional `×3`.