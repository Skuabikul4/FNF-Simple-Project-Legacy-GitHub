local C = require("src.core")
local T = require("src.textedit")
local Preview = require("src.preview")
local Script = require("src.script")
local E = {}
local g = love.graphics
local S

local types = {"text", "number", "bool", "list", "color"}
local typeNames = {text = "Texto", number = "Número", bool = "Sí / No", list = "Lista", color = "Color"}
local typeDefault = {text = "hola", number = "1", bool = "true", list = "a", color = "#FF4488"}

local function listPath() return "mods/" .. S.mod .. "/events.json" end
local function scriptPath(ev) return "mods/" .. S.mod .. "/events/" .. C.safeName(ev.name):gsub(" ", "_") .. ".lua" end
local function template(ev)
  local args, lines = {}, {}
  for i, p in ipairs(ev.params) do
    args[i] = "v" .. i
    lines[#lines+1] = "  -- v" .. i .. " = " .. p.name .. " (" .. (typeNames[p.type or "text"] or "Texto") .. ")"
  end
  return string.format([[-- Evento "%s"
function onEvent(name%s)
  if name ~= %q then return end
%s
  popup(name, 1)
  cameraZoom(0.05)
  flash("#FFFFFF", 0.3)
end
]], ev.name, #args > 0 and ", " .. table.concat(args, ", ") or "", ev.name, table.concat(lines, "\n"))
end
local function current() return S.list[S.sel] end
local function save()
  C.writeJSON(listPath(), S.list)
  local ev = current()
  if ev and S.editor then C.writeFile(scriptPath(ev), S.editor.text()) end
  S.dirty = false
end
local function fire()
  local ev = current()
  if not ev then return end
  local params = {}
  for _, p in ipairs(ev.params) do params[p.name] = p.default end
  S.view.event({name = ev.name, params = params, t = 0})
end
local function apply()
  local ev = current()
  if not ev then return end
  local fn, err = Script.compile(scriptPath(ev), S.editor.text(), {})
  S.status = fn and "Sintaxis correcta" or tostring(err)
  if fn then S.applied = S.editor.text() S.view.restart() S.pending = 0.7 end
end
local function select_(i)
  if S.dirty then save() end
  S.sel, S.editor, S.status = i, nil, ""
  local ev = S.list[i]
  if ev then
    for _, p in ipairs(ev.params) do p.type = p.type or (tonumber(p.default) and "number" or "text") end
    S.editor = T.new(love.filesystem.read(scriptPath(ev)) or template(ev), {lang = "lua"})
    S.seen, S.applied = S.editor.text(), S.editor.text()
  end
  if S.view then S.view.restart() end
end
function E.enter()
  S = {mod = C.content.current(), newName = "Mi Evento", idle = 0}
  S.list = C.readJSON("mods/" .. S.mod .. "/events.json", {})
  select_(1)
  S.view = Preview.new({mod = S.mod,
    script = function() local ev = current() if ev then return {path = scriptPath(ev), text = S.editor.text()} end end,
    events = function() return S.list end})
  S.focusCode = false
end
function E.canLeave() if S and (S.dirty or (S.editor and S.editor.text() ~= S.seen)) then save() end return true end
function E.update(dt)
  S.view.update(dt)
  if S.pending then S.pending = S.pending - dt if S.pending <= 0 then S.pending = nil fire() end end
end

function E.draw()
  local U = C.ui
  U.editorBg()
  U.header("Editor de eventos")
  local names = {}
  for i, ev in ipairs(S.list) do names[i] = ev.name end
  local p = U.list("events", names, S.sel, 10, 64, 220, 420)
  if p then select_(p) end
  S.newName = U.input("evnew", S.newName, 10, 512, 220, "Nuevo evento")
  local function unique(n) for _, ev in ipairs(S.list) do if ev.name == n then return false end end return n ~= "" end
  local function insert(ev)
    if S.dirty then save() end
    S.list[#S.list+1] = ev
    S.dirty = false select_(#S.list) save()
  end
  if U.button("Crear", 10, 548, 220, 30, {color = U.colors.ok}) then
    local n = C.safeName(S.newName)
    if unique(n) then insert({name = n, params = {{name = "valor1", type = "number", default = "1"}}})
    else C.toast("Nombre vacío o repetido") end
    return
  end
  local ev = current()
  if not ev then
    U.label("Crea un evento: aparecerá en el Chart Editor junto a los de serie y ejecutará su script.", 300, 300, 20, nil, 940, "center")
    return
  end
  if U.button("Duplicar", 10, 584, 220, 30) then
    save()
    local n, i = ev.name .. " copia", 2
    while not unique(n) do n, i = ev.name .. " copia " .. i, i + 1 end
    local params = {}
    for j, pr in ipairs(ev.params) do params[j] = {name = pr.name, type = pr.type, default = pr.default, options = pr.options} end
    local text = S.editor.text():gsub(string.format("%q", ev.name):gsub("%p", "%%%0"), (string.format("%q", n):gsub("%%", "%%%%")))
    local copy = {name = n, params = params}
    C.writeFile(scriptPath(copy), text)
    insert(copy)
    return
  end
  if U.button("Borrar evento", 10, 620, 220, 30, {color = U.colors.danger}) then
    if S.confirm == ev.name then
      love.filesystem.remove(scriptPath(ev)) table.remove(S.list, S.sel) S.editor, S.dirty, S.confirm = nil, false, nil
      C.writeJSON(listPath(), S.list) select_(1) return
    else S.confirm = ev.name C.toast("Pulsa Borrar otra vez para confirmar") end
  end

  U.label("Parámetros (máx. 4): nombre · tipo · valor inicial", 240, 62, 15, {1, 0.85, 0.4})
  for i, pr in ipairs(ev.params) do
    local y = 84 + (i - 1) * 68
    local id = S.sel .. "_" .. i
    local n, c1 = U.input("pn" .. id, pr.name, 240, y, 190)
    if c1 then pr.name, S.dirty = n, true end
    local tn, tc = U.cycle(typeNames[pr.type], {typeNames.text, typeNames.number, typeNames.bool, typeNames.list, typeNames.color}, 436, y, 170)
    if tc then for _, t in ipairs(types) do if typeNames[t] == tn then pr.type, pr.default, S.dirty = t, typeDefault[t], true end end end
    if pr.type == "bool" then
      if U.button(tostring(pr.default) == "true" and "SÍ" or "NO", 612, y, 150, 30) then pr.default, S.dirty = tostring(pr.default) == "true" and "false" or "true", true end
    else
      local d, c2 = U.input("pd" .. id, pr.default, 612, y, pr.type == "color" and 116 or 150)
      if c2 then pr.default, S.dirty = d, true end
      if pr.type == "color" then g.setColor(C.gfx.hex(pr.default)) g.rectangle("fill", 732, y, 30, 30) g.setColor(1, 1, 1) end
    end
    if pr.type == "list" then
      U.label("opciones:", 240, y + 38, 14, {0.75, 0.75, 0.82})
      local o, c3 = U.input("po" .. id, pr.options or "a,b,c", 320, y + 34, 442)
      if c3 then pr.options, S.dirty = o, true end
    end
    if U.button("X", 768, y, 34, 30, {color = U.colors.danger}) then table.remove(ev.params, i) S.dirty = true break end
  end
  local y = 84 + #ev.params * 68
  if #ev.params < 4 then
    if U.button("+ Parámetro", 240, y, 180, 30) then ev.params[#ev.params+1] = {name = "valor" .. (#ev.params + 1), type = "number", default = "1"} S.dirty = true end
    y = y + 36
  end
  if U.button("Regenerar plantilla", 240, y, 180, 28) then S.editor = T.new(template(ev), {lang = "lua"}) S.dirty = true end
  local ey = y + 36
  local c = U.click
  if c and c.b == 1 then S.focusCode = c.x >= 240 and c.x < 810 and c.y >= ey and c.y < 678 end
  S.editor.draw(240, ey, 570, 678 - ey)
  if U.button("Guardar (Ctrl+S)", 240, 684, 180, 30, {color = U.colors.ok}) then save() C.toast("Evento guardado") end
  U.label(S.status, 430, 690, 13, S.status == "Sintaxis correcta" and {0.4, 1, 0.5} or {1, 0.6, 0.5}, 380)

  S.view.draw(820, 64, 450)
  S.view.controls(820, 325, 450)
  if U.button("Aplicar y probar evento (F5)", 820, 424, 290, 34, {color = U.colors.ok}) then apply() end
  if U.button("Repetir (F6)", 1116, 424, 154, 34) then fire() end
  S.view.drawLog(820, 466, 450, 212)
end
local function code() return S.editor and S.focusCode and not C.ui.focus end
function E.typing() return code() and true or false end
function E.textinput(t) if code() then S.editor.input(t) S.dirty = true end end
function E.keypressed(k)
  if k == "s" and love.keyboard.isDown("lctrl", "rctrl") then save() C.toast("Evento guardado") return end
  if k == "f5" then apply() return end
  if k == "f6" then fire() return end
  if code() then
    if k == "escape" then if not S.editor.escape() then S.focusCode = false end return end
    local before = S.editor.text()
    S.editor.key(k)
    if S.editor.text() ~= before then S.dirty = true end
  elseif k == "escape" then E.canLeave() C.switch("dev") end
end
return E
