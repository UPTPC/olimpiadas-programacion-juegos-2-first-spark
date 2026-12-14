# GDD Técnico - La Caída del Centinela (Fase 2: Combate Táctico, Habilidades K-Setsúna y Sala con Llave)

## 1. Contexto Actualizado del Proyecto
- **Motor:** Godot Engine 4.x (GDScript puro con tipado estático).
- **Lore Base (Actualizado):** Rym es un aventurero proveniente de un continente lejano que llegó al reino mágico justo cuando estalló un **Cataclismo de Maná**. En lugar de dispersar a los habitantes, la anomalía corrompió el maná subterráneo y generó cámaras de combate selladas. Rym porta la katana **K-Setsúna** y el **Sello del Prisma** (ojos bicolor carmesí/cobalto, aura púrpura).
- **Objetivo de esta fase:** Refinar el combate cuerpo a cuerpo (ataque por la espalda, gestión de estamina/mananita), implementar las 3 habilidades de K-Setsúna, añadir enemigos menores de enjambre, curación dinámica por daño sufrido y progresión de sala con llave.

## 2. Estructura de Carpetas Actualizada
```text
res://
├── FASE_1_GODOT.md
├── FASE_2_GODOT.md
├── project.godot
├── scenes/
│   ├── main.tscn               # Sala 1 (Enjambre + Mini-Jefe Golem Sólido + Puerta Sellada)
│   ├── sala_2.tscn             # Segunda sala de prueba a la que se accede con la llave
│   ├── player.tscn             # Rym con Estamina, Mananita, K-Setsúna y Cámara con Zoom Ulti
│   ├── golem_solido.tscn       # Mini-jefe con orientación visual 2.5D de su cristal dorsal
│   ├── acaro_escoria.tscn      # Enemigo menor rápido que aparece en grupo (horda)
│   ├── orbe_curacion.tscn      # Drop de curación proporcional al daño recibido
│   └── llave_sala.tscn         # Drop del Golem para abrir la puerta a la siguiente sala
└── scripts/
    ├── player.gd
    ├── golem_solido.gd
    ├── acaro_escoria.gd
    ├── orbe_curacion.gd
    ├── llave_sala.gd
    └── hud.gd                  # Barras de Vida, Estamina, Mananita y Cooldowns