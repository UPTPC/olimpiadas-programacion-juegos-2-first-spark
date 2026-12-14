# Mobs Piso 3 — Estado Gaseoso / Aire (Paquete Autocontenido)

Copia fiel de las escenas, scripts, estadísticas reales y dependencias de los enemigos de aire del **Piso 3** extraídos del proyecto principal.

## Entidades Incluidas y Estadísticas Reales
- **Burbuja Presurizada** (`burbuja_presurizada.tscn` / `burbuja_presurizada.gd`): resistencia aleatoria de **`4 a 7` golpes** (`1` daño máximo recibido por golpe/frame), daño de contacto `4.0`, velocidad de rebote `325.0 → 403.0 px/s` y explosión final de **`10.0` daño** en radio `158.0 px`.
- **Avispa de Aire** (`avispa_aire.tscn` / `avispa_aire.gd`): `80.0 HP`, daño de embestida `4.0`, reposición orbital `340.0 px/s` (radio `245 px`), embestida rectilínea `1320.0 px/s` (`539.0 px`), secuencia aleatoria de `10` pasos (`5` reposiciones + `5` embestidas) y ventana intangible de `2.0 s` entre golpes recibidos.
- **Dependencias autocontenidas:** `orbe_curacion.tscn` / `.gd`.
