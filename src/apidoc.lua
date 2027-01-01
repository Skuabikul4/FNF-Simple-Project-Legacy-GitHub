-- Referencia completa del juego (F1). Se dibuja encima de cualquier pantalla menos la partida.
local C = require("src.core")
local g = love.graphics
local D = {open = false}
local S = {tab = 1, scroll = 0, query = ""}

local sections = {}
local function section(title) local s = {title = title} sections[#sections+1] = s return s end
-- add(firma, explicación, ejemplo)
local function add(s, sig, desc, ex) s[#s+1] = {sig = sig, desc = desc, ex = ex} end

local s = section("Empezar")
add(s, "Dónde va cada script", "mods/<mod>/scripts/*.lua|py  → en todas las canciones del mod (y modo infinito)\nmods/<mod>/songs/<canción>/*.lua|py  → solo en esa canción\nmods/<mod>/events/<Nombre_del_evento>.lua  → eventos propios\nmods/<mod>/theme/<pantalla>.lua|py  → menús (menu, songs, options, dev, pause)\nmods/<mod>/shaders/<nombre>.glsl  → shaders")
add(s, "Entorno Lua", "Aislado: pairs ipairs next type tostring tonumber select unpack pcall error assert rawget rawset setmetatable getmetatable, math, table, string.\nNo hay require, io, os ni love. Si un callback tarda demasiado o da error, ese script se detiene y se muestra el mensaje.")
add(s, "Coordenadas y medidas", "La pantalla mide 1280x720, (0,0) arriba a la izquierda. Los sprites se colocan por su CENTRO. Carriles: 0 izquierda, 1 abajo, 2 arriba, 3 derecha.")
add(s, "Capas", "\"back\" fondo (recibe el zoom de cámara) · \"front\" delante del fondo (recibe zoom) · \"hud\" encima de las notas (con el zoom del HUD).")
add(s, "Ejemplo mínimo", "Un texto que late con la música.", "function onCreate()\n  addText(\"t\", \"HOLA\", 40, 500, 0.7)\nend\nfunction onBeat(beat)\n  setSprite(\"t\", \"scale\", beat % 2 == 0 and 0.8 or 0.7)\n  cameraZoom(0.02)\nend")

s = section("Callbacks")
add(s, "onCreate()", "Al cargar la canción, antes de empezar. Crea aquí tus sprites.")
add(s, "onSongStart()", "Cuando empieza a sonar la música.")
add(s, "onUpdate(dt)", "Cada fotograma. dt = segundos desde el anterior.", "function onUpdate(dt)\n  setSprite(\"logo\", \"angle\", math.sin(getTime() / 300) * 8)\nend")
add(s, "onBeat(beat)", "Cada beat (negra). Sigue el BPM y los Change BPM. Puede ser negativo en la cuenta atrás.", "function onBeat(b)\n  if b % 4 == 0 then flash(\"#FFFFFF\", 0.2) end\nend")
add(s, "onStep(step)", "Cada paso (1/4 de beat).")
add(s, "onNoteHit(lane, rating, isPlayer)", "Nota acertada. rating = \"Sick\", \"Good\", \"Bad\" o \"Shit\". isPlayer = false si la canta el oponente.", "function onNoteHit(lane, rating, isPlayer)\n  if isPlayer and rating == \"Sick\" then cameraZoom(0.01) end\nend")
add(s, "onNoteMiss(lane)", "Fallo del jugador.", "function onNoteMiss(lane)\n  shake(10, 0.2)\n  shader(\"chromatic\", 1, 0.3)\nend")
add(s, "onKeyPress(lane)", "El jugador pulsa una tecla de nota (acierte o no). No se llama con botplay.")
add(s, "onEvent(name, v1, v2, v3, v4)", "Evento del chart. En eventos propios v1..v4 son sus parámetros en orden. En los de serie v1 = value1/text/amount y v2 = value2.", "function onEvent(name, v1)\n  if name == \"Saludo\" then popup(v1, 1) end\nend")
add(s, "onDraw()  /  onDrawHUD()", "Momento justo antes de las notas / después del HUD. Útil para lógica que deba ir sincronizada con el dibujo (los scripts no dibujan directamente: usan sprites y textos).")
add(s, "onSongEnd()  /  onGameOver()", "Al completar la canción o al quedarse sin vida.")

s = section("Funciones")
add(s, "addSprite(id, imagen, x, y, frames, fps, capa, cols)", "Imagen o tira/rejilla de frames. cols = 1 (o nada) en vertical, 0 en horizontal, N = rejilla de N columnas. Devuelve false si no existe.", "addSprite(\"arbol\", \"images/arbol.png\", 200, 450, 6, 12, \"back\", 0)")
add(s, "addSpritemap(id, imagen, anim, x, y, fps, capa)", "Animación de una hoja: imagen.png con imagen.json (spritemap ATLAS o TexturePacker/Aseprite), imagen.xml (Sparrow) o imagen.txt al lado. Admite frames recortados y girados.", "addSpritemap(\"fan\", \"images/publico.png\", \"salto\", 640, 600, 24, \"front\")")
add(s, "addText(id, texto, x, y, tamaño)", "Texto con las letras grandes (capa hud). x,y = esquina superior izquierda. Tamaño 0.5 por defecto.", "addText(\"cont\", \"0\", 40, 300, 0.8)")
add(s, "setText(id, texto)", "Cambia el texto.")
add(s, "setSprite(id, prop, valor)", "prop: x, y, scale, alpha (0-1), angle (grados), visible (true/false), layer, loop (repetir animación).", "setSprite(\"arbol\", \"alpha\", 0.5)")
add(s, "getSprite(id, prop)", "Lee una propiedad.")
add(s, "playSprite(id)  /  removeSprite(id)", "Reinicia su animación / lo borra.")
add(s, "setBackground(imagen)", "Cambia el fondo del escenario.")
add(s, "shader(nombre, intensidad, segundos)", "Activa un shader a pantalla completa. Sin segundos queda puesto; intensidad 0 lo quita.", "shader(\"vignette\", 0.8)\nshader(\"glitch\", 1, 0.5)")
add(s, "cameraZoom(cantidad, hud, vuelta)", "Golpe de zoom que vuelve solo (0.03). El HUD recibe la mitad salvo que indiques hud. vuelta = rapidez con la que regresa (1).", "cameraZoom(0.08, 0)")
add(s, "setZoom(zoom, segundos, curva, zoomHud)", "Zoom base (0.3 a 3), con transición opcional. Curvas: suave, lineal, entrada, salida, rebote.", "setZoom(1.3, 2, \"suave\")")
add(s, "shake(fuerza, segundos, fuerzaHud, eje, apagar)", "Temblor (8, 0.3). eje: \"ambos\", \"x\" o \"y\". apagar = true lo suaviza hasta cero.", "shake(14, 0.5, 0, \"x\", true)")
add(s, "flash(\"#RRGGBB\", segundos, opacidad, capa, modo)", "Destello. capa: \"todo\" o \"fondo\" (detrás de notas y HUD). modo: \"salida\", \"entrada\" o \"pulso\".", "flash(\"#FF0000\", 1, 0.5, \"fondo\", \"pulso\")")
add(s, "popup(texto, segundos, x, y, tamaño, color, efecto)", "Texto grande. efecto: \"desvanecer\", \"rebote\", \"subir\" o \"ninguno\".", "popup(\"YA\", 1, 640, 200, 1.2, \"#66FFCC\", \"rebote\")")
add(s, "setBopRate(rate, \"Beats\" | \"Steps\", intensidad, hud, desfase)", "Cámara y HUD laten cada rate beats o steps (admite 0.5). intensidad multiplica la cámara (1); hud multiplica el HUD (vacío = mitad de intensidad). 0 en rate = sin latido.", "setBopRate(4, \"Beats\", 2)  -- cámara x2, HUD x1")
add(s, "setSpeed(velocidad, segundos, curva, modo)", "Velocidad de las notas (0.3 a 8). modo \"multiplicar\" usa la velocidad inicial del chart.", "setSpeed(1.5, 4, \"lineal\", \"multiplicar\")")
add(s, "tweenSprite(id, prop, valor, segundos, curva)", "Cambia poco a poco x, y, scale, alpha o angle de un elemento.", "tweenSprite(\"arbol\", \"x\", 900, 2, \"rebote\")")
add(s, "shader(nombre, intensidad, segundos, entrada, salida)", "Efecto a pantalla completa; entrada y salida son fundidos en segundos.")
add(s, "setBackground(imagen, fundido)", "El segundo valor funde el fondo anterior con el nuevo.")
add(s, "setMod(nombre, valor, segundos, curva, aQuien)", "Modchart. Modificadores: x, y, angle, alpha, scale, speed, drunk, tipsy, wave, tornado, beat, reverse, flip, invert, center, spin, mini, stealth, hidden, sudden. aQuien: \"todos\", \"jugador\", \"rival\" o 0-7. Valor vacío = neutro.", "function onBeat(b)\n  if b == 16 then setMod(\"drunk\", 0.8, 1, \"suave\", \"jugador\") end\n  if b == 32 then resetMods(1) end\nend")
add(s, "setStrum(flecha, prop, valor, segundos, curva)  /  swapStrums(a, b, segundos, curva)", "Mueve una sola flecha o intercambia dos (0-3 rival, 4-7 jugador).", "swapStrums(4, 7, 0.5)\nsetStrum(5, \"angle\", 360, 1)")
add(s, "getMod(nombre, flecha)  /  resetMods(segundos, curva, aQuien)", "Lee un modificador o devuelve todo a su sitio.")
add(s, "noteType(nombre, noPulsar, cantidad, color)", "Crea un tipo de nota. noPulsar = true: es una trampa y cantidad es el daño; false: cantidad es vida extra. En el chart usa \"type\": nombre. Tipos incluidos: oro, fantasma, mina, spray.", "function onCreate()\n  noteType(\"hielo\", true, 0.1, \"#88DDFF\")\nend\nfunction onTrapHit(lane, tipo)\n  if tipo == \"hielo\" then setSpeed(1.2, 0.5) end\nend")
add(s, "getHealth()  /  setHealth(v)", "Vida de 0 a 1.")
add(s, "addScore(n)  /  getScore()", "Puntuación.")
add(s, "getCombo()  /  getMisses()", "Combo actual y fallos.")
add(s, "getTime()  /  getBeat()", "Milisegundos y beat actual (con decimales).")
add(s, "playSound(nombre)", "Suena sounds/nombre.ogg del mod o uno del juego (scroll, confirm, cancel, miss).")
add(s, "debugPrint(...)", "Muestra un mensaje en pantalla (y en el registro de las vistas previas).", "debugPrint(\"beat\", getBeat())")

s = section("Eventos")
local function ev(n, p, d) add(s, n .. "  {" .. p .. "}", d) end
ev("Bop Rate", "type, rate, intensity, hud, offset", "Latido de cámara y HUD. intensity multiplica la cámara (vacío = 1) y el HUD recibe la mitad, salvo que pongas hud. offset desplaza el latido.")
ev("Camera Zoom", "amount, hud, decay", "Golpe de zoom (HUD a la mitad).")
ev("Set Zoom", "zoom, hud, duration, ease", "Zoom base con transición.")
ev("Flash", "color, duration, opacity, layer, mode", "Destello.")
ev("Camera Shake", "intensity, duration, hud, axis, fade", "Temblor.")
ev("Scroll Speed", "speed, mode, duration, ease", "Velocidad de las notas.")
ev("Modchart", "mod, value, target, duration, ease", "Aplica un modificador de modchart.")
ev("Modchart Reset", "target, duration, ease", "Quita los modificadores.")
ev("Change BPM", "bpm", "Cambia el BPM desde ese momento. La rejilla del Chart Editor lo respeta.")
ev("Shader", "shader, intensity, duration, fadeIn, fadeOut", "Efecto a pantalla completa.")
ev("Change Background", "image, duration", "Cambia el fondo, con fundido.")
ev("Popup Text", "text, duration, x, y, size, color, effect", "Texto en pantalla.")
ev("Play Sprite", "id, action, x, y, scale, alpha, duration, ease", "Reproduce, muestra, oculta o mueve un elemento.")
ev("Custom", "value1, value2 + nombre", "onEvent(nombre, value1, value2).")
add(s, "Eventos propios", "Créalos en el Editor de eventos: hasta 4 parámetros de tipo Texto, Número, Sí/No, Lista o Color. Número llega como number, Sí/No como true/false y el resto como texto.", "function onEvent(name, fuerza, activo, color)\n  if name ~= \"Golpe\" then return end\n  shake(fuerza, 0.3)\n  if activo then flash(color, 0.3) end\nend")

s = section("API de menús")
add(s, "Pantallas", "theme/menu.lua, songs.lua, options.lua, dev.lua, pause.lua (también .py). Se editan en Editor de menús → Script.")
add(s, "onCreate()  onUpdate(dt)  onBeat(beat)", "Al abrir la pantalla, cada fotograma y cada beat (BPM de la pantalla).")
add(s, "onSelect(indice, nombre)", "Cambia la opción señalada (desde 1).", "function onSelect(i, nombre)\n  setText(\"titulo\", nombre)\nend")
add(s, "onConfirm(indice, nombre)  /  onLeave(indice)", "En el menú principal: al aceptar una opción y al salir de la pantalla.")
add(s, "addSprite(id, imagen, x, y, frames, fps, capa)", "Igual que en partida. capa \"back\" (detrás de la lista) o \"front\".")
add(s, "addSpritemap(id, imagen, anim, x, y, fps, capa)  addText(id, texto, x, y, tamaño)", "addText aquí centra el texto en x,y.")
add(s, "addRect(id, x, y, ancho, alto, \"#RRGGBB\", opacidad, capa)", "Rectángulo de color centrado en x,y.", "addRect(\"franja\", 640, 690, 1280, 60, \"#000000\", 0.6, \"front\")")
add(s, "setSprite(id, prop, valor)", "Cualquier propiedad: x y scale angle alpha color({r,g,b}) layer visible bobX bobY bobSpeed bump spin w h radius size text image. Vale también para los elementos creados en el editor (usa su id).", "setSprite(\"logo\", \"spin\", 20)")
add(s, "setText  getSprite  removeSprite", "Como en partida.")
add(s, "setList(prop, valor)", "Lista de opciones: x y dx dy scale selScale align(\"left\"/\"center\"/\"right\") scroll color selColor dim indent.", "function onBeat(b)\n  setList(\"selScale\", b % 2 == 0 and 1.2 or 1.1)\nend")
add(s, "setBackground(imagen)  setBackgroundColor(r, g, b)", "Fondo de la pantalla; colores de 0 a 1.")
add(s, "getSelection()  getTime()  shader(...)  playSound(...)  debugPrint(...)", "Utilidades.")

s = section("Shaders")
add(s, "Estructura", "GLSL de LÖVE. Se aplica a toda la imagen ya dibujada. El juego envía time (segundos) e intensity (0 a 1) si los declaras.", "extern number time;\nextern number intensity;\nvec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {\n  vec4 px = Texel(tex, uv);\n  return px * color;\n}")
add(s, "Parámetros de effect", "color: tinte actual · tex: la imagen · uv: coordenadas 0..1 · sc: píxel en pantalla. love_ScreenSize.xy = tamaño en píxeles.")
add(s, "Funciones útiles", "Texel mix step smoothstep clamp length distance normalize dot fract floor mod abs sin cos atan pow sqrt min max. Usa siempre decimales (1.0, no 1).")
add(s, "Onda", "Distorsión horizontal.", "uv.x += sin(uv.y * 18.0 + time * 4.0) * 0.008 * intensity;\nreturn Texel(tex, uv) * color;")
add(s, "Aberración cromática", "Separa los canales.", "float o = 0.006 * intensity;\nvec4 p = Texel(tex, uv);\np.r = Texel(tex, uv + vec2(o, 0.0)).r;\np.b = Texel(tex, uv - vec2(o, 0.0)).b;\nreturn p * color;")
add(s, "Blanco y negro / viñeta", "", "vec4 p = Texel(tex, uv);\nfloat l = dot(p.rgb, vec3(0.299, 0.587, 0.114));\np.rgb = mix(p.rgb, vec3(l), intensity);\np.rgb *= 1.0 - distance(uv, vec2(0.5)) * intensity;\nreturn p * color;")
add(s, "Incluidos", "bloom chromatic crt glitch grayscale invert pixelate vignette wave. Guardar en el mod uno con el mismo nombre lo sustituye.")

s = section("Python")
add(s, "Qué es", "El juego traduce tu .py a Lua: no hace falta instalar Python. Es un subconjunto, no CPython. Usa las mismas funciones y callbacks que Lua.", "contador = 0\ndef onNoteHit(lane, rating, isPlayer):\n    global contador\n    if isPlayer:\n        contador += 1\n        if contador % 50 == 0:\n            popup(f\"{contador} notas\", 1)")
add(s, "Sí", "def lambda class (herencia simple) if/elif/else while for break continue return global pass, comprensiones, f-strings, slicing.")
add(s, "Integradas", "len range str int float bool abs round min max sum sorted list dict enumerate zip print")
add(s, "Listas, diccionarios y texto", "lista: append pop insert index count clear sort reverse remove extend\ndict: get keys values items pop\nstr: upper lower strip startswith endswith replace find join split")
add(s, "Módulos", "import math → pi sin cos tan sqrt floor ceil atan2 exp log pow fabs inf\nimport random → random randint uniform choice")
add(s, "No", "try/except, raise, with, yield, async/await, del, assert, *args, argumentos con nombre, sets, pip u otros módulos. Las tuplas se comportan como listas.")

s = section("Archivos")
add(s, "mod.json", "Datos del mod.", "{\"name\":\"Mi mod\",\"author\":\"Yo\",\"description\":\"...\",\"enabled\":true}")
add(s, "songs/<id>/song.json", "Con inst.ogg, voices.ogg y chart-<Dificultad>.json.", "{\"name\":\"Mi canción\",\"bpm\":120,\"stage\":\"atardecer\",\n \"difficulties\":[\"Facil\",\"Normal\",\"Dificil\"],\"offset\":0,\"color\":[0.6,0.4,0.9]}")
add(s, "chart-<Dificultad>.json", "t y len en milisegundos. lane 0-3 oponente, 4-7 jugador.", "{\"bpm\":120,\"speed\":2.2,\n \"notes\":[{\"t\":1000,\"lane\":4,\"len\":0},{\"t\":1500,\"lane\":5,\"len\":500}],\n \"events\":[{\"t\":2000,\"name\":\"Flash\",\"params\":{\"color\":\"#FF0000\",\"duration\":0.3}}]}")
add(s, "stages/<nombre>.json", "Escenario (Level Editor).", "{\"background\":\"images/atardecer.png\",\n \"objects\":[{\"id\":\"obj1\",\"image\":\"images/cosa.png\",\"x\":640,\"y\":400,\"scale\":1,\n   \"alpha\":1,\"angle\":0,\"frames\":1,\"fps\":0,\"layer\":\"back\"}]}")
add(s, "events.json", "Eventos propios. type: number, text, bool, list, color.", "[{\"name\":\"Golpe\",\"params\":[\n  {\"name\":\"fuerza\",\"type\":\"number\",\"default\":\"8\"},\n  {\"name\":\"modo\",\"type\":\"list\",\"options\":\"suave,fuerte\",\"default\":\"suave\"}]}]")
add(s, "theme.json", "Una entrada por pantalla: bg, list, elements, music, bpm (Editor de menús).", "{\"menu\":{\"bg\":{\"image\":\"images/fondo.png\",\"color\":[1,1,1],\"zoom\":1.05,\"scrollX\":10},\n  \"list\":{\"x\":200,\"y\":300,\"align\":\"left\"},\n  \"elements\":[{\"id\":\"t\",\"type\":\"text\",\"text\":\"HOLA\",\"x\":900,\"y\":200,\"scale\":1,\"bump\":0.05}]}}")
add(s, "hud.json", "Editor de HUD. Variables: {score} {misses} {acc} {rank} {fc} {combo} {maxcombo} {sick} {good} {bad} {shit} {song} {diff} {time}.", "{\"underlay\":0.3,\"score\":{\"x\":0,\"y\":0,\"format\":\"{score} pts · {acc}%\",\"color\":[1,1,0]},\n \"custom\":[{\"type\":\"text\",\"format\":\"Combo {combo}\",\"x\":640,\"y\":200,\"scale\":1.5}]}")
add(s, "noteskin/", "Hoja (png + json/xml/txt) con animaciones <parte>_<left|down|up|right> o con los nombres del FNF original. Partes: note static press confirm hold holdend splash coverstart cover coverend. También valen tiras sueltas <parte>_<dir>.png.", "{\"size\":116,\"anims\":{\"confirm\":{\"fps\":22,\"loop\":2},\n \"cover\":{\"frames\":8,\"fps\":20,\"cols\":0}}}")
add(s, "healthbar/", "healthbar.json + frame.png + fill.png (máscara blanca). slice = extremos que no se estiran.", "{\"width\":620,\"height\":26,\"y\":648,\"pad\":8,\"slice\":24,\"left\":[1,0,0.16],\"right\":[0.4,1,0.2],\n \"frame\":\"frame.png\",\"fill\":\"fill.png\"}")
add(s, "Hojas de sprites", "Los frames se llaman nombre0000, nombre0001... Formatos: spritemap JSON, XML Sparrow, JSON TexturePacker/Aseprite y TXT \"nombre = x y ancho alto\".", "<TextureAtlas imagePath=\"fan.png\">\n <SubTexture name=\"salto0000\" x=\"0\" y=\"0\" width=\"100\" height=\"120\"\n   frameX=\"-4\" frameY=\"-2\" frameWidth=\"110\" frameHeight=\"124\" rotated=\"false\"/>\n</TextureAtlas>")
add(s, "Sustituir arte y sonidos", "hud/<sick|good|bad|shit|miss|combo|num0..9|count1..3|go>.png (o hud/hud.png + .json/.xml) · sounds/<scroll|confirm|cancel|miss|intro|go>.ogg · fonts/Alphabet-Spritemap.png + Alphabet.json (o alphabet.png + alphabet.xml del FNF)")

s = section("Atajos")
add(s, "En todas partes", "F1 esta ayuda · TAB menú DEV · F11 pantalla completa · Esc volver")
add(s, "Texto", "Ctrl+C/X/V/A · Ctrl+Z/Y · Ctrl+F buscar · Ctrl+H reemplazar · F3 siguiente · Ctrl+G ir a línea · Tab / Shift+Tab sangría · Ctrl+/ comentar · Ctrl+D duplicar · Ctrl+Shift+K borrar línea · Alt+flechas mover · Ctrl+Espacio autocompletar · Ctrl+rueda tamaño")
add(s, "Chart Editor", "Cuadrícula: 1 fila = 1 step, 4 = beat, 16 = compás · clic pone/quita nota · arrastrar larga · clic derecho borrar · Ctrl+clic selecciona · Shift+rueda un compás · minimapa para saltar · P vista previa en vivo · 1-8 nota · Espacio reproducir · Q/E snap · rueda mover · Ctrl+rueda zoom · H espejo · J cambiar lado · [ ] largo · W onda · Shift+arrastrar seleccionar · Ctrl+A/C/X/V/Z/Y · Ctrl+S · F5 probar")
add(s, "Editor de menús / HUD", "Arrastrar mover (Shift de 10 en 10 en menús) · flechas ajuste · Ctrl+D duplicar · Supr borrar · Ctrl+Z/Y · Ctrl+S · F5 recargar script")
add(s, "Scripts / eventos / shaders", "Scripts: F5 aplicar, F6 vista grande. Eventos: F5 aplicar y probar, F6 lanzar otra vez. Shaders: F5 compilar, F6 vista grande.")
D.sections = sections

local mono = {}
local function code(n)
  local key = n .. "@" .. tostring(C.px)
  if not mono[key] then mono[key] = g.newFont("assets/fonts/code.ttf", n, "light", C.px) end
  return mono[key]
end

local function entryText(e) return e.sig .. "\n" .. (e.desc or "") .. (e.ex and ("\n" .. e.ex) or "") end
local function visible()
  local out = {}
  if S.query == "" then
    for _, e in ipairs(sections[S.tab]) do out[#out+1] = {e = e} end
  else
    local q = S.query:lower()
    for _, sec in ipairs(sections) do
      for _, e in ipairs(sec) do
        if entryText(e):lower():find(q, 1, true) then out[#out+1] = {e = e, from = sec.title} end
      end
    end
  end
  return out
end
local function plain(list)
  local t = {}
  for _, it in ipairs(list) do
    t[#t+1] = "## " .. it.e.sig .. "\n" .. (it.e.desc or "") .. (it.e.ex and ("\n\n```\n" .. it.e.ex .. "\n```") or "")
  end
  return table.concat(t, "\n\n")
end
function D.markdown()
  local t = {"# API de FNF Simple Project: Legacy"}
  for _, sec in ipairs(sections) do
    local list = {}
    for _, e in ipairs(sec) do list[#list+1] = {e = e} end
    t[#t+1] = "# " .. sec.title .. "\n\n" .. plain(list)
  end
  return table.concat(t, "\n\n") .. "\n"
end

function D.toggle()
  D.open = not D.open
  if D.open then love.keyboard.setTextInput(true) love.keyboard.setKeyRepeat(true) end
end

local TOP, BOTTOM, LEFT, W = 122, 670, 270, 960

function D.draw()
  local U = C.ui
  g.setColor(0, 0, 0, 0.8) g.rectangle("fill", 0, 0, C.W, C.H)
  g.setColor(0.09, 0.09, 0.12, 1) g.rectangle("fill", 30, 24, 1220, 672, 8)
  g.setColor(1, 1, 1, 0.18) g.rectangle("line", 30.5, 24.5, 1219, 671, 8)
  g.setColor(1, 1, 1)
  C.gfx.text("API del juego", 48, 20, 0.5, nil, nil, {font = "editor"})
  g.setColor(0.03, 0.03, 0.06) g.rectangle("fill", LEFT, 74, 480, 32, 4)
  g.setColor(0.35, 0.75, 1) g.rectangle("line", LEFT + 0.5, 74.5, 479, 31, 4)
  U.label(S.query == "" and "Escribe para buscar en toda la API..." or S.query .. "_", LEFT + 10, 80, 16, S.query == "" and {0.55, 0.55, 0.65} or {1, 1, 1})
  if U.button("Copiar lo visible", 770, 74, 150, 32) then
    love.system.setClipboardText(plain(visible())) C.toast("Copiado al portapapeles")
  end
  if U.button("Exportar API.md", 926, 74, 150, 32) then
    if C.writeFile("API.md", D.markdown()) then C.toast("Guardado en " .. love.filesystem.getSaveDirectory() .. "/API.md") end
  end
  if U.button("Cerrar (F1)", 1082, 74, 150, 32, {color = U.colors.danger}) then D.open = false return end
  for i, sec in ipairs(sections) do
    if U.button(sec.title, 48, 74 + (i - 1) * 40, 200, 34, {active = S.query == "" and i == S.tab}) then S.tab, S.scroll, S.query = i, 0, "" end
  end
  U.label("Clic en un bloque: copia su ejemplo.\nRueda o flechas: desplazar.", 48, 640, 13, {0.65, 0.65, 0.75}, 200)

  S.scroll = math.max(0, math.min(S.scroll - (U.wheelY or 0) * 60, S.max or 0))
  local f, fd, fc = code(16), U.font(16), code(14)
  local y = TOP - S.scroll
  C.scissor(LEFT - 6, TOP, W + 12, BOTTOM - TOP)
  local list = visible()
  for _, it in ipairs(list) do
    local e = it.e
    local _, l1 = f:getWrap(e.sig, W - 24)
    local h = #l1 * 21 + 10
    local hd, hx = 0, 0
    if e.desc and e.desc ~= "" then local _, l = fd:getWrap(e.desc, W - 24) hd = #l * fd:getHeight() + 4 h = h + hd end
    if e.ex then local _, l = fc:getWrap(e.ex, W - 48) hx = #l * fc:getHeight() + 14 h = h + hx + 4 end
    if y + h > TOP and y < BOTTOM then
      local hov = U.hover(LEFT, math.max(y, TOP), W, math.max(0, math.min(y + h, BOTTOM) - math.max(y, TOP)))
      g.setColor(hov and 0.17 or 0.13, hov and 0.17 or 0.13, hov and 0.22 or 0.165) g.rectangle("fill", LEFT, y, W, h, 5)
      g.setFont(f) g.setColor(0.5, 0.86, 1) g.printf(e.sig, LEFT + 12, y + 6, W - 24)
      if it.from then U.label(it.from, LEFT, y + 6, 13, {1, 0.8, 0.45}, W - 12, "right") end
      local yy = y + #l1 * 21 + 8
      if hd > 0 then U.label(e.desc, LEFT + 12, yy, 16, {0.86, 0.87, 0.92}, W - 24) yy = yy + hd end
      if e.ex then
        g.setColor(0.04, 0.04, 0.06) g.rectangle("fill", LEFT + 12, yy, W - 24, hx, 4)
        g.setFont(fc) g.setColor(0.72, 0.95, 0.6) g.printf(e.ex, LEFT + 24, yy + 7, W - 48)
      end
      g.setColor(1, 1, 1)
      if hov and U.click and U.click.y >= TOP and U.click.y < BOTTOM then
        U.click = nil
        love.system.setClipboardText(e.ex or e.sig)
        C.toast("Copiado: " .. (e.ex and "ejemplo de " or "") .. e.sig)
      end
    end
    y = y + h + 8
  end
  g.setScissor()
  S.max = math.max(0, y + S.scroll - BOTTOM)
  if #list == 0 then U.label("Sin resultados para «" .. S.query .. "».", LEFT, 200, 20, nil, W, "center") end
  if S.max > 0 then
    local th = math.max(30, (BOTTOM - TOP) ^ 2 / (BOTTOM - TOP + S.max))
    g.setColor(1, 1, 1, 0.3) g.rectangle("fill", LEFT + W + 6, TOP + (BOTTOM - TOP - th) * S.scroll / S.max, 5, th, 2)
    g.setColor(1, 1, 1)
  end
end

function D.textinput(t) S.query, S.scroll = S.query .. t, 0 end
function D.keypressed(k)
  local ctrl = love.keyboard.isDown("lctrl", "rctrl")
  if k == "escape" then if S.query ~= "" then S.query, S.scroll = "", 0 else D.open = false end
  elseif k == "backspace" then
    local n = #S.query
    while n > 0 and (S.query:byte(n) or 0) >= 128 and (S.query:byte(n) or 0) < 192 do n = n - 1 end
    S.query, S.scroll = S.query:sub(1, math.max(0, n - 1)), 0
  elseif k == "v" and ctrl then D.textinput((love.system.getClipboardText() or ""):gsub("\n.*", ""))
  elseif k == "c" and ctrl then love.system.setClipboardText(plain(visible())) C.toast("Copiado al portapapeles")
  elseif k == "up" then S.scroll = S.scroll - 60
  elseif k == "down" then S.scroll = S.scroll + 60
  elseif k == "pageup" then S.scroll = S.scroll - 480
  elseif k == "pagedown" then S.scroll = S.scroll + 480
  elseif k == "home" then S.scroll = 0
  elseif k == "left" or k == "right" then S.tab = (S.tab - 1 + (k == "left" and -1 or 1)) % #sections + 1 S.scroll, S.query = 0, ""
  end
  S.scroll = math.max(0, math.min(S.scroll, S.max or 0))
end
return D
