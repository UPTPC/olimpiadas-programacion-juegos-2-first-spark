# Especificaciones Técnicas: Guardián del Piso 1 (400 HP), Daño Numérico Real de Rym y Debug (`F2`)

## 1. Daño Real de Rym y Visualización en HUD / Notificaciones

* **Eliminar porcentajes ambiguos (`100% + 10%`):** Tanto en el HUD lateral izquierdo de Rym como en el panel de `[ NOTIFICACIÓN DEL SISTEMA — ABSORCIÓN DE PLASMA ]`, mostrar el **valor numérico real de daño por golpe** (y nunca más solo `100%` o `110%`).
* **Consistencia de daño:** Rym inflige exactamente su mismo daño base numérico tanto a enemigos comunes (mobs) como a minijefes y jefes (sin reducciones ocultas arbitrarias ni *cooldowns* artificiales que bloqueen golpes rápidos).
* **Valores numéricos exactos de Rym:**
  * **Piso 1 (Inicio):**
    * **Vida Máxima:** `40 HP`
    * **Ataque básico (Filo de K-Setsúna):** `12` de daño por golpe (con `200%` velocidad de ataque).
    * **Destello Negro (Base):** `22` de daño (sin rompemuros ni empuje todavía).
  * **Post-Piso 1 (Al avanzar al Piso 2 tras absorber plasma sólido):**
    * **Vida Máxima:** `40 HP -> 60 HP` (`+20 HP`).
    * **Ataque básico (Filo de K-Setsúna):** `12 -> 16` de daño por golpe (`+4` de daño real).
    * **Destello Negro (Potenciado):** `22 -> 28` de daño + **destruye muros/bloques sólidos** + **empuje direccional (knockback)** hacia donde Rym apunta (sin atraer enemigos).
    * **Aumento normal de estadística:** `Max Dashes: 2 -> 3`.

## 2. Notificación del Sistema (Ajustes Visuales y de Texto)

* Reducir un **5 %** el tamaño del panel central de notificación.
* Eliminar la duplicación de texto entre la barra superior y el panel central.
* Listar `Max Dashes: 2 -> 3` como mejora normal de atributo, y reservar el bloque de **`¡NUEVA HABILIDAD!`** exclusivamente para la evolución del **Destello Negro** (fuerza para destruir bloques sólidos y empujar enemigos).

## 3. Guardián del Piso 1 — El Coloso de Basalto (Estado Sólido)

* **Estadísticas base (Piso 1):** **`400 HP`** (compensando la alta velocidad de ataque al `200%` de Rym y el escalado por distancia de los enemigos del piso, sin bloquear golpes con invulnerabilidad artificial).
* **Kit de 4 habilidades/ataques equilibrados:**
  1. **Golpe Sísmico Frontal:** Al tener a Rym en rango medio, prepara un golpe pesado (`0.6 s` de aviso) que libera una onda corta de roca frontal.
  2. **Embestida de Hierro:** Marca una línea recta hacia Rym (`0.75 s` de telegrafiado) y embiste; si falla o choca contra el borde de la sala, queda **vulnerable durante `1.2 s`**.
  3. **Alzamiento de Barreras Sólidas (1 a 2 muros parciales):** Levanta únicamente **1 o 2 muros sólidos parciales** (nunca 3, para evitar encerrar al jugador en forma de "U" frente al jefe). Siempre dejan espacio libre alrededor para rodear en el Piso 1, y en el Piso 4 (Espejos ×3) se destruyen con el Destello Negro potenciado.
  4. **Nueva Habilidad — Réplica Telúrica:** Golpea el suelo con ambos puños y genera un anillo/onda expansiva telegrafiada en el suelo (`0.8 s` de aviso visual en rojo/naranja antes de detonar) que obliga a Rym a usar su `Dash` en el momento justo o salir del radio de impacto.
* **Drop de la Llave del Piso 1:**
  * Al derrotar al Guardián, la llave **no cae encima de Rym**, sino en el centro de la arena (o desplazada al menos `120 px` lejos de Rym) con un delay de `0.5 s` antes de poder recogerla para que se aprecie su diseño.

## 4. Cámara Sala Inicial, Gólems y Menú Debug (`F2`)

* **Cámara 0 (Sala Inicial):** Ajustar el zoom y proporción panorámica de la sala inicial para que ocupe toda la pantalla y solo se vean las entradas en los bordes, ocultando los pasillos exteriores.
* **Gólems del Piso 1:** Mantener su daño duplicado (`2.0x`), pero ajustando su detección para que inicien el ataque (`¡APUNTANDO!`) cuando Rym entre a la **mitad / zona media de su rango**, no en el borde exterior. (Conservar su comportamiento actual de hitbox trasera).
* **Menú `F2` con acceso directo a Jefes:** Añadir al lado de cada botón de piso un botón directo a su jefe (`Piso 1 | Jefe Piso 1`, `Piso 2 | Jefe Piso 2`, `Piso 3 | Jefe Piso 3`, `Piso 4 | Jefe Final Serafín`).