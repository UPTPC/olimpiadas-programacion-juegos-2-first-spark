# Parche de Balance y Corrección - La Caída del Centinela (Fase 2.1)

## 1. Correcciones de Estamina y Mananita (`player.gd`)
- **Estamina:** 
  - Al gastar estamina (ataque básico o dash), activar un temporizador `stamina_lock_timer = 0.75`. 
  - La regeneración exponencial (`7% -> 14% -> 28% ...`) **NO PUEDE INICIAR** hasta que `stamina_lock_timer` llegue a `0`. Si el jugador vuelve a atacar, el temporizador se reinicia.
- **Mananita:**
  - Desactivar completamente cualquier regeneración pasiva por tiempo.
  - La mananita se incrementa **únicamente** cuando el nodo de ataque de K-Setsúna conecta con éxito contra un enemigo (`+4` por golpe normal) o al derrotar enemigos (`+20` ácaro, `+50` mini-jefe).

## 2. Ajuste del Dash y el *Destello Negro* (`player.gd`)
- **Dash normal:** Mantener 2 cargas, con distancia reducida un 30% y enfriamiento de 2.5s al gastar ambas.
- **Habilidad 1 - Destello Negro (K-Setsúna):**
  - **Corrección de distancia:** La velocidad de embestida ya no cruza el mapa. Debe ser un desplazamiento rápido controlado de distancia fija (`220 píxeles` máximos o hasta colisionar con la espalda del enemigo más cercano en la dirección del cursor). 
  - Al terminar el recorrido, frena en seco dejando la estela de daño continuo sin descontrolar la cámara.

## 3. Punto Débil Trasero del Golem (`golem_solido.gd` / `golem_solido.tscn`)
- **Hitbox de la Espalda (WeakPointHitbox):**
  - Ubicar un `Area2D` pequeño rotatorio situado estrictamente en el lado opuesto al vector `facing_direction` del Golem.
  - **Daño al cuerpo:** Si el ataque básico impacta en la colisión general del cuerpo, hace el `1%` de la vida máxima (blindaje).
  - **Daño al Punto Débil:** Si el ataque impacta en la `WeakPointHitbox` trasera, inflige un daño masivo equivalente exactamente a **1/5 de su vida total (20% por golpe, matándolo en 5 golpes limpios)**, o un `1.5x` adicional si está en estado `VULNERABLE`.

## 4. Reducción de Fuerza de Empuje (*Knockback*)
- En las físicas de daño al jugador y enemigos, reducir la fuerza de retroceso (*knockback velocity*) a un valor seguro de `85.0 px/s` con amortiguación rápida (`lerp`), evitando que los golpes expulsen al personaje por los aires o fuera de la sala.

## 5. Rango de Visión de los Ácaros de Escoria (`acaro_escoria.gd`)
- **Reducción de Agropool:** Limitar el radio de detección de los ácaros a un máximo de `220 píxeles` desde su posición inicial. Fuera de ese radio (o si hay un muro estático de por medio), el ácaro permanece en estado pasivo/patrulla y no detecta al jugador "desde el quinto carajo".