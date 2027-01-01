-- Pantalla de título: logo que salta al ritmo y "Pulsa Enter".
local C = require("src.core")
local T = {}
local g = love.graphics
local BPM = 102

function T.enter() T.t, T.go, T.beat = 0, nil, 0 end
local function start()
  if T.go then return end
  T.go = 0
  C.sfx("confirm")
end
function T.update(dt)
  T.t = T.t + dt
  if T.go then
    T.go = T.go + dt
    if T.go > 0.8 then C.switch("menu") end
  end
end
function T.draw()
  local mod = C.content.current()
  local bg = C.gfx.image(C.content.resolve(mod, "assets/ui/menu.png"))
  g.setColor(0.36, 0.27, 0.72)
  if bg then C.gfx.cover(bg, 1.1, math.sin(T.t * 0.25) * 30, 0) end
  local beat = (T.t * BPM / 60) % 1
  local pulse = 1 + math.max(0, 1 - beat * 3) * 0.05
  local logo = C.gfx.image(C.content.resolve(mod, "assets/ui/logo.png"))
  if logo then
    local s = math.min(1, 1040 / logo:getWidth()) * pulse
    g.setColor(1, 1, 1)
    g.draw(logo, C.W / 2, 292, math.sin(T.t * BPM / 60 * math.pi) * 0.012, s, s, logo:getWidth() / 2, logo:getHeight() / 2)
  end
  local lit = T.go and math.floor(T.go * 16) % 2 == 0 or (not T.go and math.floor(T.t * BPM / 60) % 2 == 0)
  local pw = C.gfx.textWidth("Pulsa Enter", 0.95)
  C.gfx.plate(C.W / 2 - pw / 2 - 40, 566, pw + 80, 104, lit)
  C.gfx.text("Pulsa Enter", C.W / 2, 556, 0.95, {1, 1, 1}, "center", {sel = lit})
  if T.go then g.setColor(1, 1, 1, math.max(0, 0.9 - T.go * 2)) g.rectangle("fill", 0, 0, C.W, C.H) end
  g.setColor(1, 1, 1)
  if C.ui.clicked(0, 0, C.W, C.H) then start() end
end
function T.keypressed(k)
  if k == "return" or k == "kpenter" or k == "space" then start()
  elseif k == "escape" then love.event.quit() end
end
return T
