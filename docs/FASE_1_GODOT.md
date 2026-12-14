# GDD Técnico - La Caída del Centinela (Fase 1: Prototipo Whitebox 2.5D)

## 1. Contexto y Configuración del Motor
- **Motor:** Godot Engine 4.x (GDScript puro, NO C#/.NET).
- **Resolución base del viewport:** `1280x720`, modo de estiramiento `canvas_items`, aspecto `keep`.
- **Perspectiva visual:** 2.5D Top-Down 3/4 (vista cenital oblicua estilo *Hyper Light Drifter* / *Hades*).
- **Profundidad espacial:** Obligatorio activar `y_sort_enabled = true` en el nodo contenedor de entidades (`WorldYSort`) para que el orden de renderizado cambie dinámicamente según la coordenada `Y` del jugador, enemigos y pilares.
- **Estilo gráfico de esta fase (Whiteboxing):** No usar imágenes externas ni CSS. Todo debe renderizarse mediante nodos `Polygon2D`, `ColorRect` o dibujo procedural en `_draw()` para poder ejecutar el juego de inmediato.

## 2. Arquitectura de Carpetas del Proyecto
Construir estrictamente bajo esta estructura:
```text
res://
├── FASE_1_GODOT.md
├── project.godot
├── scenes/
│   ├── main.tscn              # Sala de pruebas principal con muros, pilares y WorldYSort
│   ├── player.tscn            # Rym (CharacterBody2D + Ksexuna hitbox + Cámara)
│   └── golem_solido.tscn      # Primer enemigo (Golem de Estado Sólido)
└── scripts/
    ├── player.gd              # Movimiento 8 direcciones, Dash, Ataque direccional y vida
    ├── golem_solido.gd        # Máquina de estados (Patrulla, Persecución, Telegrafiado, Ataque, Vulnerable)
    └── hud.gd                 # Interfaz minimalista en CanvasLayer (Barra de vida de Rym)