local C = require("src.core")
local Tempo = require("src.tempo")
local Mods = require("src.modchart")
local Types = require("src.notetypes")
local Preview = require("src.preview")
local E = {}
local g = love.graphics
local S

-- cuadrícula: cada casilla es un step (1/16); 4 filas son un beat y 16 un compás
local CELL, EX, GX, TOP, BOT, LINE = 40, 340, 384, 100, 720, 260
local MAPX, MAPW = 744, 18
local snaps = {4, 8, 12, 16, 24, 32, 48, 64}
-- {clave, valor inicial, opciones, etiqueta}. Un valor inicial "" es opcional: vacío = lo normal
local EASES = {"suave", "lineal", "entrada", "salida", "rebote"}
local eventDefs = {
  {"Bop Rate", {{"type", "Beats", {"Beats", "Steps"}, "Tipo de intervalo"}, {"rate", 4, nil, "Cada cuántos"},
    {"intensity", "", nil, "Intensidad (vacío = 1)"}, {"hud", "", nil, "HUD (vacío = mitad)"}, {"offset", "", nil, "Desfase (vacío = 0)"}}},
  {"Camera Zoom", {{"amount", 0.05, nil, "Cantidad"}, {"hud", "", nil, "HUD (vacío = mitad)"}, {"decay", "", nil, "Vel. de vuelta (1)"}}},
  {"Set Zoom", {{"zoom", 1.1, nil, "Zoom cámara"}, {"hud", "", nil, "Zoom HUD (no cambia)"}, {"duration", "", nil, "Segundos (0 = ya)"}, {"ease", "suave", EASES, "Curva"}}},
  {"Flash", {{"color", "#FFFFFF", nil, "Color"}, {"duration", 0.4, nil, "Segundos"}, {"opacity", "", nil, "Opacidad (0.8)"},
    {"layer", "todo", {"todo", "fondo"}, "Capa"}, {"mode", "salida", {"salida", "entrada", "pulso"}, "Desvanecido"}}},
  {"Camera Shake", {{"intensity", 8, nil, "Fuerza cámara"}, {"duration", 0.3, nil, "Segundos"}, {"hud", "", nil, "Fuerza HUD (igual)"},
    {"axis", "ambos", {"ambos", "x", "y"}, "Eje"}, {"fade", "no", {"no", "si"}, "Se apaga poco a poco"}}},
  {"Scroll Speed", {{"speed", 2.5, nil, "Velocidad"}, {"mode", "fija", {"fija", "multiplicar"}, "Modo"}, {"duration", "", nil, "Segundos (auto)"}, {"ease", "suave", EASES, "Curva"}}},
  {"Modchart", {{"mod", "drunk", Mods.order, "Modificador"}, {"value", 1, nil, "Valor"}, {"target", "todos", Mods.targets, "A quién"},
    {"duration", "", nil, "Segundos (0 = ya)"}, {"ease", "suave", EASES, "Curva"}}},
  {"Modchart Reset", {{"target", "todos", Mods.targets, "A quién"}, {"duration", "", nil, "Segundos (0 = ya)"}, {"ease", "suave", EASES, "Curva"}}},
  {"Change BPM", {{"bpm", 140, nil, "BPM"}}},
  {"Shader", {{"shader", "chromatic", nil, "Shader"}, {"intensity", 1, nil, "Intensidad"}, {"duration", 2, nil, "Segundos (0 = fijo)"},
    {"fadeIn", "", nil, "Entrada (seg.)"}, {"fadeOut", "", nil, "Salida (seg.)"}}},
  {"Change Background", {{"image", "images/noche.png", nil, "Imagen"}, {"duration", "", nil, "Fundido (seg.)"}}},
  {"Popup Text", {{"text", "Hola", nil, "Texto"}, {"duration", 1.5, nil, "Segundos"}, {"x", "", nil, "X (640)"}, {"y", "", nil, "Y (380)"},
    {"size", "", nil, "Tamaño (0.85)"}, {"color", "", nil, "Color (#RRGGBB)"}, {"effect", "desvanecer", {"desvanecer", "rebote", "subir", "ninguno"}, "Efecto"}}},
  {"Play Sprite", {{"id", "obj1", nil, "id del elemento"}, {"action", "reproducir", {"reproducir", "mostrar", "ocultar"}, "Acción"},
    {"x", "", nil, "Mover a X"}, {"y", "", nil, "Mover a Y"}, {"scale", "", nil, "Escala"}, {"alpha", "", nil, "Alpha"},
    {"duration", "", nil, "Segundos"}, {"ease", "suave", EASES, "Curva"}}},
  {"Custom", {{"value1", "", nil, "value1"}, {"value2", "", nil, "value2"}}},
}
local builtin = #eventDefs
local function def(name) for _, d in ipairs(eventDefs) do if d[1] == name then return d end end end
-- añade los eventos creados en el Editor de eventos
local function loadCustom(mod)
  for i = #eventDefs, builtin + 1, -1 do eventDefs[i] = nil end
  for _, ev in ipairs(mod and C.readJSON("mods/" .. mod .. "/events.json", {}) or {}) do
    local ps = {}
    for i, p in ipairs(ev.params) do
      local d, opts = tostring(p.default), nil
      if p.type == "number" then d = tonumber(p.default) or 0
      elseif p.type == "bool" then d, opts = tostring(p.default), {"true", "false"}
      elseif p.type == "list" then
        opts = {}
        for o in tostring(p.options or ""):gmatch("[^,]+") do opts[#opts+1] = o:match("^%s*(.-)%s*$") end
        if #opts == 0 then opts = nil end
      end
      ps[i] = {p.name, d, opts}
    end
    eventDefs[#eventDefs+1] = {ev.name, ps}
  end
end

-- todo se mide en beats sobre el mapa de tempo (BPM base + eventos Change BPM)
local function retempo() S.tempo = Tempo.map(S.chart.bpm, S.chart.events) end
local function beatAt(t) return Tempo.beatAt(S.tempo, t) end
local function timeAt(b) return Tempo.timeAt(S.tempo, b) end
local function step() return 4 / S.snap end -- beats que avanza el snap
-- beats de una fila: un step; con snaps más finos (o tresillos) la fila es el propio snap
local function rowBeats() return (S.snap == 4 or S.snap == 8 or S.snap == 16) and 0.25 or 4 / S.snap end
local function rowH() return CELL * S.zoom end
local function ppb() return rowH() / rowBeats() end -- píxeles por beat
local function yOf(t) return LINE + (beatAt(t) - beatAt(S.time)) * ppb() end
local function tOf(y) return timeAt(beatAt(S.time) + (y - LINE) / ppb()) end
-- tiempo de la casilla que contiene "y" (una nota empieza en el borde superior de su casilla)
local function cellT(y)
  local q = math.max(rowBeats(), step())
  return math.max(0, timeAt(math.floor(beatAt(tOf(y)) / q + 1e-6) * q))
end
local function noteRows(n) local y = yOf(n.t) return y, yOf(n.t + n.len) end
local function snapT(t) return math.max(0, timeAt(math.floor(beatAt(t) / step() + 0.5) * step())) end
local function shift(t, beats) return math.max(0, timeAt(beatAt(t) + beats)) end
local function round(t) return math.floor(t * 10 + 0.5) / 10 end

-- cambia el BPM (base o de un evento). Con "Mover notas" cada cosa conserva su beat;
-- sin él se queda en su milisegundo (sigue pegada al audio).
local function retime(change)
  local old = S.tempo
  change()
  retempo()
  if not S.follow then return end
  local new = S.tempo
  -- los propios cambios de tempo también se desplazan: se recolocan en orden
  local events = {}
  for _, e in ipairs(S.chart.events) do events[#events+1] = {e = e, beat = Tempo.beatAt(old, e.t)} end
  table.sort(events, function(a, b) return a.beat < b.beat end)
  local done = {}
  for _, it in ipairs(events) do
    it.e.t = round(Tempo.timeAt(new, it.beat))
    done[#done+1] = it.e
    new = Tempo.map(S.chart.bpm, done)
  end
  for _, n in ipairs(S.chart.notes) do
    local a, b = Tempo.beatAt(old, n.t), Tempo.beatAt(old, n.t + n.len)
    n.t = round(Tempo.timeAt(new, a))
    n.len = n.len > 0 and round(Tempo.timeAt(new, b) - n.t) or 0
  end
  retempo()
end

-------- historial, selección y portapapeles
local clip = {}
local function snapshot() return C.json.encode({n = S.chart.notes, e = S.chart.events, b = S.chart.bpm, s = S.chart.speed}) end
local function push()
  S.undo[#S.undo+1] = snapshot()
  if #S.undo > 100 then table.remove(S.undo, 1) end
  S.redo, S.dirty = {}, true
end
local function history(from, to)
  local s = table.remove(from)
  if not s then return end
  to[#to+1] = snapshot()
  local d = C.json.decode(s)
  S.chart.notes, S.chart.events, S.chart.bpm, S.chart.speed = d.n, d.e, d.b, d.s
  S.sel, S.picked, S.drag, S.dirty = nil, {}, nil, true
  retempo()
end
local function selected()
  local out = {}
  for _, n in ipairs(S.chart.notes) do if S.picked[n] then out[#out+1] = n end end
  table.sort(out, function(a, b) return a.t < b.t end)
  return out
end
local function deleteSelected()
  if not next(S.picked) then return end
  push()
  for i = #S.chart.notes, 1, -1 do if S.picked[S.chart.notes[i]] then table.remove(S.chart.notes, i) end end
  S.picked = {}
end
local function copy()
  local sel = selected()
  if #sel == 0 then C.toast("Selecciona notas con Shift + arrastrar") return end
  clip = {}
  for _, n in ipairs(sel) do clip[#clip+1] = {type = n.type, b = beatAt(n.t) - beatAt(sel[1].t), lane = n.lane, lb = beatAt(n.t + n.len) - beatAt(n.t)} end
  C.toast(#clip .. " notas copiadas")
end
local function paste()
  if #clip == 0 then return end
  push()
  S.picked = {}
  local base = snapT(S.time)
  for _, c in ipairs(clip) do
    local t = shift(base, c.b)
    local n = {t = round(t), lane = c.lane, type = c.type, len = c.lb > 0 and round(shift(t, c.lb) - t) or 0}
    S.chart.notes[#S.chart.notes+1] = n
    S.picked[n] = true
  end
end
-------- forma de onda de las voces, para colocar notas sobre el sonido
local function loadWave(path)
  S.wave = nil
  if not C.exists(path) then return end
  local ok, sd = pcall(love.sound.newSoundData, path)
  if not ok then return end
  local per = math.max(1, math.floor(sd:getSampleRate() * 0.004))
  local ch, total = sd:getChannelCount(), sd:getSampleCount()
  local w = {}
  for i = 0, math.floor(total / per) - 1 do
    local m = 0
    for j = 0, per - 1, 8 do m = math.max(m, math.abs(sd:getSample((i * per + j) * ch))) end
    w[#w+1] = m
  end
  S.wave, S.waveStep = w, per / sd:getSampleRate() * 1000
end

local function save()
  table.sort(S.chart.notes, function(a, b) return a.t < b.t end)
  table.sort(S.chart.events, function(a, b) return a.t < b.t end)
  C.writeJSON(S.song.dir .. "/chart-" .. S.diff .. ".json", S.chart)
  local meta = C.readJSON(S.song.dir .. "/song.json")
  if meta and S.bpmEdited then
    meta.bpm, S.song.bpm = S.chart.bpm, S.chart.bpm
    C.writeJSON(S.song.dir .. "/song.json", meta)
    for _, d in ipairs(S.song.difficulties) do
      if d ~= S.diff then local ch = C.content.chart(S.song, d) ch.bpm = S.chart.bpm C.writeJSON(S.song.dir .. "/chart-" .. d .. ".json", ch) end
    end
    S.bpmEdited = false
  end
  S.dirty = false
  C.toast("Chart guardado")
end
local function pause()
  S.playing = false
  if S.inst then S.inst:pause() end
  if S.voices then S.voices:pause() end
end
local function startSources()
  local at = (S.time - S.offset) / 1000
  if at < 0 then return end -- aún no llega el offset: el audio entra después
  S.started = true
  for _, s in ipairs({S.inst, S.voices}) do
    if s then
      s:setPitch(S.rate) s:setVolume(C.settings.music)
      if at < s:getDuration() then s:play() s:seek(at) end
    end
  end
end
local function play()
  S.playing, S.started = true, false
  startSources()
end
local function seek(t)
  local was = S.playing
  pause()
  S.time = math.max(0, math.min(t, S.length))
  if was then play() end
end

local function open(song, diff)
  S.song, S.diff = song, diff
  S.chart = C.content.chart(song, diff)
  S.sel, S.picked, S.dirty, S.playing, S.bpmEdited = nil, {}, false, false, false
  S.undo, S.redo, S.box, S.drag, S.mapDrag, S.flash = {}, {}, nil, nil, nil, {}
  S.view, S.viewSig = nil, nil
  loadWave(song.dir .. "/" .. (C.exists(song.dir .. "/voices.ogg") and "voices.ogg" or "inst.ogg"))
  love.audio.stop()
  S.inst, S.voices = nil, nil
  for key, f in pairs({inst = "inst.ogg", voices = "voices.ogg"}) do
    if C.exists(song.dir .. "/" .. f) then
      local ok, src = pcall(love.audio.newSource, song.dir .. "/" .. f, "static")
      if ok then S[key] = src end
    end
  end
  S.offset = (song.offset or 0) + C.settings.offset
  -- un chart vacío toma el BPM de la canción
  if #S.chart.notes == 0 and #S.chart.events == 0 and song.bpm then S.chart.bpm = song.bpm end
  retempo()
  local audio = S.inst or S.voices
  S.length = audio and audio:getDuration() * 1000 + S.offset or 120000
  S.time = math.min(S.time or 0, S.length)
end

function E.enter(args)
  C.content.refresh()
  local mod = C.content.current()
  S = {snap = 16, zoom = 1, flash = {}, rate = 1, evType = "Bop Rate", showWave = true, picked = {}, undo = {}, redo = {}, time = args.time or 0, mod = mod}
  S.songs = C.content.songsOf(mod)
  loadCustom(mod)
  S.types, S.typeOrder = Types.load(mod)
  S.noteType = "normal"
  C.gfx.loadSkin(mod)
  C.gfx.shaderMod = mod
  local song = args.song or S.songs[1]
  if song then open(song, args.diff or song.difficulties[1]) end
  S.newName = "Mi cancion"
end
function E.canLeave() if S and S.dirty then save() end return true end

-- huella del chart para saber cuándo hay que rehacer la vista previa
local function signature()
  local h = #S.chart.notes
  for _, n in ipairs(S.chart.notes) do h = (h * 31 + n.t * 7 + n.lane * 13 + n.len * 3 + (n.type and #n.type * 101 + n.type:byte(1) or 0)) % 1000000007 end
  return h .. "|" .. S.chart.bpm .. "|" .. S.chart.speed .. "|" .. C.json.encode(S.chart.events)
end
local function updatePreview(dt)
  if not C.settings.chartPreview then S.view, S.viewSig = nil, nil return end
  if not S.view then
    local song, diff = S.song, S.diff
    S.view = Preview.new({mod = S.mod, args = function()
      return {song = song, diff = diff, chart = {bpm = S.chart.bpm, speed = S.chart.speed, notes = {}, events = {}},
        preview = {mode = "notes", loop = math.huge, songScripts = song.dir}}
    end})
    S.viewSig = nil
  end
  local sig = signature()
  S.view.sync(S.time, dt, sig ~= S.viewSig and S.chart or nil, S.length)
  S.viewSig = sig
end
local function togglePreview()
  C.settings.chartPreview = not C.settings.chartPreview
  C.save()
end

local function addNote(lane, t, len)
  for i, n in ipairs(S.chart.notes) do
    if n.lane == lane and math.abs(n.t - t) < 5 then return n end
  end
  push()
  local n = {t = math.floor(t * 10 + 0.5) / 10, lane = lane, len = len or 0, type = S.noteType ~= "normal" and S.noteType or nil}
  S.chart.notes[#S.chart.notes+1] = n
  S.dirty = true
  return n
end

function E.update(dt)
  if not S.chart then return end
  if S.playing then
    local old = S.time
    local src = (S.inst and S.inst:isPlaying()) and S.inst or (S.voices and S.voices:isPlaying()) and S.voices
    if src then S.time = src:tell() * 1000 + S.offset else S.time = S.time + dt * 1000 * S.rate end
    if not S.started then startSources() end
    local hit = false
    for _, n in ipairs(S.chart.notes) do
      if n.t > old and n.t <= S.time then S.flash[n.lane] = 0.16 hit = true end
    end
    if hit and S.hitsounds ~= false then C.sfx("scroll") end
    if S.metronome and math.floor(beatAt(S.time)) ~= math.floor(beatAt(old)) then C.sfx("intro") end
    if S.time >= S.length then pause() S.time = S.length end
  end
  for lane, v in pairs(S.flash) do S.flash[lane] = v > dt and v - dt or nil end
  updatePreview(dt)
  if S.box and not love.mouse.isDown(1) then
    local mx, my = C.mouse()
    local x1, x2 = math.min(S.box.x, mx), math.max(S.box.x, mx)
    local by = yOf(S.box.t)
    local y1, y2 = math.min(by, my), math.max(by, my)
    if not love.keyboard.isDown("lctrl", "rctrl") then S.picked = {} end
    for _, n in ipairs(S.chart.notes) do
      local x, y = GX + n.lane * CELL + CELL / 2, yOf(n.t) + rowH() / 2
      if x >= x1 - 8 and x <= x2 + 8 and y >= y1 - 8 and y <= y2 + 8 then S.picked[n] = true end
    end
    S.box = nil
  end
  local d = S.drag
  if d then
    local _, my = C.mouse()
    if love.mouse.isDown(1) then
      local t = cellT(my)
      -- mientras el ratón siga en la casilla inicial no cambia el largo
      if cellT(my) ~= d.cell then d.moved = true end
      if d.moved then
        local len = math.max(0, math.floor(t - d.n.t + 0.5))
        if math.abs(len - d.n.len) > 0.5 then
          if d.existed and not d.pushed then push() d.pushed = true end
          d.n.len = len S.dirty = true
        end
      end
    else
      -- un clic sin arrastrar sobre una nota que ya estaba la quita
      if d.existed and not d.moved then
        for i, n in ipairs(S.chart.notes) do
          if n == d.n then push() table.remove(S.chart.notes, i) S.picked[n] = nil break end
        end
      end
      S.drag = nil
    end
  end
  if S.mapDrag then
    if love.mouse.isDown(1) then
      local _, my = C.mouse()
      seek(timeAt(math.floor(beatAt(math.max(0, math.min(1, (my - TOP) / (BOT - TOP))) * S.length) * 4 + 0.5) / 4))
    else S.mapDrag = nil end
  end
end

local function mirror()
  if not next(S.picked) then C.toast("Selecciona notas primero") return end
  push()
  for n in pairs(S.picked) do n.lane = (n.lane < 4 and 0 or 4) + 3 - n.lane % 4 end
end
local function swapSides()
  push()
  local list = next(S.picked) and S.picked or nil
  for _, n in ipairs(S.chart.notes) do if not list or list[n] then n.lane = (n.lane + 4) % 8 end end
end
local function stretch(d)
  if not next(S.picked) then C.toast("Selecciona notas primero") return end
  push()
  for n in pairs(S.picked) do
    n.len = math.max(0, round(shift(n.t + n.len, d * step()) - n.t))
  end
end
-- crea una dificultad nueva copiando la actual
local function cloneDiff()
  local name = C.safeName(S.diffName or "")
  for _, d in ipairs(S.song.difficulties) do if d == name then name = "" end end
  if name == "" then C.toast("Escribe un nombre de dificultad nuevo") return end
  save()
  local meta = C.readJSON(S.song.dir .. "/song.json", {})
  meta.difficulties = meta.difficulties or {"Normal"}
  meta.difficulties[#meta.difficulties+1] = name
  C.writeJSON(S.song.dir .. "/song.json", meta)
  C.writeJSON(S.song.dir .. "/chart-" .. name .. ".json", S.chart)
  S.song.difficulties = meta.difficulties
  open(S.song, name)
  C.toast("Dificultad creada: " .. name)
end
local function typeList()
  local out = {"normal"}
  for _, k in ipairs(S.typeOrder) do out[#out+1] = k end
  return out
end
local function applyType()
  if not next(S.picked) then C.toast("Selecciona notas primero") return end
  push()
  for n in pairs(S.picked) do n.type = S.noteType ~= "normal" and S.noteType or nil end
end
-- compás (4 beats) en el que está la línea roja
local function barRange(i)
  i = i or math.floor(beatAt(S.time) / 4 + 1e-6)
  return i, timeAt(i * 4), timeAt(i * 4 + 4)
end
local function clearBar()
  local _, a, b = barRange()
  push()
  for i = #S.chart.notes, 1, -1 do
    local n = S.chart.notes[i]
    if n.t >= a - 1 and n.t < b - 1 then S.picked[n] = nil table.remove(S.chart.notes, i) end
  end
end
local function copyBar()
  local bar, a = barRange()
  if bar < 1 then C.toast("No hay compás anterior") return end
  local _, pa, pb = barRange(bar - 1)
  local list = {}
  for _, n in ipairs(S.chart.notes) do if n.t >= pa - 1 and n.t < pb - 1 then list[#list+1] = n end end
  if #list == 0 then C.toast("El compás anterior está vacío") return end
  push()
  for _, n in ipairs(list) do
    local t = shift(n.t, 4)
    local taken
    for _, o in ipairs(S.chart.notes) do if o.lane == n.lane and math.abs(o.t - t) < 5 then taken = true break end end
    if not taken then
      S.chart.notes[#S.chart.notes+1] = {t = round(t), lane = n.lane, type = n.type, len = n.len > 0 and round(shift(n.t + n.len, 4) - t) or 0}
    end
  end
end
local function toolbar()
  local U = C.ui
  local x, y = 14, 452
  local sel = 0
  for _ in pairs(S.picked) do sel = sel + 1 end
  if U.button("Deshacer", x, 180, 88, 28) then history(S.undo, S.redo) end
  if U.button("Rehacer", x + 92, 180, 88, 28) then history(S.redo, S.undo) end
  if U.button("Copiar compás anterior", x, 212, 180, 28, {size = 14}) then copyBar() end
  if U.button("Vaciar compás", x, 244, 180, 28, {size = 14}) then clearBar() end
  S.noteType = U.cycle(S.noteType, typeList(), x, 296, 180, "Tipo de nota (T)")
  if U.button("Aplicar a selección", x, 330, 180, 28) then applyType() end
  U.label(string.format("Seleccionadas: %d\nNotas/s: %.2f", sel, #S.chart.notes / math.max(1, S.length / 1000)), x, y - 44, 14, {0.75, 0.75, 0.82})
  S.hitsounds = U.toggle("Sonido notas", S.hitsounds ~= false, x, y, 180, 28)
  S.metronome = U.toggle("Metrónomo", S.metronome or false, x, y + 32, 180, 28)
  S.follow = U.toggle("Mover notas", S.follow or false, x, y - 82, 180, 28)
  if U.button("Espejo (H)", x, y + 68, 180, 28) then mirror() end
  if U.button("Cambiar de lado (J)", x, y + 100, 180, 28) then swapSides() end
  if U.button("Largo - ([)", x, y + 132, 88, 28) then stretch(-1) end
  if U.button("Largo + (])", x + 92, y + 132, 88, 28) then stretch(1) end
  S.diffName = U.input("diffname", S.diffName or "Experto", x, y + 188, 180, "Copiar a dificultad")
  if U.button("Duplicar dificultad", x, y + 222, 180, 28) then cloneDiff() return true end
end

-- parámetros del evento seleccionado; "top" es donde empieza el bloque
local function eventPanel(x, top, deleteY, deleteX)
  local U = C.ui
  local e = S.sel
  if not e then return end
  U.label("Evento: " .. e.name .. "  @ " .. string.format("%.2f s", e.t / 1000), x + 14, top, 17, {1, 0.85, 0.4})
  e.params = e.params or {}
  local d_ = def(e.name) or {e.name, {{"value1", ""}, {"value2", ""}}}
  -- dos columnas para que quepan todos los parámetros
  local function slot(i) return x + 14 + (i - 1) % 2 * 240, top + 44 + math.floor((i - 1) / 2) * 48 end
  for i, p in ipairs(d_[2]) do
    local key, default, opts, label = p[1], p[2], p[3], p[4] or p[1]
    local cur = e.params[key]
    if cur == nil then cur = default end
    local px, py = slot(i)
    if key == "shader" then opts = C.gfx.shaderList(S.mod) elseif key == "image" then opts = C.content.images(S.mod) end
    local nv, nc
    if opts then nv, nc = U.cycle(cur, opts, px, py, 232, label)
    elseif type(default) == "number" then nv, nc = U.number("ev" .. tostring(e) .. key, tonumber(cur) or default, px, py, 232, label, default % 1 == 0 and 1 or 0.05)
    else nv, nc = U.input("ev" .. tostring(e) .. key, cur, px, py, 232, label) end
    if nc then
      push()
      if e.name == "Change BPM" then
        nv = math.max(10, math.min(999, tonumber(nv) or 140))
        retime(function() e.params[key] = nv end)
      else e.params[key] = nv end
    end
  end
  if e.name == "Custom" then
    local px, py = slot(#d_[2] + 1)
    local nv, nc = U.input("evname" .. tostring(e), e.custom or "Custom", px, py, 472, "Nombre (lo recibe onEvent)")
    if nc then e.custom = nv S.dirty = true end
  end
  if U.button("Borrar evento", deleteX, deleteY, 150, 28) then
    push()
    retime(function() for i, o in ipairs(S.chart.events) do if o == e then table.remove(S.chart.events, i) break end end end)
    S.sel = nil
  end
end
local function eventPicker(x, y)
  local U = C.ui
  U.label("Evento a colocar (casilla de la columna EV)", x + 14, y, 14, {0.75, 0.72, 0.9})
  local evn = {}
  for i, e in ipairs(eventDefs) do evn[i] = e[1] end
  S.evType = U.cycle(S.evType, evn, x + 14, y + 20, 472)
end

-- con la vista previa activa: la partida arriba y lo imprescindible debajo
local function previewPanel()
  local U = C.ui
  local x = 770
  U.panel(x, 62, 500, 650)
  if S.view then S.view.draw(x + 6, 68, 488) end
  if U.button(S.playing and "Pausa (Espacio)" or "Play (Espacio)", x + 14, 352, 148, 30) then if S.playing then pause() else play() end end
  if U.button("Guardar", x + 176, 352, 148, 30) then save() end
  if U.button("Probar aquí", x + 338, 352, 148, 30) then E.test(S.time) return end
  S.snap = U.cycle(S.snap, snaps, x + 14, 408, 148, "Snap 1/")
  S.zoom = U.number("zm", S.zoom, x + 176, 408, 148, "Zoom", 0.25, 0.5, 4)
  local r, rc = U.number("rt", S.rate, x + 338, 408, 148, "Vel. audio", 0.25, 0.25, 2)
  if rc then S.rate = r seek(S.time) end
  eventPicker(x, 446)
  eventPanel(x, 506, 502, x + 336)
  if not S.sel and S.view and #S.view.log > 0 then S.view.drawLog(x + 14, 508, 472, 190) end
end

local function sidePanel()
  local U = C.ui
  if C.settings.chartPreview then return previewPanel() end
  local x = 770
  U.panel(x, 62, 500, 650)
  local names = {}
  for i, s in ipairs(S.songs) do names[i] = s.id end
  local id, ch = U.cycle(S.song.id, names, x + 14, 90, 230, "Canción")
  if ch then if S.dirty then save() end for _, s in ipairs(S.songs) do if s.id == id then open(s, s.difficulties[1]) end end return end
  local d, ch2 = U.cycle(S.diff, S.song.difficulties, x + 256, 90, 230, "Dificultad")
  if ch2 then if S.dirty then save() end open(S.song, d) return end
  local v, c = U.number("bpm", S.chart.bpm, x + 14, 148, 148, "BPM base", 1, 30, 400)
  if c then push() retime(function() S.chart.bpm = v end) S.bpmEdited = true end
  v, c = U.number("spd", S.chart.speed, x + 176, 148, 148, "Velocidad", 0.1, 0.3, 8)
  if c then push() S.chart.speed = v end
  S.snap = U.cycle(S.snap, snaps, x + 338, 148, 148, "Snap 1/")
  S.zoom = U.number("zm", S.zoom, x + 14, 206, 148, "Zoom (1 = cuadrado)", 0.25, 0.5, 4)
  local r, rc = U.number("rt", S.rate, x + 176, 206, 148, "Vel. audio", 0.25, 0.25, 2)
  if rc then S.rate = r seek(S.time) end
  if U.button(S.playing and "Pausa (Espacio)" or "Play (Espacio)", x + 338, 206, 148, 30) then if S.playing then pause() else play() end end
  if U.button("Guardar", x + 14, 248, 148, 30) then save() end
  if U.button("Probar (F5)", x + 176, 248, 148, 30) then E.test(0) return end
  if U.button("Probar aquí", x + 338, 248, 148, 30) then E.test(S.time) return end

  eventPicker(x, 292)
  eventPanel(x, 356, 582, x + 14)
  U.label("Clic: poner o quitar · Arrastrar: larga · Der.: borrar\nShift+arrastrar: seleccionar · Ctrl+clic: sumar · 1-8\nQ/E: snap · Ctrl+rueda: zoom · W: onda · P: previa · Notas: " .. #S.chart.notes, x + 14, 616, 14, {0.75, 0.75, 0.9})
  S.newName = U.input("newsong", S.newName, x + 180, 674, 180)
  if U.button("Nueva canción", x + 368, 674, 118, 30, {size = 14}) then E.new() end
end

function E.new()
  local id, err = C.content.newSong(S.mod, S.newName)
  if not id then C.toast(err) return end
  E.enter({})
  for _, s in ipairs(S.songs) do if s.id == id then open(s, "Normal") end end
  C.toast("Arrastra inst.ogg (y voices.ogg) a la ventana en el Editor de canciones o aquí")
end

function E.test(from)
  save()
  C.switch("play", {song = S.song, diff = S.diff, editor = true, from = from > 0 and from or nil})
end

function E.draw()
  local U = C.ui
  C.ui.editorBg()
  if not S.chart then
    U.header("Chart Editor")
    U.label("Este mod no tiene canciones todavía.", 0, 250, 24, nil, C.W, "center")
    S.newName = U.input("newsong", S.newName, C.W / 2 - 200, 300, 260)
    if U.button("Crear canción", C.W / 2 + 70, 300, 140, 30) then E.new() end
    return
  end
  local skin = C.gfx.skin
  local mx, my = C.mouse()
  local rb, rh = rowBeats(), rowH()
  local right = GX + 8 * CELL
  -- cuadrícula: casillas alternas, línea por beat y línea gruesa por compás
  C.scissor(0, TOP, C.W, BOT - TOP)
  local last = beatAt(math.min(tOf(BOT), S.length))
  local perBeat = math.floor(1 / rb + 0.5)
  for i = math.floor(beatAt(math.max(0, tOf(TOP))) / rb), math.ceil(last / rb) do
    if i >= 0 then
      local b = i * rb
      local y = yOf(timeAt(b))
      local h = yOf(timeAt(b + rb)) - y
      local odd = math.floor(b + 1e-6) % 2
      for col = -1, 7 do
        local x = col < 0 and EX or GX + col * CELL
        local light = (i + col) % 2 == 0 and 0.05 or 0
        if col < 0 then g.setColor(0.2 + light, 0.13 + light, 0.08 + light)
        elseif col < 4 then g.setColor(0.14 + light + odd * 0.02, 0.11 + light, 0.2 + light + odd * 0.02)
        else g.setColor(0.1 + light, 0.14 + light + odd * 0.02, 0.21 + light + odd * 0.02) end
        g.rectangle("fill", x, y, CELL, h)
        g.setColor(0, 0, 0, 0.55) g.rectangle("line", x + 0.5, y + 0.5, CELL - 1, h - 1)
      end
    end
  end
  for i = math.max(0, math.floor(beatAt(math.max(0, tOf(TOP))))), math.ceil(last) do
    local y = yOf(timeAt(i))
    local bar = i % 4 == 0
    g.setColor(1, 1, 1, bar and 0.85 or 0.3) g.setLineWidth(bar and 3 or 1)
    g.line(EX, y, EX + CELL, y) g.line(GX, y, right, y)
    if bar then U.label(i / 4 + 1, right + 5, y - 9, 14, {1, 1, 1, 0.75}) end
  end
  g.setLineWidth(3) g.setColor(1, 0.8, 0.2) g.line(GX + 4 * CELL, TOP, GX + 4 * CELL, BOT) g.setLineWidth(1)
  if S.showWave and S.wave then
    g.setColor(0.4, 0.9, 1, 0.2)
    local cx = GX + 4 * CELL
    for y = TOP, BOT, 2 do
      local i = math.floor((tOf(y) - S.offset) / S.waveStep) + 1
      local v = S.wave[i]
      if v and v > 0.02 then g.rectangle("fill", cx - v * 4 * CELL, y, v * 8 * CELL, 2) end
    end
  end
  -- notas, cada una dentro de su casilla
  local size = math.min(CELL, math.max(rh, CELL * 0.55))
  local function drawNote(type, lane, x, y, alpha)
    local d = lane % 4 + 1
    local t = type and S.types[type]
    local strip = (t and skin[t.part] and skin[t.part][d]) or skin.note[d]
    local c = t and t.color or {1, 1, 1}
    g.setColor(c[1], c[2], c[3], alpha)
    C.gfx.drawStrip(strip, 1, x, y, (size - 2) / strip.w)
    if type and not t then U.label(type, x - CELL / 2, y + 6, 11, {1, 1, 0.5}, CELL, "center") end
  end
  for _, n in ipairs(S.chart.notes) do
    local y, y2 = noteRows(n)
    if y2 + rh >= TOP and y <= BOT + rh then
      local x = GX + n.lane * CELL + CELL / 2
      local c = C.gfx.colors[n.lane % 4 + 1]
      if n.len > 0 then
        g.setColor(c[1], c[2], c[3], 0.85) g.rectangle("fill", x - 6, y + rh / 2, 12, y2 - y, 5)
      end
      if S.picked[n] then
        g.setColor(1, 1, 0.4, 0.28) g.rectangle("fill", x - CELL / 2, y, CELL, rh)
        g.setColor(1, 1, 0.4) g.rectangle("line", x - CELL / 2 + 1, y + 1, CELL - 2, rh - 2)
      end
      drawNote(n.type, n.lane, x, y + rh / 2, n.t < S.time - 1 and 0.45 or 1)
    end
  end
  -- eventos en su columna; varios en la misma casilla muestran cuántos son
  local cells = {}
  for _, e in ipairs(S.chart.events) do
    local y = yOf(e.t)
    if y + rh > TOP and y < BOT then
      local key = math.floor(y + 0.5)
      cells[key] = cells[key] or {y = y}
      table.insert(cells[key], e)
    end
  end
  for _, list in pairs(cells) do
    local y, picked = list.y, list[1]
    for _, e in ipairs(list) do if e == S.sel then picked = e end end
    g.setColor(picked == S.sel and {1, 1, 0.4} or {1, 0.6, 0.2})
    local h = math.min(rh, CELL)
    g.rectangle("fill", EX + 5, y + 3, CELL - 10, h - 6, 5)
    if #list > 1 then U.label(#list, EX, y + h / 2 - 9, 14, {0.1, 0.05, 0}, CELL, "center") end
    local name = picked.name == "Change BPM" and ("BPM " .. tostring(picked.params and picked.params.bpm or 140)) or (picked.custom or picked.name)
    if picked.name == "Modchart" and picked.params then name = "Mod: " .. tostring(picked.params.mod or "drunk") end
    if #name > 17 then name = name:sub(1, 16) .. "." end
    U.label(name, 198, y + h / 2 - 9, 14, {1, 0.8, 0.5}, EX - 204, "right")
  end
  -- casilla bajo el ratón, con vista previa de la nota
  local overNotes = mx >= GX and mx < right and my > TOP and my < BOT
  local overEvents = mx >= EX and mx < EX + CELL and my > TOP and my < BOT
  if (overNotes or overEvents) and not S.box and not S.drag then
    local t = cellT(my)
    local x = overNotes and GX + math.floor((mx - GX) / CELL) * CELL or EX
    local y = yOf(t)
    g.setColor(1, 1, 1, 0.14) g.rectangle("fill", x, y, CELL, rh)
    g.setColor(1, 1, 1, 0.9) g.rectangle("line", x + 0.5, y + 0.5, CELL - 1, rh - 1)
    if overNotes then
      drawNote(S.noteType ~= "normal" and S.noteType or nil, math.floor((mx - GX) / CELL), x + CELL / 2, y + rh / 2, 0.45)
    end
  end
  if S.box then
    local by = yOf(S.box.t)
    g.setColor(1, 1, 0.4, 0.15) g.rectangle("fill", math.min(S.box.x, mx), math.min(by, my), math.abs(mx - S.box.x), math.abs(my - by))
    g.setColor(1, 1, 0.4) g.rectangle("line", math.min(S.box.x, mx), math.min(by, my), math.abs(mx - S.box.x), math.abs(my - by))
  end
  g.setScissor()
  g.setColor(1, 0.3, 0.4) g.setLineWidth(3) g.line(EX - 4, LINE, right + 4, LINE) g.setLineWidth(1)
  -- cabecera: una flecha por columna que se enciende al sonar su nota
  for lane = 0, 7 do
    local x = GX + lane * CELL + CELL / 2
    local on = S.flash[lane]
    local strip = (on and skin.confirm and skin.confirm[lane % 4 + 1]) or skin.static[lane % 4 + 1]
    g.setColor(1, 1, 1)
    C.gfx.drawStrip(strip, 1, x, TOP - 19, (CELL - 4) / (strip.w * (on and 0.8 or 1)))
  end
  g.setColor(1, 1, 1)
  U.header("Chart Editor")
  if U.button("Vista previa (P): " .. (C.settings.chartPreview and "SÍ" or "NO"), 770, 14, 200, 30, {active = C.settings.chartPreview}) then togglePreview() end
  U.label("EV", EX, TOP - 30, 17, {1, 0.7, 0.3}, CELL, "center")
  U.label("RIVAL", GX, 40, 13, {1, 1, 1, 0.65}, 4 * CELL, "center") U.label("JUGADOR", GX + 4 * CELL, 40, 13, {1, 1, 1, 0.65}, 4 * CELL, "center")
  -- minimapa de toda la canción: clic o arrastrar para saltar
  g.setColor(0.04, 0.04, 0.07) g.rectangle("fill", MAPX, TOP, MAPW, BOT - TOP)
  local function mapY(t) return TOP + math.max(0, math.min(1, t / S.length)) * (BOT - TOP - 2) end
  for _, n in ipairs(S.chart.notes) do
    local c = C.gfx.colors[n.lane % 4 + 1]
    g.setColor(c[1], c[2], c[3], 0.9)
    g.rectangle("fill", MAPX + 1 + (n.lane >= 4 and MAPW / 2 or 0), mapY(n.t), MAPW / 2 - 2, 1.5)
  end
  g.setColor(1, 0.65, 0.2)
  for _, e in ipairs(S.chart.events) do g.rectangle("fill", MAPX - 4, mapY(e.t), 3, 2) end
  g.setColor(1, 1, 1, 0.8) g.rectangle("line", MAPX - 1, mapY(tOf(TOP)), MAPW + 2, math.max(4, mapY(tOf(BOT)) - mapY(tOf(TOP))))
  g.setColor(1, 0.3, 0.4) g.rectangle("fill", MAPX - 2, mapY(S.time), MAPW + 4, 2)
  g.setColor(1, 1, 1)
  local beat = beatAt(S.time)
  local where = overNotes and beatAt(cellT(my)) or beat
  U.label(string.format("%.2f / %.2f s\nCompás %d · beat %d · step %d\n%s %d · %d · %d\nBPM actual: %g%s", S.time / 1000, S.length / 1000,
    math.floor(beat / 4) + 1, math.floor(beat % 4) + 1, math.floor(beat * 4 + 1e-6) % 4 + 1,
    overNotes and "Ratón:" or "Línea:", math.floor(where / 4) + 1, math.floor(where % 4) + 1, math.floor(where * 4 + 1e-6) % 4 + 1,
    Tempo.bpmAt(S.tempo, S.time), S.dirty and " (sin guardar)" or ""), 14, 66, 14)
  if toolbar() then return end
  sidePanel()
  if not S.chart or not S.tempo then return end
  -- clics sobre la cuadrícula
  local click = U.click
  if click and click.y > TOP and click.y < BOT and click.x >= MAPX - 6 and click.x < MAPX + MAPW + 6 then
    if click.b == 1 then S.mapDrag = true end
    U.click = nil
  elseif click and click.y > TOP and click.y < BOT and click.x >= GX and click.x < GX + 8 * CELL then
    local lane = math.floor((click.x - GX) / CELL)
    local t = tOf(click.y)
    -- la nota que ocupa esa casilla (o su cola)
    local found, index
    for i, n in ipairs(S.chart.notes) do
      if n.lane == lane and t >= n.t - 1 and t < shift(n.t + n.len, rowBeats()) then found, index = n, i end
    end
    if click.b == 2 then
      if found then push() table.remove(S.chart.notes, index) S.picked[found] = nil end
    elseif click.b == 1 and love.keyboard.isDown("lshift", "rshift") then
      S.box = {x = click.x, t = t}
    elseif click.b == 1 and love.keyboard.isDown("lctrl", "rctrl") then
      if found then S.picked[found] = not S.picked[found] or nil end
    elseif click.b == 1 then
      S.picked = {}
      local n = found or addNote(lane, cellT(click.y))
      S.drag = {n = n, existed = found ~= nil, cell = cellT(click.y)}
    end
    U.click = nil
  elseif click and click.y > TOP and click.y < BOT and click.x >= EX and click.x < EX + CELL then
    local here, t = {}, tOf(click.y)
    for _, e in ipairs(S.chart.events) do
      if t >= e.t - 1 and t < shift(e.t, rowBeats()) then here[#here+1] = e end
    end
    local hitE = here[1]
    for i, e in ipairs(here) do if e == S.sel then hitE = here[i % #here + 1] end end
    if click.b == 2 and hitE then
      local gone = S.sel
      local ok
      for _, e in ipairs(here) do if e == gone then ok = true end end
      if not ok then gone = hitE end
      push()
      retime(function() for i, o in ipairs(S.chart.events) do if o == gone then table.remove(S.chart.events, i) break end end end)
      S.sel = nil
    elseif click.b == 1 then
      -- Shift+clic añade otro evento en una casilla ocupada
      if not hitE or love.keyboard.isDown("lshift", "rshift") then
        push()
        hitE = {t = math.floor(cellT(click.y) + 0.5), name = S.evType, params = {}}
        for _, p in ipairs(def(S.evType)[2]) do if p[2] ~= "" then hitE.params[p[1]] = p[2] end end
        retime(function() S.chart.events[#S.chart.events+1] = hitE end)
      end
      S.sel = hitE
    end
    U.click = nil
  end
end

function E.keypressed(k)
  if not S.chart then if k == "escape" then C.switch("dev") end return end
  local ctrl = love.keyboard.isDown("lctrl", "rctrl")
  if ctrl and k == "z" then
    if love.keyboard.isDown("lshift", "rshift") then history(S.redo, S.undo) else history(S.undo, S.redo) end
  elseif ctrl and k == "y" then history(S.redo, S.undo)
  elseif ctrl and k == "a" then S.picked = {} for _, n in ipairs(S.chart.notes) do S.picked[n] = true end
  elseif ctrl and k == "c" then copy()
  elseif ctrl and k == "x" then copy() deleteSelected()
  elseif ctrl and k == "v" then paste()
  elseif k == "delete" or k == "backspace" then deleteSelected()
  elseif k == "w" then S.showWave = not S.showWave
  elseif k == "h" then mirror()
  elseif k == "p" then togglePreview()
  elseif k == "t" then
    local l = typeList()
    for i, v in ipairs(l) do if v == S.noteType then S.noteType = l[i % #l + 1] break end end
  elseif k == "j" then swapSides()
  elseif k == "[" then stretch(-1)
  elseif k == "]" then stretch(1)
  elseif k == "escape" and next(S.picked) then S.picked = {}
  elseif k == "space" then if S.playing then pause() else play() end
  elseif k == "s" and ctrl then save()
  elseif k == "q" then for i, v in ipairs(snaps) do if v == S.snap and i > 1 then S.snap = snaps[i-1] break end end
  elseif k == "e" then for i, v in ipairs(snaps) do if v == S.snap and snaps[i+1] then S.snap = snaps[i+1] break end end
  elseif k:match("^[1-8]$") then addNote(tonumber(k) - 1, snapT(S.time))
  elseif k == "up" then seek(shift(snapT(S.time), -step()))
  elseif k == "down" then seek(shift(snapT(S.time), step()))
  elseif k == "pageup" then seek(shift(S.time, -4))
  elseif k == "pagedown" then seek(shift(S.time, 4))
  elseif k == "home" then seek(0)
  elseif k == "end" then seek(S.length)
  elseif k == "f5" then E.test(0)
  elseif k == "escape" then if S.dirty then save() end C.switch("dev") end
end
function E.wheelmoved(y)
  local mx = C.mouse()
  if not S.chart or mx > 760 then return end
  if love.keyboard.isDown("lctrl", "rctrl") then S.zoom = math.max(0.5, math.min(4, S.zoom + y * 0.25))
  elseif love.keyboard.isDown("lshift", "rshift") then seek(shift(snapT(S.time), -y * 4))
  else seek(shift(snapT(S.time), -y * math.max(step(), rowBeats()) * 2)) end
end
function E.filedropped(name, data)
  if not S.song then return end
  local n = name:lower()
  if not n:match("%.ogg$") then C.toast("Usa archivos .ogg") return end
  local target = n:match("voices") and "voices.ogg" or "inst.ogg"
  C.writeFile(S.song.dir .. "/" .. target, data)
  C.toast("Guardado como " .. target)
  open(S.song, S.diff)
end
return E
