local C = require("src.core")
local T = {mods = {}, songs = {}}

function T.modDir(mod) if mod == nil or mod == "" then return "base" end return "mods/" .. mod end

function T.refresh()
  T.mods, T.songs = {}, {}
  for _, name in ipairs(love.filesystem.getDirectoryItems("mods")) do
    local d = "mods/" .. name
    if love.filesystem.getInfo(d, "directory") then
      local m = C.readJSON(d .. "/mod.json", {})
      m.id = name
      m.name = m.name or name
      if m.enabled == nil then m.enabled = true end
      T.mods[#T.mods+1] = m
    end
  end
  table.sort(T.mods, function(a, b) return a.id < b.id end)
  local function scan(mod)
    local first = #T.songs + 1
    local root = T.modDir(mod) .. "/songs"
    for _, s in ipairs(C.files(root)) do
      local meta = C.readJSON(root .. "/" .. s .. "/song.json")
      if meta then
        meta.id, meta.mod, meta.dir = s, mod, root .. "/" .. s
        meta.name = meta.name or s
        meta.difficulties = (meta.difficulties and #meta.difficulties > 0) and meta.difficulties or {"Normal"}
        T.songs[#T.songs+1] = meta
      end
    end
    -- "order" en song.json fija el orden de la lista
    local group = {}
    for i = #T.songs, first, -1 do group[#group+1] = table.remove(T.songs) end
    table.sort(group, function(a, b)
      local x, y = tonumber(a.order) or 1000, tonumber(b.order) or 1000
      if x ~= y then return x < y end
      return a.id < b.id
    end)
    for _, m in ipairs(group) do T.songs[#T.songs+1] = m end
  end
  scan(nil)
  for _, m in ipairs(T.mods) do if m.enabled then scan(m.id) end end
  if C.settings.mod ~= "" and not T.mod(C.settings.mod) then C.settings.mod = "" end
end
function T.mod(id) for _, m in ipairs(T.mods) do if m.id == id then return m end end end
function T.current() if C.settings.mod ~= "" and T.mod(C.settings.mod) then return C.settings.mod end end
function T.songsOf(mod) local o = {} for _, s in ipairs(T.songs) do if s.mod == mod then o[#o+1] = s end end return o end

-- busca un recurso en el mod y después en el contenido base
function T.resolve(mod, rel)
  if not rel or rel == "" then return nil end
  if mod and C.exists("mods/" .. mod .. "/" .. rel) then return "mods/" .. mod .. "/" .. rel end
  if C.exists("base/" .. rel) then return "base/" .. rel end
  if C.exists(rel) then return rel end
end
function T.stage(mod, name)
  local p = T.resolve(mod, "stages/" .. tostring(name) .. ".json")
  local s = p and C.readJSON(p) or {background = "images/atardecer.png"}
  s.objects = s.objects or {}
  return s
end
function T.stages(mod)
  local seen, out = {}, {}
  for _, d in ipairs({T.modDir(mod) .. "/stages", "base/stages"}) do
    for _, f in ipairs(C.files(d, "json")) do
      local n = f:gsub("%.json$", "")
      if not seen[n] then seen[n] = true out[#out+1] = n end
    end
  end
  return out
end
function T.images(mod)
  local seen, out = {}, {}
  for _, d in ipairs({T.modDir(mod) .. "/images", "base/images"}) do
    for _, f in ipairs(C.files(d, "png")) do
      local n = "images/" .. f
      if not seen[n] then seen[n] = true out[#out+1] = n end
    end
    for _, f in ipairs(C.files(d, "jpg")) do
      local n = "images/" .. f
      if not seen[n] then seen[n] = true out[#out+1] = n end
    end
  end
  return out
end
function T.chart(song, diff)
  local c = C.readJSON(song.dir .. "/chart-" .. diff .. ".json", {})
  c.bpm = c.bpm or song.bpm or 120
  c.speed = c.speed or 2
  c.notes = c.notes or {}
  c.events = c.events or {}
  return c
end

---------------------------------------------------------------- crear mods
function T.create(name)
  name = C.safeName(name)
  if name == "" then return nil, "Nombre vacío" end
  if C.exists("mods/" .. name) then return nil, "Ya existe un mod con ese nombre" end
  local d = "mods/" .. name
  for _, s in ipairs({"songs", "images", "stages", "scripts", "shaders", "noteskin", "healthbar", "hud", "sounds", "import", "export"}) do
    love.filesystem.createDirectory(d .. "/" .. s)
  end
  C.writeJSON(d .. "/mod.json", {name = name, author = "Yo", description = "Mi mod", enabled = true})
  C.writeFile(d .. "/scripts/ejemplo.lua", [[-- Script global del mod (Lua)
function onCreate()
  debugPrint("Script Lua cargado")
end

function onBeat(beat)
  if beat % 16 == 0 and beat > 0 then
    cameraZoom(0.05)
  end
end
]])
  C.writeFile(d .. "/scripts/ejemplo_python.py", [[# Script global del mod (Python integrado)
combo_local = 0

def onNoteHit(lane, rating, isPlayer):
    global combo_local
    if isPlayer:
        combo_local += 1
        if combo_local % 50 == 0:
            popup(f"{combo_local} SEGUIDAS!", 1.0)

def onNoteMiss(lane):
    global combo_local
    combo_local = 0
    shake(6, 0.2)
]])
  T.refresh()
  return name
end

function T.newSong(mod, name)
  local id = C.safeName(name):lower():gsub(" ", "-")
  if id == "" then return nil, "Nombre vacío" end
  local d = "mods/" .. mod .. "/songs/" .. id
  if C.exists(d .. "/song.json") then return nil, "Esa canción ya existe" end
  love.filesystem.createDirectory(d)
  C.writeJSON(d .. "/song.json", {name = name, bpm = 120, stage = "atardecer", difficulties = {"Normal"}, offset = 0, color = {0.6, 0.4, 0.9}})
  C.writeJSON(d .. "/chart-Normal.json", {bpm = 120, speed = 2.2, notes = {}, events = {}})
  T.refresh()
  return id
end

function T.remove(path)
  if path:sub(1, 5) ~= "mods/" then return end
  if love.filesystem.getInfo(path, "directory") then
    for _, f in ipairs(love.filesystem.getDirectoryItems(path)) do T.remove(path .. "/" .. f) end
  end
  love.filesystem.remove(path)
end
return T
