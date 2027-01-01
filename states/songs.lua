local C = require("src.core")
local Theme = require("src.theme")
local S = {}
local g = love.graphics
local sel, diff = 1, 2
local bg = {0.6, 0.4, 0.9}
local NAMES = {Facil = {0.55, 1, 0.45}, Normal = {1, 0.9, 0.3}, Dificil = {1, 0.38, 0.45}}

local function songs() return C.content.songs end
local counts = {}
local function noteCount(s, d)
  local key = s.dir .. d
  if not counts[key] then
    local types = require("src.notetypes").load(s.mod)
    local n = 0
    for _, note in ipairs(C.content.chart(s, d).notes) do
      if note.lane >= 4 and not (types[note.type] and types[note.type].avoid) then n = n + 1 end
    end
    counts[key] = n
  end
  return counts[key]
end
local function start()
  local s = songs()[sel]
  if not s then return end
  C.sfx("confirm")
  C.switch("play", {song = s, diff = s.difficulties[math.min(diff, #s.difficulties)]})
end
local function preview()
  love.audio.stop()
  local s = songs()[sel]
  if s and C.exists(s.dir .. "/inst.ogg") then
    local ok, src = pcall(love.audio.newSource, s.dir .. "/inst.ogg", "stream")
    if ok then src:setVolume(C.settings.music * 0.7) src:setLooping(true) src:play() end
  end
end
local function move(d)
  if #songs() == 0 then return end
  sel = (sel - 1 + d) % #songs() + 1 C.sfx("scroll") preview()
end

function S.enter()
  counts = {}
  C.content.refresh() sel = math.max(1, math.min(sel, #songs())) S.y = sel
  S.theme = Theme.new("songs")
  if not S.theme.cfg.music then preview() end
end
function S.update(dt)
  S.y = S.y + (sel - S.y) * math.min(1, dt * 10)
  S.theme:update(dt, sel, songs()[sel] and songs()[sel].name)
  local c = songs()[sel] and songs()[sel].color or {0.6, 0.4, 0.9}
  for i = 1, 3 do bg[i] = bg[i] + (c[i] - bg[i]) * math.min(1, dt * 5) end
end
function S.draw()
  local U = C.ui
  if U.clicked(0, 0, C.W, C.H, 2) then C.switch("menu") return end
  local s = songs()[sel]
  local th = S.theme
  local tint = th.cfg.bg.color
  th:background({bg[1] * tint[1], bg[2] * tint[2], bg[3] * tint[3]}, sel)
  th:draw("back")
  for i, song in ipairs(songs()) do
    local on = i == sel
    local x, y, w = th:itemPos(i, S.y, song.name, th.cfg.list.scale)
    if y > -110 and y < C.H + 90 then
      local rx, ry, rw, rh = th:item(i, S.y, song.name, on and 1 or 0, {on = on})
      if song.mod then C.gfx.hud("mod: " .. song.mod, rx + 14, ry + rh - 4, 18, {1, 0.9, 0.5, on and 1 or 0.6}) end
      if U.clicked(rx, ry, math.max(300, rw), rh) then
        if on then start() return end
        move(i - sel)
      end
    end
  end
  if not s then th:draw("front") C.gfx.text("No hay canciones", C.W / 2, 300, 0.9, nil, "center") return end
  diff = math.max(1, math.min(diff, #s.difficulties))
  local d = s.difficulties[diff]
  local best = C.settings.scores[(s.mod or "") .. "/" .. s.id .. "/" .. d]
  th:draw("front", {
    help = function()
      g.setColor(0, 0, 0, 0.75) g.rectangle("fill", 0, C.H - 40, C.W, 40) g.setColor(1, 1, 1)
      C.gfx.hud("Arriba/Abajo: canción  ·  Izq/Der: dificultad  ·  Enter o clic: jugar  ·  Esc o clic derecho: volver", 0, C.H - 31, 17, nil, "center")
    end,
    score = function(e)
      local ox, oy = e.x or 0, e.y or 0
      g.setColor(0, 0, 0, 0.6) g.rectangle("fill", 836, 0, 444, 176) g.setColor(1, 1, 1)
      C.gfx.hud("MEJOR: " .. (best and best.score or 0), 0, 12, 36, nil, "right", C.W - 18)
      C.gfx.hud(best and (best.acc .. "%  " .. (best.rank or "")) or "SIN RÉCORD", 0, 58, 22, nil, "right", C.W - 18)
      C.gfx.hud("BPM " .. tostring(s.bpm or "?") .. "  ·  " .. noteCount(s, d) .. " notas", 0, 88, 18, {0.8, 0.8, 0.9}, "right", C.W - 18)
      C.gfx.hud("<", 850, 128, 34, nil, "center", 40)
      C.gfx.hud(d:upper(), 890, 128, 34, NAMES[d], "center", 336)
      C.gfx.hud(">", 1226, 128, 34, nil, "center", 40)
      if U.clicked(840 + ox, 118 + oy, 70, 56) then diff = (diff - 2) % #s.difficulties + 1 C.sfx("scroll") end
      if U.clicked(1206 + ox, 118 + oy, 74, 56) then diff = diff % #s.difficulties + 1 C.sfx("scroll") end
    end})
end
function S.keypressed(k)
  if k == "up" then move(-1) elseif k == "down" then move(1)
  elseif k == "left" then diff = math.max(1, diff - 1) C.sfx("scroll")
  elseif k == "right" then diff = diff + 1 C.sfx("scroll")
  elseif k == "return" then start()
  elseif k == "escape" then C.switch("menu") end
end
function S.wheelmoved(y) move(y > 0 and -1 or 1) end
return S
