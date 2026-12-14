# GDD Técnico - La Caída del Centinela (Fase 8 Completa: Escala 40 HP, Regreso del Abismo, Esqueleto de Hierro y Notificaciones Estilo Solo Leveling)

## 1. Nueva Escala de Salud (20 Corazones = 40 HP) y Escalado de Daño (`player.gd` / `game_state.gd`)
- **Salud máxima inicial de Rym:** Establecer `player_max_hp = 40.0` (equivalente a `20` corazones donde `1.0 HP = medio corazón` y `2.0 HP = 1 corazón completo`). Actualizar la barra de vida del HUD para reflejar la escala `/ 40`.
- **Recorte de ganancia de recursos:**
  - **Mananita:** Reducir un **`25%`** la ganancia al golpear o matar enemigos (pasa de `+5%` a **`+3.75%`** por golpe conectado y de `+10%` a **`+7.5%`** por enemigo derrotado).
  - **Curación:** Reducir un **`30%`** toda ganancia de vida proveniente de orbes o interacciones de sala, **excepto** en las fuentes mágicas de las **Salas Chill** (donde se mantiene la curación completa).
- **Escalado de Daño Enemigo por Distancia (`distance` desde la Sala 0):**
  - **Ácaros de Escoria:**
    - Distancia `0 - 1`: **`1.0 HP`** (medio corazón).
    - Distancia `2`: **`2.0 HP`** (1 corazón).
    - Distancia `3`: **`3.0 HP`** (1.5 corazones).
    - Distancia `4+` (tope): **`5.0 HP`** (2.5 corazones).
  - **Golems Sólidos:**
    - Distancia `0 - 1`: **`4.0 HP`** (2 corazones).
    - Distancia `2 - 3`: **`6.0 HP`** (3 corazones).
    - Distancia `4+` (tope): **`8.0 HP`** (4 corazones).

## 2. Habilidad de Teletransporte: *Regreso del Abismo* (`Tecla G`) (`player.gd` / `hud.gd`)
- **Restricción de uso:** Solo puede activarse cuando Rym está fuera de combate activo (`is_in_lockdown == false`, es decir, en salas limpias o pasillos). Si está encerrado peleando con rejas cerradas, pulsar `G` muestra un aviso breve en pantalla: `"No puedes usar Regreso del Abismo en combate"`.
- **Ventana Modal Estilo *Solo Leveling*:**
  - Al pulsar `G` en zona segura, aparece un panel translúcido oscuro con bordes brillantes azul neón/violeta: **`[ ¿Deseas activar Regreso del Abismo? ]`** detallando el coste exacto y con botones **`[ SÍ ]`** / **`[ NO ]`**.
- **Canalización de `2.0 segundos` (Estilo Recall de *Mobile Legends*):**
  - Al confirmar **`SÍ`**, Rym queda inmovilizado durante **`2.0 s`** mientras se dibuja un círculo rúnico de invocación luminoso alrededor de sus pies (preparado para vincular su animación futura). Si Rym recibe daño durante esos `2.0 s`, la canalización se cancela.
- **Costes y Destino:**
  - **Si existe un Checkpoint activo (Sala Chill descubierta en el piso actual):** Teletransporta a Rym al centro de la última Sala Chill visitada y consume **`50%` de Mananita** y **`50%` de Estamina**.
  - **Si NO existe Checkpoint en el piso:** Teletransporta a Rym al centro de la **Sala 0** del piso actual y consume **`100%` de Mananita**, **`100%` de Estamina** y **`10.0 HP` (`5 corazones`)** (dejándolo mínimo en `1.0 HP` si tenía menos).

