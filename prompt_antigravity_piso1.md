# Prompt para Google Antigravity — Mobs y Jefe del Piso 1 (Estado Sólido)
**Proyecto:** *Sentinel: Fall of the Seal* (Godot 4.x / GDScript)  
**Rama de trabajo:** `codigo-mecanicas`  
**Responsable:** Daniel Díaz (`@Hades-dark`)

---

## 📋 Instrucción directa para copiar y pegar en Antigravity

> Necesito que implementes la lógica base, escenas (`.tscn`) y scripts (`.gd`) de los enemigos restantes del **Piso 1 (Estado Sólido)** y su **Jefe de Piso** en Godot 4, respetando estrictamente la arquitectura actual del proyecto.
>
> ### ⚠️ REGLAS OBLIGATORIAS (LEER ANTES DE TOCAR NADA):
> 1. **NO crear ni modificar al Ácaro de Escoria (`acaro_escoria`):** Ese enemigo ya existe y funciona en el proyecto; déjalo intacto.
> 2. **NO generar ni buscar sprites/skins nuevos ni sobrescribir el sprite existente del Gólem:** Para las visuales de todos estos enemigos y el jefe, utiliza **exclusivamente figuras geométricas básicas de Godot (`Polygon2D` o `ColorRect`) como *placeholders*** (igual que la estructura visual de figuras que tenía el Gólem antes de ponerle su *skin*), de manera que el equipo de arte solo tenga que reemplazar el nodo visual más adelante sin tocar el código ni las colisiones.
> 3. **Compatibilidad con sistemas actuales:** Revisa primero cómo están estructurados `acaro_escoria` (o los enemigos base del proyecto), el sistema de daño de Rym (`K-Setsúna`, `Destello Negro`, `Mirada Prismática`), los grupos de nodos (`"enemies"`, `"player"`), las barras de vida/daño y el generador de salas (`dungeon_generator.gd` / `dungeon_room.gd`) para heredar o replicar exactamente las mismas señales, métodos (`take_damage`, muerte, drop de orbes/llaves) y capas de colisión.
>
> ---
>
> ### 🧱 Entidades a implementar (Solo lógica base + figuras geométricas):
>
> #### 1. Gólem Sólido (`golem_solido.tscn` / `golem_solido.gd`)
> * **Visual *placeholder*:** Cuerpo robusto rectangular/octogonal (`Polygon2D` color gris basalto oscuro con núcleo o grietas ámbar). Nota: Si ya existe una escena con la *skin* aplicada, no borres su recurso gráfico; asegura que su lógica y nodos sigan esta estructura limpia sin reemplazar texturas existentes.
> * **Comportamiento:** Tanque lento de cuerpo a cuerpo con alta vida y resistencia al retroceso (*knockback*). Persigue al jugador lentamente y ejecuta un golpe pesado en área frontal con telegrafiado previo (cambio de color/pausa corta antes del impacto).
>
> #### 2. Nyx (`nyx.tscn` / `nyx.gd`)
> * **Visual *placeholder*:** Figura ágil tipo rombo/triángulo estilizado (`Polygon2D` color púrpura oscuro/negro con detalle cian).
> * **Comportamiento:** Tiradora a distancia de vida baja/media y alta movilidad. Mantiene distancia media respecto a Rym (retrocede si el jugador se acerca demasiado), apunta con una línea o destello breve de aviso y dispara proyectiles rápidos de cristal/roca en línea recta.
>
> #### 3. Esqueleto de Hierro (`esqueleto_hierro.tscn` / `esqueleto_hierro.gd`)
> * **Visual *placeholder*:** Figura humanoide geométrica (`Polygon2D` gris metálico con un rectángulo lateral simulando escudo/espada).
> * **Comportamiento:** Guerrero equilibrado de medio alcance/cuerpo a cuerpo. Avanza en guardia (reduciendo daño frontal mientras no ataca) y realiza una estocada o corte rápido al entrar en rango.
>
> #### 4. Jefe del Piso 1 — Rey Gólem / Coloso de Basalto (`jefe_piso1_rey_golem.tscn` / `jefe_piso1_rey_golem.gd`)
> * **Visual *placeholder*:** Estructura geométrica de gran tamaño (2.5x–3x el tamaño de un enemigo normal, `Polygon2D` gris oscuro con corona/hombreras geométricas ámbar brillante).
> * **Comportamiento y Fases:**
>   * **Fase 1 (100% - 50% HP):**
>     * *Golpe Sísmico:* Golpea el suelo generando una onda expansiva o línea de pinchos/rocas hacia el jugador.
>     * *Embestida Pesada:* Se prepara brevemente (cambio de color de advertencia) y carga en línea recta hacia la última posición de Rym, quedando aturdido 1.5s si choca contra un muro de la arena.
>   * **Fase 2 (< 50% HP):**
>     * Aumenta su velocidad de ataque, sus golpes sísmicos lanzan 3 ondas en abanico y puede invocar **1 o 2 Ácaros de Escoria** existentes (sin saturar la sala) si no hay aliados activos.
>   * **Al morir:** Emite la señal de jefe derrotado del Piso 1 para desbloquear la salida/transición al Piso 2 y activar la evolución de *Destello Negro* de Rym según el flujo actual del juego.
>
> ---
>
> ### 🔗 Integración en el Piso 1:
> 1. Registra **Gólem Sólido, Nyx y Esqueleto de Hierro** en la tabla de aparición (*spawn pool*) de las salas normales del **Piso 1** junto con el **Ácaro de Escoria** ya existente.
> 2. Configura la sala del jefe del **Piso 1** para que instancie al **Rey Gólem** correctamente.
> 3. Asegúrate de que no haya errores en consola y que todos reciban daño correctamente de los ataques de Rym.

---

## 🛠️ Pasos rápidos para Daniel antes y después de correr el prompt
1. **Antes:** Hacer `git checkout codigo-mecanicas` y `git pull origin codigo-mecanicas`.
2. **Ejecución:** Abrir el proyecto en **Google Antigravity**, pegar el bloque de arriba y dejar que revise los scripts base del Piso 1 antes de crear los archivos.
3. **Verificación en Godot:** Abrir Godot 4, presionar **`F5`**, entrar a las salas del Piso 1 y comprobar que aparezcan las figuras geométricas de cada enemigo, reciban daño de Rym y el Rey Gólem complete su pelea sin errores en el *Debugger*.
4. **Subida:** `git add .` ➔ `git commit -m "feat(piso1): logica base y placeholders de mobs y rey golem"` ➔ `git push origin codigo-mecanicas`.