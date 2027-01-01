local C = require("src.core")
local Theme = require("src.theme")
local D = {}
local g = love.graphics
local tools = {
  {"mods", "Mods", "Crear, activar y editar mods", false},
  {"chart", "Chart Editor", "Notas, notas largas y eventos", true},
  {"level", "Level Editor", "Fondo y elementos del escenario", true},
  {"songeditor", "Editor de canciones", "Nombre, BPM, dificultades y audio", true},
  {"noteskin", "Editor de notas", "Notas, splash y hold covers, con prueba en vivo", true},
  {"hudeditor", "Editor de HUD", "Mover, escalar u ocultar marcadores", true},
  {"eventeditor", "Editor de eventos", "Eventos propios con parámetros y script", true},
  {"themeeditor", "Editor de menús", "Colores y fondos de los menús", true},
  {"healthbar", "Editor de barra de vida", "Marco, máscara y colores", true},
  {"code", "Editor de scripts", "Lua y Python", true},
  {"shaderedit", "Editor de shaders", "GLSL con vista previa", true},
  {"generator", "Generador de sprites", "Spritesheet y spritemap", false},
}
local sel, scroll = 1, 1
function D.enter() C.content.refresh() D.theme = Theme.new("dev") end
function D.update(dt) scroll = scroll + (sel - scroll) * math.min(1, dt * 12) D.theme:update(dt, sel, tools[sel][2]) end
local function openTool(i)
  local t = tools[i]
  if t[4] and not C.content.current() then C.toast("Primero crea o instala un mod") C.sfx("cancel") return false end
  C.sfx("confirm")
  C.switch(t[1])
  return true
end
function D.draw()
  local U = C.ui
  local th = D.theme
  th:background(nil, 2)
  th:draw("back")
  local mods = {}
  for _, m in ipairs(C.content.mods) do mods[#mods+1] = m.id end
  local cur = C.content.current()
  if not cur and mods[1] then cur = mods[1] C.settings.mod = cur end
  for i, t in ipairs(tools) do
    local on, locked = i == sel, t[4] and not cur
    local _, y = th:itemPos(i, scroll, t[2], th.cfg.list.scale)
    if y > -60 and y < C.H + 60 then
      local x, ry, w, h = th:item(i, scroll, t[2], on and 1 or 0, {on = on, color = locked and {0.45, 0.45, 0.55} or nil})
      if U.click and U.click.x < 840 and U.clicked(x, ry, w, h) then
        if on then if openTool(i) then return end else sel = i C.sfx("scroll") end
      end
    end
  end
  local leave
  th:draw("front", {panel = function(e)
    local ox, oy = e.x or 0, e.y or 0
    g.push() g.origin() g.scale(C.K)
    U.panel(860 + ox, 96 + oy, 390, 430)
    C.gfx.hud("MENÚ DE DESARROLLADOR", 880 + ox, 116 + oy, 20, {1, 0.9, 0.3}, "center", 350)
    if cur then
      local m, changed = U.cycle(C.settings.mod, mods, 884 + ox, 188 + oy, 342, "Mod que estás editando")
      C.settings.mod = m
      if changed then leave = function() D.theme = Theme.new("dev") end end
    else
      U.label("No hay ningún mod. Crea uno en 'Mods' para desbloquear los editores.", 884 + ox, 170 + oy, 17, {1, 0.8, 0.4}, 342, "center")
    end
    U.label(tools[sel][3], 884 + ox, 248 + oy, 21, nil, 342, "center")
    if U.button("Abrir  (Enter)", 930 + ox, 336 + oy, 250, 52, {color = U.colors.ok, size = 22}) then leave = function() openTool(sel) end end
    if U.button("Carpeta del juego", 930 + ox, 404 + oy, 250, 40) then C.openFolder("mods") end
    if U.button("Volver (Tab / Esc)", 930 + ox, 458 + oy, 250, 40) then leave = function() C.save() C.switch("menu") end end
    U.label("F1: API completa del juego", 860 + ox, 534 + oy, 17, {0.6, 0.9, 1}, 390, "center")
    U.label(love.filesystem.getSaveDirectory(), 860 + ox, 562 + oy, 13, {1, 1, 1, 0.8}, 390, "center")
    g.pop()
  end})
  if leave then leave() end
end
function D.keypressed(k)
  if k == "up" then sel = (sel - 2) % #tools + 1 C.sfx("scroll")
  elseif k == "down" then sel = sel % #tools + 1 C.sfx("scroll")
  elseif k == "return" then openTool(sel)
  elseif k == "escape" then C.save() C.switch("menu") end
end
function D.wheelmoved(y) if y ~= 0 then sel = math.max(1, math.min(#tools, sel - y)) C.sfx("scroll") end end
return D
