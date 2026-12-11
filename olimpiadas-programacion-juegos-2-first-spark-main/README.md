# Nombre del Proyecto
Sentinel: Fall of the Seal

# Nombre del Equipo
First Spark

# Integrantes
- Junior Gutierrez (@JuniFlahs140) (Capitán) [Capitán / Líder Técnico]
- Manuel Negrin (@manuel0815-vl) [Programador Frontend]
- Daniel Diaz (@Hades-dark) [Programador Full-Stack]
- Francis Carrizales (@carrita1006) [Programador Frontend]
- Darianny Medina (@dariannymedinacf) [Diseñador UI/UX]
- Anthony Querales (@anthonyrafaelqueralesmartinez-create) [Programador Frontend]
- Jose Yustiz (@jgyustizbri-spec) [Diseñador UI/UX]
- Yandrixon Rivas (@yandrixon24-commits) [Programador Frontend]
- Oswer Garcia (@Oveking) [Verificador / QA (Pruebas)]

# Descripción del Proyecto
Videojuego roguelike de mazmorras 2D/3D-perspectiva en Godot 4 basado en los cuatro estados de la materia: Sólido, Líquido, Gaseoso y Plasma

# Despliegue
- **Repositorio oficial:** https://github.com/UPTPC/olimpiadas-programacion-juegos-2-first-spark
- **Olimpiada:** Olimpiadas de Programación de Juegos 2027
- **Rama de despliegue en tiempo real:** `produccion`
- **URL de despliegue en vivo:** *(Colocar aquí el enlace del despliegue cuando esté disponible)*

# Tecnologia Utilizada
* **Motor:** Godot Engine 4.7.2
* **Lenguajes:** GDScript y GLSL (Shaders elementales)
* **Arte y Modelado:** Pixel Art / Sprites 2D (`.png`) y modelos 3D (`.glb`)
* **Control de Versiones:** Git y GitHub (flujo `avance` -> `main`)

---

## Reglas Oficiales de Participación y Evaluación

### 1. Licencia de Software Libre
Todo el código fuente, documentación y entregables de este repositorio deben publicarse y mantenerse bajo la **Licencia Pública General de GNU v3.0 (GNU GPL v3.0)**.

### 2. Propiedad Intelectual de Terceros
Se sugiere y advierte estrictamente **no utilizar audios, músicas, imágenes, tipografías ni videos que violen derechos de propiedad intelectual de terceros**. El uso de recursos sin licencia o con derechos de autor restringidos puede ser **causal directa de descalificación** de la competencia. Utiliza únicamente recursos propios, libres de regalías o con licencias compatibles verificables.

### 3. Criterios de Evaluación del Desarrollo
Durante la competencia se evaluará de forma continua:
- **Historial y calidad de los commits** (mensajes claros, progresión real del trabajo y participación de los integrantes).
- **Organización de las ramas** y flujo de integración.
- **Limpieza, orden y documentación** del código en producción.

### 4. Estructura y Uso Obligatorio de Ramas
- **`main` (Rama de Evaluación):** **Siempre se evalúa únicamente lo entregado en la rama `main`.** Asegúrate de fusionar (`merge`) aquí la versión estable y funcional antes del cierre de la competencia.
- **`avance` (Opcional):** Pueden utilizar de forma opcional una rama llamada `avance` para integrar y probar adelantos del equipo antes de pasarlos a `main`.
- **`produccion` (Despliegues en tiempo real):** Para realizar despliegues en tiempo real (Vercel, GitHub Pages u otro entorno), deben utilizar una rama llamada `produccion`.

---

## Guía Rápida de Trabajo con Git (HTTPS)

1. **Aceptar la invitación:** Antes de hacer `push`, acepta la invitación al repositorio en https://github.com/UPTPC/olimpiadas-programacion-juegos-2-first-spark/invitations.
2. **Clonar el repositorio:**
   ```bash
   git clone https://github.com/UPTPC/olimpiadas-programacion-juegos-2-first-spark.git
   cd olimpiadas-programacion-juegos-2-first-spark
   ```
   *(Al hacer `push` por HTTPS, utiliza tu usuario de GitHub y tu Personal Access Token o el gestor de credenciales de tu editor).*
3. **Crear ramas de trabajo / `avance` / `produccion`:**
   ```bash
   git checkout -b avance
   git push -u origin avance
   ```
4. **Guardar avances y actualizar cambios del equipo:**
   ```bash
   git pull origin main
   git add .
   git commit -m "Descripción clara del avance"
   git push
   ```
5. **Entregar en `main`:**
   ```bash
   git checkout main
   git pull origin main
   git merge avance
   git push origin main
   ```
