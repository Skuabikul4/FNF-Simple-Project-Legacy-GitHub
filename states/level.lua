local C = require("src.core")
local L = {}
local g = love.graphics
local S

local function path() return "mods/" .. S.mod .. "/stages/" .. S.name .. ".json" end
local function save() C.writeJSON(path(), S.stage) S.dirty = false C.toast("Escenario '" .. S.name .. "' guardado en el mod") end
local function load(name)
  S.name, S.stage, S.sel, S.dirty = name, C.content.stage(S.mod, name), nil, false
  S.undo, S.redo, S.last = {}, {}, nil
end
function L.enter()
  C.content.refresh()
  S = {mod = C.content.current(), newName = "mi_escenario", play = true, t = 0}
  load(C.content.stages(S.mod)[1] or "atardecer")
end
function L.canLeave() if S and S.dirty then save() end return true end
function L.update(dt) if S.play then S.t = S.t + dt end
  if S.drag then
    if love.mouse.isDown(1) then
      local mx, my = C.mouse()
      local x, y = math.floor((mx - 10) / S.k - S.dx), math.floor((my - 64) / S.k - S.dy)
      if x ~= S.drag.x or y ~= S.drag.y then S.drag.x, S.drag.y, S.dirty = x, y, true end
    else S.drag = nil end
  end
end
local function strip(o)
  local p = C.content.resolve(S.mod, o.image)
  if o.anim then return C.gfx.atlasAnim(p, o.anim, o.fps) end
  return C.gfx.strip(p, o.frames or 1, o.fps or 0, o.cols)
end

