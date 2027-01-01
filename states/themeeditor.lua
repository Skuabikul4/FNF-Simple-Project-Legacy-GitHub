local C = require("src.core")
local Theme = require("src.theme")
local TE = require("src.textedit")
local E = {}
local g = love.graphics
local S

local K, VX, VY = 0.66, 10, 98
local tabs = {{"elements", "Elementos"}, {"list", "Lista"}, {"bg", "Fondo/audio"}, {"script", "Script"}}
local typeNames = {image = "Imagen", text = "Letras grandes", label = "Texto pequeño", rect = "Rectángulo", widget = "Pieza del juego"}
local widgetNames = {score = "Marcador y botones", help = "Barra de ayuda", panel = "Panel de desarrollo"}
local widgetRects = {score = {780, 0, 500, 260}, help = {0, 660, 1280, 60}, panel = {860, 96, 390, 430}}
local samples = {menu = {}, songs = {"Cancion uno", "Cancion dos", "Cancion tres", "Cancion cuatro"},
  options = {"Downscroll", "Middlescroll", "Ghost tapping", "Botplay"}, dev = {"Mods", "Chart Editor", "Level Editor", "Editor de notas"},
  pause = {"Continuar", "Reiniciar", "Botplay: NO", "Salir"}}

local scriptTemplate = [[-- Script de esta pantalla. Pulsa F1 para ver toda la API.
function onCreate()
  addText("aviso", "HOLA", 1050, 420, 0.7)
end

function onUpdate(dt)
  setSprite("aviso", "angle", math.sin(getTime() / 300) * 6)
end

function onSelect(index, name)
  setSprite("aviso", "color", {1, 1, 0.3})
end
]]

local function scriptFile() return Theme.scriptPath(S.mod, S.screen) or ("mods/" .. S.mod .. "/theme/" .. S.screen .. ".lua") end

local function rebuild()
  local old = S.view and S.view.t
  love.audio.stop()
  C.fx = {}
  local script = S.code and {path = scriptFile(), text = S.code.text()} or nil
  S.view = Theme.new(S.screen, {cfg = Theme.copy(S.cfg), silent = true, script = script})
  S.view.t = old or 0
end

local function saveScript()
  if S.code and S.code.dirty then
    love.filesystem.createDirectory("mods/" .. S.mod .. "/theme")
    C.writeFile(scriptFile(), S.code.text())
    S.code.dirty = false
  end
end
local function save()
  saveScript()
  if S.dirty then
    S.all[S.screen] = S.cfg
    C.writeJSON("mods/" .. S.mod .. "/theme.json", S.all)
    S.dirty = false
  end
  C.toast("Tema guardado (se ve con este mod activo)")
end

local function loadScreen(name)
  S.screen = name
  S.cfg = Theme.config(name, S.all)
  if S.cfg.bg.none then S.cfg.bg.image = S.cfg.bg.image end
  S.sel, S.drag, S.undo, S.redo, S.last, S.view = nil, nil, {}, {}, nil, nil
  local p = Theme.scriptPath(S.mod, name)
  S.code = p and TE.new(love.filesystem.read(p), {lang = p:match("%.py$") and "py" or "lua"}) or nil
  rebuild()
end

function E.enter()
  S = {mod = C.content.current(), tab = "elements", item = 1, listPos = 1, newType = "image", focusCode = false}
  S.all = Theme.modCfg(S.mod)
  loadScreen("menu")
end
function E.canLeave() if S then if S.dirty or (S.code and S.code.dirty) then save() end end return true end
function E.typing() return S and S.tab == "script" and S.focusCode and S.code ~= nil and not C.ui.focus end

local function changed() S.dirty = true rebuild() end

