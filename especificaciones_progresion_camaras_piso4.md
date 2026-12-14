# Especificaciones Técnicas: Progresión de Rym, Balance Piso 1, Cámaras Integradas y Expansión Piso 4

## 1. Implementación Base del Piso 1 y Progresión de Rym (Transición Piso 1 -> Piso 2)
- **Piso 1 (Estado Sólido):** Implementar la estructura y progresión base del Piso 1 como punto de partida oficial del bucle de juego.
- **Tercer Dash al bajar del Piso 1 al Piso 2:**
  - En el Piso 1, Rym cuenta con su límite inicial de dashes (2 cargas).
  - Al completar/descender del **Piso 1 al Piso 2** (absorbiendo el plasma residual sólido), Rym desbloquea permanentemente un **tercer dash** (`max_dashes = 3`).
- **Indicador Visual en Pantalla de Nuevas Habilidades y Porcentaje de Daño:**
  - Cuando Rym adquiera sus habilidades nuevas o mejoras al cambiar de piso, mostrar en la interfaz exclusiva de Rym (HUD) el nuevo **porcentaje de daño** actualizado (ej. `+35 %`, `135 %`, etc.) junto con la notificación/indicador visual de la habilidad desbloqueada.

## 2. Balance de Enemigos en el Piso 1 (Gólems) y Velocidad de Ataque de Rym
- **Gólems del Piso 1:** Ajustar el daño de los gólems del Piso 1 para que inflijan el **doble de daño (`2.0x` / +100 %)** respecto a su valor base anterior.
- **Velocidad de Ataque de Rym:** Duplicar la velocidad de ataque de Rym (`2.0x` / el doble por ciento de velocidad de ataque, reduciendo a la mitad la duración/cooldown entre golpes) para equilibrar los combates frente a enemigos más letales.

## 3. Integración Permanente del Sistema de Cámaras por Zonas
- Integrar el sistema de transición de cámaras probado en el test (`Sala Fija` -> `Túnel con Seguimiento y Mini Zoom` -> `Encuadre de Sala`) directamente en el **flujo normal de los pisos y habitaciones** del juego (no solo como escena aislada de prueba).
- Asegurar que al cruzar los pasillos/túneles entre cámaras se active suavemente el seguimiento con leve aumento de zoom, y al entrar a una sala se encuadre la habitación correspondiente sin quedarse trabado.

## 4. Expansión del Piso 4 (Pasillo Largo y Arena del Serafín)
- **Pasillo de acceso 4 veces más largo:** Multiplicar por **4 (`4.0x`)** la longitud del pasillo recto previo a la sala del trono en el Piso 4 para aumentar la tensión antes del jefe final.
- **Arena de Batalla del Serafín 3 veces más grande:** Al terminar el pasillo largo, la sala/arena del trono donde se libra la batalla contra **El Serafín** debe ser **3 veces más grande (`3.0x`)** en dimensiones que su tamaño actual, dando espacio amplio para los espejos ×3 y las fases del jefe.
- **Ocultar Minimapa en el Piso 4:** Desactivar/ocultar automáticamente la interfaz del minimapa (`Control` / `Panel` del mapa) en cuanto el jugador entre al **Piso 4** (tanto en el pasillo largo como durante la batalla final contra El Serafín).