local C = require("src.core")
local E = {}
local g = love.graphics
local S

local function meta() return S.songs[S.sel] end
local function save()
  local m = meta()
  C.writeJSON(m.dir .. "/song.json", {name = m.name, bpm = m.bpm, stage = m.stage, difficulties = m.difficulties, offset = m.offset, color = m.color})
end
local function reload(id)
  C.content.refresh()
  S.songs = C.content.songsOf(S.mod)
  S.sel = 1
  for i, s in ipairs(S.songs) do if s.id == id then S.sel = i end end
end
function E.enter()
  S = {mod = C.content.current(), newName = "Mi cancion", newDiff = "Dificil"}
  reload()
end
function E.draw()
  local U = C.ui
  C.ui.editorBg()
  U.header("Editor de canciones")
  local names = {}
  for i, s in ipairs(S.songs) do names[i] = s.name end
  local p = U.list("songs", names, S.sel, 20, 70, 340, 560)
  if p then S.sel = p end
  S.newName = U.input("nn", S.newName, 20, 660, 220, "Nueva canción")
  if U.button("Crear", 250, 660, 110, 30) then
    local id, err = C.content.newSong(S.mod, S.newName)
    if id then reload(id) else C.toast(err) end
  end
  local m = meta()
  if not m then U.label("No hay canciones en este mod.", 420, 100, 22) return end
  U.panel(380, 70, 880, 620, m.id)
  local v, c = U.input("sn" .. m.id, m.name, 400, 130, 400, "Nombre visible")
  if c then m.name = v save() end
  v, c = U.number("sb" .. m.id, m.bpm or 120, 820, 130, 200, "BPM", 1, 30, 400)
  if c then m.bpm = v save()
    for _, d in ipairs(m.difficulties) do local ch = C.content.chart(m, d) ch.bpm = v C.writeJSON(m.dir .. "/chart-" .. d .. ".json", ch) end
  end
  v, c = U.number("so" .. m.id, m.offset or 0, 1040, 130, 200, "Offset (ms)", 5)
  if c then m.offset = v save() end
  v, c = U.cycle(m.stage or "atardecer", C.content.stages(S.mod), 400, 190, 400, "Escenario")
  if c then m.stage = v save() end
  m.color = m.color or {0.6, 0.4, 0.9}
  for i, lab in ipairs({"R", "G", "B"}) do
    v, c = U.number("col" .. i .. m.id, m.color[i], 820 + (i - 1) * 130, 245, 122, "Color " .. lab, 0.1, 0, 1)
    if c then m.color[i] = v save() end
  end
  g.setColor(m.color) g.rectangle("fill", 1210, 245, 34, 30, 6) g.setColor(1, 1, 1)
  U.label("Dificultades", 400, 245, 18, {1, 0.85, 0.4})
  for i, d in ipairs(m.difficulties) do
    local y = 272 + (i - 1) * 36
    U.label(d .. "   (" .. #C.content.chart(m, d).notes .. " notas)", 400, y + 6, 17)
    if U.button("Editar chart", 700, y, 140, 30) then C.switch("chart", {song = m, diff = d}) return end
    if #m.difficulties > 1 and U.button("Quitar", 850, y, 90, 30) then table.remove(m.difficulties, i) save() break end
  end
  local y = 280 + #m.difficulties * 36
  S.newDiff = U.input("nd", S.newDiff, 400, y, 200)
  if U.button("+ Dificultad", 610, y, 140, 30) and #m.difficulties < 8 then
    local d = C.safeName(S.newDiff)
    local exists = false
    for _, o in ipairs(m.difficulties) do if o == d then exists = true end end
    if d ~= "" and not exists then
      if not C.exists(m.dir .. "/chart-" .. d .. ".json") then C.writeJSON(m.dir .. "/chart-" .. d .. ".json", C.content.chart(m, m.difficulties[1])) end
      m.difficulties[#m.difficulties+1] = d save()
    end
  end
  U.label("Audio:  inst.ogg " .. (C.exists(m.dir .. "/inst.ogg") and "[OK]" or "[falta]") .. "    voices.ogg " .. (C.exists(m.dir .. "/voices.ogg") and "[OK]" or "[opcional]") ..
    "\nArrastra un .ogg a la ventana (si el nombre contiene 'voices' se guarda como voces).", 400, 600, 17, nil, 620)
  if U.button("Abrir carpeta", 1080, 640, 160, 34) then C.openFolder(m.dir) end
end
function E.filedropped(name, data)
  local m = meta()
  if not m or not name:lower():match("%.ogg$") then C.toast("Arrastra un .ogg con una canción seleccionada") return end
  local t = name:lower():match("voices") and "voices.ogg" or "inst.ogg"
  C.writeFile(m.dir .. "/" .. t, data)
  C.toast("Guardado " .. t)
end
function E.keypressed(k) if k == "escape" then C.switch("dev") end end
return E
