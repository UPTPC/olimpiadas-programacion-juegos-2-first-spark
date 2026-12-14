# Mobs Piso 2 — Estado Líquido (Paquete Autocontenido)

Copia fiel de las escenas, scripts, estadísticas reales y dependencias de los enemigos del **Piso 2** extraídos del proyecto principal.

## Entidades Incluidas y Estadísticas Reales
- **Charky / Sharky (`PuddleLurker`)** (`puddle_lurker.tscn` / `puddle_lurker.gd` / `water_jet_projectile.gd`): `46.0 HP`, proyectil de agua `5.0` (`430.0 px/s`), invulnerable sumergido, intercambio entre charcos en `0.40 s` (`<= 340 px`) y cadencia alterna `3.0 s / 4.0 s`.
- **Lancero Acústico / Lanzador (`BlueLiquidMob`)** (`blue_liquid_mob.tscn` / `blue_liquid_mob.gd` / `blue_liquid_projectile.gd`): `68.0 HP`, ráfaga de `4 × 3.0` proyectiles cortables (`330.0 px/s`, `7` en piso `>= 8`) cada `0.78 s` y barrido melee de lanza líquida `5.0` (`<= 92 px`), acecho `132.0 px/s`.
- **Slime Líquido y Variantes** (`slime_liquido.tscn` / `slime_liquido.gd` / `slime_puddle.gd`):
  - Medianos: Maná `64.0 HP`, Veneno/Ácido `58.0 HP`, Viscoso `72.0 HP` (daño `3.0`, salto `87 px / 0.52 s`, sueltan `2` o `3` minis + charco elemental `8.0 s`).
  - Mini-Slime: `24.0 HP`, daño `2.0`, fusión tras `5.0 s`.
  - Fusiones Doble (`×1.45 HP`, daño `4.0`) y Triple (`×1.90 HP`, daño `5.0`).
  - **Giga Slime:** `200.0 HP`, daño `10.0`, escala `1.75×`, velocidad `×0.85`, charco `×1.40` y división en `2` medianos.
- **Sloog** (`sloog.tscn` / `sloog.gd` / `oil_puddle.gd` / `oil_slow_effect.gd`): `100.0 HP`, melee `6.0`, explosión al morir `10.0` (`0.50 s`), charco de petróleo denso `12.0 s` (`7.0` daño + slow `0.50×`), ciclo `2.6 s` vulnerable / `1.8 s` inmune con requisito de proximidad `<= 64 px`.
- **Dependencias autocontenidas:** `orbe_curacion.tscn` / `.gd`.
