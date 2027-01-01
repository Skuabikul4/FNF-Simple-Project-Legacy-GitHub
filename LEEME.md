# FNF Simple Project: Legacy

Juego de ritmo para LÖVE 11.x (probado con 11.5 en Linux). Arte y música hechos para este juego. Fuentes libres: Knewave, Rubik y JetBrains Mono (licencias en assets/fonts/licenses).

## Cómo ejecutar
- Windows: arrastra la carpeta del juego (o el .love) sobre love.exe.
- Linux / Mac: `love FNF-Simple-Project-Legacy.love`

## Canciones
| # | Canción | BPM | Novedad |
|---|---|---|---|
| 1 | Primer Acorde | 104 | Lo básico y notas largas |
| 2 | Cielo Naranja | 118 | Notas de oro y modchart suave |
| 3 | Bombas de Pintura | 128 | Minas, spray, giros y cambios de velocidad |
| 4 | Medianoche | 140 | Notas fantasma, flechas cruzadas y scroll invertido |
| 5 | Legacy | 156 | Todo junto |

## Notas especiales
| Nota | Qué hacer | Efecto |
|---|---|---|
| Oro (dorada con destellos) | Pulsar | +1000 puntos y más vida |
| Fantasma (con ojos) | Pulsar | Se desvanece al acercarse |
| Mina (bola roja con X) | **No pulsar** | Quita mucha vida y corta el combo |
| Spray (lata rosa) | **No pulsar** | Quita poca vida y mancha la pantalla |

Dejarlas pasar no cuenta como fallo. En el Chart Editor se eligen en "Tipo de nota" (tecla T).
Un mod puede crear tipos propios en `mods/MiMod/notetypes.json`:
`[{"name":"hielo","avoid":true,"damage":0.1,"color":"#88DDFF"}]`

## Modchart
Eventos `Modchart` (modificador, valor, a quién, segundos, curva) y `Modchart Reset`, o desde un script:
`setMod("drunk", 1, 2, "suave", "jugador")`, `swapStrums(4, 7, 0.5)`, `resetMods(1)`.
La lista completa está en F1. Se puede apagar en Opciones ("Modchart").
Cada canción admite scripts propios en su carpeta (ejemplo: `base/songs/legacy/pulso.lua`).
El orden de la lista se fija con `"order"` en `song.json`.

## Controles
| Tecla | Acción |
|---|---|
| D F J K / flechas | Notas (se pueden cambiar en Opciones) |
| Enter / Esc | Pausa |
| R / Q | Reiniciar / salir (en pausa) |
| TAB | Menú de desarrollador (en los editores de texto se usa el botón "Menú DEV") |
| F1 | API completa (scripts, eventos, menús, shaders, Python, archivos, atajos) |
| F11 | Pantalla completa |

## Dónde están los mods
En la carpeta de guardado de LÖVE (botón "Abrir carpeta del juego" en el menú TAB):
- Windows: `%APPDATA%\LOVE\fnf-simple-legacy\mods`
- Linux: `~/.local/share/love/fnf-simple-legacy/mods`
- En la versión compilada (.exe o AppImage) no va la carpeta `LOVE`: `%APPDATA%\fnf-simple-legacy\mods` o `~/.local/share/fnf-simple-legacy/mods`

```
mods/MiMod/
  mod.json
  songs/mi-cancion/  song.json  inst.ogg  voices.ogg  chart-Normal.json  *.lua  *.py
  stages/*.json      images/    scripts/  shaders/*.glsl
  noteskin/          healthbar/ sounds/   import/  export/
```

## Chart Editor
Cuadrícula: cada casilla es un step, 4 filas son un beat y 16 un compás. Con snaps más finos (1/24, 1/32...) cada fila es un snap.

- **Notas:** clic en una casilla vacía pone la nota, clic en una nota la quita, arrastrar hacia abajo la alarga y clic derecho borra.
- **Selección:** Shift+arrastrar marca un grupo y Ctrl+clic suma o quita notas.
- **Eventos:** columna EV. Shift+clic añade otro en la misma casilla y los clics siguientes los recorren.
- **Vista previa:** botón "Vista previa" arriba (o tecla P), apagada al principio. Muestra la partida a tiempo real, con modchart, eventos y tipos de nota, y sigue tus cambios.
- **Moverse:** rueda (Shift+rueda: un compás), o clic y arrastrar en el minimapa de la derecha.
- **Compases:** "Copiar compás anterior" y "Vaciar compás" actúan sobre el compás de la línea roja.
- 1-8: nota en la línea roja · Espacio: reproducir · Q/E: snap · Ctrl+rueda: zoom · Ctrl+S: guardar · F5: probar.

