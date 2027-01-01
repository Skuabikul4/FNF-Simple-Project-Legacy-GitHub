local C = require("src.core")
local Theme = require("src.theme")
local O = {}
local g = love.graphics
local waiting, rows
local sel, scroll = 2, 2

local function build()
  local s = C.settings
  local function head(t) return {head = t} end
  local function tog(key, name, help) return {name = name, help = help, value = function() return s[key] and "SÍ" or "NO" end, change = function() s[key] = not s[key] end} end
  local function num(key, name, step, min, max, fmt, help)
    return {name = name, help = help, value = function() return fmt and fmt(s[key]) or string.format("%g", s[key]) end,
      change = function(d) s[key] = math.max(min, math.min(max, math.floor((s[key] + d * step) * 100 + 0.5) / 100)) end}
  end
  local function pct(v) return math.floor(v * 100 + 0.5) .. "%" end
  rows = {head("Jugabilidad"),
    tog("downscroll", "Downscroll", "Las notas bajan en vez de subir."),
    tog("middlescroll", "Middlescroll", "Tus notas en el centro."),
    tog("zoomSkipNotes", "Notas sin zoom", "El bop y los zooms no afectan a las notas."),
    tog("modchart", "Modchart", "Las flechas se mueven en las canciones que lo usan."),
    tog("ghost", "Ghost tapping", "Pulsar sin nota no cuenta como fallo."),
    tog("botplay", "Botplay", "El juego toca solo (no guarda récord)."),
    tog("practice", "Práctica", "No pierdes vida."),
    num("scrollMult", "Velocidad", 0.1, 0.5, 3, function(v) return "x" .. v end, "Multiplica la velocidad de las notas."),
    num("offset", "Offset", 5, -500, 500, function(v) return v .. " ms" end, "Si las notas van adelantadas, súbelo."),
    head("Controles")}
  local dirs = {"Izquierda", "Abajo", "Arriba", "Derecha"}
  for _, set in ipairs({{"keys", ""}, {"keysAlt", " 2"}}) do
    for i = 1, 4 do
      rows[#rows+1] = {name = dirs[i] .. set[2], help = "Enter o clic y pulsa la tecla nueva.", bind = {set[1], i},
        value = function() return s[set[1]][i]:upper() end, change = function() waiting = {set[1], i} end}
    end
  end
  local list = C.gfx.shaderList()
  table.insert(list, 1, "ninguno")
  for _, r in ipairs({head("Audio y vídeo"),
    num("music", "Música", 0.1, 0, 1, pct), num("sfx", "Efectos", 0.1, 0, 1, pct),
    tog("shaders", "Shaders", "Activa los efectos de pantalla."),
    {name = "Shader global", help = "Filtro para menú y partidas.", value = function() return s.postfx end,
      change = function(d) local i = 1 for k, v in ipairs(list) do if v == s.postfx then i = k end end s.postfx = list[(i - 1 + d) % #list + 1] end},
    num("postfxIntensity", "Intensidad", 0.1, 0, 1, pct),
    {name = "Pantalla completa", value = function() return s.fullscreen and "SÍ" or "NO" end,
      change = function() s.fullscreen = not s.fullscreen love.window.setFullscreen(s.fullscreen) end},
    tog("fps", "Mostrar FPS"),
    {name = "Volver", value = function() return "" end, change = function() C.save() C.switch("menu") end, action = true}}) do rows[#rows+1] = r end
end

local function move(d)
  repeat sel = (sel - 1 + d) % #rows + 1 until not rows[sel].head
  C.sfx("scroll")
end
local function change(d)
  local r = rows[sel]
  C.sfx("scroll")
  r.change(d)
end

function O.enter() O.theme = Theme.new("options") waiting = nil build() sel = math.max(2, math.min(sel, #rows)) scroll = sel end
function O.update(dt) scroll = scroll + (sel - scroll) * math.min(1, dt * 14) O.theme:update(dt, sel, rows[sel].name) end
function O.draw()
  local U = C.ui
  local th = O.theme
  local L = th.cfg.list
  th:background(nil, 2)
  th:draw("back")
  local picked
  for i, r in ipairs(rows) do
    local o = i - scroll
    local _, y = th:itemPos(i, scroll, "A", L.scale)
    if y > 0 and y < C.H - 40 then
      local a = math.max(0.3, 1 - math.abs(o) * 0.2)
      if r.head then
        C.gfx.text(r.head, C.W / 2, y - 62 * 0.8, 0.8, {1, 0.9, 0.3, a}, "center")
      else
        local on = i == sel
        th:item(i, scroll, r.name, on and 1 or 0, {on = on, alpha = on and 1 or a * L.dim})
        local v = r.value()
        if waiting and on then v = "..." end
        if not r.action then
          local sc = on and L.selScale or L.scale
          C.gfx.text(on and ("< " .. v .. " >") or v, L.valueX, y - 62 * sc, sc, on and {1, 1, 1} or {1, 1, 1, a * L.dim}, "right", {sel = on})
        end
        if U.click and U.click.y >= y - 45 and U.click.y < y + 47 and U.clicked(60, y - 45, C.W - 120, 92) then picked = i end
      end
    end
  end
  local r = rows[sel]
  th:draw("front", {help = function()
    g.setColor(0, 0, 0, 0.75) g.rectangle("fill", 0, C.H - 74, C.W, 74) g.setColor(1, 1, 1)
    C.gfx.hud(waiting and "Pulsa la tecla nueva (Esc cancela)" or (r.help or ""), 0, C.H - 64, 22, nil, "center")
    C.gfx.hud("Flechas: moverse y cambiar  ·  Esc o clic derecho: guardar y volver", 0, C.H - 32, 16, {0.75, 0.75, 0.85}, "center")
  end})
  if U.clicked(0, 0, C.W, C.H, 2) then waiting = nil C.save() C.switch("menu") return end
  if picked then
    local mx = C.mouse()
    if picked ~= sel then sel = picked C.sfx("scroll")
    else change((rows[picked].bind or mx > C.W * 0.75) and 1 or (mx > C.W / 2 and -1 or 1)) end
  end
end
function O.keypressed(k)
  if waiting then
    if k ~= "escape" then C.settings[waiting[1]][waiting[2]] = k C.sfx("confirm") end
    waiting = nil
    return
  end
  if k == "escape" then C.save() C.switch("menu")
  elseif k == "up" then move(-1)
  elseif k == "down" then move(1)
  elseif k == "left" and not rows[sel].bind and not rows[sel].action then change(-1)
  elseif k == "right" and not rows[sel].bind and not rows[sel].action then change(1)
  elseif k == "return" or k == "space" then change(1) end
end
function O.wheelmoved(y) if y ~= 0 and not waiting then move(y > 0 and -1 or 1) end end
return O
