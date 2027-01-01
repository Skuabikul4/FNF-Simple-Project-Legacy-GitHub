local C = require("src.core")
local N = {}
local g = love.graphics
local S

local parts = {"note", "static", "press", "confirm", "hold", "holdend", "splash", "coverstart", "cover", "coverend"}
local titles = {note = "Nota", static = "Receptor quieto", press = "Receptor pulsado", confirm = "Acierto (confirm)", hold = "Nota larga (cuerpo)",
  holdend = "Nota larga (punta)", splash = "Splash", coverstart = "Hold cover: inicio", cover = "Hold cover: bucle", coverend = "Hold cover: al soltar"}
local function dir() return "mods/" .. S.mod .. "/noteskin" end
local function file() return S.part .. "_" .. C.gfx.dirs[S.dir] .. ".png" end
local function reload() C.gfx.clear() S.skin = C.gfx.loadSkin(S.mod) end
local function writeCfg(anim, size)
  local cfg = C.readJSON(dir() .. "/noteskin.json", {anims = {}})
  cfg.anims = cfg.anims or {}
  if anim then cfg.anims[S.part] = anim end
  cfg.size = size or cfg.size or S.skin.size
  C.writeJSON(dir() .. "/noteskin.json", cfg)
  reload()
end
function N.enter()
  S = {mod = C.content.current(), part = "confirm", dir = 1, t = 0, play = true, frame = 1, lanes = {}, fx = {}}
  for i = 1, 4 do S.lanes[i] = {anim = "static", t = 0} end
  reload()
end
function N.update(dt)
  S.t = S.t + dt
  for _, l in ipairs(S.lanes) do
    l.t = l.t + dt
    if not l.down and l.anim ~= "static" and l.t > 0.16 then l.anim = "static" end
  end
  for i = #S.fx, 1, -1 do
    local f = S.fx[i]
    f.t = f.t + dt
    if f.t > f.strip.frames / math.max(1, f.strip.fps) then table.remove(S.fx, i) end
  end
end
local function laneX(i) return 500 + (i - 1) * 130 end
-- prueba en vivo: un toque da splash; mantener más de 0.2 s simula una nota larga
local function laneDown(i)
  local l = S.lanes[i]
  l.anim, l.t, l.down, l.age = "confirm", 0, true, love.timer.getTime()