## 3. Notificación Estilo *Solo Leveling* al Avanzar de Piso (`hud.gd` / `game_state.gd`)
- Cuando Rym derrota al Jefe del piso y cruza el portal hacia el siguiente nivel (`current_floor += 1`), antes de liberar el movimiento en el nuevo piso debe desplegarse en el centro de pantalla una **Ventana de Notificación del Sistema (estilo *Solo Leveling*)**:
  - **Estética:** Panel oscuro semitransparente (`#0B1120` con alpha `0.92`), borde luminoso azul cian/violeta (`#38BDF8`), tipografía limpia y destello visual de subida de nivel.
  - **Contenido dinámico mostrando la suma exacta:**
    - Título: **`[ NOTIFICACIÓN DEL SISTEMA — ABSORCIÓN DE PLASMA ]`**
    - Subtítulo: **`Has purificado al guardián y avanzado al Piso X. Estadísticas mejoradas:`**
    - Líneas de stats calculadas en tiempo real:
      - `HP Máximo: [HP_ANTERIOR] HP + [INCREMENTO] HP = [NUEVO_HP] HP` (ej. `40 HP + 6 HP = 46 HP`, restaurando también la vida actual al nuevo máximo).
      - `Velocidad Base: [VEL_ANTERIOR] + 15 = [NUEVA_VEL]`
      - `Filo de K-Setsúna: [DAÑO_ANTERIOR]% + 10% = [NUEVO_DAÑO]%`
  - **Cierre:** Botón **`[ ACEPTAR ]`** (o pulsar `Enter` / `Espacio`) que cierra la ventana y reanuda el control.

## 4. IA Avanzada de Ácaros de Escoria y Pilares Infestados (`acaro_escoria.gd` / `dungeon_generator.gd`)
1. **Evasión (`8%`) y Flanqueo Coordinado:**
   - **Esquiva:** Al entrar en el área de corte básico de K-Setsúna, cada ácaro tiene un **`8%` de probabilidad** de dar un pequeño salto evasivo hacia atrás o hacia un lado, esquivando el golpe.
   - **Rodeo:** Cuando hay `3` o más ácaros persiguiendo a Rym, la mitad de ellos aplica un vector lateral (`flank_offset`) para rodear a Rym por los flancos en lugar de amontonarse todos en línea recta.
2. **Pilares Generadores de Escoria:**
   - En las salas de combate que tengan pilares interiores, seleccionar aleatoriamente **`~40%`** de esos pilares como **Pilares Infestados** (con un ligero brillo/grieta violeta).
   - Mientras la sala esté en combate (`is_in_lockdown == true`) y Rym se acerque a menos de `150 px` de un Pilar Infestado, el pilar genera **`1` a `2` Ácaros de Escoria** cada `6.5 segundos`, con un **límite máximo estricto de `3` activaciones por pilar** (sumándolos al contador de enemigos vivos de la sala para que las puertas no se abran hasta eliminarlos). Una vez superada la sala, los pilares quedan inertes para siempre.

## 5. Nuevo Enemigo del Piso 1: *Esqueleto de Hierro* (`esqueleto_hierro.tscn` / `esqueleto_hierro.gd`)
- **Aparición:** A partir de salas con **`distance >= 5`** con un **`80%` de probabilidad** de aparecer (`1` o `2` por sala profunda).
- **Variante Élite Mutada (`1%` de probabilidad):** Al instanciarse, tiene un **`1%` de probabilidad** de nacer como **Esqueleto de Hierro Corrupto (x3)**: escala ligeramente más grande (`1.25x`), aura carmesí/violeta y **`x3` en todas sus estadísticas** (vida, velocidad y daño).
- **Visual Provisional:** Figura esbelta de acero templado (`32x50 px`, color gris metálico `#CBD5E1` con ojos azul helado, gran espada plateada y barra de postura/guardia encima).
- **Stats Base:** `90 HP` (soporta varios golpes de K-Setsúna), velocidad rápida (`195 px/s`), daño de espada **`10.0 HP` (`5 corazones`)**.
- **Mecánica de Duelo (Guardia y Contraataque):**
  1. **Modo Guardia Activa (Estado por defecto):** Mientras su barra de guardia está cargada, bloquea el **`100%` del daño** (`0` de daño recibido ante ataques normales **y también ante *Mirada del Prisma***). Al golpearlo con la guardia arriba, suelta chispas metálicas azules, empuja ligeramente hacia atrás a Rym (`40 px`) y aplica un leve *screen shake*.
  2. **Ataque de Espada Corta:** Cuando Rym entra en rango cercano, el Esqueleto lanza un tajo rápido cuyo alcance es un **`20%` más corto** que el alcance del corte básico de K-Setsúna.
  3. **Ventana Vulnerable (`2.5 segundos`):** Inmediatamente después de lanzar su ataque, baja su guardia durante **`2.5 segundos` exactos**. En ese estado recibe el `100%` del daño normal de K-Setsúna y, si recibe **Mirada del Prisma (`R`)** con la guardia baja, sufre **`45%` de su vida máxima** (`25%` si es la variante Corrupta `x3`).