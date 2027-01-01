local C = require("src.core")
local H = {}
local g = love.graphics
local S

local function dir() return "mods/" .. S.mod .. "/healthbar" end
local function reload() C.gfx.clear() S.hb = C.gfx.loadHealthbar(S.mod) end
local function ensure()
  if not C.exists(dir() .. "/healthbar.json") then
    for _, f in ipairs({"healthbar.json", "frame.png", "fill.png"}) do C.writeFile(dir() .. "/" .. f, love.filesystem.read("assets/healthbar/" .. f)) end
  end
end
local function save() ensure() C.writeJSON(dir() .. "/healthbar.json", S.hb.cfg) end
function H.enter() S = {mod = C.content.current(), hp = 0.5, anim = true, t = 0} reload() end
function H.update(dt) S.t = S.t + dt if S.anim then S.hp = 0.5 + math.sin(S.t) * 0.45 end end
function H.draw()
  local U = C.ui
  C.ui.editorBg()
  U.header("Editor de barra de vida")
  C.gfx.cover(C.gfx.image("base/images/pradera.png"), 1, 0, 0)
  g.setColor(0.07, 0.05, 0.12, 0.6) g.rectangle("fill", 0, 0, C.W, C.H) g.setColor(1, 1, 1)
  U.header("Editor de barra de vida")
  C.gfx.drawHealthbar(S.hp, 110, 0)
  local cfg = S.hb.cfg
  S.anim = U.toggle("Animar", S.anim, 510, 210, 260)
  if not S.anim then S.hp = U.number("hp", S.hp, 510, 270, 260, "Vida", 0.05, 0, 1) end
  local sv, sc = U.number("hbslice", C.gfx.barSlice(cfg, S.hb.frame), 820, 210, 260, "Extremos sin estirar (px)", 2, 0, math.floor(S.hb.frame:getWidth() / 2) - 1)
  if sc then cfg.slice = sv save() end
  local function num(key, label, x, y, step, min, max, default)
    local v, c = U.number("hb" .. key, cfg[key] or default, x, y, 260, label, step, min, max)
    if c then cfg[key] = v save() end
  end
  num("width", "Ancho", 200, 350, 10, 100, 1200, 620)
  num("height", "Alto", 510, 350, 2, 10, 160, 26)
  num("y", "Posición Y", 820, 350, 4, 0, 700, 628)
  for i, side in ipairs({{"left", "Color rival"}, {"right", "Color jugador"}}) do
    local y = 390 + i * 70
    cfg[side[1]] = cfg[side[1]] or {1, 1, 1}
    for j, ch in ipairs({"R", "G", "B"}) do
      local v, c = U.number(side[1] .. ch, cfg[side[1]][j], 200 + (j - 1) * 270, y, 250, side[2] .. " " .. ch, 0.05, 0, 1)
      if c then cfg[side[1]][j] = v save() end
    end
    g.setColor(cfg[side[1]]) g.rectangle("fill", 1020, y, 60, 30, 6) g.setColor(1, 1, 1)
  end
  U.label("Arrastra un PNG: si el nombre contiene 'frame' o 'marco' será el marco; en otro caso, el relleno blanco (máscara).\nEl relleno solo define la forma: el juego lo tiñe con los colores. Al estirar, los extremos conservan su forma.", 60, 610, 16, nil, 1160, "center")
  if U.button("Restaurar original", 510, 680, 260, 32) then
    for _, f in ipairs({"healthbar.json", "frame.png", "fill.png"}) do love.filesystem.remove(dir() .. "/" .. f) end
    reload()
  end
end
function H.filedropped(name, data)
  if not name:lower():match("%.png$") then C.toast("Solo .png") return end
  ensure()
  local f = (name:lower():match("frame") or name:lower():match("marco")) and "frame.png" or "fill.png"
  C.writeFile(dir() .. "/" .. f, data)
  reload()
  if f == "frame.png" then S.hb.cfg.slice = nil save() end -- imagen nueva: corte automático
  C.toast("Guardado " .. f)
end
function H.keypressed(k) if k == "escape" then C.switch("dev") end end
return H
