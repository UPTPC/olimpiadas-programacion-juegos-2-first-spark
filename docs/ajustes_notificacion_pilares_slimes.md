# Especificaciones de Ajustes — Dos Pantallas de Recompensa, Pilares de Escoria y Slimes

## 1. Flujo en Dos Pantallas al Vencer al Jefe
- **Pantalla 1 (`[ NOTIFICACIÓN DEL SISTEMA — ABSORCIÓN DE PLASMA ]`):**
  - Muestra la purificación del guardián, el avance al Piso 2 y las estadísticas mejoradas (`HP Máximo`, `Filo de K-Setsúna`, `Destello Negro`, `Max Dashes`, `Velocidad Base`).
  - Quita la descripción larga de `DESTELLO NEGRO EVOLUCIONADO` de esta primera pantalla y ajusta el alto/espaciado vertical para que el botón `[ ACEPTAR ]` tenga amplio margen y nunca se superponga con ningún texto.
  - Al pulsar `[ ACEPTAR ]`, pasa a la **Pantalla 2**.

- **Pantalla 2 (Evolución de Habilidad):**
  - Título principal: `DESTELLO NEGRO EVOLUCIONÓ`
  - Debajo, una descripción breve y clara de lo obtenido, con puntos/líneas cortas:
    - **Fuerza de desplazamiento:** mejora en la fuerza/impulso de desplazamiento.
    - **Romper barreras:** ahora puedes romper las barreras.
    - **Empuje:** ahora puedes empujar a los enemigos.
  - Incluye su botón de confirmación/continuar bien espaciado abajo, sin superposiciones.

## 2. Pilares de Escoria Exclusivos del Piso 1
- Restringir por completo la generación/spawn de los pilares de escoria al **Piso 1** (`floor == 1` / estado sólido).
- En pisos inferiores (`floor > 1`, como Piso 2 y siguientes), no deben generarse pilares de escoria en ninguna sala.

## 3. Comportamiento de Salto de Slimes Grandes y Mini-Slimes
- **Slimes grandes:**
  - Reducir su velocidad general.
  - Hacer que se desplacen **solo mediante saltos** (sin desplazamiento continuo normal entre saltos), con saltos de longitud media equivalentes a unos **2 pilares** de distancia, manteniendo su lógica de división en mini-slimes y charco de 8 segundos al morir.
- **Mini-slimes (pequeños):**
  - Hacer que salten **más rápido** (mayor ritmo/frecuencia de salto o ejecución más ágil), pero con una distancia por salto equivalente a **la mitad** de la distancia de salto del slime grande.