end
local function laneUp(i)
  local l = S.lanes[i]
  if not l.down then return end
  l.down = false
  local part = love.timer.getTime() - l.age > 0.2 and "coverend" or "splash"
  if S.skin[part][i] then S.fx[#S.fx+1] = {strip = S.skin[part][i], lane = i, t = 0} end
  l.anim = "static"
end
local function keyLane(k) for i = 1, 4 do if C.settings.keys[i] == k or C.settings.keysAlt[i] == k then return i end end end
function N.draw()
  local U = C.ui
  U.editorBg()
  U.header("Editor de notas, splash y hold covers")
  local names = {}
  for i, p in ipairs(parts) do names[i] = titles[p] end
  local t = U.cycle(titles[S.part], names, 20, 90, 360, "Parte")
  for _, p in ipairs(parts) do if titles[p] == t and p ~= S.part then S.part, S.frame = p, 1 end end
  local d = U.cycle(C.gfx.dirs[S.dir], C.gfx.dirs, 20, 150, 360, "Dirección")
  for i, v in ipairs(C.gfx.dirs) do if v == d then S.dir = i end end
  local strip = S.skin[S.part][S.dir]
  local custom = C.exists(dir() .. "/" .. file())
  U.label("Archivo: " .. file() .. (custom and "  (del mod)" or "  (por defecto)"), 20, 188, 15)
  if strip then
    local cur = {frames = strip.frames, fps = strip.fps, loop = strip.loop}
    local f, c1 = U.number("fr" .. S.part, strip.frames, 20, 236, 175, "Frames", 1, 1, 200)
    local fps, c2 = U.number("fp" .. S.part, strip.fps, 205, 236, 175, "FPS", 1, 0, 120)
    if c1 or c2 then
      if c1 and not custom then C.toast("Los frames solo se cambian en imágenes importadas")
      else cur.frames, cur.fps = f, fps writeCfg(cur) return end
    end
    if S.part == "confirm" then
      local lp, c3 = U.number("loop", strip.loop or 2, 20, 296, 360, "El bucle (nota larga) vuelve al frame", 1, 1, strip.frames)
      if c3 then cur.loop = lp writeCfg(cur) return end
    end
    U.panel(400, 70, 200, 420, "Tira")
    local k = math.min(1, 360 / (strip.h * strip.frames), 160 / strip.w)
    for i = 1, strip.frames do C.gfx.drawFrame(strip, i, 500 - strip.w * k / 2, 108 + (i - 1) * strip.h * k, k, k, 0, 0, 0) end
    g.setColor(1, 1, 1, 0.3)
    for i = 0, strip.frames - 1 do g.rectangle("line", 500 - strip.w * k / 2, 108 + i * strip.h * k, strip.w * k, strip.h * k) end
    g.setColor(1, 1, 1)
    U.panel(620, 70, 640, 420, "Animación")
    local fr = math.min(S.frame, strip.frames)
    if S.play and strip.fps > 0 then fr = math.floor(S.t * strip.fps) % strip.frames + 1 S.frame = fr end
    C.gfx.drawStrip(strip, fr, 940, 260, math.min(1.6, 320 / math.max(strip.w, strip.h)))
    if U.button("<", 790, 444, 40, 30) then S.play, S.frame = false, (fr - 2) % strip.frames + 1 end
    if U.button(S.play and "Pausar" or "Animar", 840, 444, 120, 30) then S.play = not S.play end
    if U.button(">", 970, 444, 40, 30) then S.play, S.frame = false, fr % strip.frames + 1 end
    U.label("frame " .. fr .. " / " .. strip.frames, 1030, 450, 15)
  end
  local sz, c = U.number("size", S.skin.size, 20, 356, 360, "Tamaño de las notas en juego", 4, 48, 200)
  if c then writeCfg(nil, sz) return end
  if custom and U.button("Restaurar original", 20, 396, 360, 32) then love.filesystem.remove(dir() .. "/" .. file()) reload() end
  U.label("Arrastra un PNG (tira vertical u horizontal) para la parte elegida, o una hoja PNG + XML/JSON.", 20, 440, 15, {0.75, 0.75, 0.82}, 360)
  if U.button("Exportar skin actual al mod", 20, 650, 360, 34) then
    for _, f in ipairs(C.files("assets/noteskin")) do
      if f ~= "noteskin.json" and not C.exists(dir() .. "/" .. f) then C.writeFile(dir() .. "/" .. f, love.filesystem.read("assets/noteskin/" .. f)) end
    end
    if not C.exists(dir() .. "/noteskin.json") then C.writeFile(dir() .. "/noteskin.json", love.filesystem.read("assets/noteskin/noteskin.json")) end
    reload() C.openFolder(dir())
  end
  U.panel(400, 500, 860, 210, "Prueba en vivo: pulsa tus teclas o haz clic (mantén para nota larga)")
  local k = S.skin.size / 128
  for i = 1, 4 do
    local l = S.lanes[i]
    local st = S.skin[l.anim][i]
    local frame = l.anim == "confirm" and l.down and C.gfx.frameLoop(st, l.t, st.loop or 2) or C.gfx.frameAt(st, l.t, false)
    C.gfx.drawStrip(st, frame, laneX(i), 620, k / st.res)
    if l.down and l.t > 0.2 then
      local intro, loop = S.skin.coverstart[i], S.skin.cover[i]
      local ct = l.t - 0.2
      local len = intro and intro.frames / math.max(1, intro.fps) or 0
      local cv, fr = loop, loop and C.gfx.frameAt(loop, ct - len, true)
      if intro and ct < len then cv, fr = intro, C.gfx.frameAt(intro, ct) end
      if cv then C.gfx.drawStrip(cv, fr, laneX(i), 620, k / cv.res) end
    end
    local nt = S.skin.note[i]
    C.gfx.drawStrip(nt, 1, 1040 + (i - 1) * 60, 620, 0.45 / nt.res)
    if U.clicked(laneX(i) - 60, 560, 120, 120) then laneDown(i) S.mouseLane = i end
  end
  for _, f in ipairs(S.fx) do C.gfx.drawStrip(f.strip, C.gfx.frameAt(f.strip, f.t), laneX(f.lane), 620, k / f.strip.res) end
  if S.mouseLane and not love.mouse.isDown(1) then laneUp(S.mouseLane) S.mouseLane = nil end
end
function N.filedropped(name, data)
  local low = name:lower()
  if low:match("%.xml$") or low:match("%.json$") or low:match("%.txt$") then
    C.writeFile(dir() .. "/" .. name, data) reload()
    C.toast("Descripción copiada. El PNG debe llamarse igual.")
    return
  end
  if not low:match("%.png$") then C.toast("Suelta un .png, .xml, .json o .txt") return end
  local ok, img = pcall(function() return love.image.newImageData(love.filesystem.newFileData(data, name)) end)
  if not ok then C.toast("PNG no válido") return end
  -- si ya está su descripción en la carpeta, es una hoja completa (también las de FNF)
  if C.gfx.atlasMeta(dir() .. "/" .. name) then
    C.writeFile(dir() .. "/" .. name, data) reload() C.toast("Hoja de sprites cargada")
    return
  end
  C.writeFile(dir() .. "/" .. file(), data)
  local w, h = img:getDimensions()
  local frames, cols = 1, 1
  if h > w and h % w == 0 then frames = h / w
  elseif w > h and w % h == 0 then frames, cols = w / h, 0 end
  writeCfg({frames = frames, cols = cols, fps = frames > 1 and 24 or 0, loop = S.part == "confirm" and math.min(2, frames) or nil})
end
function N.keypressed(k, rep)
  if k == "escape" then C.switch("dev") return end
  local i = keyLane(k)
  if i and not rep then laneDown(i) end
end
function N.keyreleased(k) local i = keyLane(k) if i then laneUp(i) end end
return N
