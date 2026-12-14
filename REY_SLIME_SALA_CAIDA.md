# SALA ESPECIAL Y CAÍDA POR SUELO ROTO — REY SLIME

> **Instrucción para el agente (Modo Ahorro de Tokens):** Revisa únicamente la implementación actual del Rey Slime (`rey_slime.gd` / `slime_liquido.gd`), el gestor de salas/transiciones (`dungeon_generator.gd` / `game_state.gd`) y la Arena de Pruebas (`test_combat_arena.gd`). No leas archivos ajenos. Valida `0` errores en consola al finalizar.

---

## 1. Verificación / Creación de la Sala Especial del Rey Slime
- Verifica si ya existe la **Sala Especial del Rey Slime** (arena amplia dedicada de temática cian/gelatinosa, más grande que una cámara normal pero menor que la sala del Serafín Final, donde las fusiones hacia Rey Slime están bloqueadas para que no aparezca un segundo Rey Slime).
- Si aún no existe o quedó incompleta, créala como arena dedicada con colisiones periféricas, iluminación ambiental cian/subterránea y salida/portal de retorno al derrotar al Rey Slime (regresando a la mazmorra o a la Arena de Pruebas según desde dónde se invocó).

---

## 2. Secuencia de Invocación: Suelo Resquebrajado y Animación de Caída
- Tanto cuando se cumple la **fusión secreta** en la mazmorra como cuando se pulsa el botón **"Invocar Rey Slime"** en la Arena de Pruebas (`test_combat_arena`):
  1. Se muestra la **secuencia cinemática de `5.0 s`**: el suelo bajo Rym y la fusión empieza a **resquebrajarse con grietas brillantes cian/oscuras**, vibración progresiva de cámara y caída de escombros.
  2. El suelo cede y se abre un **boquete/agujero**, reproduciendo una **animación de caída de Rym** (encogimiento/descenso vertical con estela de viento y fundido oscuro) mientras el botón de la Arena de Pruebas también dispara exactamente esta misma transición hacia la Sala Especial (en lugar de invocarlo encima de la arena normal).
  3. Al aterrizar en el centro de la **Sala Especial del Rey Slime**, cae desde lo alto el **Rey Slime** (`2.5×` Giga Slime, azul cian con su coronita dorada tosca, `500 HP`, `15 DMG`) con impacto de ondas gelatinosas e inicia el combate.