Eventos: Bop Rate (Beats/Steps + rate), Camera Zoom, Set Zoom, Flash, Camera Shake, Scroll Speed, Change BPM,
Shader, Change Background, Popup Text, Play Sprite y Custom (llega a `onEvent(name, value1, value2)`).

## Editor de texto (scripts, shaders y campos)
| Atajo | Acción |
|---|---|
| Arrastrar, Shift+flechas, doble/triple clic | Seleccionar |
| Ctrl+C / X / V / A | Copiar, cortar, pegar, todo |
| Ctrl+Z / Ctrl+Y | Deshacer, rehacer |
| Ctrl+F / Ctrl+H / F3 | Buscar, reemplazar, siguiente |
| Ctrl+G | Ir a línea |
| Tab / Shift+Tab | Sangrar, quitar sangría |
| Ctrl+/ | Comentar |
| Ctrl+D / Ctrl+Shift+K | Duplicar, borrar línea |
| Alt+arriba/abajo | Mover líneas |
| Ctrl+Espacio, luego Tab | Autocompletar |
| Ctrl+rueda | Tamaño de letra |
| Clic derecho | Menú contextual |

En el Chart Editor: Shift+arrastrar selecciona notas; Ctrl+A/C/X/V/Z/Y; Supr borra; W muestra la onda de las voces.
Lo pegado aparece en la línea roja.

## Dificultades
**Difícil** es el chart original: una nota por cada nota que se canta. Normal y Fácil son versiones con menos notas.

## Barra de vida
Se dibuja en 3 partes: los dos extremos nunca se deforman y solo el centro se estira. `slice` en `healthbar.json` (o "Extremos sin estirar" en el editor) es el ancho en píxeles de cada extremo dentro del PNG. El centro del PNG conviene que sea uniforme a lo ancho.

## Splash, hold covers y confirm
La skin va en dos hojas: `assets/noteskin/notes.png` (notas, receptores, confirm y colas) y `fx.png` (splash y hold covers), cada una con su `.json`. El hold cover tiene tres partes: `coverstart` al empezar la nota larga, `cover` en bucle mientras la mantienes y `coverend` al soltarla. `anims.confirm.loop` es el frame al que vuelve el confirm durante una nota larga.

## Editores nuevos
- **HUD:** mueve, escala u oculta rating, contador, puntuación, tiempo y nombre (`hud.json`).
- **Eventos:** eventos propios con hasta 4 parámetros y su script (`events.json` y `events/*.lua`); reciben `onEvent(nombre, v1, v2, v3, v4)` y salen en el Chart Editor.
- **Menús:** menú principal, canciones, opciones, DEV y pausa: añadir y mover imágenes, spritemaps, textos y rectángulos; colocar y colorear la lista; fondo con zoom y movimiento, música, BPM y script propio (`theme.json`, `theme/<pantalla>.lua`).
- **HUD:** además, textos con variables, colores, barra de tiempo y elementos propios.
- **Vista previa en vivo** en scripts, eventos, shaders y HUD: gameplay con notas, sin notas, solo escenario o fondo de cuadros.
- **Chart:** H espejo, J cambiar de lado, [ ] largo de notas, metrónomo y duplicar dificultad.
- **Level:** Ctrl+Z/Y deshacer, Ctrl+D duplicar, flechas para mover.

## BPM en el Chart Editor
La rejilla, el snap, el metrónomo y el pegado siguen el BPM base y todos los eventos Change BPM, con el mismo cálculo que la partida. "Mover notas" (Chart Editor): activado, las notas conservan su beat al cambiar un BPM; desactivado, conservan su momento en el audio.

## Resolución
El juego se dibuja a la resolución real de la ventana (también con el escalado de Windows). F11: pantalla completa.

