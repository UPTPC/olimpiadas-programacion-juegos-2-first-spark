# Referencia Maestra de Estadísticas — La Caída del Centinela

> **Documento maestro único de consulta** generado leyendo directamente los scripts `.gd` actuales del proyecto (`player.gd`, `game_state.gd`, `dungeon_generator.gd`, `void_reflect_push_effect.gd`, `prism_gaze_eyes_fx.gd`, `test_3d_realm.gd` y los scripts individuales de enemigos, proyectiles, charcos y jefes).
>
> - **Conversión de corazones:** `1.0 HP = 0.5 ♥` (`2.0 HP = 1.0 ♥`). La vida base de Rym (`40.0 HP`) equivale a `20 ♥`.
> - **Atajos de inspección en partida (`game_state.gd`):**
>   - `F1`: Revelar minimapa completo | `F2`: Teletransporte rápido a Pisos 1–4, Jefes y Plano 3D
>   - `F3`: Menú de invocación de pruebas + Selector de Fase de Rym (`Fase 1`, `Fase 2`, `Fase 3`)
>   - `F4`: Simulador idempotente de derrota de jefe y absorción de plasma
>   - `F5`: Superposición global de todas las hitboxes en tiempo real
>   - `F6`: Sala de Exhibición estática y sin IA (mobs y variantes en los `8` ángulos, proyectiles y entidades/charcos)
> - **Controles de Rym (`user://controls_config.cfg`, menú de 3 pestañas en Pausa/Menú Principal):**
>   - **Teclado y Ratón (`[keyboard_mouse]`):** `WASD`/Flechas mover, `Clic Izq.`/`J` ataque básico (`attack_basic`), `Espacio`/`Shift` Dash, `Q`/`Clic Der.` `Destello Negro` (`skill_black_flash`), `E`/`2` `Reflejo del Vacío` (`skill_void_reflect`), `R`/`F` `Mirada del Prisma` (`skill_prism_gaze`), `G` `Regreso del Abismo`, `C` interactuar, `M` mapa, `ESC` pausa.
>   - **Mando (`[gamepad]`, pestaña dinámica en vivo):** Stick Izq./Cruceta mover, Stick Der. apuntar, `A/✕` (`R2`) ataque, `B/○` (`R1`) Dash, `X/□` (`L2`) `Destello Negro`, `Y/△` `Reflejo del Vacío`, `LB/L1` `Mirada del Prisma`, `R3` `Regreso del Abismo`, `L3` interactuar, `Select` mapa, `Start` pausa; `Deadzone` ajustable (`0.10`–`0.40`, defecto `0.20`) y `Vibración` activable/desactivable. Pestaña `Táctil` (`[touch]`) reservada como *Próximamente*.

---

## Índice

