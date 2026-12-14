# Especificaciones Técnicas: Variantes de Slime del Piso 2 (Estado Líquido) y Pantalla de Muerte

## 1. Tres Variantes de Slime del Piso 2 (Mini-slimes y Charcos de `8.0 s`)

### Reglas Generales de Charcos y Efectos Residuales
* **División al morir:** Al ser derrotado, cada slime principal genera sus mini-slimes y deja un charco en el suelo en la posición donde murió.
* **Duración del charco en el suelo:** Todos los charcos permanecen activos durante **`8.0 segundos`** desde el momento en que muere el slime principal, y luego se desvanecen automáticamente.
* **Mecánica de pausa dentro / cuenta al salir:**
  * Mientras Rym permanece **sobre el charco**, el efecto correspondiente se mantiene activo de forma continua y **congelado/pausado** en su duración inicial sin empezar a agotarse.
  * En el momento en que Rym **sale del área del charco**, comienza la cuenta regresiva del efecto residual hasta limpiarse.

---

### A) Slime #1 — Drenaje de Maná y Supresión de Dash
* **Comportamiento dentro del charco:**
  * Elimina **1 dash** de forma temporal (bloqueo de dash por `5.0 s` / mientras permanezca bajo el efecto).
  * Roba maná de manera continua a razón de **`10 de maná por segundo`** mientras Rym pisa el área.
* **Comportamiento al salir del charco:**
  * El efecto residual dura **`1.5 segundos`** antes de desaparecer.
  * Durante esos `1.5 s` de salida se drena de forma proporcional el equivalente a **`15 de maná` en total** (`10 de maná/s` repartidos a lo largo de `1.5 s`).
  * Al terminar el efecto/temporizador, se restaura el dash bloqueado.

---

### B) Slime #2 — Verde Ácido (Veneno)
* **Comportamiento dentro del charco:**
  * Deja un charco pequeño de ácido que daña mientras Rym está encima y fija el estado de **Veneno en `2.0 segundos`**, manteniéndolo pausado en `2.0 s` mientras no salga del charco.
* **Comportamiento al salir del charco:**
  * El contador de **`2.0 segundos`** empieza a descender.
  * Mientras corre el veneno, inflige **medio corazón de daño cada `1.0 segundo`** hasta agotarse.

---

### C) Slime #3 — Azul Claro Viscoso (Ralentización)
* **Comportamiento dentro del charco:**
  * Deja una zona de baba un poco más amplia que reduce la velocidad de movimiento de Rym.
  * Mientras Rym pisa la baba, la ralentización se mantiene activa y pausada en su duración base.
* **Comportamiento al salir del charco:**
  * El efecto de ralentización dura **`3.0 segundos`** bajando la cuenta regresiva antes de devolver la velocidad normal de Rym.

---

## 2. Actualización de la Pantalla de Muerte de Rym

* **Reemplazo del aviso textual antiguo:** Sustituir el mensaje anterior de *"presiona..."* en la pantalla de derrota por una interfaz limpia con **dos botones apilados verticalmente** de tamaño moderado (compactos, sin ocupar demasiado espacio en pantalla):
  1. **`Regenerar`** (botón superior): Ejecuta exactamente la lógica de regeneración/reintento ya implementada.
  2. **`Menú principal`** (botón inferior): Sale de la partida actual y regresa a la escena del menú principal.