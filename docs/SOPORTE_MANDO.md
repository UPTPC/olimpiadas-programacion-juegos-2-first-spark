# TAREA PENDIENTE — LA CAÍDA DEL CENTINELA

> **Instrucción para el agente:** Ejecuta únicamente los 4 bloques de este archivo con cambios quirúrgicos en los scripts indicados. No leas archivos ajenos a esta lista salvo que sea estrictamente necesario para resolver una referencia. Al finalizar, valida que todos los `.gd` compilen con `0` errores y actualiza `stats_referencia.md` con todos los stats y controles actuales.

---

## 1. Reversión de Jefes Base vs. Aislamiento exclusivo en Shadows `×3` (`is_serafin_shadow_x3`)
* **Regla estricta:** Cuando `is_serafin_shadow_x3 == false` (Pisos 1, 2 y 3 normales y botones normales en `F3`), los 3 jefes deben usar **exactamente sus valores y mecánicas base originales**. Todos los buffs y mecánicas nuevas se activan **únicamente** cuando `is_serafin_shadow_x3 == true`.

### A. Rey Gólem (`guardian_piso1.gd`)
* **Base (`is_serafin_shadow_x3 == false`):** `500.0 HP`, velocidad/cadencia original (`154 px/s` persecución, `670 px/s` embestida, `ACTION_COOLDOWN_BASE = 0.68 s`, Telúrica CD `3.2 s`) y `1–2` muros sueltos (sin cuadro cerrado de 4 paredes).
* **Shadow `×3` (`is_serafin_shadow_x3 == true`, tintado Plasma Rojo saturado):**
  * Vida/daño `×3` sobre base buffeada (`900.0 × 3 = 2700.0 HP`, daños `×3`).
  * `+25%` velocidad en ataques y propagación de onda expansiva/Telúrica, y mayor frecuencia/spam de acercamiento y embestida hacia Rym.
  * **Encierro en cuadro perfecto:** levanta **4 paredes alrededor de Rym formando un cuadro cerrado** (rompibles con `Destello Negro Evo` + expiración temporal para no bloquear la sala).

### B. Acuarium / Tulpa Hidromorfa (`jefe_piso2_tulpa.gd`, `tulpa_water_wave.gd`)
* **Base (`is_serafin_shadow_x3 == false`):** `700.0 HP` (división al `<= 350.0 HP`), límite de **`6` charcos**, sin generación táctica extra de charcos a sus pies/lejos/cerca, sin `33.33%` de charco al salir del río y disparo normal de **1 sola ráfaga de olas**.
* **Shadow `×3` (`is_serafin_shadow_x3 == true`, tintado Plasma Azul/Cian saturado):**
  * Vida/daño `×3` (`700.0 × 3 = 2100.0 HP`, daños `×3`).
  * **`9` charcos máx.** (`+3` extras).
  * **Movilidad táctica por charcos:** genera charcos a sus pies para moverse, lejos de Rym para desplazarse y atacar a distancia, cerca de Rym para atacar de cerca, y tiene **`33.33%` de probabilidad (`1/3`)** al salir del río de crear un charco para ir al centro de la arena y lanzar una ola.
  * **Olas en espejo:** dispara formación de `2` olas → espera **`0.5 s`** → dispara **réplica idéntica de `2` olas (`4` en total) en la misma dirección** antes de retomar su patrón.

### C. Céfira (`jefe_piso3_aire.gd`, `air_boss_whirlwind.gd`, `air_effect_cloud.gd`)
* **Base (`is_serafin_shadow_x3 == false`):** `900.0 HP`, velocidad original (`300 / 648 px/s`), **`3` flechas** por ráfaga, torbellino radio **`270.0 px`** y nubes de **`1` efecto inicial**.
* **Shadow `×3` (`is_serafin_shadow_x3 == true`, tintado Plasma Violeta/Magenta saturado):**
  * Vida/daño `×3` sobre base buffeada (`1200.0 × 3 = 3600.0 HP`, daños `×3`).
  * `+20%` velocidad extra (`360.0 px/s` planeo, `777.6 px/s` dash).
  * **`5` flechas** en abanico por disparo.
  * Torbellino **`+35%` de radio** (`364.5 px`, escalando área de atracción y visual).
  * **Nubes fusionadas de base:** cada nube invocada nace combinando **`2` efectos elementales/de estado simultáneos** desde el inicio.