local function addObject(image)
  local o = {id = "obj" .. (#S.stage.objects + 1), image = image, x = 640, y = 400, scale = 1, alpha = 1, angle = 0, frames = 1, fps = 0, layer = "back"}
  local anims = C.gfx.atlasAnims(C.content.resolve(S.mod, image))
  if anims[1] then o.anim, o.fps = anims[1], 24 end
  S.stage.objects[#S.stage.objects+1] = o
  S.sel, S.dirty = o, true
end

-- historial automático: guarda un estado cada vez que el escenario cambia
local function track()
  if S.drag then return end
  local now = C.json.encode(S.stage)
  if S.last and now ~= S.last then S.undo[#S.undo+1] = S.last S.redo = {} if #S.undo > 60 then table.remove(S.undo, 1) end end
  S.last = now
end
local function step(from, to)
  local s = table.remove(from)
  if not s then return end
  to[#to+1] = C.json.encode(S.stage)
  S.stage, S.sel, S.drag, S.dirty, S.last = C.json.decode(s), nil, nil, true, s
  S.stage.objects = S.stage.objects or {}
end

function L.draw()
  track()
  local U = C.ui
  C.ui.editorBg()
  U.header("Level Editor")
  S.k = 0.66
  local vx, vy, vw, vh = 10, 64, C.W * S.k, C.H * S.k
  C.scissor(vx, vy, vw, vh)
  g.push() g.translate(vx, vy) g.scale(S.k)
  local bg = C.gfx.image(C.content.resolve(S.mod, S.stage.background))
  if bg then C.gfx.cover(bg) end
  for _, o in ipairs(S.stage.objects) do
    local s = strip(o)
    if s then
      g.setColor(1, 1, 1, o.alpha or 1)
      C.gfx.drawStrip(s, C.gfx.frameAt(s, S.t, true), o.x, o.y, o.scale, math.rad(o.angle or 0))
      if o == S.sel then g.setColor(1, 0.9, 0.2) g.rectangle("line", o.x - s.w * o.scale / 2, o.y - s.h * o.scale / 2, s.w * o.scale, s.h * o.scale) end
      g.setColor(1, 1, 1)
    end
  end
  g.pop()
  g.setScissor()
  local click = U.click
  if click and click.b == 1 and click.x < vx + vw and click.x >= vx and click.y >= vy and click.y < vy + vh then
    local px, py = (click.x - vx) / S.k, (click.y - vy) / S.k
    S.sel = nil
    for i = #S.stage.objects, 1, -1 do
      local o = S.stage.objects[i]
      local s = strip(o)
      if s and math.abs(px - o.x) <= s.w * o.scale / 2 and math.abs(py - o.y) <= s.h * o.scale / 2 then
        S.sel, S.drag, S.dx, S.dy = o, o, px - o.x, py - o.y
        break
      end
    end
    U.click = nil
  end

  local x = 870
  local stages = C.content.stages(S.mod)
  local n, ch = U.cycle(S.name, stages, x, 80, 400, "Escenario")
  if ch then if S.dirty then save() end load(n) end
  S.newName = U.input("stname", S.newName, x, 138, 270, "Nuevo (copia del actual)")
  if U.button("Crear", x + 280, 138, 120, 30) then
    local nm = C.safeName(S.newName)
    if nm ~= "" then S.name = nm save() S.stage = C.content.stage(S.mod, nm) end
  end
  local images = C.content.images(S.mod)
  local b, bc = U.cycle(S.stage.background, images, x, 196, 400, "Imagen de fondo")
  if bc then S.stage.background, S.dirty = b, true end

  U.label("Elementos", x, 236, 16, {1, 0.85, 0.4})
  local names, idx = {}, nil
  for i, o in ipairs(S.stage.objects) do names[i] = o.id .. "  " .. o.image if o == S.sel then idx = i end end
  local p = U.list("objs", names, idx, x, 258, 400, 100, 24)
  if p then S.sel = S.stage.objects[p] end
  S.addImg = S.addImg or images[1]
  S.addImg = U.cycle(S.addImg, images, x, 366, 270)
  if U.button("+ Añadir", x + 280, 366, 120, 30) and S.addImg then addObject(S.addImg) end
  local o = S.sel
  if o and (o.frames or 1) > 1 and not C.gfx.atlasAnims(C.content.resolve(S.mod, o.image))[1] then
    if U.button(o.cols == 0 and "Tira: horizontal" or "Tira: vertical", x + 240, 230, 160, 24) then o.cols, S.dirty = o.cols == 0 and 1 or 0, true end
  end
  if o then
    local function num(key, label, step, col, row, min, max)
      local v, c = U.number("o" .. tostring(o) .. key, o[key] or 0, x + col * 136, 424 + row * 54, 128, label, step, min, max)
      if c then o[key], S.dirty = v, true end
    end
    local id, ic = U.input("oid" .. tostring(o), o.id, x, 424, 128, "id (scripts)")
    if ic then o.id, S.dirty = id, true end
    num("x", "x", 10, 1, 0) num("y", "y", 10, 2, 0)
    num("scale", "escala", 0.1, 0, 1, 0.05) num("alpha", "alpha", 0.1, 1, 1, 0, 1) num("angle", "ángulo", 5, 2, 1)
    local anims = C.gfx.atlasAnims(C.content.resolve(S.mod, o.image))
    if anims[1] then
      local a, ac = U.cycle(o.anim or anims[1], anims, x, 532, 128, "animación")
      if ac then o.anim, S.dirty = a, true end
    else num("frames", "frames", 1, 0, 2, 1) end
    num("fps", "fps", 1, 1, 2, 0)
    local l, lc = U.cycle(o.layer or "back", {"back", "front"}, x + 272, 532, 128, "capa")
    if lc then o.layer, S.dirty = l, true end
    local function move(d)
      for i, v in ipairs(S.stage.objects) do
        if v == o then
          if d == 0 then table.remove(S.stage.objects, i) S.sel = nil
          elseif S.stage.objects[i + d] then S.stage.objects[i], S.stage.objects[i+d] = S.stage.objects[i+d], o end
          S.dirty = true break
        end
      end
    end
    if U.button("Subir", x, 576, 128, 30) then move(1) end
    if U.button("Bajar", x + 136, 576, 128, 30) then move(-1) end
    if U.button("Quitar (Supr)", x + 272, 576, 128, 30) then move(0) end
  end
  if U.button("Guardar (Ctrl+S)", x, 624, 196, 36) then save() end
  S.play = U.toggle("Animar", S.play, x + 204, 624, 196, 36)
  local songs, ids = C.content.songsOf(S.mod), {}
  for i, s in ipairs(songs) do ids[i] = s.id end
  if #ids > 0 then
    S.song = S.song or ids[1]
    S.song = U.cycle(S.song, ids, x, 680, 250)
    if U.button("Asignar", x + 260, 680, 140, 30) then
      for _, s in ipairs(songs) do
        if s.id == S.song then
          local meta = C.readJSON(s.dir .. "/song.json", {}) meta.stage = S.name
          C.writeJSON(s.dir .. "/song.json", meta) save()
        end
      end
    end
  end
  U.label("Aquí solo se colocan el fondo y elementos (imágenes o tiras de frames).\nPara que un elemento reaccione al jugador, escribe un script:\nplaySprite(\"obj1\"), setSprite(\"obj1\", \"scale\", 1.2)...\nArrastra un .png a la ventana para importarlo.", 16, 560, 17, {0.8, 0.8, 0.9}, 830)
end
function L.keypressed(k)
  local ctrl = love.keyboard.isDown("lctrl", "rctrl")
  local d = ({left = {-1, 0}, right = {1, 0}, up = {0, -1}, down = {0, 1}})[k]
  if k == "s" and ctrl then save()
  elseif k == "z" and ctrl then track() step(S.undo, S.redo)
  elseif k == "y" and ctrl then step(S.redo, S.undo)
  elseif k == "d" and ctrl and S.sel then
    local o = C.json.decode(C.json.encode(S.sel))
    o.id, o.x, o.y = "obj" .. (#S.stage.objects + 1), o.x + 30, o.y + 30
    S.stage.objects[#S.stage.objects+1] = o S.sel, S.dirty = o, true
  elseif d and S.sel then
    local m = love.keyboard.isDown("lshift", "rshift") and 10 or 1
    S.sel.x, S.sel.y, S.dirty = S.sel.x + d[1] * m, S.sel.y + d[2] * m, true
  elseif k == "delete" and S.sel then
    for i, v in ipairs(S.stage.objects) do if v == S.sel then table.remove(S.stage.objects, i) S.sel, S.dirty = nil, true break end end
  elseif k == "escape" then L.canLeave() C.switch("dev") end
end
function L.filedropped(name, data)
  if not name:lower():match("%.png$") and not name:lower():match("%.jpg$") then C.toast("Solo .png o .jpg") return end
  C.writeFile("mods/" .. S.mod .. "/images/" .. name, data)
  C.gfx.clear()
  C.toast("Imagen importada: images/" .. name)
end
return L
