# GDD Técnico - La Caída del Centinela (Fase 7: Salas Amplias, Spawn Seguro, Niebla Visual y Golem Ágil)

## 1. Ampliación de Tamaño de Salas (`2.2x`) (`dungeon_generator.gd`)
- Multiplicar las dimensiones base (ancho y alto en tiles) de todas las cámaras generadas (Sala 0, Salas Normales, Salas Chill, Salas Trampa y Cámara del Jefe) por un factor de **`2.2x`**.
- Aumentar proporcionalmente la separación (`MACRO_PITCH_TILE`) entre los centros de las habitaciones en la cuadrícula para que los pasillos de conexión tengan longitud suficiente y las salas grandes nunca se solapen entre sí.

## 2. Spawn Seguro Tras Cerrar Rejas (Fix de Enemigos Atrapados en Pasillos)
- **Problema resuelto:** Anteriormente los enemigos ya existían antes de entrar y quedaban encerrados fuera de las rejas en el pasillo, bloqueando el combate.
- **Nueva lógica obligatoria:**
  1. Mientras `cleared == false`, la sala está **completamente vacía de enemigos** antes de que Rym entre.
  2. El trigger de activación (`Area2D`) de cada sala debe estar retraído hacia el **interior de la habitación** (`48 px` hacia adentro desde las puertas), garantizando que Rym ya cruzó completamente el umbral antes de disparar el evento.
  3. Al activarse el trigger:
     - Primero se cierran las rejas físicas (`StaticBody2D`) en todas las entradas de la sala.
     - Inmediatamente después, se instancian los enemigos **únicamente en puntos seguros dentro del área interior de la sala** (con un margen mínimo de `120 px` lejos de cualquier puerta/reja), asegurando que el `100%` de los enemigos queden encerrados adentro junto con Rym.

## 3. Niebla Visual / Ocultamiento de Salas Adyacentes (`dungeon_generator.gd`)
- Evitar que desde los pasillos o desde el borde de una sala se vean las habitaciones vecinas flotando en el fondo.
- **Implementación:**
  - Cada habitación debe tener una capa visual de oscuridad/sombra (`RoomFogOverlay`, `Polygon2D` o `ColorRect` negro `#090812` en un `Z-index` superior al suelo y muros de esa sala).
  - **Regla de visibilidad:**
    - Cuando Rym está **dentro de una sala**, el velo negro de **esa sala** se desvanece (`modulate.a = 0.0`), mientras que **todas las demás salas del mapa** mantienen su velo negro opaco (`modulate.a = 1.0`).
    - Cuando Rym camina por un **pasillo**, los pasillos permanecen visibles pero **todas las salas permanecen cubiertas por su velo oscuro** hasta que Rym cruza la entrada de una de ellas.

## 4. Aceleración del Ataque del Golem Sólido (`-40%` Tiempo de Carga) (`golem_solido.gd`)
- Reducir la duración del estado de anticipación/carga (`TELEGRAPH`) del **Golem Sólido** en un **`40%`** (pasando de `1.15s` a **`0.69s`**), haciendo sus embestidas más rápidas y exigentes ahora que las cámaras son más amplias.