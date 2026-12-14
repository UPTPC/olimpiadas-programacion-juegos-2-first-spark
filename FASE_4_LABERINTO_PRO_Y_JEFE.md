# GDD Técnico - La Caída del Centinela (Fase 4: Laberinto Ramificado con Niebla, Sala Chill, Prototipo Jefe y Menús)

## 1. Objetivo de esta Actualización
1. Rehacer el **Generador de Laberintos (`game_state.gd`)** para que la Sala 0 tenga 4 puertas obligatorias, múltiples callejones sin salida profundos (hasta distancia 12-15) y **estrictamente 1 única Sala del Jefe** ubicada a distancia `6..10`.
2. Aplicar **Niebla de Guerra estricta en el Minimapa (`hud.gd`)**: prohibido mostrar salas adyacentes no descubiertas.
3. Añadir la **Sala Chill (Santuario / Checkpoint)** y la **Sala del Jefe (Placeholder con Golem inmóvil de 1 HP)** que desbloquea el paso al Piso 2.
4. Implementar **Menú Principal (estilo Minecraft con creación de partidas)** y **Menú de Pausa (`ESC`)**.

## 2. Arquitectura de Archivos Actualizada
```text
res://
├── FASE_4_LABERINTO_PRO_Y_JEFE.md
├── project.godot                  # Main scene -> res://scenes/main_menu.tscn
├── scenes/
│   ├── main_menu.tscn             # Pantalla de inicio + selector/creador de partidas
│   ├── pause_menu.tscn            # Menú de pausa con ESC (Reanudar, Opciones, Guardar y Salir)
│   ├── dungeon_room.tscn          # Sala dinámica (Normal, Chill o Cámara del Jefe)
│   ├── rey_golem_dummy.tscn       # Placeholder del Rey Golem (1 HP, inmóvil, corona visible)
│   └── ... (escenas anteriores)
└── scripts/
    ├── game_state.gd              # Generador de árbol ramificado, checkpoints por piso y guardado
    ├── main_menu.gd
    ├── pause_menu.gd
    ├── dungeon_room.gd
    ├── rey_golem_dummy.gd
    └── hud.gd                     # Minimapa con niebla de guerra total