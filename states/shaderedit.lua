local C = require("src.core")
local T = require("src.textedit")
local Preview = require("src.preview")
local Theme = require("src.theme")
local K = {}
local g = love.graphics
local S

local sources = {"Imagen", "Gameplay con notas", "Gameplay sin notas", "Solo escenario", "Menú principal"}
local modes = {["Gameplay con notas"] = "notes", ["Gameplay sin notas"] = "nonotes", ["Solo escenario"] = "stage"}

local function modPath(n) return "mods/" .. S.mod .. "/shaders/" .. n .. ".glsl" end
local function compile()
  local ok, sh = pcall(g.newShader, S.ed.text())
  if ok then S.shader, S.status = sh, "Compilado" else S.status = tostring(sh) end
  S.compiled = S.ed.text()
end
local function open(n)
  S.name, S.newName = n, n
  local p = C.exists(modPath(n)) and modPath(n) or ("assets/shaders/" .. n .. ".glsl")
  S.ed, S.shader = T.new(love.filesystem.read(p), {lang = "glsl"}), nil
  compile()
end
local function save()
  local n = C.safeName(S.newName)
  if n == "" then return end
  C.writeFile(modPath(n), S.ed.text())
  S.name, S.ed.dirty = n, false
  C.gfx.shaders = {}
  C.toast("Shader guardado en el mod: " .. n)
end
local function setSource(s)
  S.source = s
  if modes[s] then
    if not S.view then S.view = Preview.new({mod = S.mod, mode = modes[s]}) else S.view.setMode(modes[s]) end
  elseif s == "Menú principal" and not S.menu then
    S.menu = Theme.new("menu", {silent = true})
    S.menuCv = g.newCanvas(C.W, C.H)
  end
end
function K.enter()
  S = {mod = C.content.current(), intensity = 1, status = "", image = "images/atardecer.png", idle = 0, original = false}
  C.gfx.shaderMod = S.mod
  setSource("Gameplay con notas")
  open("chromatic")
end
function K.canLeave() if S and S.ed.dirty then save() end return true end
function K.update(dt)
  if modes[S.source] then S.view.update(dt) end
  if S.source == "Menú principal" then S.menu:update(dt, 1, S.menu.cfg.list.labels[1]) end
  local now = S.ed.text()
  if now ~= S.last then S.last, S.idle = now, 0 else S.idle = S.idle + dt end
  if now ~= S.compiled and S.idle > 0.8 then compile() end
end

local function applied()
  local sh = not S.original and S.shader or nil
  if sh then
    if sh:hasUniform("time") then sh:send("time", C.time) end
    if sh:hasUniform("intensity") then sh:send("intensity", S.intensity) end
  end
  return sh
end

local function drawPreview(x, y, w)
  local h = w * C.H / C.W
  if modes[S.source] then
    S.view.draw(x, y, w, (not S.original and S.shader) and {{S.shader, S.intensity}} or nil)
    return h
  end
  local img
  if S.source == "Menú principal" then
    local K_ = C.K
    g.push("all")
    g.setCanvas({S.menuCv, stencil = true}) g.setScissor() g.origin() g.clear(0, 0, 0, 1)
    C.K = 1
    local v = S.menu
    v:background(nil, 1) v:draw("back")
    for i, label in ipairs(v.cfg.list.labels) do v:item(i, 1, label, i == 1 and 1 or 0, {on = i == 1}) end
    v:draw("front")
    C.K = K_
    g.pop()
    img = S.menuCv
  else
    img = C.gfx.image(C.content.resolve(S.mod, S.image) or "base/images/atardecer.png")
  end
  local sh = applied()
  C.scissor(x, y, w, h)
  g.setShader(sh)
  g.draw(img, x, y, 0, w / img:getWidth(), h / img:getHeight())
  g.setShader()
  g.setScissor()
  return h
end

function K.draw()
  local U = C.ui
  U.editorBg()
  U.header("Editor de shaders (GLSL)")
  local list = C.gfx.shaderList(S.mod)
  local sel
  for i, n in ipairs(list) do if n == S.name then sel = i end end
  local x = 820
  if S.big then
    drawPreview(10, 66, 1080)
    if U.button("Volver al código", 1100, 640, 170, 36, {color = U.colors.ok}) then S.big = false end
    S.intensity = U.number("intb", S.intensity, 1100, 100, 170, "Intensidad", 0.1, 0, 1)
    local o, oc = U.toggle("Original", S.original, 1100, 146, 170, 30)
    if oc then S.original = o end
    return
  end
  local p = U.list("sh", list, sel, 10, 64, 180, 600)
  if p then open(list[p]) end
  S.ed.draw(200, 64, 610, 600)
  S.newName = U.input("shn", S.newName, 200, 676, 250)
  if U.button("Guardar en el mod", 460, 676, 180, 30, {color = U.colors.ok}) then save() compile() end
  if U.button("Compilar (F5)", 650, 676, 160, 30) then compile() end
  local w = 450
  local h = drawPreview(x, 64, w)
  local y = 64 + h + 8
  local s = U.cycle(S.source, sources, x, y, w)
  if s ~= S.source then setSource(s) end
  y = y + 36
  if S.source == "Imagen" then
    local im = C.content.images(S.mod)
    S.image = U.cycle(S.image, im, x, y, w)
  elseif modes[S.source] then
    local bw = (w - 8) / 3
    if U.button("Reiniciar", x, y, bw, 30) then S.view.restart() end
    if U.button(S.view.paused and "Seguir" or "Pausa", x + bw + 4, y, bw, 30) then S.view.paused = not S.view.paused end
    if U.button("Otro escenario", x + 2 * (bw + 4), y, bw, 30) then S.view.nextStage() end
  end
  y = y + 56
  S.intensity = U.number("int", S.intensity, x, y, w, "Intensidad (uniform intensity)", 0.1, 0, 1)
  y = y + 38
  local o, oc = U.toggle("Ver sin shader", S.original, x, y, 220, 30)
  if oc then S.original = o end
  if U.button("Vista grande (F6)", x + 230, y, 220, 30) then S.big = true end
  U.label(S.status, x, y + 40, 13, S.status == "Compilado" and {0.4, 1, 0.5} or {1, 0.6, 0.5}, w)
end
function K.typing() return not S.big end
function K.keypressed(k)
  if k == "f6" then S.big = not S.big return end
  if k == "f5" then compile() return end
  if S.big then if k == "escape" then S.big = false end return end
  if k == "escape" then if S.ed.escape() then return end if S.ed.dirty then save() end C.switch("dev") return end
  if k == "s" and love.keyboard.isDown("lctrl", "rctrl") then save() compile()
  else S.ed.key(k) end
end
function K.textinput(t) if not S.big then S.ed.input(t) end end
return K
