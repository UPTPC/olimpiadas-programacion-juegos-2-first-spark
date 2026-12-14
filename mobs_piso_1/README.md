# Mobs Piso 1 — Estado Sólido (Paquete Autocontenido)

Copia fiel de las escenas, scripts, estadísticas reales y dependencias de los enemigos del **Piso 1** extraídos del proyecto principal.

## Entidades Incluidas y Estadísticas Reales
- **Ácaro de Escoria** (`acaro_escoria.tscn` / `acaro_escoria.gd`): `22.0 HP`, daño `1.0` (Salas 1–3) / `1–2` (Salas 4–8) / `1–3` (Sala 9+), patrulla `58.0 px/s`, enjambre `181.5 px/s`, embestida `313.5 px/s`, excavación `380.0 px/s`, evasión `8%`, backstab `×1.8`.
- **Gólem Sólido** (`golem_solido.tscn` / `golem_solido.gd` + `sprites/`): `200.0 HP`, daño base `8.0` (`8 / 12 / 16` en P1), patrulla `56.0 px/s`, persecución `114.0 px/s`, embestida `340.0 px/s`, blindaje `1% HP` (+`3.0` Mananita) y ventana `VULNERABLE` de `2.30 s` en el cristal dorsal.
- **Esqueleto de Hierro** (`esqueleto_hierro.tscn` / `esqueleto_hierro.gd`): `90.0 HP` (`270.0 HP` variante Corrupta `1% ×3`), daño `10.0` (`30.0` Corrupto), patrulla `95.0 px/s`, persecución `195.0 px/s`, guardia frontal `100%` y ventana `VULNERABLE` de `2.50 s` tras atacar.
- **Nyx** (`nyx.tscn` / `nyx.gd` / `nyx_crystal_arrow.gd`): `50.0 HP`, flecha esmeralda `5.0` (`460.0 px/s`) + estallido de `8` fragmentos de `4.0` daño, acecho `192.0 px/s`, huida `242.0 px/s` (`<= 190 px`).
- **Dependencias autocontenidas:** `orbe_curacion.tscn` / `.gd`, `llave_sala.tscn` / `.gd` y `sprites/golem_normal/` + `golem_video1_temp_sheet.png`.
