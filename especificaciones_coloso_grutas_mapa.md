# Especificaciones Técnicas: Ajuste del Coloso de Basalto, Laberinto de Grutas por Elevaciones y Tecla `M` para Ocultar el Mapa

## 1. Rebalance del Guardián del Piso 1 — El Coloso de Basalto (`guardian_piso1.gd`)

Tras las pruebas recientes, el patrón actual del Coloso de Basalto resulta demasiado punitivo/roto (`40 HP -> 0 HP` en muy poco tiempo). Se ajusta para mantener la tensión, la velocidad de reacción y el uso de las mecánicas sin volverlo instantáneamente letal:

* **Expansión circular:** Reducir su radio/tamaño respecto a la versión excesiva actual (por ejemplo, recortar un ~20–25 % el radio máximo de la circunferencia expansiva) para que sea esquivable con un *dash* bien medido o desplazamiento limpio, manteniendo su lectura visual clara.
* **Ataque en línea:** Moderar su longitud y velocidad de ejecución respecto al pico actual para que telegrafíe con claridad y castigue sin ser imposible de esquivar en espacios reducidos.
* **Muros parciales:** Colocar únicamente **1 a 2 muros sólidos parciales** (nunca 3 en forma de "U"), dejando siempre huecos claros para rodear en el Piso 1 y siendo destruibles luego en el Piso 2+ mediante **Destello Negro** potenciado.
* **Escoria condicional:** Mantener el spawn de la "Escoria" ligado exclusivamente a cuando un ataque golpea de verdad a Rym, con **80 % de probabilidad** (`randf() < 0.80`) al impactar (y `0 %` si falla o Rym esquiva).
* **Ritmo general:** Suavizar ligeramente los tiempos entre patrones respecto a la versión "rota" para que el combate exija atención y *timing* sin derretir a Rym en segundos.

## 2. Generador de Laberinto de Grutas y Elevaciones (`dungeon_generator.gd` / Mapa `F1`)

Tomando como base la estructura de múltiples cámaras y distancias (`DIST`) observada en el mapa del Piso 1:

* **Mayor densidad tipo laberinto:** Ampliar el trazado (alrededor de 35–45 cámaras/secciones conectadas) con más ramificaciones, hileras y desvíos, evitando que nodos adyacentes queden encimados o pegados de forma accidental.
* **Formas orgánicas de gruta:** Evitar que todas las salas y conexiones sean cajas rectangulares rígidas; aplicar contornos irregulares/orgánicos de gruta y bordes trabajados con los *tiles*/sprites de roca y cueva del proyecto.
* **Superposición por elevaciones (`elevation_level`):**
  * Introducir niveles de elevación (por ejemplo `elevation_level = 0` para rutas base y `elevation_level = 1` para pasarelas/tramos elevados o superpuestos) con ajuste de `z_index` y reglas de colisión/paso separadas por altura para que los caminos puedan superponerse sin bloquearse ni colisionar entre niveles distintos.
  * Representar de forma comprensible en el mapa/minimapa (`F1`) las conexiones y superposiciones/elevaciones sin saturar la lectura.

## 3. Tecla `M` (Configurable) para Ocultar el Mapa por Completo

* **Atajo configurable:** Añadir la acción/tecla **`M`** (definida como acción de entrada / variable exportada o configurable en un diccionario de atajos para poder reasignarla fácilmente en el futuro) dedicada a **ocultar o mostrar por completo el mapa/minimapa**.
* **Desaparición real sin ocupar espacio:** Al ocultarlo con `M`, establecer `visible = false` en el contenedor raíz del mapa/minimapa (y excluirlo del *layout* / desactivar su interacción) para que desaparezca por completo de la pantalla y **no ocupe espacio** ni deje huecos o paneles fantasma.
* **Integración con el Piso 4:** Respetar que en el **Piso 4** el mapa permanezca oculto automáticamente durante la aproximación y la batalla contra **El Serafín**.