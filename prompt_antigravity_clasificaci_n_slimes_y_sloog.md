# Ajustes de Clasificación, Progresión por Sala, Slimes y Nuevo Mob `Sloog`

Aplica en Godot los siguientes ajustes sobre clasificación de entidades, progresión de spawn por sala, lógica de fusión/división de slimes y creación del nuevo mob `Sloog` (sin alterar lo ya implementado):

---

## 1. Clasificación de Entidades
Asigna y registra el rango/clasificación correspondiente a cada enemigo y jefe:
- **Especial:** `Golem`, `Esqueleto` y `Sloog`.
- **Épico:** `Rey Golem` (minijefe del Piso 1) y los minijefes del Piso 2 y del Piso 3.
- **Final boss:** `El Serafín`.
- **Normal:** el resto de mobs.

---

## 2. Progresión de Spawn por Número de Sala
Respeta las siguientes salas mínimas de aparición:
- **Los 2 slimes base:** siguen spawneando desde la **sala 1**.
- **`Charky` y `Slime de veneno`:** disponibles a partir de la **sala 2**.
- **`Lancero acústico`:** disponible a partir de la **sala 4**.
- **`Sloog` (Piso 2):** disponible a partir de la **sala 5**.

---

## 3. Reglas de Fusión, División y Comportamiento de Mini-Slimes
- **Memoria de fusión de slimes grandes:** Haz que la sala/mundo registre cuando 2 slimes grandes se fusionan en un slime fusión; al morir ese slime fusión, debe soltar únicamente **1 mini-slime de cada tipo involucrado** (no 4).
- **Fusión de 4 mini-slimes a 2 medianos:** Agrega la regla de que si se juntan **4 mini-slimes**, se fusionen generando **2 slimes medianos** (manteniendo el comportamiento actual de los slimes medianos).
- **Comportamiento del mini-slime solitario:** Si un mini-slime queda solo, debe buscar fusionarse si existe otro mini-slime disponible (de su mismo tipo o de otro tipo); si **no hay ningún otro mini-slime**, pasa directamente a atacar al jugador.

---

## 4. Nuevo Mob `Sloog` (Rango Especial — Piso 2, desde Sala 5)
Crea e integra al nuevo enemigo **`Sloog`** con las siguientes características:
- **Apariencia:** Masa amorfa de color negro hecha de petróleo denso.
- **Vulnerabilidad condicionada y proximidad:** Por su naturaleza líquida/viscosa, alterna/condiciona momentos en los que recibe daño y momentos en los que es inmune/no recibe daño, exigiendo además que Rym se acerque más de lo habitual para poder golpearlo.
- **Ataque:** Exclusivamente **cuerpo a cuerpo de alcance medio-alto**, con una cadencia/intervalo de **1 segundo (1s) entre ataques**.
- **Explosión y charco al morir:**
  - Al ser derrotado, tarda **0.5 segundos** en explotar e inflige **10 de daño** por la explosión.
  - Genera un **charco amorfo bastante amplio** de petróleo denso que hace **7 de daño**, **ralentiza** tanto a Rym como a **todos los mobs** que pasen sobre él, y cuyo efecto de ralentización dura **4 segundos** en quitarse.

---

## Verificación
Muéstrame qué archivos, escenas, scripts, variables, rangos y señales creaste o modificaste y confirma que la consola quede sin errores.