1. [Rym — Fases, Evoluciones, Recursos y Habilidades](#1-rym--fases-evoluciones-recursos-y-habilidades)
   - [1.1 Estadísticas de Rym por Fase / Estado](#11-estadísticas-de-rym-por-fase--estado)
   - [1.2 Absorción de Plasma Residual y Bono de Cámaras Rojas](#12-absorción-de-plasma-residual-y-bono-de-cámaras-rojas)
   - [1.3 Recursos: Mananita, Estamina, Dash, Defensa y Curación](#13-recursos-mananita-estamina-dash-defensa-y-curación)
   - [1.4 Habilidades Activas y Evoluciones de Rym](#14-habilidades-activas-y-evoluciones-de-rym)
   - [1.5 Estados Alterados, Debuffs y Resistencias sobre Rym](#15-estados-alterados-debuffs-y-resistencias-sobre-rym)
2. [Sistemas Globales de Mazmorra: Escalado, Variantes Raras y Spawn](#2-sistemas-globales-de-mazmorra-escalado-variantes-raras-y-spawn)
   - [2.1 Escalado Acumulativo de Vida por Sala (`+10%`, tope `×2.0`)](#21-escalado-acumulativo-de-vida-por-sala-10-tope-20)
   - [2.2 Escalado de Daño por Distancia (Ácaros y Gólems)](#22-escalado-de-daño-por-distancia-ácaros-y-gólems)
   - [2.3 Variantes Raras Globales (`1% ×3` y `0.01%` Dorada)](#23-variantes-raras-globales-1-3-y-001-dorada)
   - [2.4 Estructura de Pisos y Reglas de Spawn por Piso y Sala](#24-estructura-de-pisos-y-reglas-de-spawn-por-piso-y-sala)
3. [Enemigos y Variantes por Piso](#3-enemigos-y-variantes-por-piso)
   - [3.1 Piso 1 — Estado Sólido](#31-piso-1--estado-sólido)
   - [3.2 Piso 2 — Estado Líquido (Slimes, Fusiones, Giga Slime, Charky, Lancero y Sloog)](#32-piso-2--estado-líquido-slimes-fusiones-giga-slime-charky-lancero-y-sloog)
   - [3.3 Piso 3 — Estado Gaseoso / Aire (Avispa de Aire y Burbuja Presurizada)](#33-piso-3--estado-gaseoso--aire-avispa-de-aire-y-burbuja-presurizada)
4. [Jefes de Piso y Jefe Final](#4-jefes-de-piso-y-jefe-final)
   - [4.1 Tabla Comparativa de Jefes](#41-tabla-comparativa-de-jefes)
   - [4.2 Fichas Detalladas de Mecánicas y Subvariantes de Jefes](#42-fichas-detalladas-de-mecánicas-y-subvariantes-de-jefes)

---

## 1. Rym — Fases, Evoluciones, Recursos y Habilidades

Fuentes principales: `scripts/player.gd`, `scripts/game_state.gd`, `scripts/void_reflect_push_effect.gd`, `scripts/prism_gaze_eyes_fx.gd`, `scripts/orbe_curacion.gd` y `scripts/test_3d_realm.gd`.

### 1.1 Estadísticas de Rym por Fase / Estado

Valores sin bonos adicionales de Cámaras Rojas (ver fórmulas exactas con Cámaras Rojas en la sección **1.2**):

| Fase / Estado | Vida Máx. (`HP` / `♥`) | Daño Básico (`K-Setsúna`) | Mult. Poder (`attack_power_multiplier`) | Daño `Destello Negro` | Velocidad Mov. | Dashes Máx. | Estamina Máx. | Mananita Máx. | Mejoras / Estado Especial Activo |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| **Estado Base — Fase 1 (Piso 1)** | `40.0 HP` (`20 ♥`) | `12.0` | `1.00×` | `22.0` (base) | `240.0 px/s` | `2` | `100.0` | `100.0` | Vel. ataque `2.0×` (`84 FPS`), `void_reflect_charges = 4`. |
| **Fase 2 — Post-Jefe P1 → Piso 2** | `60.0 HP` (`30 ♥`) | `16.0` | `1.33×` | `28.0` (Evo) | `255.0 px/s` | `3` | `100.0` | `100.0` | Desbloquea **Destello Negro Evolucionado** (rompemuros + empuje `1.92`). |
| **Fase 3 — Post-Jefe P2 → Piso 3 (Partida Secuencial)** | `90.0 HP` (`45 ♥`) | `24.0` | `2.00×` | `42.0` (Evo) | `332.0 px/s` (`255 × 1.30`) | `3` | `150.0` (`+50`) | `100.0` | Desbloquea **Reflejo del Vacío Evolucionado** (onda `675 px/s` + stun `1.50 s`). |
| **Fase 3 — Selector `F3` (`apply_rym_evolution_phase(3)`)** | `90.0 HP` (`45 ♥`) | `24.0` | `2.00×` | `42.0` (Evo) | `312.0 px/s` (`240 × 1.30`) | `4` | `150.0` (`+50`) | `100.0` | Variante directa de testeo en `F3` (`312 px/s` y `4` cargas de dash; línea base `F4` usa `312 px/s` y `3` dashes). |
| **Fase 4 — Post-Jefe P3 → Piso 4 (Resonancia de Plasma base `+25%`)** | `113.0 HP` (`56.5 ♥`) | `30.0` | `2.50×` | `53.0` (Evo) | `347.0 px/s` *(o `327.0` desde `F4`)* | `3` | `150.0` | `100.0` | Resonancia de Plasma Piso 4 (`+25%` base sobre atributos previos + bono de Cámaras Rojas). |
| **Poder Prohibido — Alteración 3D (`test_3d_realm.gd`)** | Sincronizada (`GameState.player_hp / max_hp`) | `max(12.0, basic)` (`12 / 16 / 24 / 30+`) | Igual a fase activa | Color evolutivo en onda 3D | `9.2 m/s` (FPS 3D) | ∞ *(CD `0.55 s`, impulso `19.5 m/s`)* | No consume | No consume | Dura `15.0 s` en arena 3D (`R = 21 m`), salto `7.4 m/s`, gravedad `19.5 m/s²`, corte proyectado (`34 m/s`, alcance `20 m`, CD `0.24 s`), i-frames `0.45 s` al recibir golpe. |

> **Nota técnica sobre «Espejos» / cargas de reflejo en los scripts actuales:**
> En `player.gd` (`@export var void_reflect_charges: int = 4`) y `game_state.gd` (`var void_reflect_charges: int = 4`) se conserva la propiedad persistente de `4` cargas base; no existe en los `.gd` actuales una transformación separada llamada literalmente `"Espejos ×3"` (el multiplicador `×3` en código corresponde a las variantes raras `1% ×3`, `Esqueleto Corrupto ×3` y `El Serafín Excepcional 0.0125% ×3`), mientras que la habilidad de espejo/vacío activa de Rym es **Corte / Reflejo del Vacío (`E`)**, la cual opera por coste de Mananita/Estamina y cooldown sin gastar cargas limitadas.

---

### 1.2 Absorción de Plasma Residual y Bono de Cámaras Rojas

Fuente: `GameState.apply_plasma_absorption()` (`scripts/game_state.gd`).

Al ganar **Cámaras Rojas (`TRAP`)** durante un piso no se recibe curación inmediata; el bono queda almacenado y se consume al derrotar al jefe del piso:

- **Base fija de absorción (`PLASMA_BASE_ATTR_PCT`):** `0.25` (`+25%`)
- **Cámara Roja de `2` rondas (`RED_CHAMBER_2R_BONUS_PCT`):** `+0.08` (`+8%`) por victoria (`wins_2r`)
- **Cámara Roja de `3` rondas (`RED_CHAMBER_3R_MULT = 1.25`):** `+0.10` (`+10%`, `0.08 × 1.25`) por victoria (`wins_3r`)
- **Variables derivadas:**
  - `red_bonus_pct = 0.08 * wins_2r + 0.10 * wins_3r`
  - `total_pct = 0.25 + red_bonus_pct`
  - `red_scale_factor = 1.0 + (red_bonus_pct / 0.25)`
  - `extra_red_factor = max(0.0, red_scale_factor - 1.0)`

| Transición de Piso | Vida Máx. (`player_max_hp`) | Vel. Movimiento (`player_move_speed`) | Estamina Máx. | Daño Básico (`K-Setsúna`) | Daño `Destello Negro` | Dashes y Desbloqueo |
|---|---|---|---|---|---|---|
| **Piso 1 → Piso 2** | `+round(20 * red_scale_factor)` *(base `+20` → `60 HP`)* | `+max(10, round(15 * (1 + red_bonus_pct)))` *(base `+15` → `255`)* | `100.0` (sin cambio) | `+round(max(4, basic * 0.25) * red_scale_factor)` *(base `+4` → `16`)* | `+round(max(6, bf * 0.25) * red_scale_factor)` *(base `+6` → `28`)* | `max_dashes = 3` + **Destello Negro Evolucionado** y curación al `100%`. |
| **Piso 2 → Piso 3** | `max(90, round(90 + 30 * extra_red_factor))` | `max(vel + 10, round(vel * 1.30))` *(+`30%`)* | `max(150, stam + 50)` *(`150.0`)* | `max(24, round(24 + 8 * extra_red_factor))` | `max(42, round(42 + 14 * extra_red_factor))` | Mantiene `>= 3` dashes + **Reflejo del Vacío Evolucionado** y curación/estamina al `100%`. |
| **Piso 3 → Piso 4** | `+round(max(10, max_hp * 0.25) * red_scale_factor)` *(base `+23` → `113 HP`)* | `+max(10, round(15 * (1 + red_bonus_pct)))` *(base `+15`)* | `150.0` (sin cambio) | `+round(max(4, basic * 0.25) * red_scale_factor)` *(base `+6` → `30`)* | `+round(max(6, bf * 0.25) * red_scale_factor)` *(base `+11` → `53`)* | **Resonancia de Plasma Piso 4** y curación al `100%`. |

---

### 1.3 Recursos: Mananita, Estamina, Dash, Defensa y Curación

#### Movimiento Físico y Dash (`player.gd`)
- **Aceleración / Fricción:** `acceleration = 1900.0 px/s²` | `friction = 2200.0 px/s²` (movimiento cuantizado a `8` direcciones).
- **Dash (`Espacio` / `Shift`):**
  - **Velocidad:** `712.0 px/s` | **Duración:** `0.15 s` (~`106.8 px` por dash; otorga **invulnerabilidad completa** mientras dura `is_dashing`).
  - **Coste de Estamina:** `1.0` por dash (`0` Mananita).
  - **Cargas máximas:** `2` en Piso 1, `3` en Pisos 2–4 (`4` en selector `F3` Fase 3). Bajo efecto de charco de drenaje de maná se suprime temporalmente `-1` carga (mínimo `1` disponible).
  - **Enfriamiento de recarga (`dash_recharge_cooldown`):** `2.5 s` (restaura el total de cargas efectivas al completarse).

#### Estamina y Regeneración Exponencial (`player.gd`)
- **Máximo:** `100.0` (Pisos 1–2) | `150.0` (Pisos 3–4).
- **Bloqueo tras gasto (`STAMINA_LOCK_DURATION`):** `0.75 s` sin regenerar tras cualquier consumo de estamina (reinicia el acumulador exponencial).
- **Fórmula de regeneración exponencial (`stamina_base_exp_rate = 0.07`):**
  - Se activa cuando `stamina_lock_timer == 0` y Rym **no** está haciendo dash, atacando, canalizando `Regreso del Abismo` ni bajo el estado **Cansancio** de Céfira.
  - Escalón `step = min(4, floor(segundos_regenerando))` → tasa `0.07 * (2 ^ step)` de `max_stamina` por segundo:
    - `0.0 – 1.0 s`: **`7% / s`** (`7.0/s` en 100 | `10.5/s` en 150)
    - `1.0 – 2.0 s`: **`14% / s`** (`14.0/s` en 100 | `21.0/s` en 150)
    - `2.0 – 3.0 s`: **`28% / s`** (`28.0/s` en 100 | `42.0/s` en 150)
    - `3.0 – 4.0 s`: **`56% / s`** (`56.0/s` en 100 | `84.0/s` en 150)
    - `4.0 s+` (tope): **`112% / s`** (`112.0/s` en 100 | `168.0/s` en 150)

#### Mananita (Maná) — Máximo, Regeneración y Ganancia por Golpe / Baja
- **Mananita máxima (`max_mananita`):** `100.0` en todas las fases (inicia la partida en `0.0`, con tope estricto `clampf(0.0, 100.0)`).
- **Regeneración pasiva por tiempo:** **`0.0 / s`** (se obtiene exclusivamente en combate).
- **Ganancia por impacto:**
  - **Golpe básico válido con `K-Setsúna`:** **`+3.75`** Mananita (`mana_gain_on_basic_hit`) por enemigo impactado (cuando no es bloqueado ni esquivado).
  - **Golpe contra `Gólem Sólido` en estado INMUNE / PROTEGIDO (`golem_solido.gd`):** otorga exactamente **`+3.0` Mananita** (`immune_hit_mana_reward = 3.0`) mientras le quita el `1%` de su vida máxima, **limitado a `1` sola vez por impacto/frame físico** (`last_immune_mana_frame`) aunque solapen `BodyHitbox` y `WeakPointHitbox`, y sin sumar los `+3.75` del corte normal.
- **Ganancia al derrotar enemigos:**

| Enemigo / Categoría Derrotada | Mananita Otorgada | Script Fuente |
|---|---:|---|
| **Mini-Slime** | `+3.5` | `slime_liquido.gd` |
| **Charky (`PuddleLurker`)** | `+6.0` | `puddle_lurker.gd` |
| **Enemigos estándar / élites y Guardián P1** (`Ácaro`, `Gólem Sólido`, `Esqueleto de Hierro`, `Slime Mediano`, `Lancero`, `Sloog`, `Avispa de Aire`, `Burbuja Presurizada`, `Rey Gólem / Guardián P1`, `ReyGolemDummy`) | `+7.5` | Scripts respectivos |
| **Nyx** *(Raro P1)* y **Tulpa Hidromorfa / Clones F2** *(Jefe P2)* | `+10.0` | `nyx.gd`, `jefe_piso2_tulpa.gd` |
| **Giga Slime** *(Especial P2, Sala 6+)* | `+12.0` | `slime_liquido.gd` |
| **Céfira — Heraldo del Viento** *(Jefa P3)* | `+20.0` | `jefe_piso3_aire.gd` |
| **Rey Slime** *(Jefe Secreto P2 / Sala Especial)* | `+25.0` | `rey_slime.gd` |

#### Defensa, Knockback Recibido y Curación
- **Invulnerabilidad tras recibir golpe (`invuln_timer`):** `0.65 s` (los ticks de estado alterado ácido/veneno usan `take_status_damage()` y no activan i-frames ni empujan).
- **Knockback recibido por Rym (`KNOCKBACK_FORCE`):** `85.0 px/s` alejándose del origen del golpe (decaimiento `lerp 14.0 * delta`).
- **Orbe de Curación (`orbe_curacion.gd`):** solo aparece si ese enemigo dañó previamente a Rym. Fórmula en `OrbeCuracion.setup_from_enemy_damage()`: `(daño_infligido * 0.50) * 0.70 = 35%` del daño infligido por ese mob (imán de `135 px` a `340 px/s`). *(Nota exacta de código: `BlueLiquidMob`, `PuddleLurker` y `Sloog` pre-multiplican por `0.70` al llamar al método, resultando en `24.5%` del daño infligido).*
- **Fuentes de Santuario (`Sala Chill`, `dungeon_generator.gd`):** curan continuamente **`10.0 HP/s`** hasta el `100%` de vida al acercarse a `<= 180 px` del centro y guardan Checkpoint.

---

### 1.4 Habilidades Activas y Evoluciones de Rym

| Habilidad | Tecla Base | Daño | Coste Mananita | Coste Estamina | Cooldown | Radio / Alcance | Invuln. (`i-frames`) | Empuje / Knockback y Efectos Clave |
|---|---|---:|---:|---:|---:|---:|---:|---|
| **Filo de K-Setsúna** *(Ataque Básico)* | `Clic Izq.` / `J` | `12` → `16` → `24` → `30+` | `0` *(gana `+3.75` o `+3.0`)* | `5.0` | `0.13 s` *(`0.26 / 2.0`)* | ~`62 px` frontal (duración `0.11 s`) | — | Avance corto `95 px/s`; knockback estándar `1.0×` (`85 px/s` en la mayoría de mobs); corta `cuttable_projectiles`; **no atraviesa** Gólems inmunes ni guardia de Esqueleto. |
| **Destello Negro** *(Base — Piso 1)* | `Q` / `Clic Der.` | `22.0` | `20.0` | `20.0` | `3.2 s` | Línea `220.0 px` (`1350 px/s`) | `0.25 s` | **Empuje `0.0×`**; **atraviesa cuerpos enemigos** y se coloca `40 px` a la espalda del objetivo (`perp <= 48 px`); deja estela activa de `1.6 s` (chequeo cada `0.16 s`) y corta proyectiles (`<= 44 px`). |
| **Destello Negro Evolucionado** *(Piso 2+)* | `Q` / `Clic Der.` | `28` → `42` → `53+` | `20.0` | `20.0` | `3.2 s` | Línea `220.0 px` (`1350 px/s`) | `0.25 s` | **Empuje direccional residual `1.92×`** (`2.4 × 0.80`, reducido un `-20%`) hacia donde apunta Rym; **destruye muros/bloques** (`destructible_solid_blocks` a `<= 58 px`, salvo barreras de jefe en P1) y **parte/atraviesa olas parciales de Tulpa** (`<= 120 px`). |
| **Corte / Reflejo del Vacío** *(Base y Evo Piso 3+)* | `E` / `2` | `44.0` | `40.0` | `60.0` | `5.0 s` | Circular `195.0 px` | `0.35 s` | Onda expansiva (`VoidReflectPushEffect`): empuje radial controlado de **`675.0 px/s`** en centro hasta `526.5 px/s` (`0.78×`) en borde durante máx. `0.26 s` (**`50%` en Jefes**: `337.5`–`263.25 px/s`) + **stun exacto de `1.50 s`** al frenar o chocar contra muro. |
| **Mirada del Prisma** *(Definitiva)* | `R` / `F` | **`%` Vida Máx. Verdadero** *(según rango)* | `100.0` | `80.0` | `10.0 s` | Circular **`241.5 px`** *(`+15%` sobre `210`)* | `1.15 s` inicio / `0.90 s` estallido | Zoom `1.32×` + apertura de **ojo izquierdo rojo y ojo derecho azul** (`0.26 s` apertura, `0.12 s` brillo, `0.36 s` disipación) → **daño verdadero**: **`90%`** Normal/Raro, **`60%`** Élite (`GolemSolido`, `Sloog`), **`45%`** `EsqueletoHierro` vulnerable (`25%` si Corrupto `×3`; `0%` con guardia alta), **`18%`** Jefes (`boss`), **`1` golpe** en `BurbujaPresurizada`. Knockback `1.0×` (`0.8×` Sloog, `0.6× × 0.5` Céfira). |
| **Regreso del Abismo** | `G` | — | `50.0` *(Chill)* / `100.0` *(Sala 0)* | `50.0` *(Chill)* / `100.0` *(Sala 0)* | Sin CD *(fuera de combate)* | Teletransporte de piso | — | Canalización inmóvil de **`2.0 s`** (se interrumpe si Rym recibe daño o congelación). Sin Checkpoint Chill consume además **`10.0 HP` (`5 ♥`)** dejando mínimo `1.0 HP`. No disponible en combate ni en Piso 4. |

---

### 1.5 Estados Alterados, Debuffs y Resistencias sobre Rym

Fuentes: `scripts/player.gd`, `scripts/slime_puddle.gd`, `scripts/oil_puddle.gd`, `scripts/air_effect_cloud.gd`, `scripts/air_boss_whirlwind.gd`.

| Estado / Origen | Efecto Mientras Rym Está Dentro | Efecto Residual al Salir / Culminar | Resistencias / Interacciones en `player.gd` |
|---|---|---|---|
| **Charco Drenaje de Maná** *(Slime #1 / Nube #3)* | Drena **`10.0` Mananita/s** y **suprime `-1` carga de Dash** (mínimo `1` dash disponible; temporizador pausado encima). | Drena `10.0/s` durante **`1.5 s`** (`15.0` Mananita extra); la supresión de `-1` Dash dura **`5.0 s`** tras salir. | No quita HP ni aplica hitstun. |
| **Charco Ácido / Veneno** *(Slime #2 / Nube #4 / Flecha Tóxica)* | Quita **`1.0 HP` (`0.5 ♥`) cada `0.75 s`** mientras pisa el ácido y mantiene cargado el veneno en `2.0 s`. | Al salir aplica **Veneno durante `2.0 s`**: **`1.0 HP` (`0.5 ♥`) cada `1.0 s`** (`2.0 HP` totales). La Flecha Tóxica de Céfira aplica directamente `2.0 s` de este veneno. | Usa `take_status_damage()`: ignora i-frames de golpe pero **cancela `Regreso del Abismo`**. |
| **Charco Viscoso** *(Slime #3 / Nube #5)* | Reduce velocidad de movimiento a **`0.48×` (`-52%`)** (temporizador pausado encima). | Mantiene `0.48×` durante **`3.0 s`** al salir. | No reduce la velocidad fija del Dash (`712 px/s`) ni de `Destello Negro` (`1350 px/s`). |
| **Petróleo Denso** *(Sloog — `oil_puddle.gd`)* | Inflige **`7.0 HP` cada `1.45 s`** (respeta i-frames de `take_damage`) y reduce velocidad de Rym a **`0.50×` (`-50%`)** (también ralentiza a los mobs a `0.52×`). | La ralentización `0.50×` tarda **`4.0 s`** en limpiarse tras salir del petróleo. | Si coincide con Baba Viscosa o Escarcha, `player.gd` toma el multiplicador más restrictivo (`minf`), sin multiplicarlos entre sí. |
| **Nube de Hielo** *(Céfira — Nube #0)* | Acumula escarcha de `0.0` a **`3.0 s`** reduciendo gradualmente la velocidad desde **`0.86×` (`-14%`) hasta `0.34×` (`-66%`)**. | Al llegar a `3.0 s`: **Congelación total durante `2.0 s`** (`velocidad = 0`, cancela ataque, dash, `Destello Negro` y canalización `G`). Al descongelarse otorga **`0.35 s` de gracia** inmune a escarcha. Si sale antes de `3.0 s`, decae a `0.65/s`. | Mientras está congelado recibe solo `25%` del arrastre del Torbellino (`external_pull_velocity * 0.25`). |
| **Nube de Oscuridad / Ceguera** *(Céfira — Nube #1)* | Sin efecto en `0.0–1.0 s`; entre **`1.0 s` y `6.0 s`** oscurece progresivamente la pantalla (`14%` a `86%` de opacidad y bordes cerrados). | Al alcanzar `6.0 s`: **Ceguera Total (`99.2%` opacidad) durante `3.0 s`**. Si sale antes de `6.0 s`, se aclara a `1.25/s`. | No impide moverse, atacar ni usar habilidades/dashes. |
| **Nube de Cansancio** *(Céfira — Nube #2)* | Drena **`3%` de la Estamina máxima por segundo** (`3.0/s` con `100` estamina; **`4.5/s` con `150` estamina**) y **bloquea por completo la regeneración de estamina**. | Continúa drenando `3%/s` y bloqueando la regeneración durante **`2.0 s` residuales** tras salir. | Reinicia `stamina_regen_elapsed = 0.0` mientras dura. |
| **Atracción del Torbellino** *(Céfira — `air_boss_whirlwind.gd`)* | Arrastra a Rym hacia el vórtice a **`95.0 – 148.0 px/s`** (+ componente tangencial `22%`), con tope acumulado de `210.0 px/s`. | Cesa al salir del radio (`270 px`) o al expirar el torbellino (`5.5 s`). | **Inmunidad total al arrastre** durante `Dash` (`is_dashing`) y `Destello Negro` (`is_black_flashing`). |
| **Empuje / Wall-Slam de Tulpa** *(Jefe Piso 2)* | Aplica retroceso (`210 px/s`) + **parálisis de `1.0 s`** en espacio abierto. | Si durante los primeros `0.48 s` del retroceso Rym choca contra un muro o pilar sólido, se eleva a **Stun de `3.0 s`** (`TULPA_WALL_SLAM_STUN_DURATION`). | Evitable con i-frames de Dash, `Destello Negro`, `Reflejo del Vacío` o `Mirada del Prisma`. |

---

## 2. Sistemas Globales de Mazmorra: Escalado, Variantes Raras y Spawn

Fuentes: `scripts/dungeon_generator.gd` y `scripts/game_state.gd`.

### 2.1 Escalado Acumulativo de Vida por Sala (`+10%`, tope `×2.0`)

Definido en `DungeonGenerator._get_room_mob_hp_multiplier(dist)`:
- **Fórmula salas normales:** `min(2.0, 1.0 + 0.10 * max(0, dist - 1))`
- **Fórmula Cámaras Rojas (`TRAP`):** `min(2.0, _get_room_mob_hp_multiplier(dist) + 0.08 * max(0, ronda - 1))` (`+0.00` en Ronda 1, `+0.08` en Ronda 2, `+0.16` en Ronda 3, sin superar nunca `2.00×`).

| Distancia / Sala (`dist`) | Bono Acumulado | Multiplicador `hp_mult` (Normal) | Cámara Roja R2 (`+0.08`) | Cámara Roja R3 (`+0.16`) |
|---:|---:|---:|---:|---:|
| **Sala 0 y Sala 1 (`dist <= 1`)** | `+0%` (base limpia) | **`1.00×`** | `1.08×` | `1.16×` |
| **Sala 2** | `+10%` | **`1.10×`** | `1.18×` | `1.26×` |
| **Sala 3** | `+20%` | **`1.20×`** | `1.28×` | `1.36×` |
| **Sala 4** | `+30%` | **`1.30×`** | `1.38×` | `1.46×` |
| **Sala 5** | `+40%` | **`1.40×`** | `1.48×` | `1.56×` |
| **Sala 6** | `+50%` | **`1.50×`** | `1.58×` | `1.66×` |
| **Sala 7** | `+60%` | **`1.60×`** | `1.68×` | `1.76×` |
| **Sala 8** | `+70%` | **`1.70×`** | `1.78×` | `1.86×` |
| **Sala 9** | `+80%` | **`1.80×`** | `1.88×` | `1.96×` |
| **Sala 10** | `+90%` | **`1.90×`** | `1.98×` | `2.00×` (tope) |
| **Sala 11 o superior (`dist >= 11`)** | **`+100%` (tope máximo)** | **`2.00×`** | `2.00×` (tope) | `2.00×` (tope) |

> **Nota sobre cómo se aplica `hp_mult` en código:** Se aplica a `Ácaro de Escoria`, `Gólem Sólido`, `Nyx`, `Slimes` medianos, `Giga Slime`, `Lancero`, `Sloog` y `Avispa de Aire`. `Burbuja Presurizada` usa siempre su contador fijo de golpes (`4..7`), `Esqueleto de Hierro` usa sus `90 HP` base (`270 HP` si muta a Corrupto `×3`) y los **Jefes de Piso** usan su vida fija de jefe (`500` / `700` / `900` / `1000 HP`).

---

### 2.2 Escalado de Daño por Distancia (Ácaros y Gólems)

Definido en `_get_acaro_damage_range_for_distance(dist)` y `_get_golem_damage_for_distance(dist)` (`dungeon_generator.gd`). El Ácaro tira el dado **en cada golpe** (`damage_min`/`damage_max`, tope `3.0 HP`):

| Distancia de Sala (`dist`) | Daño `Ácaro de Escoria` (Todos los Pisos) | Daño `Gólem Sólido` en **Piso 1** *(Balance `×2.0`)* | Daño `Gólem Sólido` en **Otros Pisos (Piso 3)** *(Base `×1.0`)* |
|---:|---:|---:|---:|
| **Sala 0–1 (`dist <= 1`)** | `1.0 HP` fijo (`0.5 ♥`) | `8.0 HP` (`4.0 ♥`) | `4.0 HP` (`2.0 ♥`) |
| **Sala 2 (`dist == 2`)** | `1.0 HP` fijo (`0.5 ♥`) | `12.0 HP` (`6.0 ♥`) | `6.0 HP` (`3.0 ♥`) |
| **Sala 3 (`dist == 3`)** | `1.0 HP` fijo (`0.5 ♥`) | `12.0 HP` (`6.0 ♥`) | `6.0 HP` (`3.0 ♥`) |
| **Salas 4–8 (`4 <= dist <= 8`)** | `randi_range(1, 2)` → `1.0` o `2.0 HP` | `16.0 HP` (`8.0 ♥`, tope) | `8.0 HP` (`4.0 ♥`, tope) |
| **Sala 9+ (`dist >= 9`)** | `randi_range(1, 3)` → `1.0`, `2.0` o `3.0 HP` (tope `1.5 ♥`) | `16.0 HP` (`8.0 ♥`, tope) | `8.0 HP` (`4.0 ♥`, tope) |

---

### 2.3 Variantes Raras Globales (`1% ×3` y `0.01%` Dorada)

Definidas en `GameState.roll_and_apply_rare_mob_variants()` (`scripts/game_state.gd`). **Excluyen estrictamente a todos los jefes** (`boss`, `final_boss`, rango `Épico` y `Final boss`):

1. **Variante Triple (`MOB_TRIPLE_VARIANT_CHANCE = 1%` / `0.01`):**
   - **Vida máxima:** `× 3.0` (`round(max_health * 3.0)`).
   - **Daño:** `× 3.0` sobre `attack_damage`, `melee_damage`, `projectile_damage`, `arrow_damage` y `fragment_damage`.
   - **Velocidad de ataque / cadencia:** intervalos divididos entre `3.0` con piso de seguridad de `0.18 s` en propiedades (`0.25 s` en nodos `Timer`).
   - Añade el nodo visual `golden_variant_aura.gd` en modo triple.
2. **Variante Dorada (`MOB_GOLDEN_VARIANT_CHANCE = 0.01%` / `0.0001`):**
   - Variante cosmética/prestigio ultra-rara con aura dorada radiante (`variant_golden`).
   - **Acumulable con la Variante Triple `×3`** (`0.0001%` de probabilidad combinada).

---

### 2.4 Estructura de Pisos y Reglas de Spawn por Piso y Sala

- **Pisos 1, 2 y 3 (Laberintos Continuos Pregenerados, `36–44` cámaras por piso):**
  - `1` **Cámara 0** de inicio (`42×24` tiles, `4` salidas cardinales, sin enemigos).
  - `4–5` **Salas Chill / Santuarios** (`>= 3` pasos de separación; siempre se garantiza una antes de Cámaras Rojas cuando aplica).
  - `3–4` **Cámaras Rojas / Trampa (`TRAP`)** de `2` o `3` rondas.
  - `1` **Cámara Colosal del Jefe (`BOSS`)** (`58×58` tiles, distancia `>= 8`).
  - Resto: **Salas Normales de Combate** con niveles de elevación `0` y `1` conectados por rampas y pasarelas.
  - **Spawn seguro:** las salas permanecen vacías hasta que Rym cruza el trigger interior (`48 px` dentro); primero se cierran las rejas físicas y al instante aparecen los enemigos a `>= 140 px` de las puertas.
  - **Pilares Infestados (`dungeon_generator.gd`):** ~`40%` de los pilares en salas de combate; cuando Rym se acerca a `< 150 px`, invocan `1–2` `Ácaros de Escoria` cada **`6.5 s`** hasta un máximo de **`3` activaciones** por pilar.
- **Piso 4 — Cámara de Plasma (`res://scenes/piso_4_plasma.tscn`):** escena fija (no procedural) con un pasillo largo recto hacia el norte que desemboca directamente en la Sala del Trono de **El Serafín**.

#### Tabla Maestra de Spawn por Piso, Distancia de Sala y Cámaras Rojas

| Piso | Sala / Distancia | Composición de Enemigos (Salas `NORMAL`) | Composición en Cámaras Rojas (`TRAP` — Rondas `1 / 2 / 3`) |
|---|---|---|---|
| **Piso 1 (Sólido)** | **Sala 1** | `4` Ácaros de Escoria | R1: `5` Ácaros + `1` Gólem \| R2: `4` Ácaros + `2` Gólems (+`55%` `1` Nyx) \| R3: `6` Ácaros + `2` Gólems (+`55%` `1` Nyx). |
| **Piso 1 (Sólido)** | **Salas 2–3** | `5` Ácaros + `1` Gólem Sólido + **`45%` prob. de `1` Nyx** | Igual que arriba. |
| **Piso 1 (Sólido)** | **Sala 4** | `4` Ácaros + `2` Gólems Sólidos + **`60%` prob. de `1` Nyx** | Igual que arriba. |
| **Piso 1 (Sólido)** | **Sala 5+** | `4` Ácaros + `2` Gólems + `60%` `1` Nyx + **`80%` prob. de `1–2` Esqueletos de Hierro (máx. `2` vivos por sala)** | Suma `80%` prob. de `1–2` Esqueletos de Hierro respetando el tope global de **`2` vivos por sala**. |
| **Piso 2 (Líquido)** | **Sala 1** | `3` Slimes medianos (solo tipos **Maná** y **Viscoso**) | R1: `4` Slimes \| R2: `5` Slimes \| R3: `6` Slimes (solo Maná/Viscoso si `dist == 1`). |
| **Piso 2 (Líquido)** | **Sala 2** | `3` Slimes medianos (**se habilita Veneno/Ácido**) + **Charky (`PuddleLurker`) en `3` de cada `8` charcos ambientales** | `3 + ronda` Slimes (`4 / 5 / 6`) + Charky en charcos ambientales (`3/8`). |
| **Piso 2 (Líquido)** | **Sala 3** | `4` Slimes medianos (`3` tipos) + Charky (`3/8` charcos) | `3 + ronda` Slimes (`4 / 5 / 6`). |
| **Piso 2 (Líquido)** | **Sala 4** | `4` Slimes medianos + **`1` Lancero Acústico** + `2` Ácaros + Charky (`3/8` charcos) | `3 + ronda` Slimes + `1` Lancero (`2` en R3). |
| **Piso 2 (Líquido)** | **Sala 5** | `5` Slimes medianos + **`2` Lanceros Acústicos** + `2` Ácaros + **`1` Sloog** *(Esqueletos de Hierro eliminados del Piso 2)* | `3 + ronda` Slimes + `1–2` Lanceros + **`1` Sloog**. |
| **Piso 2 (Líquido)** | **Sala 6+** | `4` Slimes medianos + **`1` Giga Slime** *(sustituye al 5.º slime)* + `2` Lanceros + `2` Ácaros + `1` Sloog | `3 + ronda - 1` Slimes medianos + **`1` Giga Slime** + `1–2` Lanceros + `1` Sloog. |
| **Piso 3 (Gaseoso)** | **Salas 1–2** | Misma base Sólida (`4` Ácaros en Sala 1; `5` Ácaros + `1` Gólem en Sala 2) | R1: `5` Ácaros + `1` Gólem \| R2: `4` Ácaros + `2` Gólems \| R3: `6` Ácaros + `2` Gólems. |
| **Piso 3 (Gaseoso)** | **Sala 3** | `5` Ácaros + `1` Gólem + **`1` Avispa de Aire + `1` Burbuja Presurizada** | Base R1–R3 + **`1` Avispa de Aire + `1` Burbuja Presurizada** por ronda. |
| **Piso 3 (Gaseoso)** | **Sala 4** | `4` Ácaros + `2` Gólems + **`1` Avispa de Aire + `1` Burbuja Presurizada** | Base R1–R3 + **`1` Avispa de Aire + `1` Burbuja Presurizada** por ronda. |
| **Piso 3 (Gaseoso)** | **Sala 5+** | `4` Ácaros + `2` Gólems + **`2` Avispas de Aire + `2` Burbujas Presurizadas** | Base R1–R3 + **`2` Avispas de Aire + `2` Burbujas Presurizadas** por ronda. |

---

## 3. Enemigos y Variantes por Piso

> Todos los valores de vida mostrados abajo son **valores base (`Sala 1 = 1.00×`)** antes de multiplicar por `hp_mult` de sala (Sección **2.1**) o por la Variante Rara `1% ×3` (Sección **2.3**).

### 3.1 Piso 1 — Estado Sólido

| Enemigo / Variante | Rango | Vida Base (`HP`) | Daño | Velocidades (`px/s`) | Cooldowns / Ventanas de Inmunidad y Mecánicas Exactas |
|---|---|---:|---|---|---|
| **Ácaro de Escoria** (`acaro_escoria.gd`) | Normal | **`22.0`** *(muere de `2` golpes básicos de `12.0` en Salas 1–2, `3` desde Sala 3+ y `4` en salas inferiores por `hp_mult`)* | Salas 1–3: `1.0` \| Salas 4–8: `1–2` \| Sala 9+: `1–3` (aleatorio por golpe, tope `3.0`) | Patrulla `58.0` \| Enjambre `181.5` \| Embestida `313.5` (`0.16 s`) \| **Viaje subterráneo `380.0`** | Recuperación post-embestida `0.45 s`; detección **`275 px`** (`+25%`; `alert` de manada `180 px`: `50%` perseguidores directos y `50%` flanqueadores predictivos). **IA de enterrado:** si Rym está **lejos (`> 70 px`, fuera del alcance medio de K-Setsúna)** evalúa cada `0.9 s` (`45%`) entre correr o enterrarse: viaja bajo tierra sin colisión con Rym/mobs ni daño recibido (máx. `1.6 s`, rastro de tierra/partículas) y **emerge saltando** (`0.22 s` de salto-embestida) al llegar a `<= 62 px`; si Rym está **cerca (`<= 70 px`) nunca se entierra** y combate cuerpo a cuerpo (si vuelve a alejarse `> 70 px`, reevalúa al instante). Spawn: `ceil(base × 1.75) + randi_range(1, 2)` ácaros por sala/oleada. **Recibe `×1.8` daño por la espalda** (`dot >= 0.28`). **`8%` de probabilidad de evasión** (`320 px/s` por `0.16 s`) ante el corte básico de `K-Setsúna`. Knockback base `85 px/s`. |
| **Gólem Sólido** (`golem_solido.gd`) | Especial *(Élite)* | `200.0` | **P1:** `8 / 12 / 16` \| **P3:** `4 / 6 / 8` | Patrulla `56.0` \| Persecución `114.0` \| Embestida `340.0` (giro `3.0 rad/s`) | Detección `290 px` (pierde agro `460 px`), disparo de golpe a `86 px` con hitbox radio `92 px` proyectada `+54 px` al frente; sin hitbox de combate en los pies (`uses_area_hurtbox_only`); cristal desplazado `+10%` hacia atrás (`X=37.27, Y=18.63`, altura `-46`). **Ciclo:** Telegrafía `0.69 s` → Ataque `0.30 s` → **`VULNERABLE` `2.30 s`** → **`RECOMPOSICION` `0.52 s`**. **Inmune por defecto** en cualquier otro estado: recibe solo **`1%` HP máx.** (`2.0 HP` base), bloquea el corte básico (no atraviesa, aunque `Destello Negro` sí pasa) y **otorga exactamente `+3.0` de Mananita a Rym** (`1` vez por impacto). **Únicamente en `VULNERABLE`** tras atacar y quedar quieto se abre su cristal desde cualquier lado: daño `min(max(raw * 2.60, max_hp * 0.28) * 1.45, max_hp * 0.44)` (`40.6%` a `44%` HP máx.) e inmediatamente pasa a `RECOMPOSICION` cerrando la ventana (**anti-spam**). `Mirada del Prisma` le quita **`60%` HP máx.** |
| **Nyx** (`nyx.gd`, `nyx_crystal_arrow.gd`) | Raro | `50.0` | Flecha directa **`5.0`** \| Fragmentos (`×8`) **`4.0`** | Patrulla `95.0` \| Acecho `192.0` \| Huida `242.0` | Aura verde tipo linterna. Alcance `630.0 px`; si Rym se acerca a **`<= 190.0 px`** entra en **modo Huida**. **Cadencia de disparo:** **`3.5 s`** en acecho normal / **`5.5 s`** en huida (telegrafía `0.36 s`). Lanza **`2` flechas de cristal esmeralda** (`460 px/s`) que al llegar a `<= 86 px` de Rym (o fin de recorrido/muro) estallan durante `0.52 s` en **`8` fragmentos** expansivos hasta radio `165.375 px`. Knockback base `105 px/s`. |
| **Esqueleto de Hierro** (`esqueleto_hierro.gd`) | Especial | `90.0` | **`10.0`** (`5 ♥`) | Patrulla `95.0` \| Persecución `195.0` \| Tajo `240.0` | **Solo Piso 1, Sala 5+ (`máx. 2` vivos por sala).** Detección `380 px`; alcance de espada corta `49.6 px` (`-20%` vs `K-Setsúna`); windup `0.132 s`, tajo `0.096 s`. **Guardia Activa por defecto:** bloquea el **`100%` del daño** (`0` daño ante ataques normales, `Destello Negro` y `Mirada del Prisma`), suelta chispas azules y empuja a Rym `40 px`. Tras cada tajo baja la guardia durante **`2.50 s` exactos (`VULNERABLE`)**: recibe `100%` del daño normal y **`45%` HP máx.** ante `Mirada del Prisma`. |
| **↳ Esqueleto de Hierro Corrupto (`1%`)** (`esqueleto_hierro.gd`) | Especial *(Subvariante `×3` propia)* | **`270.0`** (`90 × 3`) | **`30.0`** (`15 ♥`) | Patrulla **`285.0`** \| Persecución **`585.0`** (`×3`, escala `1.25×`) | `1%` de probabilidad propia en `_roll_corrupted_mutation()` (independiente del `1%` global). Mantiene la misma Guardia Activa (`0` daño) y ventana vulnerable de `2.50 s`, pero reduce el daño de `Mirada del Prisma` en vulnerable de `45%` a **`25%` HP máx.** |

---

### 3.2 Piso 2 — Estado Líquido (Slimes, Fusiones, Giga Slime, Charky, Lancero y Sloog)

#### A) Familia de Slimes (`scripts/slime_liquido.gd` y `scripts/slime_puddle.gd`)

| Variante / Estado de Slime | Rango | Vida Base (`HP`) | Daño Salto | Perfil de Salto y Velocidad | División al Morir y Charco Generado (`8.0 s`) |
|---|---|---:|---:|---|---|
| **Slime Mediano — Drenaje de Maná (`0`)** | Normal | `64.0` | `3.0` | Salto `87 px` en `0.52 s` (`167.3 px/s` aire; descanso `1.45 s`, media `44.2 px/s`; `×0.80` patrulla, `×1.10` ataque) | `75%` suelta **`2` minis** \| **`25%` suelta `3` minis** (`MEDIUM_VARIANT_3_CHANCE`). Charco morado radio base `56 px` (`× 0.78..1.26`): `-1` Dash (`5 s`) + drena `10` maná/s (`+15` residual en `1.5 s`). |
| **Slime Mediano — Ácido / Veneno (`1`)** | Normal | `58.0` | `3.0` | Ídem (`87 px` / `0.52 s`, detección `300 px`, recup. `0.36 s`) | `75%` suelta **`2` minis** \| **`25%` suelta `3` minis**. Charco verde pequeño radio base `42 px`: `1.0 HP` cada `0.75 s` encima + `2.0 s` de veneno al salir (`1.0 HP/s`). |
| **Slime Mediano — Viscoso (`2`)** | Normal | `72.0` | `3.0` | Ídem (`87 px` / `0.52 s`, knockback base `110 px/s`) | `75%` suelta **`2` minis** \| **`25%` suelta `3` minis**. Charco azul amplio radio base `76 px`: ralentiza a `0.48×` (`3.0 s` residuales al salir). |
| **Slime Mediano — Variante `×3` Crías (`25%`)** | Normal | `64 / 58 / 72` *(según tipo)* | `3.0` | Ídem al mediano estándar | Exactamente las mismas estadísticas de combate del mediano de su color, pero su `split_memory` inicial guarda **`count = 3`**, soltando **`3` Mini-Slimes** al morir. |
| **Slime Fusionado Doble (`2` tipos)** | Normal | `× 1.45` (`93` / `84` / `104`) | **`4.0`** | Escala visual `1.15×`; mismo perfil de salto | Combina los `2` efectos en un charco `+10%` más grande y **conserva la memoria exacta de crías (`split_memory`)**: `2 + 2 = 4 minis`, **`3 + 2 = 5 minis`**, `3 + 3 = 6 minis`. |
| **Slime Fusionado Triple (`3` tipos)** | Normal | `× 1.90` (`122` / `110` / `137`) | **`5.0`** | Escala visual `1.30×` (tope `MAX_FUSION_MATERIALS = 3`) | Charco combinado con los **3 efectos simultáneos** (`+20%` radio) y **memoria proporcional**: `2 + 2 + 2 = 6 minis` (hasta `9` si los tres eran variante `×3`). |
| **Mini-Slime** *(de cualquiera de los 3 tipos)* | Normal | **`24.0`** | **`2.0`** | Escala `0.58×`; salto `43.5 px` en `0.28 s` (`155.4 px/s` aire, descanso `0.62 s`, recup. `0.20 s`) | **`0.50 s` de invulnerabilidad al nacer**; huye de Rym (`<= 195 px`) mientras existan otros minis; si queda solo, ataca. Tras sobrevivir **`5.0 s`** puede fusionarse: **4 minis (`<= 74 px`) se fusionan en `2` slimes medianos**; si `1` mini se une a `1` mediano, suma `+1` mini a su `split_memory`. No deja charco al morir. |
| **Giga Slime** *(Sala 6+, `1` por sala)* | **Especial** | **`200.0`** | **`10.0`** | **Velocidad `×0.85` (`-15%`)**: salto `73.95 px` en `0.52 s` (`142.2 px/s` aire, descanso `1.706 s`, media `33.2 px/s`); escala **`1.75×`**, radio golpe `44 px` | **NO puede fusionarse** con ningún otro slime. Al morir genera un **charco gigante `×1.40` (`+40%` radio)** de su elemento y **suelta `2` Slimes Medianos** de `split_override = 2` (que a su vez sueltan `2` minis cada uno = **`4` minis totales**). |

> **Reglas de proximidad de fusión (`slime_liquido.gd`):** Los slimes medianos solo buscan fusionarse dentro de un radio corto de **`145.0 px`** (`FUSION_PROXIMITY_RADIUS`, contacto a `<= 56 px`, CD inicial `1.0 s`), nunca de punta a punta de la sala. Los Mini-Slimes fusionan en par a `<= 48 px` o en grupo de `4` dentro de `74 px` tras cumplir `5.0 s` vivos.
> - **Fusión Secreta hacia el Rey Slime:** si un **Slime Fusionado Triple / `×9`** con **`3` de cada tipo base** (`3` Drenaje de Maná + `3` Veneno + `3` Ralentización) se acerca a **`<= 96.0 px`** (atracción desde `<= 280.0 px`) de **`1` Giga Slime** de cualquier color **fuera** de la Sala Especial del Rey Slime, inicia un **ritual de absorción cian de `5.0 s`** y teletransporta a Rym a la **Sala Especial del Rey Slime (`1440×1080 px`)**. Dentro de esa sala especial las fusiones entre slimes quedan deshabilitadas (`in_rey_slime_arena = true`) para impedir bucles o un segundo Rey Slime.

#### B) Resto de Enemigos del Piso 2 (`puddle_lurker.gd`, `blue_liquid_mob.gd`, `sloog.gd`)

| Enemigo / Variante | Rango | Vida Base (`HP`) | Daño | Velocidades (`px/s`) | Cooldowns / Ventanas de Inmunidad y Mecánicas Exactas |
|---|---|---:|---|---|---|
| **Charky (`PuddleLurker`)** (`puddle_lurker.gd`, `water_jet_projectile.gd`) | Normal | `46.0` | Proyectil de agua **`5.0`** (`430 px/s`) | Fijo en charco \| Viaje sumergido entre charcos en `0.40 s` (`<= 340 px`) | Spawn en Sala 2+ en **`3` de cada `8` charcos**. **Totalmente invulnerable (`0` daño) e indetectable mientras está sumergido** (`SUMERGIDO` / `INTERCAMBIO`, CD de cambio `1.6–2.8 s`). Detección `700 px` con **cadencia estrictamente alterna `3.0 s → 4.0 s → 3.0 s → 4.0 s`**: emerge `0.55 s` (vulnerable) → dispara y permanece expuesto `0.80 s` → se sumerge `0.35 s`. |
| **Lancero Acústico (`BlueLiquidMob`) — Normal** (`blue_liquid_mob.gd`, `blue_liquid_projectile.gd`) | Normal | `68.0` | Ráfaga: **`4 × 3.0`** (`330 px/s`) \| Lanza melee: **`5.0`** | Patrulla `62.0` \| Acecho `132.0` (distancia preferida `210 px`, detección `360 px`) | Sala 4 (`1`), Sala 5+ (`2`). Vel. ataque `1.15×`: dispara **ráfaga de `4` proyectiles cortables** cada **`0.78 s`** (`0.078 s` entre proyectiles). Si Rym entra a **`<= 92.0 px`**, cambia a barrido de lanza líquida (`108 px` radio: telegrafía `0.365 s`, golpe `0.19 s`, recuperación `0.39 s`). Knockback base `95 px/s`. |
| **↳ Lancero Acústico — Variante Piso `+8`** (`blue_liquid_mob.gd`) | Normal *(Subvariante Piso `>= 8`)* | `68.0` *(× `hp_mult`)* | Ráfaga: **`7 × 3.0`** (`330 px/s`) \| Melee: **`5.0`** | Patrulla `62.0` \| Acecho `132.0` | En `_resolve_burst_count()`, cuando `GameState.current_floor >= 8` eleva automáticamente la ráfaga de `4` a **`7` proyectiles por ráfaga** (`burst_projectile_count_floor8 = 7`). *(Preparado en código para pisos `>= 8`; la campaña actual llega hasta Piso 4).* |
| **Sloog** (`sloog.gd`, `oil_puddle.gd`) | Especial *(Élite)* | `100.0` | Melee **`6.0`** \| Explosión final **`10.0`** \| Charco petróleo **`7.0`** | Patrulla `46.0` \| Acecho `92.0` (detección `320 px`) | Sala 5+ (`1` por sala). Golpe melee cada **`1.0 s` exacto** (`114 px` trigger / `132 px` radio, telegrafía `0.36 s`, golpe `0.22 s`). **Doble condición para dañarlo:** (1) alterna **`2.6 s` fase densa vulnerable ↔ `1.8 s` fase líquida INMUNE (`0` daño)**, y (2) exige que Rym esté a **`<= 64.0 px`** (`max_damage_proximity`). Al llegar a `0 HP` tarda **`0.50 s`** en explotar (**`10.0` daño**, radio `138 px`) y deja un **Charco de Petróleo Denso** durante **`12.0 s`** (radio base `124 px`, `7.0` daño cada `1.45 s` y slow `4.0 s` a Rym `0.50×` y a todos los mobs `0.52×`). `Mirada del Prisma`: `60%` HP máx. (solo si está en fase vulnerable y a `<= 64 px`). |

---

### 3.3 Piso 3 — Estado Gaseoso / Aire (Avispa de Aire y Burbuja Presurizada)

Además de `Ácaro de Escoria` y `Gólem Sólido` (con daño base `4 / 6 / 8` en Piso 3), a partir de la **Sala 3** spawnean:

| Enemigo / Variante | Rango | Vida Base / Resistencia | Daño | Velocidades (`px/s`) | Cooldowns / Ventanas de Inmunidad y Mecánicas Exactas |
|---|---|---:|---|---|---|
| **Avispa de Aire** (`avispa_aire.gd`) | Normal | **`80.0 HP`** | **`4.0`** por embestida | Patrulla `204.0` (`340 × 0.60`) \| Reposición `340.0` \| Embestida **`1320.0`** (`539.0 px`, `+250%`) | Sala 3–4 (`1`), Sala 5+ (`2`). Cuerpo translúcido; detección `440 px` (pierde agro `680 px`). **Ventana de recepción de golpes (`HIT_RECEIVE_COOLDOWN = 2.0 s`):** **solo puede recibir `1` ataque cada `2.0` segundos** (cualquier golpe adicional antes de cumplirse los `2.0 s` es ignorado con destello `"INTANGIBLE"`). **Secuencia aleatoria de `10` pasos (`0..9`):** intercala **`5` reposicionamientos sin daño** (`0.82 s` máx., radio orbital `245 px`) eligiendo en cada paso un **ángulo orbital aleatorio alrededor de Rym (sin repetir ángulo consecutivo: `>= 1.2 rad / ~69°`)** con **`5` embestidas rectilíneas estilo Destello Negro** (`0.36 s` telegrafía + cruce de `539.0 px` atravesando a Rym **sin fuego ni charco**), con **`+0.50 s` de cadencia extra** entre pasos y **`1.15 s` de recuperación** (`0.65 + 0.50 s`). Knockback base `90 px/s`. |
| **Burbuja Presurizada** (`burbuja_presurizada.gd`) | Normal | **`4 a 7` golpes** *(aleatorio al spawnear; no escala con `hp_mult`)* | Contacto **`4.0`** \| Explosión grande **`10.0`** | Rebote base **`325.0`** → acelera hasta **`403.0`** (`+24%`) según presión acumulada | Sala 3–4 (`1`), Sala 5+ (`2`). **Daño recibido estrictamente de `1` en `1`** por golpe válido (`1` impacto máx. por frame físico; incluso `Mirada del Prisma` le quita exactamente `1` punto). Rebota rápido contra muros curvándose continuamente hacia Rym (`player_seek_bias = 0.36`); contacto con CD `0.65 s` (radio `30 px`). Al recibir su golpe final aleatorio (**entre el golpe `4` y el `7`**), **detona en una explosión grande de radio `158.0 px` infligiendo `10.0` de daño** (`0.36 s` VFX). |

---

## 4. Jefes de Piso y Jefe Final

Fuentes: `scripts/guardian_piso1.gd`, `scripts/rey_golem_dummy.gd`, `scripts/jefe_piso2_tulpa.gd`, `scripts/tulpa_water_wave.gd`, `scripts/tulpa_water_lance.gd`, `scripts/jefe_piso3_aire.gd`, `scripts/air_effect_cloud.gd`, `scripts/air_boss_whirlwind.gd`, `scripts/air_wind_projectile.gd` y `scripts/el_serafin.gd`.

### 4.1 Tabla Comparativa de Jefes

> Todos los jefes activos (`boss`) reciben **`18%` de su vida máxima** ante `Mirada del Prisma` y solo el **`50%` de fuerza de empuje** (`337.5 px/s` máx.) + **`1.50 s` de stun** ante `Reflejo del Vacío`, y están excluidos de las variantes raras `1% ×3` / `0.01%` Dorada de mobs comunes.

| Jefe / Subvariante | Piso | Rango | Vida Máx. (`HP`) | Velocidades (`px/s`) | Daños por Habilidad / Proyectil | Cooldowns / Ventanas Vulnerables / Fases |
|---|---|---|---:|---|---|---|
| **Rey Gólem — Guardián del Piso 1 (BASE, `is_serafin_shadow_x3 == false`)** (`guardian_piso1.gd`) | Piso 1 | Épico | **`500.0`** | Persecución `154.0` \| Embestida `670.0` | Golpe Sísmico **`6.0`** \| Embestida **`8.0`** \| Réplica Telúrica **`8.0`** \| Escoria invocada **`2.0`** | CD base `0.68 s`; Telúrica CD `3.2 s`. Sin invulnerabilidad artificial. **`1.20 s` `VULNERABLE`** si falla la embestida contra muro/pilar. Solo `1–2` muros sueltos (sin cuadro cerrado). |
| **↳ Rey Gólem Shadow ×3** (`is_serafin_shadow_x3 == true`, Plasma Rojo) | Shadow / Serafín | Épico | **`2700.0`** (`900 × 3`) | Persecución `154 × 1.25 × 1.15 = 221.4` \| Embestida `837.5` (`+25%`) | Daños `×3` (`18 / 24 / 24`) | CD base `0.38 s`, telegrafías `/1.25`, spam de acercamiento/embestida; **Encierro en cuadro perfecto de `4` paredes** alrededor de Rym (rompibles con Destello Negro Evo + expiran en `6.2–7.2 s`). |
| **Rey Gólem Dummy** (`rey_golem_dummy.gd`) | Respaldo | Épico | `1.0` | `0.0` (estático) | `0.0` | Muere de `1` golpe, otorga `+7.5` Mananita y suelta la llave del piso. |
| **Acuarium / Tulpa Hidromorfa (Fase 1, BASE)** (`jefe_piso2_tulpa.gd`) | Piso 2 | Épico | **`700.0`** *(se divide al `<= 350 HP`)* | Deslizamiento `156.31` \| Impulso `670.0` \| Río `460.0` | Impulso **`3.0`** \| Olas **`5.0`** \| Lanza a presión **`6.0`** (`920 px/s`) *(sin daño de contacto)* | CD olas `2.40 s` (`1.65 s` post-ola), CD charcos `4.2 s` (máx. `6` charcos), CD río `4.6 s`. Sumergida en río/charco = invulnerable. **Parálisis `1.50 s`** al fallar ataque cercano (`2.5 s` CD si falla). |
| **↳ Tulpa Shadow ×3** (`is_serafin_shadow_x3 == true`, Plasma Azul/Cian) | Shadow / Serafín | Épico | **`2100.0`** (`700 × 3`) | Deslizamiento `×1.14` | Daños `×3` | **`9` charcos máx.** (`+3`); genera charcos a sus pies (moverse), lejos (atacar a distancia) y cerca de Rym; **`33.33%`** al salir del río de crear charco → centro de la arena → ola; **olas en espejo:** `2` olas → `0.5 s` → réplica idéntica (`4` en total) en la misma dirección. Los clones de Fase 2 heredan el flag. |
| **↳ Clones de Tulpa (Fase 2, `×2` unidades)** (`jefe_piso2_tulpa.gd`) | Piso 2 (50% HP) | Épico | **`175.0 – 210.0` c/u** *(`max(175, round(hp * 0.60))`)* | Deslizamiento `156.31` \| Impulso `603.0` \| Río `505.0` | Impulso **`1.95`** \| Olas **`3.25`** \| Lanza **`3.90`** (`power_scale = 0.65`) | Escala `0.72×`; heredan todo el kit compartiendo los `6` charcos; CD charcos más ágil (`2.1 s`), CD río `3.8 s`, CD olas `2.85 s`. |
| **Céfira — Heraldo del Viento (BASE)** (`jefe_piso3_aire.gd`) | Piso 3 | Épico | **`900.0`** | Planeo **`300.0`** (`+20%`) \| Dash evasivo **`648.0`** (`+20%`) | Flecha Blanca **`6.0`** \| Flecha Tóxica **`5.5` + veneno `2 s`** \| Ráfaga contacto **`5.0`** | Flechas CD `3.0 s` (`3` por ráfaga a `410 px/s`, homing suave `1.45 rad/s` por `1.35 s`); Nubes CD `5.0 s` (`2` por casteo, máx. `6`, duran `14 s`); **Torbellino** CD `8.4 s` (dura `5.5 s`, radio `270 px`). Nubes de `1` efecto. |
| **↳ Céfira Shadow ×3** (`is_serafin_shadow_x3 == true`, Plasma Violeta/Magenta) | Shadow / Serafín | Épico | **`3600.0`** (`1200 × 3`) | Planeo **`360.0`** \| Dash **`777.6`** (`+20%`) | Daños `×3` (`18.0` / `16.5`) | **`5` flechas** en abanico; torbellino **`364.5 px`** (`+35%`); **nubes fusionadas** que nacen con `2` efectos simultáneos. |
| **Rey Slime — Soberano Cian** (`rey_slime.gd`) | Secreto P2 / `F3` | Épico *(Jefe Secreto)* | **`500.0`** | Marcha `88.0` \| Salto aplastante `345.0` (`0.58 s`) | Contacto / Aplastamiento **`15.0 HP`** (`7.5 ♥`) \| Charcos alquímicos **`×1` y `×2`** | Escala **`2.5×` Giga Slime** (`4.375×` mediano: `192.5×144.4 px`, colisión `70 px`, impacto `110 px`), color `Color(0.08, 0.88, 1.0)` y coronita dorada estilo Terraria. Deja charcos pequeños/medianos cada `1.12 s` al pisar (`36%` potenciados **`×2`**) e invoca `1–2` slimes cada `5.2 s` (máx. `8`, **sin Sloog**) que reaccionan con los charcos (`×2`, dual y fusión triple) sin poder formar otro Rey Slime. |
| **El Serafín — Fase 1 Trono** (`el_serafin.gd`) | Piso 4 | `Final boss` | **`1000.0`** | `0.0` (sentado en el trono) | Daño base preparado: **`12.0`** | CD base preparado: **`2.4 s`**. En la etapa actual (`FASE_1_TRONO`) permanece **pasivo e inmune** (`can_attack = false`, `can_receive_damage = false`) hasta `activate_combat()`. |
| **↳ El Serafín Excepcional (`0.0125% ×3`)** (`el_serafin.gd`) | Piso 4 | `Final boss` | **`3000.0`** (`1000 × 3`) | `0.0` en Fase 1 Trono | Daño preparado: **`36.0`** (`12 × 3`) | Probabilidad **`0.0125%`** (`EXCEPTIONAL_X3_CHANCE = 0.000125`). CD preparado **`0.80 s`** (`2.4 / 3`) y aura dorada-carmesí; si invoca a los jefes de los Pisos 1–3, les aplica **escalado `×3`** (`HP ×3`, daño `×3`). |

---

### 4.2 Fichas Detalladas de Mecánicas y Subvariantes de Jefes

#### 1. Guardián del Piso 1 — Rey Gólem / El Coloso de Basalto (`guardian_piso1.gd`)
- **Estadísticas base:** `500.0 HP`, velocidad `154.0 px/s`, `ACTION_COOLDOWN_BASE = 0.68 s`, knockback reducido (`45–55 px/s`, inamovible durante `CHARGE_DASH`).
- **4 Habilidades:**
  1. **Golpe Sísmico Frontal:** `0.55 s` telegrafía → `0.22 s` impacto frontal hasta `220.0 px` (**`6.0` daño**).
  2. **Embestida de Hierro:** se activa a `<= 185 px` o `>= 250 px`; `0.64 s` telegrafía → embiste a `670.0 px/s` durante `0.62 s` (alcance `220` a `623 px`, radio `52 px`, **`8.0` daño**). Si choca contra muro/pilar sin golpear a Rym entra en **`VULNERABLE` durante `1.20 s`**.
  3. **Alzamiento de Barreras Sólidas:** `0.42 s` de casteo; levanta `1–2` muros rompibles sobre cuadrícula (`168×28 px`, nunca `3` para no encerrar en `"U"`, duración `10.0–15.0 s`, máx. `10` activos; protegidos como `floor1_boss_barriers` en Piso 1).
  4. **Réplica Telúrica:** `0.82 s` de aviso circular en suelo (`+1.0 s` de retardo previo si Rym está a `<= 250 px`) → explosión de `0.25 s` en radio **`315.0 px`** (**`8.0` daño**, post-CD `3.2 s`).
- **Pasiva de invocación:** cada vez que golpea a Rym tiene **`80%` de probabilidad** de generar `1` `Ácaro de Escoria` (`attack_damage = 2.0`, máximo **`4` activos**; se limpian todos al morir el jefe).
- **Regla estricta base vs Shadow:** con `is_serafin_shadow_x3 == false` (Pisos 1–3 normales y botones normales de `F3`) usa exactamente los valores base de arriba. Solo con `apply_serafin_x3_boost(3.0)` (`is_serafin_shadow_x3 == true`): `2700.0 HP` (`900 × 3`), daños `×3` (`18 / 24 / 24`), `+25%` velocidad de ataques/onda (`837.5 px/s` embestida), mayor spam de embestida y **Encierro de `4` paredes en cuadro cerrado** alrededor de Rym (rompible con Destello Negro Evo y con expiración temporal).

#### 2. Jefe del Piso 2 — Acuarium / Tulpa Hidromorfa (`jefe_piso2_tulpa.gd`)
- **Estadísticas base:** `700.0 HP`, deslizamiento `156.31 px/s` (`154 × 1.015`, sin daño de contacto), carga agresiva `670.0 px/s` hasta pegarse a `42 px` de Rym → espera `1.0 s` → lanza ola.
- **Red táctica de Río y `6` Charcos:**
  - Nada por el río perimetral a `460.0 px/s` (`505.0 px/s` clones; inmersión `0.26 s`, nado `1.4–3.4 s`, emersión `0.28 s`, CD `4.6 s` / `3.8 s`, invulnerable bajo el agua).
  - Gestiona hasta **`6` charcos estratégicos** (`PUDDLE_RADIUS = 54 px`, entra si está a `<= 108 px`; al crear un 7.º recicla el charco más redundante).
- **Ataques y Castigos:**
  - **Impulso de Agua:** **`3.0` daño** + empuje `210 px/s` con **parálisis `1.0 s`** en espacio libre o **Stun `3.0 s` contra pared/pilar** (seguido de pausa `0.85 s` y golpe telegrafiado de `0.62 s` que deja `~0.26 s` de reacción justa al salir del stun).
  - **Olas de Agua (`tulpa_water_wave.gd`):** **`5.0` daño**, empuje `210`, patrones no repetitivos `[P,P,G]`, `[P,G]`, `[P,G,P]`, `[G,P,P]` (`108 px` pequeñas / `216 px` grandes; ola trasera recta de `504 px`; olas frontales atravesables con **Destello Negro Evolucionado**).
  - **Parálisis y Lanza de Agua (`tulpa_water_lance.gd`):** si falla su ataque cercano queda **`1.50 s` paralizada**; al terminar, si Rym sigue a `<= 160 px`, dispara al instante una lanza fina a **`920.0 px/s`** (**`6.0` daño**).
- **Shadow ×3 (`is_serafin_shadow_x3 == true`):** `2100.0 HP`, daños `×3`, `9` charcos, movilidad táctica por charcos (pies / lejos / cerca), `33.33%` de charco al salir del río para ir al centro y lanzar ola, y olas en espejo (`2` olas → `0.5 s` → réplica idéntica = `4` olas). En modo base conserva `6` charcos y `1` sola ráfaga de olas.
- **Fase 2 — División al `50%` HP (`<= 350.0 HP`):** se divide en **`2` clones pequeños** (`0.72×` escala, `175–210 HP` c/u, `power_scale = 0.65`) que atacan desde flancos opuestos; la llave del piso cae únicamente cuando mueren **ambas** mitades.

#### 3. Jefa del Piso 3 — Céfira, Heraldo del Viento (`jefe_piso3_aire.gd`)
- **Estadísticas base:** `900.0 HP`, altura visual `87.0 px` (`1.5×` Rym), planeo orbital **`300.0 px/s`** a distancia `240 px`, dash evasivo **`648.0 px/s`** (`0.28 s`, CD `2.6–4.0 s`), ráfaga de contacto **`5.0` daño**. Arquitectura visual modular (`VisualRig/SpriteSlot` + `AnimationHook` + `ProceduralFallback`).
- **Kit de Viento y Nubes:**
  1. **Ráfaga Intercalada de Flechas (`air_wind_projectile.gd`):** CD `3.0 s`; dispara **`3` flechas** en abanico (`-0.16`, `0.0`, `+0.16` rad, cada `0.12 s`) a **`410.0 px/s`** (vida `3.4 s`), con **seguimiento parcial suave** (`1.45 rad/s` durante los primeros `1.35 s`) y **cortables** por `K-Setsúna` / `Destello Negro`. Alterna estrictamente entre **Flecha Blanca (`6.0` daño)** y **Flecha Tóxica (`5.5` daño + `2.0 s` de veneno)**.
  2. **Nubes Volumétricas de Efecto (`air_effect_cloud.gd`):** invoca **`2` nubes cada `5.0 s`** (`0.72 s` casteo, radio `96.0 px`, duración `14.0 s`, máximo **`6` nubes activas**, separadas `>= 158 px`). Selección sin repetir las `2` anteriores: **`62%`** entre los 3 efectos propios del Piso 3 (**Hielo**, **Oscuridad/Ceguera**, **Cansancio**) y **`38%`** entre los 3 efectos de Slimes (**Maná**, **Ácido/Veneno**, **Viscoso**).
  3. **Torbellino (`air_boss_whirlwind.gd`):** CD `8.4 s`, casteo `0.90 s`, duración **`5.5 s`**, radio **`270.0 px`**. Atrae moderadamente a Rym (`95–148 px/s`), curva proyectiles activos (`340 px/s`) y **atrae nubes cercanas (`<= 340 px` a `108 px/s`) fusionándolas al llegar al núcleo (`<= 82 px`) en una única nube unificada ordenada** que se limpia por completo al disiparse el vórtice. Mientras hay un torbellino activo, Céfira tiene un **`58%` de probabilidad** periódica (`whirlwind_arrow_attempt_chance`) de lanzar ráfagas adicionales de flechas.

- **Shadow ×3 (`is_serafin_shadow_x3 == true`):** `3600.0 HP` (`1200 × 3`), daños `×3`, `+20%` velocidad (`360.0` planeo / `777.6` dash), `5` flechas por ráfaga, torbellino `+35%` (`364.5 px`) y nubes que nacen fusionadas con `2` efectos. Base: `900.0 HP`, `3` flechas, torbellino `270.0 px`, nubes de `1` efecto.

#### 4. Jefe Final (Piso 4) — El Serafín (`el_serafin.gd`)
- **Estadísticas base preparadas:** `1000.0 HP`, rango `Final boss`, `base_ability_damage = 12.0`, `base_ability_cooldown = 2.4 s`, fases declaradas `FASE_1_TRONO`, `FASE_2_DESPERTAR` y `FASE_3_PLASMA`.
- **Estado actual en partida (`FASE_1_TRONO`):** sentado en el trono al fondo del Piso 4 como presencia inicial solemne (`is_combat_active = false`, `can_attack = false`, `can_receive_damage = false`, fuera del grupo `"enemies"` para no recibir daño ni impactos hasta que se invoque `activate_combat()`).
- **Variante Excepcional (`0.0125%` — `EXCEPTIONAL_X3_CHANCE = 0.000125`):** multiplica por **`×3.0`** su vida (`3000.0 HP`) y daño base (`36.0`), reduce su cooldown base a **`0.80 s`** (`max(0.55, 2.4 / 3.0)`), despliega aura dorada-carmesí y escala **`×3.0`** a los jefes de piso invocados mediante `summon_floor_boss()` / `summon_all_floor_bosses()`.
- **Integración 3D (visual):** `el_serafin.gd` monta `res://assets/models/serafin_cosmico.glb` con `res://scripts/serafin_cosmico_3d.gd` en un `SubViewport` 3D transparente sobre el trono (fallback 2D si el modelo no está importado; shaders `res://shaders/cosmic_*.gdshader` con carga segura `ResourceLoader.exists` y fallback `StandardMaterial3D` emisivo cósmico). Mantiene el estado pasivo `FASE_1_TRONO` y la variante `×3` (tinte dorado). `test_3d_realm.gd` también muestra el modelo sobre el núcleo del Serafín.

#### 5. Jefe Secreto — Rey Slime (`rey_slime.gd`, `slime_liquido.gd`, `slime_puddle.gd`, `dungeon_generator.gd`)
- **Condición de Invocación Secreta y Anti-Bucle:**
  - Requiere que un **Slime Triple / `×9`** con los **3 elementos base (`3` Veneno + `3` Ralentización + `3` Drenaje de Maná)** se fusione con **`1` Giga Slime** de cualquier color (`<= 96.0 px`).
  - Dispara una **secuencia de invocación de `5.0 s`** (absorción de masa cian, partículas en espiral, sacudida de cámara y cuenta regresiva) que al culminar teletransporta a Rym a la **Sala Especial del Rey Slime (`1440×1080 px`)**. Al derrotarlo se abre un **Portal de Retorno** cian-dorado en el centro que devuelve a Rym a su sala y elevación originales.
  - **Anti-bucle estricto:** esta fusión está prohibida dentro de la Sala Especial del Rey Slime (`GameState.in_rey_slime_special_room = true` / `in_rey_slime_arena = true`), donde los slimes invocados tampoco pueden fusionarse entre sí. También invocable directamente en la Arena de Pruebas (`F3` → **Invocar Rey Slime**).
- **Apariencia, Escala y Estadísticas:**
  - Cuerpo gelatinoso **azul cian brillante/cristalino** (`Color(0.08, 0.88, 1.0)`) con núcleo translúcido y **coronita dorada tosca/humilde estilo Terraria** arriba que rebota y se inclina con los saltos.
  - **Escala `2.5×` el tamaño del Giga Slime** (`4.375×` el mediano: `192.5×144.4 px`, `CollisionShape2D` radio `70.0 px`, `BossHurtbox` radio `96.0 px`, radio de aplastamiento `110.0 px`).
  - **Vida máxima:** **`500.0 HP`** | **Daño de contacto / aplastamiento:** **`15.0 HP`** (`7.5 ♥`, CD de golpe `0.80 s`) | **Recompensa:** `+25.0` Mananita.
- **Invocaciones, Charcos de Pisada (`×2`) y Reacciones Químicas:**
  - **Invocación de Slimes:** cada `5.2 s` invoca `1–2` slimes (tope `8` activos) de cualquier variante/tamaño/fusión (`Mini-Slimes`, `Medianos`, `Duales`, `Triples` y `Giga Slimes`), **excluyendo estrictamente al monstruo de petróleo (`Sloog`)**.
  - **Charcos al caminar/pisar:** cada `1.12 s` de marcha deja charcos pequeños/medianos (`radius_mult = 0.68..0.94`, máx. `12`, duración `9.0 s`) de `Drenaje`, `Veneno` o `Ralentización`, con **`36%` de probabilidad de potencia `×2`** (`Drenaje ×2`, `Veneno ×2`, `Ralentización ×2`).
  - **Reacción química Slime + Charco:** cuando un slime invocado pisa un charco del Rey Slime:
    1. *Mismo elemento:* evoluciona a **`×2`** (`+25%` HP máx., `×1.50` daño y deja charco `×2` al morir).
    2. *Segundo elemento distinto:* crea **combinación dual** (`Veneno + Ralentización`, `Veneno + Drenaje` o `Ralentización + Drenaje`).
    3. *Tercer elemento distinto:* forma un **Slime + Charco de Fusión Triple**, del cual tras `1.35 s` puede emerger `1` slime elemental o triple (marcado con `in_rey_slime_arena = true`, nunca otro Rey Slime).