local function track()
  if S.drag then return end
  local now = C.json.encode(S.cfg)
  if S.last and now ~= S.last then S.undo[#S.undo+1] = S.last S.redo = {} if #S.undo > 80 then table.remove(S.undo, 1) end end
  S.last = now
end
local function history(from, to)
  local s = table.remove(from)
  if not s then return end
  to[#to+1] = C.json.encode(S.cfg)
  S.cfg, S.last, S.sel = C.json.decode(s), s, nil
  S.cfg.elements = S.cfg.elements or {}
  changed()
end

local function selIndex() for i, e in ipairs(S.cfg.elements) do if e == S.sel then return i end end end
local function newId(prefix)
  local n = 1
  local function used(id) for _, e in ipairs(S.cfg.elements) do if e.id == id then return true end end end
  while used(prefix .. n) do n = n + 1 end
  return prefix .. n
end
local function addElement(kind, image)
  local e = {type = kind, id = newId(kind), x = 640, y = 360, scale = 1, alpha = 1, angle = 0, layer = "front", color = {1, 1, 1}}
  if kind == "image" then e.image = image or C.content.images(S.mod)[1] or "assets/ui/logo.png" e.layer = "back" if e.image:match("logo") then e.scale = 0.4 end
  elseif kind == "text" then e.text = "Texto nuevo" e.scale = 0.7
  elseif kind == "label" then e.text = "Texto pequeño" e.size = 22 e.x, e.y = 560, 360
  elseif kind == "rect" then e.w, e.h, e.color, e.alpha, e.layer = 320, 160, {0, 0, 0}, 0.6, "back" end
  S.cfg.elements[#S.cfg.elements+1] = e
  S.sel = e
  changed()
end
local function duplicate()
  if not S.sel or S.sel.type == "widget" then return end
  local e = Theme.copy(S.sel)
  e.id, e.x, e.y = newId(e.type), (e.x or 0) + 30, (e.y or 0) + 30
  S.cfg.elements[#S.cfg.elements+1] = e
  S.sel = e
  changed()
end
local function remove()
  local i = selIndex()
  if i then table.remove(S.cfg.elements, i) S.sel = nil changed() end
end
local function reorder(d)
  local i = selIndex()
  local el = S.cfg.elements
  if i and el[i + d] then el[i], el[i + d] = el[i + d], el[i] changed() end
end

function E.update(dt)
  if not S.view then return end
  S.listPos = S.listPos + (S.item - S.listPos) * math.min(1, dt * 12)
  local fx = C.fx
  C.muted = true
  S.view:update(dt, S.item, (S.cfg.list.labels or samples[S.screen])[S.item])
  C.muted = false
  for name, f in pairs(fx) do if f.t then f.t = f.t - dt if f.t <= 0 then fx[name] = nil end end end
  if S.drag then
    if love.mouse.isDown(1) then
      local mx, my = C.mouse()
      local x, y = math.floor((mx - VX) / K - S.drag.dx), math.floor((my - VY) / K - S.drag.dy)
      if S.drag.snap then x, y = math.floor(x / 10 + 0.5) * 10, math.floor(y / 10 + 0.5) * 10 end
      local t = S.drag.target
      if x ~= t.x or y ~= t.y then t.x, t.y = x, y changed() end
    else S.drag = nil end
  end
end

local function labels() return S.screen == "menu" and S.cfg.list.labels or samples[S.screen] end

local function drawPreview()
  local U = C.ui
  local w, h = C.W * K, C.H * K
  C.scissor(VX, VY, w, h)
  g.setColor(0.2, 0.2, 0.22) g.rectangle("fill", VX, VY, w, h) g.setColor(1, 1, 1)
  g.push() g.translate(VX, VY) g.scale(K)
  local v = S.view
  v:background(nil, S.item)
  local widgets = {}
  for name, r in pairs(widgetRects) do
    widgets[name] = function()
      g.setColor(0, 0, 0, 0.62) g.rectangle("fill", r[1], r[2], r[3], r[4], 6)
      g.setColor(1, 1, 1) C.gfx.hud(widgetNames[name], r[1], r[2] + 12, 24, nil, "center", r[3])
    end
  end
  v:draw("back", widgets)
  local rects = {}
  for i, label in ipairs(labels()) do
    local x, y, rw, rh = v:item(i, S.listPos, label, i == S.item and 1 or 0, {on = i == S.item})
    rects[i] = {x, y, rw, rh}
  end
  if S.screen == "options" then C.gfx.text("SÍ", v.cfg.list.valueX, v.cfg.list.y - 62 * v.cfg.list.selScale, v.cfg.list.selScale, {0.4, 0.96, 1}, "right") end
  v:draw("front", widgets)
  if S.sel then
    local r
    if S.sel.type == "widget" then local w_ = widgetRects[S.sel.widget] r = {w_[1] + (S.sel.x or 0), w_[2] + (S.sel.y or 0), w_[3], w_[4]}
    else
      local i = selIndex()
      for e, rr in pairs(v.rects) do if e.id == S.sel.id then r = rr end end
    end
    if r then g.setColor(1, 0.9, 0.2) g.setLineWidth(3) g.rectangle("line", r[1], r[2], r[3], r[4]) g.setLineWidth(1) g.setColor(1, 1, 1) end
  end
  g.pop()
  g.setScissor()
  -- ratón: elementos primero (de arriba hacia abajo), después la lista
  local c = U.click
  if c and c.b == 1 and c.x >= VX and c.x < VX + w and c.y >= VY and c.y < VY + h then
    local px, py = (c.x - VX) / K, (c.y - VY) / K
    local function inside(r) return r and px >= r[1] and px < r[1] + r[3] and py >= r[2] and py < r[2] + r[4] end
    local found
    for _, layer in ipairs({"front", "back"}) do
      for i = #S.cfg.elements, 1, -1 do
        local e = S.cfg.elements[i]
        if not found and (e.layer or "back") == layer and e.visible ~= false then
          local r
          if e.type == "widget" then local wr = widgetRects[e.widget] r = {wr[1] + (e.x or 0), wr[2] + (e.y or 0), wr[3], wr[4]}
          else for ve, rr in pairs(v.rects) do if ve.id == e.id then r = rr end end end
          if inside(r) then found = e end
        end
      end
      if layer == "front" and not found then
        for i, r in ipairs(rects) do
          if inside(r) and not found then
            S.tab, found = "list", true
            S.item = i
            S.drag = {target = S.cfg.list, dx = px - S.cfg.list.x, dy = py - S.cfg.list.y, snap = love.keyboard.isDown("lshift", "rshift")}
          end
        end
      end
      if found then break end
    end
    if type(found) == "table" then
      S.sel, S.tab = found, "elements"
      S.drag = {target = found, dx = px - (found.x or 0), dy = py - (found.y or 0), snap = love.keyboard.isDown("lshift", "rshift")}
    elseif not found then S.sel = nil end
    U.click = nil
  end
end

-- controles compactos del panel derecho
local X, W = 870, 396
local function num(obj, key, label, col, y, step, default, min, max)
  local v, c = C.ui.number("t" .. tostring(obj) .. key, obj[key] == nil and default or obj[key], X + col * 134, y, 128, label, step, min, max)
  if c then obj[key] = v changed() end
end
local function rgb(obj, key, label, y)
  local col = obj[key] or {1, 1, 1}
  for i, ch in ipairs({"R", "G", "B"}) do
    local v, c = C.ui.number("c" .. tostring(obj) .. key .. i, col[i], X + (i - 1) * 134, y, 128, label .. " " .. ch, 0.05, 0, 1)
    if c then local n = {col[1], col[2], col[3]} n[i] = v obj[key] = n changed() end
  end
  g.setColor(col) g.rectangle("fill", X + W - 30, y - 18, 30, 14) g.setColor(1, 1, 1)
end
local function files(dir, ext)
  local out = {"(ninguno)"}
  for _, f in ipairs(C.files("mods/" .. S.mod .. "/" .. dir, ext)) do out[#out+1] = dir .. "/" .. f end
  return out
end
local function images()
  local list = C.content.images(S.mod)
  list[#list+1] = "assets/ui/logo.png"
  list[#list+1] = "assets/ui/menu.png"
  return list
end

local function elementsTab()
  local U = C.ui
  local names = {}
  for i, e in ipairs(S.cfg.elements) do names[i] = (e.visible == false and "(oculto) " or "") .. e.id .. "  —  " .. (e.type == "widget" and widgetNames[e.widget] or typeNames[e.type] or e.type) end
  local p = U.list("tels", names, selIndex(), X, 100, W, 96, 24)
  if p then S.sel = S.cfg.elements[p] end
  local kinds = {typeNames.image, typeNames.text, typeNames.label, typeNames.rect}
  local k = U.cycle(typeNames[S.newType], kinds, X, 202, 280)
  for id, n in pairs(typeNames) do if n == k then S.newType = id end end
  if U.button("+ Añadir", X + 286, 202, 110, 30, {color = U.colors.ok}) then addElement(S.newType) return end
  if U.button("Duplicar", X, 236, 96, 28) then duplicate() return end
  if U.button("Borrar", X + 100, 236, 96, 28, {color = U.colors.danger}) then remove() return end
  if U.button("Al frente", X + 200, 236, 96, 28) then reorder(1) return end
  if U.button("Atrás", X + 300, 236, 96, 28) then reorder(-1) return end
  local e = S.sel
  if not e then U.label("Haz clic en un elemento de la vista previa para moverlo y editarlo. Arrastra un PNG a la ventana para añadirlo.", X, 290, 17, {0.75, 0.75, 0.82}, W) return end
  num(e, "x", "x", 0, 292, 5, 0) num(e, "y", "y", 1, 292, 5, 0)
  local vis, vc = U.toggle("Visible", e.visible ~= false, X + 268, 292, 128, 30)
  if vc then e.visible = vis changed() end
  if e.type == "widget" then
    U.label("Pieza propia de esta pantalla: se puede mover u ocultar.", X, 340, 16, {0.75, 0.75, 0.82}, W)
    return
  end
  local id, ic = U.input("eid" .. tostring(e), e.id, X, 344, 196, "id (para scripts)")
  if ic and id ~= "" then e.id = id changed() end
  local l, lc = U.cycle(e.layer or "back", {"back", "front"}, X + 200, 344, 196, "capa (detrás / delante)")
  if lc then e.layer = l changed() end
  num(e, "scale", "escala", 0, 396, 0.05, 1, 0.05) num(e, "alpha", "opacidad", 1, 396, 0.1, 1, 0, 1) num(e, "angle", "ángulo", 2, 396, 5, 0)
  local y = 448
  if e.type == "image" then
    local v, c = U.cycle(e.image, images(), X, y, W, "imagen")
    if c then e.image, e.anim = v, nil changed() end
    local anims = C.gfx.atlasAnims(C.content.resolve(S.mod, e.image))
    if anims[1] then
      local a, ac = U.cycle(e.anim or "(ninguna)", anims, X, y + 50, 262, "animación (spritemap)")
      if ac then e.anim = a e.fps = e.fps or 24 changed() end
    else num(e, "frames", "frames", 0, y + 50, 1, 1, 1) end
    num(e, "fps", "fps", 2, y + 50, 1, 0, 0, 120)
    y = y + 102
  elseif e.type == "text" or e.type == "label" then
    local v, c = U.input("etx" .. tostring(e), (e.text or ""):gsub("\n", "\\n"), X, y, W, "texto (\\n = salto de línea)")
    if c then e.text = v:gsub("\\n", "\n") changed() end
    if e.type == "label" then num(e, "size", "tamaño de letra", 0, y + 50, 1, 18, 8, 90) y = y + 50 end
    y = y + 52
  elseif e.type == "rect" then
    num(e, "w", "ancho", 0, y, 10, 320, 1) num(e, "h", "alto", 1, y, 10, 160, 1) num(e, "radius", "esquinas", 2, y, 2, 0, 0)
    y = y + 52
  end
  rgb(e, "color", "color", y)
  y = y + 50
  num(e, "bobX", "vaivén X", 0, y, 2, 0) num(e, "bobY", "vaivén Y", 1, y, 2, 0) num(e, "bobSpeed", "velocidad", 2, y, 0.25, 2, 0)
  num(e, "bump", "latido", 0, y + 50, 0.01, 0, 0, 1) num(e, "spin", "giro °/s", 1, y + 50, 5, 0)
end

local function listTab()
  local U = C.ui
  local L = S.cfg.list
  U.label("Lista de opciones. También puedes arrastrarla en la vista previa.", X, 128, 15, {0.75, 0.75, 0.82}, W)
  num(L, "x", "x", 0, 190, 5, 0) num(L, "y", "y", 1, 190, 5, 0)
  local a, ac = U.cycle(L.align, {"left", "center", "right"}, X + 268, 190, 128, "alineación")
  if ac then L.align = a changed() end
  num(L, "dx", "paso X", 0, 242, 2, 0) num(L, "dy", "paso Y", 1, 242, 2, 90)
  local sc, scc = U.toggle("Desliza", L.scroll, X + 268, 242, 128, 30)
  if scc then L.scroll = sc changed() end
  num(L, "scale", "tamaño", 0, 294, 0.05, 0.8, 0.1, 3) num(L, "selScale", "elegido", 1, 294, 0.05, 1, 0.1, 3) num(L, "dim", "opac. resto", 2, 294, 0.05, 0.6, 0, 1)
  rgb(L, "color", "color", 346)
  rgb(L, "selColor", "color elegido", 398)
  num(L, "indent", "sangría elegido", 0, 450, 5, 0)
  if S.screen == "options" then num(L, "valueX", "x de los valores", 1, 450, 10, 1200) end
  if S.screen == "menu" then
    U.label("Nombres de los botones (jugar, infinito, opciones, salir)", X, 494, 15, {0.8, 0.77, 0.95})
    for i = 1, 4 do
      local v, c = U.input("lbl" .. i, L.labels[i], X + (i - 1) % 2 * 200, 516 + math.floor((i - 1) / 2) * 36, 196)
      if c then L.labels[i] = v changed() end
    end
  end
  if U.button("Siguiente elegido", X, 600, 196, 30) then S.item = S.item % #labels() + 1 end
end

local function bgTab()
  local U = C.ui
  local B = S.cfg.bg
  local list = images()
  table.insert(list, 1, "(ninguno)")
  local v, c = U.cycle(B.image or "(ninguno)", list, X, 150, W, "imagen de fondo")
  if c then B.image = v ~= "(ninguno)" and v or nil changed() end
  if S.screen == "songs" then U.label("El color se multiplica por el de cada canción.", X, 186, 14, {0.75, 0.75, 0.82}, W) end
  rgb(B, "color", "color", 226)
  num(B, "zoom", "zoom", 0, 278, 0.02, 1, 0.5, 4) num(B, "scrollX", "mover X px/s", 1, 278, 5, 0) num(B, "scrollY", "mover Y px/s", 2, 278, 5, 0)
  num(B, "parallax", "parallax", 0, 330, 1, 0) num(B, "alpha", "opacidad", 1, 330, 0.05, 1, 0, 1)
  local m, mc = U.cycle(S.cfg.music or "(ninguno)", files("sounds", "ogg"), X, 396, W, "música de la pantalla (mods/<mod>/sounds)")
  if mc then S.cfg.music = m ~= "(ninguno)" and m or nil changed() end
  num(S.cfg, "bpm", "BPM (latidos)", 0, 448, 1, 120, 30, 400)
  U.label("Arrastra aquí:\n• .png / .jpg — se importa y queda como fondo (en la pestaña Elementos se añade como elemento)\n• .ogg — música de esta pantalla\n\nSonidos propios: sounds/scroll.ogg, confirm.ogg y cancel.ogg del mod sustituyen a los del juego.\nLetras propias: fonts/Alphabet-Spritemap.png + Alphabet.json del mod.", X, 500, 15, {0.75, 0.75, 0.82}, W)
end

local function scriptTab()
  local U = C.ui
  if not S.code then
    U.label("Con un script la pantalla puede hacer cualquier cosa: crear y animar elementos, reaccionar al elegir, cambiar colores, usar shaders...", X, 140, 18, nil, W)
    if U.button("Crear script de esta pantalla", X, 260, W, 40, {color = U.colors.ok}) then
      S.code = TE.new(scriptTemplate, {lang = "lua"}) S.code.dirty = true saveScript() rebuild()
    end
    return
  end
  S.code.draw(X - 10, 132, W + 10, 540)
  if U.button("Aplicar (F5)", X, 680, 196, 30, {color = U.colors.ok}) then saveScript() rebuild() end
  if U.button("Borrar script", X + 200, 680, 196, 30, {color = U.colors.danger}) then
    love.filesystem.remove(scriptFile()) S.code = nil rebuild()
  end
end

function E.draw()
  local U = C.ui
  track()
  U.editorBg()
  U.header("Editor de menús")
  local names = {}
  for i, k in ipairs(Theme.screens) do names[i] = Theme.titles[k] end
  local t = U.cycle(Theme.titles[S.screen], names, VX, 62, 340)
  for _, k in ipairs(Theme.screens) do
    if Theme.titles[k] == t and k ~= S.screen then
      if S.dirty or (S.code and S.code.dirty) then save() end
      S.item, S.listPos = 1, 1 loadScreen(k) return
    end
  end
  if U.button("Deshacer", 360, 62, 100, 30) then history(S.undo, S.redo) end
  if U.button("Rehacer", 464, 62, 100, 30) then history(S.redo, S.undo) end
  if U.button("Guardar (Ctrl+S)", 570, 62, 160, 30, {color = U.colors.ok}) then S.dirty = true save() end
  if U.button("Restaurar", 736, 62, 114, 30, {color = U.colors.danger}) then
    if S.confirm == S.screen then
      S.all[S.screen], S.confirm = nil, nil
      C.writeJSON("mods/" .. S.mod .. "/theme.json", S.all)
      S.dirty = false loadScreen(S.screen) return
    else S.confirm = S.screen C.toast("Pulsa Restaurar otra vez para volver al diseño original") end
  end
  if S.tab == "script" then local c = U.click if c and c.b == 1 then S.focusCode = c.x >= X - 10 and c.y >= 132 and c.y < 672 end end
  drawPreview()
  U.label("Clic y arrastra para mover (Shift: de 10 en 10) · Flechas: ajuste fino · Ctrl+D duplicar · Supr borrar · Ctrl+Z deshacer · F1 API", VX, VY + C.H * K + 8, 15, {0.75, 0.75, 0.82}, C.W * K)
  for i, tb in ipairs(tabs) do
    if U.button(tb[2], X + (i - 1) * 100, 62, 96, 30, {active = S.tab == tb[1], size = 14}) then S.tab = tb[1] end
  end
  if S.tab == "elements" then elementsTab() elseif S.tab == "list" then listTab() elseif S.tab == "bg" then bgTab() else scriptTab() end
end

function E.filedropped(name, data)
  local n = name:lower()
  if n:match("%.png$") or n:match("%.jpg$") then
    C.writeFile("mods/" .. S.mod .. "/images/" .. name, data)
    C.gfx.clear() C.gfx.refreshAlphabet()
    if S.tab == "bg" then S.cfg.bg.image, S.cfg.bg.color, S.cfg.bg.none = "images/" .. name, {1, 1, 1}, nil changed()
    else addElement("image", "images/" .. name) S.tab = "elements" end
  elseif n:match("%.ogg$") then
    C.writeFile("mods/" .. S.mod .. "/sounds/" .. name, data)
    S.cfg.music = "sounds/" .. name changed()
  else C.toast("Solo .png, .jpg u .ogg") end
end
function E.textinput(t) if E.typing() then S.code.input(t) end end
function E.keypressed(k)
  local ctrl = love.keyboard.isDown("lctrl", "rctrl") and not love.keyboard.isDown("ralt")
  if k == "f5" then saveScript() rebuild() return end
  if k == "s" and ctrl then S.dirty = true save() return end
  if E.typing() then
    if k == "escape" then if not S.code.escape() then S.focusCode = false end else S.code.key(k) end
    return
  end
  local d = ({left = {-1, 0}, right = {1, 0}, up = {0, -1}, down = {0, 1}})[k]
  if k == "z" and ctrl then track() history(S.undo, S.redo)
  elseif k == "y" and ctrl then history(S.redo, S.undo)
  elseif k == "d" and ctrl then duplicate()
  elseif k == "delete" and S.sel and S.sel.type ~= "widget" then remove()
  elseif d and (S.sel or S.tab == "list") then
    local m = love.keyboard.isDown("lshift", "rshift") and 10 or 1
    local t = (S.tab == "list") and S.cfg.list or S.sel
    t.x, t.y = (t.x or 0) + d[1] * m, (t.y or 0) + d[2] * m changed()
  elseif k == "escape" then E.canLeave() love.audio.stop() C.switch("dev") end
end
return E
