-- Marcadores del juego, compartidos por la partida y el editor de HUD.
local C = require("src.core")
local H = {}
local g = love.graphics

H.order = {"rating", "judge", "score", "time", "name"}
H.titles = {rating = "Rating y combo", judge = "Contador de juicios", score = "Puntuación", time = "Barra de tiempo", name = "Nombre de canción"}
H.formats = {
  score = "Puntos: {score} | Fallos: {misses} | Rating: {rank} ({acc}%) - {fc}",
  judge = "Sicks: {sick}\nGoods: {good}\nBads: {bad}\nShits: {shit}\nCombo: {combo}\nMáximo: {maxcombo}",
  name = "{song} - {diff}",
  time = "{song}  {time}",
}
H.vars = {"score", "misses", "acc", "rank", "fc", "combo", "maxcombo", "sick", "good", "bad", "shit", "song", "diff", "time"}
H.sample = {score = 12345, misses = 2, acc = "98.20", rank = "S", fc = "SDCB", combo = 123, maxcombo = 140, sick = 120, good = 3, bad = 1, shit = 0, song = "Canción", diff = "DIFICIL", time = "1:12"}
function H.format(fmt, vars) return (tostring(fmt):gsub("{(%w+)}", function(k) local v = vars[k] if v ~= nil then return tostring(v) end end)) end

function H.element(k)
  local e = {x = 0, y = 0, scale = 1, show = true, alpha = 1}
  if k ~= "rating" then e.format, e.color = H.formats[k], {1, 1, 1} end
  if k == "time" then e.w, e.h, e.fill, e.back = 400, 20, {1, 1, 1}, {0.45, 0.45, 0.48} end
  return e
end
function H.defaults()
  local d = {underlay = 0, custom = {}}
  for _, k in ipairs(H.order) do d[k] = H.element(k) end
  return d
end
function H.load(mod)
  local d = H.defaults()
  local over = mod and C.readJSON("mods/" .. mod .. "/hud.json")
  if type(over) == "table" then
    d.underlay = tonumber(over.underlay) or 0
    for _, k in ipairs(H.order) do
      for key, v in pairs(type(over[k]) == "table" and over[k] or {}) do d[k][key] = v end
    end
    for _, c in ipairs(type(over.custom) == "table" and over.custom or {}) do d.custom[#d.custom+1] = c end
  end
  return d
end

local function scaled(e, ax, ay, fn)
  g.push() g.translate(ax + e.x, ay + e.y) g.scale(e.scale) fn() g.pop()
end
-- posición de cada elemento (rectángulo en pantalla), para arrastrarlo en el editor
function H.rect(cfg, k, barY, barH)
  local e = cfg[k]
  local ty = C.settings.downscroll and C.H - 34 or 12
  local r = ({
    rating = {C.settings.middlescroll and 250 or 640, 270, -110, -50, 220, 240},
    judge = {34, 296, 0, 0, 130, 130},
    score = {C.W / 2, barY + barH + 2, -340, 0, 680, 28},
    time = {C.W / 2, ty, -204, 0, 408, 24},
    name = {12, C.H - 28, 0, 0, 260, 24},
  })[k]
  return r[1] + e.x + r[3] * e.scale, r[2] + e.y + r[4] * e.scale, r[5] * e.scale, r[6] * e.scale, r[1], r[2]
end

-- info = {vars, barY, barH, progress}; devuelve los rectángulos de los elementos propios
function H.draw(cfg, info)
  local v = info.vars
  local function col(e) local c = e.color or {1, 1, 1} return {c[1], c[2], c[3], e.alpha or 1} end
  local function at(k, fn)
    local e = cfg[k]
    if not e.show then return end
    local _, _, _, _, ax, ay = H.rect(cfg, k, info.barY, info.barH)
    scaled(e, ax, ay, function() fn(e) end)
  end
  at("score", function(e) C.gfx.hud(H.format(e.format, v), -640, 0, 18, col(e), "center", 1280) end)
  at("judge", function(e) C.gfx.hud(H.format(e.format, v), 0, 0, 17, col(e)) end)
  at("name", function(e) C.gfx.hud(H.format(e.format, v), 0, 0, 16, col(e)) end)
  if info.progress then
    at("time", function(e)
      local w, h = e.w or 400, e.h or 20
      local a = e.alpha or 1
      g.setColor(0, 0, 0, a) g.rectangle("fill", -w / 2, 0, w, h)
      local b, f = e.back or {0.45, 0.45, 0.48}, e.fill or {1, 1, 1}
      g.setColor(b[1], b[2], b[3], a) g.rectangle("fill", -w / 2 + 4, 4, w - 8, h - 8)
      g.setColor(f[1], f[2], f[3], a) g.rectangle("fill", -w / 2 + 4, 4, (w - 8) * info.progress, h - 8)
      g.setColor(1, 1, 1)
      C.gfx.hud(H.format(e.format, v), -w / 2, (h - 22) / 2, 17, col(e), "center", w)
    end)
  end
  local rects = {}
  for i, e in ipairs(cfg.custom or {}) do
    if e.show ~= false then
      if e.type == "image" then
        local path = C.content.resolve(info.mod, e.image)
        local img = path and C.gfx.image(path)
        if img then
          local w, h = img:getWidth() * (e.scale or 1), img:getHeight() * (e.scale or 1)
          g.setColor(col(e)) g.draw(img, e.x - w / 2, e.y - h / 2, 0, e.scale or 1, e.scale or 1) g.setColor(1, 1, 1)
          rects[i] = {e.x - w / 2, e.y - h / 2, w, h}
        end
      else
        local text = H.format(e.format or "", v)
        local _, lines = text:gsub("\n", "")
        local w, h = 700, 24 * (lines + 1)
        g.push() g.translate(e.x, e.y) g.scale(e.scale or 1)
        C.gfx.hud(text, -w / 2, -h / 2, 20, col(e), "center", w)
        g.pop()
        local bw = math.max(80, math.min(w, #text * 11 / (lines + 1))) * (e.scale or 1)
        rects[i] = {e.x - bw / 2, e.y - h * (e.scale or 1) / 2, bw, h * (e.scale or 1)}
      end
    end
  end
  return rects
end
return H
