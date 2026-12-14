# Especificaciones de Ajustes — Piso 2, UI, Partida Rápida, Pasillos y Velocidades de Mobs/Slimes

## 1. Flujo de 2 Pantallas al Vencer al Jefe
- **Pantalla 1 (`[ NOTIFICACIÓN DEL SISTEMA — ABSORCIÓN DE PLASMA ]`):**
  - Muestra la purificación del guardián, el avance al Piso 2 y las estadísticas mejoradas (`HP Máximo`, `Filo de K-Setsúna`, `Destello Negro`, `Max Dashes`, `Velocidad Base`).
  - Sin descripción larga de `DESTELLO NEGRO EVOLUCIONADO` y con margen/altura suficientes para que el botón `[ ACEPTAR ]` no se superponga con el texto.
  - Al pulsar `[ ACEPTAR ]`, pasa a la **Pantalla 2**.

- **Pantalla 2 (Evolución de Habilidad):**
  - Título: `DESTELLO NEGRO EVOLUCIONÓ`.
  - Descripción breve en puntos de lo obtenido:
    - **Fuerza de desplazamiento:** mejora en la fuerza/impulso de desplazamiento.
    - **Romper barreras:** ahora puedes romper las barreras.
    - **Empuje:** ahora puedes empujar a los enemigos.
  - Botón para continuar bien espaciado.

## 2. Pantalla de Muerte
- Mantener los dos botones (`Regenerar` y `Menú principal`).
- Eliminar el título `LA CAÍDA DEL CENTINELA`.
- Hacer el fondo/panel de la pantalla de muerte semitranslúcido para que se perciba parte del escenario detrás.

## 3. Pilares de Escoria Exclusivos del Piso 1
- Generar pilares de escoria únicamente en el **Piso 1**; nunca en pisos inferiores (`floor > 1`).

## 4. Partida Rápida Temporal
- `JUGAR PARTIDA RÁPIDA` inicia una sesión temporal aislada y nunca carga ni sobrescribe la `Partida 1` de las partidas guardadas (`UN JUGADOR (SELECCIONAR / CREAR PARTIDA)`).
- Al salir de la partida rápida, se borra/descarta automáticamente su progreso o guardado temporal.

## 5. Capas y Visibilidad de Rym en Pasillos
- Ajustar `z_index` y capas de elevación en pasillos y transiciones para que Rym no quede oculto/tapado antes de tiempo por capas del corredor al moverse (especialmente hacia arriba).

## 6. Velocidades por Estado (Mobs y Slimes) y Salto/IA de Slimes
- **Velocidades de mobs en general:**
  - Velocidad de patrulla/normal ligeramente reducida y velocidad normal/completa al acechar y atacar.
- **Velocidades de Slimes:**
  - En estado normal / sin hacer nada: **reducir velocidad un 20%** respecto a la actual.
  - Al atacar / moverse para atacar al jugador: **aumentar velocidad un 10%** respecto a la velocidad actual de ataque/acecho.
- **Salto e IA de Slimes:**
  - Reducir un **25%** la distancia de salto.
  - Reducir velocidad/frecuencia de saltos para que no salten tan rápido ni en bucle continuo.
  - Mejorar la IA fuera de ataque para que alternen estados claros en vez de saltar erráticamente en el mismo lugar; mini-slimes más rápidos en cadencia de salto pero con la mitad de distancia por salto que los grandes.