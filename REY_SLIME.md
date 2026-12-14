# JEFE SECRETO: REY SLIME — LA CAÍDA DEL CENTINELA

> **Instrucción para el agente (Modo Ahorro de Tokens):** Implementa el Jefe Secreto **Rey Slime** y su lógica de fusión/sala especial revisando únicamente los scripts de slimes (`slime_liquido.gd` y variantes/fusión), el gestor de salas/mazmorra (`dungeon_generator.gd` / `game_state.gd`) y la Arena de Pruebas (`test_combat_arena.gd` / `.tscn`). No leas archivos ajenos a estos sistemas. Al finalizar, valida `0` errores en consola y actualiza `stats_referencia.md`.

---

## 1. Condición de Invocación por Fusión Secreta
* **Fórmula exacta de fusión:**
  * Requiere la fusión de los **3 tipos de Slime base (`Veneno`, `Ralentización` y `Drenaje de Maná`)** en su versión **Triple / ×9** (`3` de cada tipo) junto con **1 Giga Slime de cualquier color**.
  * **Restricción anti-bucle:** Esta fusión **NO** puede ocurrir dentro de la Sala Especial del Rey Slime (donde las fusiones de slimes normales hacia Rey Slime quedan deshabilitadas para que nunca aparezca un segundo Rey Slime).
* **Secuencia de invocación (`5.0 s`):**
  * Al cumplirse la fusión, se dispara una **mini-animación de invocación de `5.0 s`** (absorción de masa cian brillante, temblor de cámara, partículas y aviso en pantalla) y al terminar **teletransporta a Rym a la Sala Especial del Rey Slime** (una arena amplia dedicada, más grande que una sala normal aunque menor que la sala del Serafín Final, con salida/retorno al derrotarlo).

---

## 2. Apariencia, Escala y Stats Base del Rey Slime
* **Visual procedural / sprite:**
  * Color **azul cian brillante/cristalino** (`Color(0.08, 0.88, 1.0)` con núcleo translúcido).
  * **Escala:** **`2.5×` el tamaño del Giga Slime** (ajustando proporcionalmente su `CollisionShape2D`, área de impacto y barra de vida de jefe en el HUD).
  * **Corona pixel/procedural arriba:** dibuja/genera una **coronita dorada tosca/humilde ("culera" estilo Terraria)** encajada en la parte superior del cuerpo gelatinoso que rebota y se inclina ligeramente con los saltos del Rey Slime.
* **Stats de combate:**
  * **Vida máxima:** **`500.0 HP`**.
  * **Daño de contacto / aplastamiento:** **`15.0 HP`** por golpe.

---

## 3. Mecánicas de Combate, Invocaciones y Charcos Alquímicos
* **Invocación de Slimes:**
  * Periódicamente invoca slimes de **cualquier tipo, tamaño y fusión elemental** (pequeños, medianos, triples, Giga Slimes), **EXCLUYENDO estrictamente al monstruo de petróleo** (que no es un slime).
  * Dentro de la sala del Rey Slime, los slimes invocados **no pueden fusionarse entre sí** para formar otro Rey Slime.
* **Charcos al caminar/pisar (no charcos gigantes por salto):**
  * Al desplazarse/pisar, el Rey Slime deja **charcos pequeños/medianos** de efectos elementales (`Veneno`, `Ralentización`, `Drenaje de Maná`), incluyendo variantes **potenciadas `×2`** (`Veneno ×2`, `Ralentización ×2`, `Drenaje ×2`).
* **Reacción química de Slime + Charco:**
  * Si cualquier slime invocado pisa uno de estos charcos, **absorbe y fusiona el efecto del charco con el suyo propio**:
    * *Mismo efecto:* escala de nivel (ej. Slime de Veneno + Charco de Veneno → **Veneno `×2`**).
    * *Efectos distintos:* crea combinación dual (ej. **Veneno + Ralentización**, **Veneno + Drenaje**, **Ralentización + Drenaje**).
    * *Triple combinación:* si pisa un tercer efecto distinto, puede formar un **charco/slime de Fusión Triple** (y de estos charcos de fusión triple pueden emerger slimes elementales, incluyendo slimes triples, pero nunca otro Rey Slime).

---

## 4. Botón en la Arena de Pruebas (`test_combat_arena`)
* Añade el botón **"Invocar Rey Slime"** dentro del `ScrollContainer` de jefes en la Arena de Pruebas (con `focus_mode = Control.FOCUS_ALL` para mando) para invocarlo directamente en prueba.