# GDD Técnico - La Caída del Centinela (Fase 6: Mazmorra Continua de Gran Escala Estilo Enter the Gungeon)

## 1. Cambio Arquitectónico Fundamental: Mapa Único Continuo
- **Eliminar el cambio de escena entre salas (`change_scene_to_file`):** Todo el piso actual se genera proceduralmente dentro de **una sola escena continua (`dungeon_floor.tscn`)** compuesta por cámaras de distintos tamaños y formas conectadas físicamente mediante **pasillos/túneles transitables**.
- **Cámara suave (`Camera2D`):** Sigue a Rym continuamente a través de pasillos y salas sin cortes ni pantallas de carga, con ligero *smoothing* y zoom dinámico durante *Mirada del Prisma*.
- **Comportamiento de Puertas y Pasillos:**
  - En los **pasillos**, el jugador camina libremente sin restricciones ni combates.
  - Al cruzar el umbral (`Area2D` trigger) hacia cualquier **Sala de Combate, Sala Trampa o Cámara del Jefe** que aún no haya sido limpiada (`cleared == false`), **todas las puertas/rejas de los pasillos conectados a esa sala se cierran de golpe**, encerrando a Rym hasta derrotar al `100%` de los enemigos de esa cámara. Una vez limpia, las rejas se abren permanentemente.

## 2. Algoritmo de Generación Procedural del Mapa Completo (`dungeon_generator.gd`)
Generar un mapa grande en una cuadrícula de espacio de mundo (ej. `4500 x 4500 px` o tiles de `32x32 px`) con **24 a 32 cámaras** conectadas por pasillos ortogonales (rectos o en `L` de `3 tiles` de ancho) con bucles, ramificaciones y callejones sin salida[cite: 3]:

1. **Cámara 0 — Inicio (Punto Amarillo) [`1` única]:**
   - Ubicada en el centro del mapa[cite: 3]. Cámara mediana-grande (`16x16 tiles`) con **4 salidas obligatorias** (Norte, Sur, Este, Oeste)[cite: 3]. Sin enemigos.
2. **Salas Normales de Combate (Formas Variadas) [`16 a 22` cámaras]:**
   - Alternar formas geométricas reales al tallar el suelo y muros (`TileMapLayer` o `Polygon2D` + `StaticBody2D`): salas cuadradas grandes, salas rectangulares, cámaras en forma de `L` con pilares interiores y salas alargadas[cite: 3].
   - La cantidad y dureza de enemigos (**Ácaros de Escoria** y **Golems Sólidos**) escala según la distancia real desde la Cámara 0.
3. **Salas Chill / Santuarios (Puntos Azules) [`3 a 4` cámaras]:**
   - Distribuidas en distintos cuadrantes del mapa con una separación mínima entre ellas[cite: 3].
   - Contienen una fuente luminosa en el centro: al acercarse, Rym recupera vida gradualmente y actualiza su **Checkpoint** en el piso actual.
4. **Salas Trampa / Emboscada (Puntos Rojos) [`2 a 3` cámaras]:**
   - Cámaras medianas aparentemente vacías al mirar desde el pasillo[cite: 3].
   - En el instante en que Rym pisa el centro de la sala, las puertas se sellan con barreras rojas y **aparecen en emboscada 2 oleadas seguidas** de enemigos (ej. 6 Ácaros + 1 Golem en oleada 1; 4 Ácaros + 2 Golems en oleada 2). Al sobrevivir, sueltan mejores probabilidades de orbes de curación.
5. **Cámara del Mini-Jefe / Rey Golem (Punto Vinotinto) [`1` única]:**
   - Ubicada en un extremo lejano del mapa (distancia >= 7 salas desde la Cámara 0), diseñada como una **cámara colosal (`26x26 tiles`)**[cite: 3].
   - Contiene al prototipo del **Rey Golem** (`rey_golem_dummy.tscn` de 1 HP por ahora) que, al ser derrotado, aplica la **Absorción de Plasma** (mejora permanente de stats) y abre el portal al siguiente piso.

## 3. Minimapa Continuo con Niebla de Guerra y Modo Tester (`hud.gd`)
- **Renderizado espacial real:** El minimapa en la esquina superior derecha dibuja a escala las siluetas reales de las cámaras (cuadradas, en L, gigante de jefe) y los pasillos que las unen, **únicamente de las zonas que Rym ya ha pisado/descubierto** (`discovered == true`).
- **Código de colores:**
  - Cámara 0: Amarillo (`#FACC15`)[cite: 3].
  - Salas Chill descubiertas: Azul cian (`#38BDF8`)[cite: 3].
  - Salas Trampa descubiertas: Rojo brillante (`#EF4444`)[cite: 3].
  - Cámara del Jefe descubierta: Vinotinto (`#881337`)[cite: 3].
  - Posición exacta de Rym en tiempo real: Punto blanco parpadeante moviéndose por salas y pasillos.
- **Botón Tester (`F1` / `[TEST: REVELAR MAPA]`):** Mantiene la función de alternar la niebla de guerra para inspeccionar todo el mapa generado al instante y comprobar la distribución de colores.

## 4. Optimización de Rendimiento (Vital para 8 GB RAM)
- Los enemigos de cada cámara deben mantenerse **inactivos (`process_mode = PROCESS_MODE_DISABLED` o dormidos)** hasta que Rym entre en su cámara o pasillo adyacente, garantizando `60 FPS` estables en todo el mapa gigante.