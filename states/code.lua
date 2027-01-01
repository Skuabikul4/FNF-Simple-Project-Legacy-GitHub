local C = require("src.core")
local Script = require("src.script")
local T = require("src.textedit")
local Preview = require("src.preview")
local K = {}
local g = love.graphics
local S

local templates = {
  lua = [[function onCreate()
  debugPrint("Hola desde Lua")
  addText("cartel", "MI SCRIPT", 40, 500, 0.6)
end

function onBeat(beat)
  if beat % 4 == 0 then
    cameraZoom(0.03)
    flash("#FFFFFF", 0.15)
  end
end
]],
  py = [[def onCreate():
    debugPrint("Hola desde Python")
    addText("cartel", "MI SCRIPT", 40, 500, 0.6)

def onBeat(beat):
    if beat % 4 == 0:
        cameraZoom(0.03)
        flash("#FFFFFF", 0.15)
]]}

local tests = {
  {"Flash", {color = "#FFFFFF", duration = 0.4}}, {"Camera Shake", {intensity = 12, duration = 0.4}},
  {"Camera Zoom", {amount = 0.1}}, {"Popup Text", {text = "Hola", duration = 1.5}},
  {"Shader", {shader = "chromatic", intensity = 1, duration = 1.5}},
}

local function scan()
  local root = "mods/" .. S.mod
  S.files = {}
  local function add(dir)
    for _, f in ipairs(C.files(dir)) do
      if f:match("%.lua$") or f:match("%.py$") then S.files[#S.files+1] = dir .. "/" .. f end
    end
  end
  add(root .. "/scripts")
  for _, s in ipairs(C.files(root .. "/songs")) do add(root .. "/songs/" .. s) end
  S.events = {}
  for _, t in ipairs(tests) do S.events[#S.events+1] = t end
  for _, ev in ipairs(C.readJSON(root .. "/events.json", {})) do
    local params = {}
    for _, p in ipairs(ev.params or {}) do params[p.name] = p.default end
    S.events[#S.events+1] = {ev.name, params}
  end
end
local function save()
  if S.path and S.ed.dirty then C.writeFile(S.path, S.ed.text()) S.ed.dirty = false C.toast("Guardado") end
end
local function check()
  if not S.ed then return false end
  local fn, err = Script.compile(S.path, S.ed.text(), {})
  S.status = fn and "Sintaxis correcta" or tostring(err)
  return fn ~= nil
end
local function apply()
  if not (S.ed and check()) then return end
  S.applied = S.ed.text()
  S.view.restart()
end
local function open(path)
  save()
  S.path, S.ed, S.status = path, T.new(love.filesystem.read(path), {lang = path:match("%.py$") and "py" or "lua"}), ""
  S.applied = S.ed.text()
  if S.view then S.view.restart() end
end

function K.enter()
  C.content.refresh()
  S = {mod = C.content.current(), newName = "nuevo", lang = "lua", status = "", dest = "(global)", auto = true, idle = 0, event = 1}
  scan()
  S.view = Preview.new({mod = S.mod,
    script = function() if S.ed then return {path = S.path, text = S.ed.text()} end end,
    events = function() return C.readJSON("mods/" .. S.mod .. "/events.json", {}) end})
  if S.files[1] then open(S.files[1]) end
end
function K.canLeave() if S then save() end return true end

function K.update(dt)
  S.view.update(dt)
  if S.ed then
    local now = S.ed.text()
    if now ~= S.last then S.last, S.idle = now, 0 else S.idle = S.idle + dt end
    -- recarga sola cuando dejas de escribir y el código compila
    if S.auto and now ~= S.applied and S.idle > 1.2 then
      S.applied = now
      if check() then S.view.restart() end
    end
  end
end

function K.draw()
  local U = C.ui
  U.editorBg()
  U.header("Scripts (Lua / Python)")
  if S.big then
    local w = 960
    S.view.draw(10, 66, w)
    S.view.controls(980, 90, 290)
    S.view.drawLog(980, 200, 290, 360)
    if U.button("Volver al código", 980, 66 + w * 9 / 16 - 36, 290, 36, {color = U.colors.ok}) then S.big = false end
    return
  end
  local root = "mods/" .. S.mod .. "/"
  local names, sel = {}, nil
  for i, f in ipairs(S.files) do names[i] = f:sub(#root + 1) if f == S.path then sel = i end end
  local p = U.list("files", names, sel, 10, 64, 220, 400)
  if p then open(S.files[p]) end
  S.newName = U.input("sname", S.newName, 10, 492, 150, "Nuevo script")
  if U.button("." .. S.lang, 164, 492, 66, 30) then S.lang = S.lang == "lua" and "py" or "lua" end
  local dests = {"(global)"}
  for _, s in ipairs(C.files(root .. "songs")) do dests[#dests+1] = s end
  S.dest = U.cycle(S.dest, dests, 10, 530, 220)
  if U.button("Crear", 10, 566, 220, 30, {color = U.colors.ok}) then
    local n = C.safeName(S.newName)
    if n ~= "" then
      local path = root .. (S.dest == "(global)" and "scripts/" or ("songs/" .. S.dest .. "/")) .. n .. "." .. S.lang
      if not C.exists(path) then C.writeFile(path, templates[S.lang]) end
      scan() open(path)
    end
  end
  U.label("F1: toda la API\nF5: aplicar a la vista previa\nF6: vista previa grande\nCtrl+S: guardar", 10, 608, 14, {0.75, 0.75, 0.88}, 220)
  if S.ed then
    S.ed.draw(240, 64, 600, 590)
    if U.button("Guardar", 240, 662, 110, 30) then save() end
    if U.button("Aplicar (F5)", 356, 662, 130, 30, {color = U.colors.ok}) then apply() end
    local a, ac = U.toggle("Recarga sola", S.auto, 492, 662, 170, 30)
    if ac then S.auto = a end
    if U.button("Borrar", 750, 662, 90, 30, {color = U.colors.danger}) then
      if S.confirm == S.path then love.filesystem.remove(S.path) S.path, S.ed, S.confirm = nil, nil, nil scan() S.view.restart() return end
      S.confirm = S.path C.toast("Pulsa Borrar otra vez para confirmar")
    end
    U.label(S.status, 240, 698, 13, S.status == "Sintaxis correcta" and {0.4, 1, 0.5} or {1, 0.6, 0.5}, 600)
  else
    U.label("Crea un script a la izquierda para empezar.", 240, 300, 20, nil, 600, "center")
  end
  local x = 850
  S.view.draw(x, 64, 420)
  S.view.controls(x, 308, 420)
  local evn = {}
  for i, e in ipairs(S.events) do evn[i] = e[1] end
  local name = U.cycle(evn[S.event] or evn[1], evn, x, 404, 290)
  for i, n in ipairs(evn) do if n == name then S.event = i end end
  if U.button("Lanzar evento", x + 296, 404, 124, 30) then
    local e = S.events[S.event]
    S.view.event({name = e[1], params = e[2], t = 0})
  end
  S.view.drawLog(x, 442, 420, 214)
  if U.button("Vista previa grande (F6)", x, 662, 420, 30) then S.big = true end
end

function K.typing() return S.ed ~= nil and not S.big end
function K.keypressed(k)
  if k == "f6" then S.big = not S.big return end
  if k == "f5" then apply() if S.big then S.view.restart() end return end
  if S.big then if k == "escape" then S.big = false end return end
  if S.ed and k == "escape" and S.ed.escape() then return end
  if k == "escape" then save() C.switch("dev") return end
  if not S.ed then return end
  if k == "s" and love.keyboard.isDown("lctrl", "rctrl") and not love.keyboard.isDown("ralt") then save()
  else S.ed.key(k) end
end
function K.textinput(t) if S.ed and not S.big then S.ed.input(t) end end
return K
