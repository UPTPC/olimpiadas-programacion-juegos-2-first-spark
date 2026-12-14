# Jefe Piso 2 — Acuarium / Tulpa Hidromorfa y Jefe Secreto Rey Slime (Paquete Autocontenido)

Copia fiel de las escenas, scripts, estadísticas reales y dependencias del jefe del **Piso 2** (y su jefe secreto alquímico) extraídos del proyecto principal.

## Jefes Incluidos y Estadísticas Reales
- **Acuarium / Tulpa Hidromorfa (`JefePiso2Tulpa`)** (`jefe_piso2_tulpa.tscn` / `jefe_piso2_tulpa.gd`):
  - **Base Fase 1:** `700.0 HP` (`2100.0 HP` en Shadow `×3`), deslizamiento `156.31 px/s`, impulso `670.0 px/s` (daño `3.0` + parálisis `1.0 s` o wall-slam stun `3.0 s`), nado en río `460.0 px/s`, red de `6` charcos estratégicos, Olas de Agua `5.0` (`tulpa_water_wave.gd`) y Lanza a Presión `6.0` a `920.0 px/s` (`tulpa_water_lance.gd`) tras `1.50 s` de parálisis por fallo.
  - **Fase 2 (`<= 350.0 HP`):** se divide en **`2` clones** (`0.72×` escala, `175–210 HP` c/u, `power_scale = 0.65`).
- **Rey Slime — Soberano Cian (Jefe Secreto Piso 2)** (`rey_slime.tscn` / `rey_slime.gd` / `rey_slime_pit_helper.gd`):
  - `500.0 HP`, daño de aplastamiento/contacto `15.0`, marcha `88.0 px/s`, salto `345.0 px/s` (`0.58 s`), escala `2.5×` Giga Slime, charcos de pisada (`36%` potenciados `×2`) e invocación de slimes con reacciones químicas.
- **Dependencias autocontenidas:** `tulpa_boss_river.gd`, `tulpa_water_wave.gd`, `tulpa_water_lance.gd`, `slime_liquido.tscn` / `.gd`, `slime_puddle.gd`, `orbe_curacion.tscn` / `.gd`, `llave_sala.tscn` / `.gd` y `serafin_shadow_fx.gd`.
