local C = require("src.core")
local Hud = require("src.hud")
local Preview = require("src.preview")
local E = {}
local g = love.graphics
local S

local K, VX, VY = 0.66, 10, 66
local X, W = 870, 396

local function save() C.writeJSON("mods/" .. S.mod .. "/hud.json", S.cfg) S.dirty = false C.toast("HUD guardado en el mod") end
function E.enter()
  S = {mod = C.content.current(), sel = "rating", dirty = false, undo = {}, redo = {}}
  S.cfg = Hud.load(S.mod)
  S.view = Preview.new({mod = S.mod, hud = function() return S.cfg end})
end
function E.canLeave() if S and S.dirty then save() end return true end
local function barInfo()
  local hb = C.gfx.hb.cfg
  return C.settings.downscroll and 36 or (hb.y or 638), hb.height or 72
end
local function elem() if type(S.sel) == "number" then return S.cfg.custom[S.sel] end return S.cfg[S.sel] end
local function rectOf(k)
  if type(k) == "number" then local r = S.view.session and S.view.session.hudRects r = r and r[k] if r then return unpack(r) end return nil end
  local barY, barH = barInfo()
  return Hud.rect(S.cfg, k, barY, barH)
end
local function changed() S.dirty = true end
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
  S.cfg, S.last, S.dirty = C.json.decode(s), s, true
  S.cfg.custom = S.cfg.custom or {}
  if type(S.sel) == "number" and not S.cfg.custom[S.sel] then S.sel = "rating" end
