local C = require("src.core")
local Theme = require("src.theme")
local M = {}
local g = love.graphics
local items = 4 -- jugar, infinito, opciones, salir (los nombres se cambian en el tema)
local sel, chosen, timer, grow = 1, nil, 0, {}

local function label(i) return M.theme.cfg.list.labels[i] or "" end

local function go(i)
  if chosen then return end
  sel, chosen, timer = i, i, 0.75
  M.theme:call("onConfirm", i, label(i))
  C.sfx("confirm")
end

function M.enter() C.content.refresh() chosen = nil M.theme = Theme.new("menu") end
function M.update(dt)
  M.theme:update(dt, sel, label(sel))
  for i = 1, items do grow[i] = (grow[i] or 0) + ((i == sel and 1 or 0) - (grow[i] or 0)) * math.min(1, dt * 14) end
  if not chosen then return end
  timer = timer - dt
  if timer <= 0 then
    local i = chosen
    chosen = nil
    M.theme:call("onLeave", i)
    if i == 1 then C.switch("songs")
    elseif i == 2 then C.switch("play", {infinite = true})
    elseif i == 3 then C.switch("options")
    else love.event.quit() end
  end
end
function M.draw()
  local th = M.theme
  local flick = chosen and math.floor(C.time * 9) % 2 == 0
  th:background(nil, sel, flick and {1, 0.3, 0.64})
  th:draw("back")
  local mx, my = C.mouse()
  for i = 1, items do
    local slide = (chosen and i ~= chosen) and (0.75 - timer) ^ 2 * 2600 * (i % 2 == 0 and 1 or -1) or 0
    local opts = {on = i == sel, slide = slide}
    if chosen and i ~= chosen then opts.alpha = math.max(0, timer * 2) end
    if chosen == i then opts.lit = math.floor(C.time * 16) % 2 == 0 end
    local x, y, w, h = th:item(i, sel, label(i), grow[i] or 0, opts)
    if not chosen and C.ui.hover(x - 20, y, w + 40, h) and (M.lx ~= mx or M.ly ~= my) then sel = i end
    if C.ui.clicked(x - 20, y, w + 40, h) then go(i) end
  end
  M.lx, M.ly = mx, my
  th:draw("front")
end
function M.keypressed(k)
  if chosen then return end
  if k == "up" then sel = (sel - 2) % items + 1 C.sfx("scroll")
  elseif k == "down" then sel = sel % items + 1 C.sfx("scroll")
  elseif k == "return" or k == "space" then go(sel) end
end
return M
