# Jefe Piso 3 — Céfira, Heraldo del Viento (Paquete Autocontenido)

Copia fiel de la escena, script, estadísticas reales y dependencias de la jefa del **Piso 3** extraídos del proyecto principal.

## Jefa Incluida y Estadísticas Reales
- **Céfira — Heraldo del Viento (`JefePiso3Aire`)** (`jefe_piso3_aire.tscn` / `jefe_piso3_aire.gd`):
  - **Base:** `900.0 HP`, planeo orbital `300.0 px/s` (radio `240 px`), dash evasivo `648.0 px/s`, ráfaga de contacto `5.0`.
  - **Ráfagas Intercaladas (`air_wind_projectile.gd`):** CD `3.0 s`, `3` flechas por ráfaga a `410.0 px/s` con homing parcial suave (`1.45 rad/s` por `1.35 s`), alternando Flecha Blanca (`6.0` daño) y Flecha Tóxica (`5.5` daño + `2.0 s` veneno).
  - **Nubes Volumétricas (`air_effect_cloud.gd`):** `2` nubes cada `5.0 s` (radio `96 px`, duración `14.0 s`, máx. `6`), combinando Hielo, Oscuridad/Ceguera, Cansancio y efectos de Slimes.
  - **Torbellino (`air_boss_whirlwind.gd`):** CD `8.4 s`, duración `5.5 s`, radio `270.0 px`, atrae a Rym, curva proyectiles y fusiona nubes cercanas en el núcleo.
  - **Modo Shadow ×3 (`is_serafin_shadow_x3`):** `3600.0 HP`, daños `×3`, `+20%` velocidad (`360.0 / 777.6 px/s`), `5` flechas por ráfaga, torbellino `364.5 px` y nubes de `2` efectos simultáneos.
- **Dependencias autocontenidas:** `air_effect_cloud.gd`, `air_boss_whirlwind.gd`, `air_wind_projectile.gd` y `serafin_shadow_fx.gd`.
