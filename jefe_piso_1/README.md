# Jefe Piso 1 — Rey Gólem / El Coloso de Basalto (Paquete Autocontenido)

Copia fiel de la escena, script, estadísticas reales y dependencias del jefe del **Piso 1** extraídos del proyecto principal.

## Jefe Incluido y Estadísticas Reales
- **Guardián del Piso 1 — Rey Gólem (`GuardianPiso1`)** (`guardian_piso1.tscn` / `guardian_piso1.gd`):
  - **Base:** `500.0 HP`, persecución `154.0 px/s`, embestida de hierro `670.0 px/s` (`1.20 s` `VULNERABLE` al chocar contra muro), Golpe Sísmico Frontal `6.0` (`220 px`), Embestida `8.0`, Alzamiento de `1–2` Barreras Sólidas, Réplica Telúrica `8.0` (radio `315 px`, CD `3.2 s`) e invocación pasiva (`80%`, máx. `4`) de `Ácaro de Escoria` (`2.0` daño).
  - **Modo Shadow ×3 (`is_serafin_shadow_x3`):** `2700.0 HP` (`900 × 3`), daños `×3` (`18 / 24 / 24`), velocidad de ataque `+25%` (`837.5 px/s` embestida) y encierro de `4` paredes en cuadro cerrado.
- **Respaldo incluido:** `rey_golem_dummy.tscn` / `rey_golem_dummy.gd` (`1.0 HP`).
- **Dependencias autocontenidas:** `acaro_escoria.tscn` / `.gd`, `orbe_curacion.tscn` / `.gd`, `llave_sala.tscn` / `.gd`, `serafin_shadow_fx.gd` y `sprites/golem_video1_temp_sheet.png`.