end
local function add(kind, image)
  local e = {type = kind, x = 640, y = 360, scale = 1, alpha = 1, color = {1, 1, 1}, show = true}
  if kind == "text" then e.format = "Combo: {combo}" else e.image = image or C.content.images(S.mod)[1] e.scale = 0.2 end
  S.cfg.custom[#S.cfg.custom+1] = e
  S.sel = #S.cfg.custom
  changed()
end

function E.update(dt)
  S.view.update(dt)
  if S.drag then
    if love.mouse.isDown(1) then
      local mx, my = C.mouse()
      local e = elem()
      local x, y = math.floor((mx - VX) / K - S.drag.x), math.floor((my - VY) / K - S.drag.y)
      if x ~= e.x or y ~= e.y then e.x, e.y = x, y changed() end
    else S.drag = nil end
  end
end

local function num(e, key, label, col, y, step, default, min, max)
  local v, c = C.ui.number("h" .. tostring(e) .. key, e[key] == nil and default or e[key], X + col * 134, y, 128, label, step, min, max)
  if c then e[key] = v changed() end
end
local function rgb(e, key, label, y)
  local col = e[key] or {1, 1, 1}
  for i, ch in ipairs({"R", "G", "B"}) do
    local v, c = C.ui.number("hc" .. tostring(e) .. key .. i, col[i], X + (i - 1) * 134, y, 128, label .. " " .. ch, 0.05, 0, 1)
    if c then local n = {col[1], col[2], col[3]} n[i] = v e[key] = n changed() end
  end
  g.setColor(col) g.rectangle("fill", X + W - 30, y - 18, 30, 14) g.setColor(1, 1, 1)
end

function E.draw()
  local U = C.ui
  track()
  U.editorBg()
  U.header("Editor de HUD")
  local vw, vh = C.W * K, C.H * K
  S.view.draw(VX, VY, vw)
  local rx, ry, rw, rh = rectOf(S.sel)
  if rx then
    C.scissor(VX, VY, vw, vh)
    g.setColor(1, 0.9, 0.2) g.setLineWidth(2) g.rectangle("line", VX + rx * K, VY + ry * K, rw * K, rh * K) g.setLineWidth(1) g.setColor(1, 1, 1)
    g.setScissor()
  end
  local c = U.click
  if c and c.b == 1 and c.x >= VX and c.x < VX + vw and c.y >= VY and c.y < VY + vh then
    local px, py = (c.x - VX) / K, (c.y - VY) / K
    local keys = {}
    for i = #S.cfg.custom, 1, -1 do keys[#keys+1] = i end
    for _, k in ipairs(Hud.order) do keys[#keys+1] = k end
    for _, k in ipairs(keys) do
      local x, y, w, h = rectOf(k)
      if x and px >= x and px < x + w and py >= y and py < y + h then
        S.sel = k
        S.drag = {x = px - elem().x, y = py - elem().y}
        break
      end
    end
    U.click = nil
  end

  local by = VY + vh + 10
  local mode = U.cycle(Preview.titles[S.view.mode], {Preview.titles.notes, Preview.titles.nonotes}, VX, by, 300)
  S.view.setMode(mode == Preview.titles.notes and "notes" or "nonotes")
  if U.button(S.view.paused and "Seguir" or "Pausa", VX + 306, by, 100, 30) then S.view.paused = not S.view.paused end
  if U.button("Acierto", VX + 412, by, 100, 30) then S.view.hit() end
  if U.button("Fallo", VX + 518, by, 100, 30) then S.view.miss() end
  if U.button("Otro escenario", VX + 624, by, 220, 30) then S.view.nextStage() end
  U.label("Arrastra los elementos en la vista previa o usa las flechas (Shift: 10 px). Ctrl+Z / Ctrl+Y. La posición de la barra de vida se cambia en su editor.\nVariables para los textos: {" .. table.concat(Hud.vars, "} {") .. "}", VX, by + 40, 14, {0.75, 0.75, 0.82}, vw)

  local names, keys = {}, {}
  for _, k in ipairs(Hud.order) do keys[#keys+1] = k names[#names+1] = Hud.titles[k] end
  for i, e in ipairs(S.cfg.custom) do keys[#keys+1] = i names[#names+1] = (e.type == "image" and "Imagen propia " or "Texto propio ") .. i end
  local sel
  for i, k in ipairs(keys) do if k == S.sel then sel = i end end
  local p = U.list("hudl", names, sel, X, 64, W, 142, 22)
  if p then S.sel = keys[p] end
  if U.button("+ Texto", X, 212, 96, 28, {color = U.colors.ok}) then add("text") end
  if U.button("+ Imagen", X + 100, 212, 96, 28, {color = U.colors.ok}) then add("image") end
  if U.button("Borrar", X + 200, 212, 96, 28, {color = U.colors.danger}) then
    if type(S.sel) == "number" then table.remove(S.cfg.custom, S.sel) S.sel = "rating" changed() else C.toast("Los elementos del juego se pueden ocultar, no borrar") end
  end
  if U.button("Restaurar", X + 300, 212, 96, 28) then
    if type(S.sel) == "string" then S.cfg[S.sel] = Hud.element(S.sel) changed() end
  end

  local e = elem()
  num(e, "x", "x", 0, 262, 4, 0) num(e, "y", "y", 1, 262, 4, 0)
  local sh, chg = U.toggle("Visible", e.show ~= false, X + 268, 262, 128, 30)
  if chg then e.show = sh changed() end
  num(e, "scale", "escala", 0, 312, 0.05, 1, 0.05, 6) num(e, "alpha", "opacidad", 1, 312, 0.1, 1, 0, 1)
  local y = 364
  if S.sel == "rating" then
    U.label("Usa las imágenes hud/ del mod (sick, good, bad, shit, miss, combo, num0-9). Arrástralas a la ventana.", X, y, 15, {0.75, 0.75, 0.82}, W)
    y = y + 60
  elseif type(S.sel) == "number" and e.type == "image" then
    local v, ch = U.cycle(e.image or "(ninguna)", C.content.images(S.mod), X, y, W, "imagen")
    if ch then e.image = v changed() end
    rgb(e, "color", "color", y + 52)
    y = y + 104
  else
    local v, ch = U.input("hfmt" .. tostring(e), (e.format or ""):gsub("\n", "\\n"), X, y, W, "texto (\\n = salto de línea, {variables})")
    if ch then e.format = v:gsub("\\n", "\n") changed() end
    rgb(e, "color", "color del texto", y + 52)
    y = y + 104
    if S.sel == "time" then
      num(e, "w", "ancho barra", 0, y, 10, 400, 60, 1270) num(e, "h", "alto barra", 1, y, 2, 20, 10, 80)
      rgb(e, "fill", "relleno", y + 52)
      rgb(e, "back", "fondo barra", y + 104)
      y = y + 156
    end
  end
  local v, ch = U.number("underlay", S.cfg.underlay, X, math.max(y + 8, 590), W, "Oscurecer carril del jugador", 0.1, 0, 1)
  if ch then S.cfg.underlay = v changed() end
  if U.button("Restaurar todo", X, 674, 196, 34, {color = U.colors.danger}) then S.cfg, S.sel = Hud.defaults(), "rating" changed() end
  if U.button("Guardar (Ctrl+S)", X + 200, 674, 196, 34, {color = U.colors.ok}) then save() end
end
function E.filedropped(name, data)
  local n = name:lower()
  if not (n:match("%.png$") or n:match("%.jpg$")) then C.toast("Solo .png o .jpg") return end
  local stem = n:gsub("%.%w+$", "")
  if stem == "sick" or stem == "good" or stem == "bad" or stem == "shit" or stem == "miss" or stem == "combo" or stem:match("^num%d$") or stem:match("^count%d$") or stem == "go" then
    C.writeFile("mods/" .. S.mod .. "/hud/" .. stem .. ".png", data)
    C.gfx.clear()
    S.view.restart()
  else
    C.writeFile("mods/" .. S.mod .. "/images/" .. name, data)
    C.gfx.clear()
    add("image", "images/" .. name)
  end
end
function E.keypressed(k)
  local ctrl = love.keyboard.isDown("lctrl", "rctrl")
  local step = love.keyboard.isDown("lshift", "rshift") and 10 or 1
  local d = ({left = {-1, 0}, right = {1, 0}, up = {0, -1}, down = {0, 1}})[k]
  if d then local e = elem() e.x, e.y = e.x + d[1] * step, e.y + d[2] * step changed()
  elseif k == "z" and ctrl then track() history(S.undo, S.redo)
  elseif k == "y" and ctrl then history(S.redo, S.undo)
  elseif k == "s" and ctrl then save()
  elseif k == "delete" and type(S.sel) == "number" then table.remove(S.cfg.custom, S.sel) S.sel = "rating" changed()
  elseif k == "escape" then E.canLeave() C.switch("dev") end
end
return E
