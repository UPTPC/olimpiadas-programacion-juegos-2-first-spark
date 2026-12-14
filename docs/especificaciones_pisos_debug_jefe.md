# Especificaciones Técnicas y de Diseño — Pisos, Debug (F2) y Jefe Final (Fase 1)

## 1. Estructura de los 4 Pisos Pregenerados
El juego contará con exactamente **4 pisos** ya pregenerados en el proyecto:
- **Piso 1 (Elemento 1 — Sólido):** Reutilizar la estructura actual de laberinto y los enemigos actuales sin duplicar código ni cambiar colores o mecánicas todavía.
- **Piso 2 (Elemento 2 — Líquido):** Reutilizar exactamente la misma base de laberinto y enemigos actuales sin duplicar código ni cambiar colores o mecánicas todavía.
- **Piso 3 (Elemento 3 — Gaseoso):** Reutilizar exactamente la misma base de laberinto y enemigos actuales sin duplicar código ni cambiar colores o mecánicas todavía.
- **Piso 4 (Elemento 4 — Plasma / Cámara del Jefe Final):** Escena fija (no generada proceduralmente como laberinto) compuesta por un **pasillo largo y recto** que desemboque al final en la **cámara/sala del trono**. Este pasillo y su disposición se mantienen fijos.

## 2. Jefe Final — El Serafín (Fase 1 Base / Trono)
- Ubicar a **El Serafín** al fondo de la sala del trono en el **Piso 4**.
- En esta etapa inicial de implementación, debe aparecer en su **Fase 1: sentado en el trono**, con su apariencia base/corriente leve.
- **Estado actual en código:** Funciona únicamente como presencia/escena inicial en el trono (sin hacer daño ni recibir daño ni ejecutar ataques/fases avanzadas todavía, ya que los jefes/minijefes previos aún no están implementados), pero dejando el nodo y las variables base limpias y preparadas para futuras fases.

## 3. Menú de Teletransporte / Debug con `F2`
- Al presionar la tecla **`F2`** durante la partida, debe abrirse (o alternarse) un menú rápido de depuración que permita seleccionar e ir directamente a cualquiera de los **4 pisos** (`Piso 1`, `Piso 2`, `Piso 3` y `Piso 4`).
- Al elegir un piso, el jugador debe aparecer en el punto de aparición (`SpawnPoint`) correspondiente de ese piso y el menú debe cerrarse automáticamente.