## Sprites propios
- **HUD:** `assets/hud/hud.png` + `hud.json`. Un mod puede traer `mods/<mod>/hud/hud.png` con su descripción, o imágenes sueltas `hud/<nombre>.png`.
- **Notas:** pon en `mods/<mod>/noteskin/` una hoja con animaciones `<parte>_<dirección>` (o con los nombres del FNF original), o tiras sueltas.
- **Letras:** `mods/<mod>/fonts/Alphabet-Spritemap.png` + `Alphabet.json`, o `alphabet.png` + `alphabet.xml`.
- **Menús:** `assets/ui/logo.png` y `menu.png`.

## Animaciones
- **Tiras y rejillas sin descripción:** indicas `frames`, `fps` y `cols` (1 = vertical, 0 = horizontal, N = rejilla).
- **Hojas con descripción** (un archivo con el mismo nombre que la imagen): spritemap JSON de Animate (ATLAS), XML Sparrow/Starling, JSON de TexturePacker o Aseprite, y TXT `nombre = x y ancho alto`. Admiten frames recortados (`frameX`, `frameY`, `frameWidth`, `frameHeight`) y girados 90° (`rotated`). Los frames de una animación se llaman `nombre0000`, `nombre0001`...
- **Generador:** arrastra imágenes (mismo nombre = misma animación) y elige disposición: columnas, filas, compacto (recorta y une frames repetidos) o compacto con giro. Exporta spritemap JSON, XML Sparrow o TexturePacker, y cada animación como tira suelta. También separa hojas ya hechas (suelta el PNG y su XML/JSON) y corta rejillas.

## Scripts (.lua y .py)
Los de `scripts/` se cargan en todas las canciones que se juegan con ese mod (y en modo infinito si es el mod
seleccionado). Los que están junto a una canción, solo en ella. Se ejecutan aislados: sin acceso a archivos ni al sistema.

Callbacks: `onCreate() onSongStart() onUpdate(dt) onBeat(beat) onStep(step) onNoteHit(lane, rating, isPlayer)
onNoteMiss(lane) onKeyPress(lane) onEvent(name, v1, v2) onDraw() onDrawHUD() onSongEnd() onGameOver()`

Funciones (pantalla de 1280x720; lane = 0 a 3):
```
addSprite(id, imagen, x, y, frames, fps, capa, cols)  capa: "back", "front" o "hud"
addSpritemap(id, imagen, anim, x, y, fps, capa)
addText(id, texto, x, y, tamaño)   setText(id, texto)
setSprite(id, prop, valor)  getSprite(id, prop)    props: x y scale alpha angle visible layer loop
playSprite(id)  removeSprite(id)  setBackground(imagen)
shader(nombre, intensidad, segundos)               intensidad 0 = quitar
cameraZoom(n)  setZoom(n)  shake(fuerza, seg)  flash("#RRGGBB", seg)  popup(texto, seg)
setBopRate(rate, "Beats"/"Steps")  setSpeed(n)
getHealth() setHealth(0..1) addScore(n) getScore() getCombo() getMisses() getTime() getBeat()
playSound(nombre)  debugPrint(...)
```

### Python integrado (PyLua)
No hace falta instalar Python: el juego traduce tu `.py` a Lua. Es un **subconjunto** de Python, no CPython.

- Sí: def, lambda, class (herencia simple), if/elif/else, while, for, break, continue, return, global,
  listas, diccionarios, slicing, comprensiones, f-strings, `range len enumerate zip min max sum sorted abs round int float str`,
  `import math`, `import random`.
- No: pip ni otras librerías, try/except, with, yield, async, `*args`, argumentos con nombre, sets, operadores de bits.
- Las tuplas se comportan como listas. Evita `None` dentro de listas.

## Shaders
En `assets/shaders/` (libres, CC0): bloom, chromatic, crt, glitch, grayscale, invert, pixelate, vignette, wave.
Cada uno recibe `time` e `intensity`.

## Eventos personalizables
Todos los eventos del Chart Editor tienen parámetros extra; si se dejan vacíos se usa lo normal. El bop late en la cámara y en el HUD: `intensity` multiplica la cámara (1) y el HUD recibe la mitad (con `intensity` 2: cámara x2, HUD x1), o lo que pongas en `hud`. En Opciones, "Notas sin zoom" (desactivado) deja las notas quietas.