---

## 2. Rework completo del Ácaro de Escoria (`acaro_escoria.gd` y `dungeon_generator.gd`)
* **Vida base:** cambiar de `45.0` a **`22.0 HP`** (muere de `2` golpes básicos de Rym `12.0` en Sala 1–2, `3` golpes desde Sala 3+ y `4` golpes en salas inferiores con el escalado de sala).
* **Daño randomizado por tramo de sala (tope `3.0 HP`):**
  * `Salas 1 a 3`: **`1.0 HP`** fijo.
  * `Salas 4 a 8`: aleatorio **`randi_range(1, 2)` HP** (`1.0` o `2.0`).
  * `Sala 9 o superior (9+)`: aleatorio **`randi_range(1, 3)` HP** (`1.0`, `2.0` o `3.0`).
* **Spawn (`dungeon_generator.gd`):** incrementar ligeramente la generación de Ácaros por sala (`+1` a `+2` ácaros extra en las salas/oleadas donde aparecen).
* **Radio de detección (`+25%`):** aumentar de `220.0 px` a **`275.0 px`**.
* **Nueva IA — Persecución y salto subterráneo:**
  * Cuando detecta a Rym y está **lejos** (más allá del alcance medio de la espada `K-Setsúna`, `> 70.0 px`), la IA decide probabilísticamente entre **correr** o **enterrarse bajo tierra** (desplazamiento rápido bajo tierra con rastro visual de tierra/partículas y sin colisión de cuerpo mientras viaja) y **emerger saltando** para atacar.
  * Cuando ya está **cerca** (`<= 70.0 px`, distancia media de espada), **no se entierra**: ataca cuerpo a cuerpo con embestidas normales; si Rym vuelve a alejarse fuera de ese rango, vuelve a evaluar si se entierra.

---

## 3. Patrón aleatorio de la Avispa de Aire (`avispa_aire.gd`)
* Mantener `80.0 HP`, `4.0` de daño por golpe, inmunidad entre golpes de `2.0 s`, cadencia `+0.5 s` extra y embestidas rectilíneas estilo Destello Negro (`+250%` distancia atravesando a Rym, **sin dejar fuego ni charco en el suelo**).
* **Trayectoria aleatoria en los `10` pasos (`5` reposiciones sin daño + `5` embestidas):** eliminar el orden fijo de ángulos. En cada reposicionamiento, elegir **un ángulo/posición orbital aleatorio alrededor de Rym** (evitando repetir el mismo ángulo/lado consecutivo) para que las embestidas vengan desde direcciones aleatorias en cada ciclo.

---

## 4. Arreglo del Parse Error + Integración 3D de El Serafín Cósmico
* Mueve `res://assets/raw_gifs/bosss final/serafin_cosmico_3d.gd` a `res://scripts/serafin_cosmico_3d.gd` y `res://assets/raw_gifs/bosss final/serafin_cosmico.glb` a `res://assets/models/serafin_cosmico.glb`, eliminando la carpeta duplicada `res://assets/raw_gifs/bosss final/` para evitar scripts huérfanos con rutas rotas.
* En `res://scripts/serafin_cosmico_3d.gd` (líneas 90, 104 y 108), corrige el `Parse Error` de los `preload("res://shaders/cosmic_*.gdshader")` inexistentes sustituyéndolos por carga segura con `ResourceLoader.exists(...)`, tipado explícito (`var sh: Shader = ...`) y fallback visual a `StandardMaterial3D` emisivo cósmico.
* Conecta `serafin_cosmico_3d.gd` + `serafin_cosmico.glb` en la escena/entidad de **El Serafín** (Piso 4 / `test_3d_realm.gd` / `SubViewport` 3D) conservando su estado pasivo en `FASE_1_TRONO` y su variante excepcional `×3`.