local C = require("src.core")
local Script = require("src.script")
local Tempo = require("src.tempo")
local Hud = require("src.hud")
local Theme = require("src.theme")
local Mods = require("src.modchart")
local Types = require("src.notetypes")
local P = {}
local g = love.graphics
local S -- estado de la partida

local windows = {{"Sick", 45, 350, 1, {0.45, 0.95, 1}}, {"Good", 90, 200, 0.75, {0.45, 1, 0.5}}, {"Bad", 135, 100, 0.45, {1, 0.85, 0.35}}, {"Shit", 167, 50, 0.2, {1, 0.4, 0.4}}}
local HIT = 167

local function strumX(lane)
  local d, player = lane % 4, lane >= 4
  if C.settings.middlescroll then
    if player then return C.W / 2 - 168 + d * 112 end
    return (d < 2 and 90 + d * 100 or C.W - 190 + (d - 2) * 100)
  end
  return (player and 764 or 180) + d * 112
end
local function strumY() return C.settings.downscroll and 590 or 110 end

---------------------------------------------------------------- tiempo
local function beatAt(ms) return Tempo.beatAt(S.tempo, ms) end

---------------------------------------------------------------- utilidades de eventos
-- número de un parámetro; vacío o no válido = def
local function num(v, def)
  if type(v) == "number" then return v end
  if type(v) == "string" then v = tonumber((v:gsub(",", "."))) if v then return v end end
  return def
end
local function truthy(v) return v == true or v == "true" or v == "si" or v == "sí" end
local EASE = {
  lineal = function(x) return x end,
  suave = function(x) return x * x * (3 - 2 * x) end,
  entrada = function(x) return x * x * x end,
  salida = function(x) return 1 - (1 - x) ^ 3 end,
  rebote = function(x) local y = x - 1 return 1 + 2.7 * y * y * y + 1.7 * y * y end,
}
-- cambia un valor poco a poco; una transición nueva sobre lo mismo sustituye a la anterior
local function tween(key, from, to, duration, ease, set)
  if not duration or duration <= 0 or S.skipping then S.tweens[key] = nil set(to) return end
  S.tweens[key] = {from = from, to = to, t = 0, d = duration, ease = EASE[ease] or EASE.suave, set = set}
end

---------------------------------------------------------------- API de scripts
local function makeAPI()
  local api = {}
  local function obj(id) return S.objects[id] end
  function api.debugPrint(...) C.toast(table.concat({...}, " ")) end
  function api.addSprite(id, image, x, y, frames, fps, layer, cols)
    local path = C.content.resolve(S.mod, image) or C.content.resolve(S.mod, "images/" .. tostring(image))
    local strip = C.gfx.strip(path, frames or 1, fps or 0, cols)
    if not strip then C.toast("No existe la imagen " .. tostring(image)) return false end
    if not S.objects[id] then S.order[#S.order+1] = id end
    S.objects[id] = {strip = strip, x = x or 0, y = y or 0, scale = 1, alpha = 1, angle = 0, t = 0, layer = layer or "back", visible = true, loop = true}
    return true
  end
  function api.addSpritemap(id, image, anim, x, y, fps, layer)
    local path = C.content.resolve(S.mod, image) or C.content.resolve(S.mod, "images/" .. tostring(image))
    local strip = C.gfx.atlasAnim(path, tostring(anim), fps)
    if not strip then C.toast("No existe la animación " .. tostring(anim) .. " en " .. tostring(image)) return false end
    if not S.objects[id] then S.order[#S.order+1] = id end
    S.objects[id] = {strip = strip, x = x or 0, y = y or 0, scale = 1, alpha = 1, angle = 0, t = 0, layer = layer or "back", visible = true, loop = true}
    return true
  end
  function api.addText(id, text, x, y, size)
    if not S.objects[id] then S.order[#S.order+1] = id end
    S.objects[id] = {text = tostring(text), x = x or 0, y = y or 0, scale = size or 0.5, alpha = 1, angle = 0, t = 0, layer = "hud", visible = true}
  end
  function api.setText(id, text) if obj(id) then obj(id).text = tostring(text) end end
  local props = {x = true, y = true, scale = true, alpha = true, angle = true, visible = true, layer = true, loop = true, scaleX = true}
  function api.setSprite(id, prop, value) if obj(id) and props[prop] then obj(id)[prop] = value end end
  function api.getSprite(id, prop) return obj(id) and obj(id)[prop] end
  function api.playSprite(id) if obj(id) then obj(id).t = 0 end end
  function api.removeSprite(id) S.objects[id] = nil for i, v in ipairs(S.order) do if v == id then table.remove(S.order, i) break end end end
  function api.setBackground(image, duration)
    local p = C.content.resolve(S.mod, image) or C.content.resolve(S.mod, "images/" .. tostring(image))
    local img = p and C.gfx.image(p)
    if not img then return end
    local d = num(duration, 0)
    if d > 0 and not S.skipping and S.bg then
      S.oldBg, S.bgAlpha = S.bg, 0
      tween("bg", 0, 1, d, "lineal", function(v) S.bgAlpha = v if v >= 1 then S.oldBg = nil end end)
    else S.oldBg, S.bgAlpha, S.tweens.bg = nil, 1, nil end
    S.bg = img
  end
  function api.shader(name, intensity, duration, fadeIn, fadeOut)
    if not name then return end
    local i = num(intensity, 1)
    if i <= 0 then C.fx[name] = nil return end
    local d, fi, fo = num(duration), num(fadeIn, 0), num(fadeOut, 0)
    if S.skipping then fi = 0 end
    C.fx[name] = {i = fi > 0 and 0 or i, base = i, t = (d and d > 0) and d or nil, fadeIn = fi, fadeOut = fo, age = 0}
  end
  -- todos los parámetros extra son opcionales: vacío = comportamiento de siempre
  function api.cameraZoom(amount, hudAmount, decay)
    if S.skipping then return end
    local a = num(amount, 0.03)
    S.zoom = S.zoom + a
    S.hudZoom = S.hudZoom + num(hudAmount, a / 2)
    S.zoomDecay = math.max(0.05, num(decay, 1))
  end
  function api.setZoom(zoom, duration, ease, hudZoom)
    tween("zoom", S.baseZoom, math.max(0.3, math.min(3, num(zoom, 1))), num(duration, 0), ease, function(v) S.baseZoom = v end)
    local h = num(hudZoom)
    if h then tween("hudzoom", S.hudBase, math.max(0.3, math.min(3, h)), num(duration, 0), ease, function(v) S.hudBase = v end) end
  end
  function api.shake(intensity, duration, hudIntensity, axis, fade)
    if S.skipping then return end
    local i, d = num(intensity, 8), num(duration, 0.3)
    S.shake = {i = i, hud = num(hudIntensity, i), t = d, d = d, axis = axis, fade = truthy(fade)}
  end
  function api.flash(color, duration, opacity, layer, mode)
    if S.skipping then return end
    local d = math.max(0.01, num(duration, 0.4))
    if not color or color == "" then color = "#FFFFFF" end
    S.flash = {c = C.gfx.hex(color), t = d, d = d, a = math.max(0, math.min(1, num(opacity, 0.8))), layer = layer, mode = mode}
  end
  function api.popup(text, duration, x, y, size, color, effect)
    if S.skipping then return end
    local d = num(duration, 1.5)
    S.popup = {text = tostring(text), t = d, d = d, x = num(x, C.W / 2), y = num(y, 380), size = num(size, 0.85),
      color = (color and color ~= "") and C.gfx.hex(color) or {1, 0.9, 0.35}, effect = effect}
  end
  function api.setBopRate(rate, kind, intensity, hudIntensity, offset)
    local i = num(intensity, 1)
    S.bop = {rate = num(rate, 4), type = (kind and kind ~= "") and kind or "Beats", i = i, hud = num(hudIntensity, i / 2), offset = num(offset, 0)}
  end
  function api.setSpeed(speed, duration, ease, mode)
    local v = num(speed)
    if not v then return end
    if mode == "multiplicar" then v = S.baseSpeed * v end
    v = math.max(0.3, math.min(8, v))
    local d = num(duration)
    if S.skipping then d = 0 end
    S.speedTarget, S.tweens.speed = nil, nil
    if not d then S.speedTarget = v else tween("speed", S.speed, v, d, ease, function(x) S.speed = x end) end
  end
  function api.tweenSprite(id, prop, value, duration, ease)
    local o, v = obj(id), num(value)
    if o and v and (prop == "x" or prop == "y" or prop == "scale" or prop == "alpha" or prop == "angle") then
      tween("obj." .. tostring(id) .. "." .. prop, o[prop] or 0, v, num(duration, 0), ease, function(x) o[prop] = x end)
    end
  end
  ---- modchart
  function api.setMod(name, value, duration, ease, target)
    if not C.settings.modchart then return false end
    local d = Mods.defs[name]
    if not d then C.toast("Modificador desconocido: " .. tostring(name)) return false end
    local v, dur = num(value, d[1]), num(duration, 0)
    for _, lane in ipairs(Mods.lanes(target)) do
      tween("mc." .. lane .. "." .. name, S.mc[lane][name], v, dur, ease, function(x) S.mc[lane][name] = x end)
    end
    return true
  end
  function api.getMod(name, lane) local m = S.mc[math.floor(num(lane, 4)) % 8] return m[name] end
  function api.resetMods(duration, ease, target)
    for name in pairs(Mods.defs) do api.setMod(name, nil, duration, ease, target) end
  end
  function api.setStrum(lane, prop, value, duration, ease) return api.setMod(prop, value, duration, ease, num(lane, 4)) end
  -- intercambia dos flechas de sitio (0-7)
  function api.swapStrums(a, b, duration, ease)
    a, b = math.floor(num(a, 4)) % 8, math.floor(num(b, 5)) % 8
    api.setMod("x", strumX(b) - strumX(a), duration, ease, a)
    api.setMod("x", strumX(a) - strumX(b), duration, ease, b)
  end
  function api.noteType(name, avoid, damage, color) S.types[tostring(name)] = Types.make(tostring(name), avoid, damage, color) end
  function api.getHealth() return S.health end
  function api.setHealth(v) S.health = math.max(0, math.min(1, v)) end
  function api.addScore(v) S.score = S.score + math.floor(v) end
  function api.getScore() return S.score end
  function api.getCombo() return S.combo end
  function api.getMisses() return S.misses end
  function api.getTime() return S.time end
  function api.getBeat() return S.beat end
  function api.playSound(name)
    local p = C.content.resolve(S.mod, "sounds/" .. tostring(name) .. ".ogg")
    if C.muted then return end
    if p then local s = love.audio.newSource(p, "static") s:setVolume(C.settings.sfx) s:play() else C.sfx(name) end
  end
  return api
end

---------------------------------------------------------------- eventos
local function runEvent(e)
  local p, a = e.params or {}, S.api
  if e.name == "Bop Rate" then a.setBopRate(p.rate, p.type, p.intensity, p.hud, p.offset)
  elseif e.name == "Camera Zoom" then a.cameraZoom(p.amount, p.hud, p.decay)
  elseif e.name == "Set Zoom" then a.setZoom(p.zoom, p.duration, p.ease, p.hud)
  elseif e.name == "Flash" then a.flash(p.color, p.duration, p.opacity, p.layer, p.mode)
  elseif e.name == "Camera Shake" then a.shake(p.intensity, p.duration, p.hud, p.axis, p.fade)
  elseif e.name == "Scroll Speed" then a.setSpeed(p.speed, p.duration, p.ease, p.mode)
  elseif e.name == "Shader" then a.shader(p.shader, p.intensity, p.duration, p.fadeIn, p.fadeOut)
  elseif e.name == "Change Background" then a.setBackground(p.image, p.duration)
  elseif e.name == "Modchart" then
    if C.settings.modchart then a.setMod(p.mod or "drunk", p.value, p.duration, p.ease, p.target) end
  elseif e.name == "Modchart Reset" then
    if C.settings.modchart then a.resetMods(p.duration, p.ease, p.target) end
  elseif e.name == "Popup Text" then a.popup(p.text, p.duration, p.x, p.y, p.size, p.color, p.effect)
  elseif e.name == "Play Sprite" then
    if p.action == "mostrar" or p.action == "ocultar" then a.setSprite(p.id, "visible", p.action == "mostrar") else a.playSprite(p.id) end
    for _, key in ipairs({"x", "y", "scale", "alpha"}) do a.tweenSprite(p.id, key, p[key], p.duration, p.ease) end
  end
  local custom = S.custom[e.name]
  if custom then
    local v = {}
    for i = 1, 4 do
      local d = custom.params[i]
      if d then
        local x = p[d.name]
        if x == nil then x = d.default end
        if d.type == "bool" then v[i] = tostring(x) == "true"
        elseif d.type == "text" or d.type == "list" then v[i] = tostring(x)
        elseif d.type == "color" then v[i] = tostring(x)
        else v[i] = tonumber(x) or x end
      end
    end
    S.hooks.call("onEvent", e.name, v[1], v[2], v[3], v[4])
  else
    S.hooks.call("onEvent", e.custom or e.name, p.value1 or p.text or p.amount, p.value2)
  end
end

---------------------------------------------------------------- inicio
local function loadAudio(path)
  if path and C.exists(path) then
    local ok, s = pcall(love.audio.newSource, path, "static")
    if ok then return s end
    C.log("Audio no válido: " .. path)
  end
end

function P.enter(args)
  S = {args = args, infinite = args.infinite, time = 0, score = 0, combo = 0, maxCombo = 0, misses = 0, health = 0.5,
    hits = 0, judged = 0, acc = 0, zoom = 0, baseZoom = 1, hudZoom = 0, hudBase = 1, zoomDecay = 1, tweens = {}, bop = {rate = 4, type = "Beats", i = 1, hud = 0.5, offset = 0}, objects = {}, order = {},
    strums = {}, splashes = {}, ends = {}, custom = {}, held = {}, pops = {}, count = {Sick = 0, Good = 0, Bad = 0, Shit = 0}, nextEvent = 1, bumpHUD = 0, ratingT = 0, level = 1, pitch = 1, notes = {}, events = {}, tempo = {}}
  local mod, stage
  if S.infinite then
    mod = C.content.current()
    S.bpm, S.speed = 120, require("src.infinite").speed(1)
    S.name, S.diff = "Modo infinito", ""
    stage = C.content.stage(mod, "noche")
    S.inst = loadAudio("assets/sounds/infinite.ogg")
    S.inst:setLooping(true)
    S.loopLen = S.inst:getDuration() * 1000
    S.gen = require("src.infinite").new()
  else
    local song = args.song
    mod = song.mod
    local chart = args.chart or C.content.chart(song, args.diff)
    S.song, S.name, S.diff = song, song.name, args.diff
    S.bpm, S.speed = chart.bpm, chart.speed
    S.offset = song.offset or 0
    for _, n in ipairs(chart.notes) do
      if n.t >= (args.from or 0) then S.notes[#S.notes+1] = {t = n.t, lane = n.lane, len = n.len or 0, type = n.type} end
    end
    table.sort(S.notes, function(a, b) return a.t < b.t end)
    for _, e in ipairs(chart.events) do
      S.events[#S.events+1] = e
    end
    table.sort(S.events, function(a, b) return a.t < b.t end)
    stage = C.content.stage(mod, song.stage)
    if not args.preview then
      S.inst = loadAudio(song.dir .. "/inst.ogg")
      S.voices = loadAudio(song.dir .. "/voices.ogg")
    end
    local last = S.notes[#S.notes]
    S.length = S.inst and S.inst:getDuration() * 1000 or (last and last.t + last.len + 2000 or 5000)
  end
  S.offset = (S.offset or 0) + C.settings.offset
  S.tempo = Tempo.map(S.bpm, S.events)
  S.mod = mod
  S.mc = Mods.new()
  S.types = Types.load(mod)
  S.hud = Hud.load(mod)
  for _, ev in ipairs(mod and C.readJSON("mods/" .. mod .. "/events.json", {}) or {}) do S.custom[ev.name] = ev end
  C.gfx.shaderMod = mod
  C.gfx.loadSkin(mod)
  C.gfx.loadHealthbar(mod)
  S.bg = C.gfx.image(C.content.resolve(mod, stage.background))
  for i = 0, 7 do S.strums[i] = {anim = "static", t = 0} end
  S.api = makeAPI()
  S.hooks = Script.new(S.api)
  for i, o in ipairs(stage.objects) do
    local id = o.id or ("obj" .. i)
    local added
    if o.anim then added = S.api.addSpritemap(id, o.image, o.anim, o.x, o.y, o.fps, o.layer)
    else added = S.api.addSprite(id, o.image, o.x, o.y, o.frames, o.fps, o.layer, o.cols) end
    if added then
      local so = S.objects[id]
      so.scale, so.alpha, so.angle = o.scale or 1, o.alpha or 1, o.angle or 0
    end
  end
  local pv = args.preview
  S.preview = pv
  if pv then
    -- la vista previa de los editores solo carga el script que se está editando
    for _, ev in ipairs(pv.events or {}) do S.custom[ev.name] = ev end
    for _, sc in ipairs(pv.scripts or {}) do S.hooks.loadSource(sc.path, sc.text) end
    if pv.songScripts then
      if mod then S.hooks.loadDir("mods/" .. mod .. "/scripts") S.hooks.loadDir("mods/" .. mod .. "/events") end
      S.hooks.loadDir(pv.songScripts)
    end
    S.bg0 = S.bg
  else
    if mod then S.hooks.loadDir("mods/" .. mod .. "/scripts") S.hooks.loadDir("mods/" .. mod .. "/events") end
    if S.song then S.hooks.loadDir(S.song.dir) end
  end
  S.hooks.call("onCreate")
  local beatLen = 60000 / Tempo.bpmAt(S.tempo, args.from or 0)
  local from = args.from or 0
  S.time = from - (from > 0 and 1000 or beatLen * 4)
  S.countBeat = 99
  if pv then S.time, S.countBeat = -600, 0 end
  S.beat = beatAt(S.time)
  S.lastBeat, S.lastStep = math.floor(S.beat), math.floor(S.beat * 4)
  S.baseSpeed = S.speed
  S.skipping = true
  while S.events[S.nextEvent] and S.events[S.nextEvent].t < from do runEvent(S.events[S.nextEvent]) S.nextEvent = S.nextEvent + 1 end
  S.skipping = false
end

local ranking
local function finish(dead)
  if S.over or S.done or S.preview then return end
  if S.inst then S.inst:pause() end
  if S.voices then S.voices:pause() end
  if dead then S.over = true C.sfx("cancel") S.hooks.call("onGameOver")
  else S.done = true C.sfx("confirm") S.hooks.call("onSongEnd") end
  if S.preview then return end
  if not S.args.editor and not C.settings.botplay and not C.settings.practice and (S.infinite or not dead) then
    local key = S.infinite and "infinito" or ((S.mod or "") .. "/" .. S.song.id .. "/" .. S.diff)
    local best = C.settings.scores[key]
    if S.score > (best and best.score or 0) then
      local letter, fc = ranking()
      C.settings.scores[key] = {score = S.score, acc = math.floor(S.acc * 100) / 100, rank = letter .. " " .. fc}
      S.record = true
      C.save()
    end
  end
end

local function leave()
  C.fx = {}
  if S.args.editor then C.switch("chart", {song = S.song, diff = S.diff, time = S.args.from})
  elseif S.infinite then C.switch("menu") else C.switch("songs") end
end

local function updateAcc() S.acc = S.judged > 0 and S.hits / S.judged * 100 or 0 end
function ranking()
  local c = S.count
  local letter = S.judged == 0 and "-" or S.acc >= 100 and "S+" or S.acc >= 95 and "S" or S.acc >= 90 and "A" or S.acc >= 80 and "B" or S.acc >= 70 and "C" or "D"
  local fc = S.judged == 0 and "-" or S.misses >= 10 and "Clear" or S.misses > 0 and "SDCB" or (c.Bad + c.Shit > 0) and "FC" or c.Good > 0 and "GFC" or "SFC"
  return letter, fc
end
-- rating y combo que saltan y caen, como en el original
local function popRating(name, combo)
  local cx, cy = C.settings.middlescroll and 250 or 640, 270
  S.pops = {}
  local e = S.hud.rating
  if not e.show then return end
  local function add(name_, x, y, scale, vx, vy)
    local img, res = C.gfx.hudSprite(S.mod, name_)
    if img then S.pops[#S.pops+1] = {img = img, x = cx + e.x + (x - cx) * e.scale, y = cy + e.y + (y - cy) * e.scale, s = scale * e.scale / res, vx = vx, vy = vy, t = 0} end
  end
  add(name, cx, cy, 0.85, love.math.random(-12, 12), -130)
  if combo and combo >= 3 then
    local digits = string.format("%03d", combo)
    for i = 1, #digits do
      add("num" .. digits:sub(i, i), cx + (i - (#digits + 1) / 2) * 52, cy + 90, 0.75, love.math.random(-20, 20), -love.math.random(100, 190))
    end
    if combo >= 10 then add("combo", cx, cy + 156, 0.8, 0, -100) end
  end
end
local CHORDS = {0, 5, -2, 3}
local function sing(n, player)
  if not S.infinite then return end
  local ch = CHORDS[math.floor(math.max(0, beatAt(n.t)) / 4) % 4 + 1]
  C.vox((player and "p" or "o") .. (n.lane % 4 + 1), 2 ^ (ch / 12) * S.pitch)
end

local function miss(lane, silent)
  S.misses, S.combo, S.judged = S.misses + 1, 0, S.judged + 1
  S.score = S.score - 10
  if not C.settings.practice then S.health = S.health - 0.0475 end
  updateAcc()
  if not silent then C.sfx("miss") end
  if S.voices then S.voices:setVolume(0) end
  popRating("miss")
  S.hooks.call("onNoteMiss", lane % 4)
  if S.preview then S.health = math.max(0.08, S.health) end
  if S.health <= 0 then finish(true) end
end

local function confirm(lane, hold)
  local s = S.strums[lane]
  s.anim, s.t, s.hold = "confirm", 0, hold
end

local function typeOf(n) return n.type and S.types[n.type] end
local function avoid(n) local t = typeOf(n) return t and t.avoid end

-- pulsar una nota que no se debía
local function trap(n)
  local t = typeOf(n)
  n.hit = true
  S.combo = 0
  if not C.settings.practice then S.health = S.health - (t.damage or 0.1) end
  S.score = S.score - 100
  C.sfx("miss")
  confirm(n.lane)
  popRating("miss")
  if t.paint then S.paint = {t = t.paint, d = t.paint, seed = love.math.random(1, 9999)} end
  S.api.shake(10, 0.25)
  S.api.flash(n.type == "spray" and "#FF3CA0" or "#FF5030", 0.25, 0.45)
  S.hooks.call("onTrapHit", n.lane % 4, n.type)
  if S.preview then S.health = math.max(0.08, S.health) end
  if S.health <= 0 then finish(true) end
end

local function hit(n, diff)
  local r = windows[#windows]
  for _, w in ipairs(windows) do if math.abs(diff) <= w[2] then r = w break end end
  n.hit = true
  S.count[r[1]] = S.count[r[1]] + 1
  sing(n, true)
  S.combo, S.judged, S.hits = S.combo + 1, S.judged + 1, S.hits + r[4]
  S.maxCombo = math.max(S.maxCombo, S.combo)
  S.score = S.score + r[3]
  S.health = math.min(1, S.health + (r[1] == "Shit" and 0 or 0.023))
  local t = typeOf(n)
  if t then
    S.score = S.score + (t.score or 0)
    S.health = math.min(1, S.health + (t.health or 0))
  end
  updateAcc()
  popRating(r[1]:lower(), S.combo)
  confirm(n.lane)
  if r[1] == "Sick" then S.splashes[#S.splashes+1] = {lane = n.lane, t = 0, rot = love.math.random() * 0.8 - 0.4} end
  if S.voices then S.voices:setVolume(C.settings.music) end
  if n.len > 0 then n.holding = true S.held[n.lane] = n end
  S.hooks.call("onNoteHit", n.lane % 4, r[1], true, n.type)
end

local function bot() return S.preview ~= nil or C.settings.botplay end

local function press(d)
  if S.paused or S.over or S.done or bot() then return end
  local lane = 4 + d
  S.hooks.call("onKeyPress", d)
  -- el instante real de la pulsación, no el del último fotograma
  local now = S.time + math.min(0.03, love.timer.getTime() - (S.stamp or 0)) * 1000 * S.pitch
  if S.resume then return end
  local best, mine
  for _, n in ipairs(S.notes) do
    if n.t - now > HIT then break end
    if n.lane == lane and not n.hit and avoid(n) then
      -- las trampas tienen una zona más estrecha que las notas normales
      if math.abs(n.t - now) <= 85 then mine = n end
    elseif n.lane == lane and not n.hit and not n.missed and math.abs(n.t - now) <= HIT then
      -- si la primera ya va muy tarde y hay otra mucho más cercana, se toma la cercana
      if not best then best = n
      elseif now - best.t > 90 and math.abs(n.t - now) < 45 then best = n break end
    end
  end
  if best then hit(best, best.t - now)
  elseif mine then trap(mine)
  else
    S.strums[lane].anim, S.strums[lane].t = "press", 0
    if not C.settings.ghost and S.time > 0 then miss(lane) end
  end
end
local function release(d)
  local lane = 4 + d
  local n = S.held[lane]
  if n then
    if n.t + n.len - S.time > 160 then miss(lane, true) n.missed = true end
    n.holding = false S.held[lane] = nil
  end
  S.strums[lane].anim = "static"
end
local function keyDir(k)
  for i = 1, 4 do if C.settings.keys[i] == k or C.settings.keysAlt[i] == k then return i - 1 end end
end
local function keyHeld(d)
  if love.keyboard.isDown(C.settings.keys[d+1]) or love.keyboard.isDown(C.settings.keysAlt[d+1]) then return true end
  if S.touches then for _, v in pairs(S.touches) do if v == d then return true end end end
  return false
end

---------------------------------------------------------------- actualización
local function startAudio()
  S.started = true
  local from = math.max(0, S.time) / 1000
  for _, s in ipairs({S.inst, S.voices}) do
    if s then
      s:setVolume(C.settings.music)
      if S.infinite or from < s:getDuration() then s:play() s:seek(S.infinite and 0 or from) end
    end
  end
  S.hooks.call("onSongStart")
end

-- latido: la cámara completa y el HUD a la mitad (o lo que diga el evento)
local function bop(step)
  local b = S.bop
  local unit = b.type == "Steps" and 1 or 4
  if b.rate <= 0 or S.time < 0 then return end
  local every = math.max(1, math.floor(b.rate * unit + 0.5))
  if (step - math.floor((b.offset or 0) * unit + 0.5)) % every ~= 0 then return end
  local amount = b.type == "Steps" and 0.025 or 0.035
  S.zoom = S.zoom + amount * (b.i or 1)
  S.hudZoom = S.hudZoom + amount * (b.hud or 0.5)
  S.zoomDecay = 1
end

function P.update(dt)
  if S.paused or S.over or S.done then return end
  if S.resume then
    local before = math.ceil(S.resume / 0.4)
    S.resume = S.resume - dt
    if math.ceil(S.resume / 0.4) < before and S.resume > 0 then C.sfx("intro") end
    if S.resume <= 0 then
      S.resume = nil
      for _, s in ipairs({S.inst, S.voices}) do if s and S.started and (S.infinite or s:tell() > 0 or S.time < 500) then s:play() end end
    end
    S.stamp = love.timer.getTime()
    return
  end
  local beatLen = 60000 / Tempo.bpmAt(S.tempo, S.time)
  S.time = S.time + dt * 1000 * S.pitch
  if S.time < S.offset then
    local c = math.ceil((S.offset - S.time) / beatLen)
    if c < S.countBeat and c <= 4 then S.countBeat = c C.sfx(c == 1 and "go" or "intro") end
  end
  if not S.started and S.time >= S.offset then startAudio() end
  -- corrige la deriva respecto al audio
  if S.started and not S.infinite and S.inst and S.inst:isPlaying() then
    local audio = S.inst:tell() * 1000 + S.offset
    local d = audio - S.time
    if math.abs(d) > 80 then S.time = audio else S.time = S.time + d * math.min(1, dt * 3) end
    if S.voices and S.voices:isPlaying() and math.abs(S.voices:tell() - S.inst:tell()) > 0.05 then S.voices:seek(S.inst:tell()) end
  end

  if S.infinite then
    local I = require("src.infinite")
    local level = 1 + math.floor(math.max(0, beatAt(S.time)) / I.beatsPerLevel)
    if level ~= S.level then
      S.level = level
      S.pitch = I.pitch(level)
      if S.inst then S.inst:setPitch(S.pitch) end
      S.speed = I.speed(level)
      S.api.popup("Nivel " .. level, 1.5)
      S.api.flash("#FFFFFF", 0.3)
      S.bop.rate = level >= 8 and 1 or level >= 4 and 2 or 4
    end
    S.gen.fill(S.notes, beatAt(S.time) + 12, beatLen, 0, 0)
    while S.notes[1] and S.notes[1].t + S.notes[1].len < S.time - 1000 do table.remove(S.notes, 1) end
  end

  while S.events[S.nextEvent] and S.events[S.nextEvent].t <= S.time do
    runEvent(S.events[S.nextEvent]) S.nextEvent = S.nextEvent + 1
  end

  S.beat = beatAt(S.time)
  local step = math.floor(S.beat * 4)
  while S.lastStep < step do
    S.lastStep = S.lastStep + 1
    bop(S.lastStep)
    S.hooks.call("onStep", S.lastStep)
    if S.lastStep % 4 == 0 then
      local b = S.lastStep / 4
      S.hooks.call("onBeat", b)
    end
  end

  -- notas
  for _, n in ipairs(S.notes) do
    if n.t - S.time > HIT then break end
    if not n.hit and not n.missed and not avoid(n) then
      if n.lane < 4 then
        if n.t <= S.time then
          n.hit = true
          confirm(n.lane, n.len > 0)
          sing(n, false)
          if n.len > 0 then n.holding = true S.held[n.lane] = n end
          if S.voices then S.voices:setVolume(C.settings.music) end
          S.hooks.call("onNoteHit", n.lane, "Sick", false, n.type)
        end
      elseif bot() then
        if n.t <= S.time then hit(n, 0) end
      elseif S.time - n.t > HIT then
        n.missed = true miss(n.lane)
      end
    end
    if S.over then return end
  end
  for lane = 0, 7 do
    local n = S.held[lane]
    if n then
      if S.time >= n.t + n.len then
        n.holding, n.done = false, true S.held[lane] = nil
        if lane >= 4 then S.ends[#S.ends+1] = {lane = lane, t = 0} end
        S.strums[lane].anim = (lane >= 4 and not bot() and keyHeld(lane % 4)) and "press" or "static"
      elseif lane >= 4 and not bot() and not keyHeld(lane % 4) then
        release(lane - 4)
      else
        S.strums[lane].anim = "confirm"
        if lane >= 4 then S.health = math.min(1, S.health + dt * 0.06) S.score = S.score + math.floor(dt * 100) end
      end
    end
    local s = S.strums[lane]
    s.t = s.t + dt
    if s.anim == "confirm" and not S.held[lane] and s.t > 0.16 and (lane < 4 or bot() or not keyHeld(lane % 4)) then s.anim = "static" end
  end

  for _, list in ipairs({{S.splashes, "splash"}, {S.ends, "coverend"}}) do
    local fx, part = list[1], list[2]
    for i = #fx, 1, -1 do
      fx[i].t = fx[i].t + dt
      local st = C.gfx.skin[part][fx[i].lane % 4 + 1]
      if not st or fx[i].t > st.frames / math.max(1, st.fps) then table.remove(fx, i) end
    end
  end
  for _, o in pairs(S.objects) do o.t = o.t + dt end
  local decay = math.exp(-dt * 6 * S.zoomDecay)
  S.zoom, S.hudZoom = S.zoom * decay, S.hudZoom * decay
  for key, w in pairs(S.tweens) do
    w.t = w.t + dt
    local x = math.min(1, w.t / w.d)
    w.set(x >= 1 and w.to or w.from + (w.to - w.from) * w.ease(x))
    if x >= 1 then S.tweens[key] = nil end
  end
  for i = #S.pops, 1, -1 do
    local p = S.pops[i]
    p.t = p.t + dt p.vy = p.vy + 520 * dt p.x = p.x + p.vx * dt p.y = p.y + p.vy * dt
    if p.t > 0.75 then table.remove(S.pops, i) end
  end
  S.stamp = love.timer.getTime()
  if S.paint then S.paint.t = S.paint.t - dt if S.paint.t <= 0 then S.paint = nil end end
  if S.speedTarget then S.speed = S.speed + (S.speedTarget - S.speed) * math.min(1, dt * 4) end
  if S.shake then S.shake.t = S.shake.t - dt if S.shake.t <= 0 then S.shake = nil end end
  if S.flash then S.flash.t = S.flash.t - dt if S.flash.t <= 0 then S.flash = nil end end
  if S.popup then S.popup.t = S.popup.t - dt if S.popup.t <= 0 then S.popup = nil end end
  for name, f in pairs(C.fx) do
    if f.t then f.t = f.t - dt end
    if f.t and f.t <= 0 then C.fx[name] = nil
    elseif f.base then
      f.age = f.age + dt
      local k = f.fadeIn > 0 and math.min(1, f.age / f.fadeIn) or 1
      if f.t and f.fadeOut > 0 then k = k * math.min(1, f.t / f.fadeOut) end
      f.i = f.base * k
    end
  end
  S.hooks.call("onUpdate", dt)
  if S.preview then
    if S.time >= S.preview.loop then P.rewind() end
  elseif not S.infinite and S.time >= S.length + S.offset then finish(false) end
end

-- la vista previa repite el mismo tramo sin recargar los scripts
function P.rewind()
  for _, n in ipairs(S.notes) do n.hit, n.missed, n.done, n.holding = nil, nil, nil, nil end
  S.time, S.nextEvent, S.held = -600, 1, {}
  S.zoom, S.hudZoom, S.baseZoom, S.hudBase, S.tweens = 0, 0, 1, 1, {}
  S.speed, S.speedTarget = S.baseSpeed or S.speed, nil
  S.mc, S.paint = Mods.new(), nil
  S.beat = beatAt(S.time)
  S.lastBeat, S.lastStep = math.floor(S.beat), math.floor(S.beat * 4)
  S.health, S.score, S.combo, S.misses, S.judged, S.hits, S.acc, S.maxCombo = 0.5, 0, 0, 0, 0, 0, 0, 0
  S.count = {Sick = 0, Good = 0, Bad = 0, Shit = 0}
  for i = 0, 7 do S.strums[i] = {anim = "static", t = 0} end
end
-- vista previa que sigue al reloj del Chart Editor ------------------------
-- estado exacto en "time": los eventos anteriores ya aplicados y las notas pasadas quitadas
local function seekTo(time)
  P.rewind()
  S.bg, S.oldBg = S.bg0, nil
  S.bop = {rate = 4, type = "Beats", i = 1, hud = 0.5, offset = 0}
  S.pops, S.splashes, S.ends = {}, {}, {}
  C.fx = {}
  S.time, S.skipping = time, true
  while S.events[S.nextEvent] and S.events[S.nextEvent].t <= time do
    local e = S.events[S.nextEvent]
    local dur = e.name == "Shader" and (tonumber(e.params and e.params.duration) or 0) or 0
    if dur <= 0 or e.t + dur * 1000 > time then runEvent(e) end
    S.nextEvent = S.nextEvent + 1
  end
  S.skipping = false
  S.flash, S.shake, S.popup, S.zoom, S.hudZoom = nil, nil, nil, 0, 0
  if S.speedTarget then S.speed = S.speedTarget end
  for _, n in ipairs(S.notes) do
    if n.t > time then break end
    n.hit = true
    if n.len > 0 then
      if n.t + n.len > time and not avoid(n) then n.holding = true S.held[n.lane] = n else n.done = true end
    end
  end
  S.beat = beatAt(time)
  S.lastBeat, S.lastStep = math.floor(S.beat), math.floor(S.beat * 4)
end

-- chart solo se pasa cuando ha cambiado
function P.sync(time, dt, chart, length)
  if length then S.length = length end
  if chart then
    S.notes, S.events = {}, {}
    for _, n in ipairs(chart.notes) do S.notes[#S.notes+1] = {t = n.t, lane = n.lane, len = n.len or 0, type = n.type} end
    table.sort(S.notes, function(a, b) return a.t < b.t end)
    for _, e in ipairs(chart.events) do S.events[#S.events+1] = e end
    table.sort(S.events, function(a, b) return a.t < b.t end)
    S.bpm, S.speed, S.baseSpeed = chart.bpm, chart.speed, chart.speed
    S.tempo = Tempo.map(S.bpm, S.events)
  end
  local d = time - S.time
  -- un salto (o un cambio en el chart) rehace el estado; si no, la partida avanza normal
  if chart or d < -1 or d > 250 then seekTo(time) end
  S.time = time - dt * 1000
  P.update(dt)
end
function P.forceHit(diff) hit({lane = 4 + love.math.random(0, 3), len = 0, t = S.time}, diff or 0) end
function P.forceMiss() miss(4 + love.math.random(0, 3)) end
function P.runEvent(e) runEvent(e) end

---------------------------------------------------------------- dibujo
local function drawObjects(layer)
  for _, id in ipairs(S.order) do
    local o = S.objects[id]
    if o and o.visible and o.layer == layer then
      g.setColor(1, 1, 1, o.alpha)
      if o.text then C.gfx.text(o.text, o.x, o.y, o.scale, {1, 1, 1, o.alpha})
      else C.gfx.drawStrip(o.strip, C.gfx.frameAt(o.strip, o.t, o.loop), o.x, o.y, o.scale, math.rad(o.angle)) end
      g.setColor(1, 1, 1)
    end
  end
end

local function drawNotes(hidden)
  local skin = C.gfx.skin
  local down = C.settings.downscroll
  local basePx = 0.45 * S.speed * C.settings.scrollMult
  local k = skin.size / 128
  local mid = C.settings.middlescroll
  local mc = S.mc
  local ctx = {x = strumX, y = strumY(), other = down and 110 or 590, dir = down and -1 or 1, time = math.max(0, S.time) / 1000, beat = S.beat}
  local function pose(lane, dist) return Mods.pose(mc, ctx, lane, dist) end
  local function side(lane) if mid and lane < 4 then return 0.75, 0.55 end return 1, 1 end
  local strums = {}
  for lane = 0, 7 do
    local s = S.strums[lane]
    local d = lane % 4 + 1
    local strip = skin[s.anim][d]
    local x, y, ang, al, sc = pose(lane, 0)
    local ms, ma = side(lane)
    strums[lane] = {x, y, ang, al * ma, sc * ms}
    g.setColor(1, 1, 1, al * ma)
    local frame = (s.anim == "confirm" and S.held[lane]) and C.gfx.frameLoop(strip, s.t, strip.loop or 2) or C.gfx.frameAt(strip, s.t, false)
    C.gfx.drawStrip(strip, frame, x, y, k * sc * ms / strip.res, ang)
  end
  -- tramo de cola entre dos distancias; "tex" es el cuerpo o la punta
  local function ribbon(tex, lane, from, to, width, alpha)
    if to - from < 0.5 then return end
    local n = Mods.curved(mc, lane) and math.max(1, math.ceil((to - from) / 26)) or 1
    local x1, y1 = pose(lane, from)
    for i = 1, n do
      local x2, y2 = pose(lane, from + (to - from) * i / n)
      local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
      if len > 0.3 and math.max(y1, y2) > -60 and math.min(y1, y2) < C.H + 60 then
        g.setColor(1, 1, 1, alpha * Mods.noteAlpha(mc, lane, from + (to - from) * (i - 0.5) / n))
        if n == 1 then C.gfx.drawFrame(tex, 1, x1, y1, width / tex.res, len / tex.h, math.atan2(x1 - x2, y2 - y1), tex.w / 2, 0)
        else
          -- cada trozo usa su parte de la textura para que no se note la unión
          C.gfx.drawSlice(tex, x1, y1, width / tex.res, len, math.atan2(x1 - x2, y2 - y1), (i - 1) / n, i / n)
        end
      end
      x1, y1 = x2, y2
    end
  end
  -- colas primero, cabezas después
  for pass = 1, hidden and 0 or 2 do
    for _, n in ipairs(S.notes) do
      local dt = n.t - S.time
      if dt * basePx * 0.3 > C.H * 1.5 then break end
      local lane = n.lane
      local d = lane % 4 + 1
      local pxms = basePx * mc[lane].speed
      local dist = dt * pxms
      local _, ma = side(lane)
      local t = n.type and S.types[n.type]
      if pass == 1 and n.len > 0 and not n.done then
        local startT = n.holding and math.max(S.time, n.t) or n.t
        local from, to = (startT - S.time) * pxms, (n.t + n.len - S.time) * pxms
        local hold, cap = skin.hold[d], skin.holdend[d]
        if hold and cap and to - from > 0.5 and from < C.H * 1.3 then
          local _, _, _, al, sc = pose(lane, 0)
          local ms = side(lane)
          local width = k * sc * ms
          local capLen = math.min(cap.h * width / cap.res, to - from)
          local alpha = (n.missed and 0.3 or 0.85) * ma * al
          local far = math.min(to - capLen, C.H * 1.4)
          ribbon(hold, lane, from, far, width, alpha)
          if to - capLen < C.H * 1.3 then ribbon(cap, lane, to - capLen, to, width, alpha) end
        end
      elseif pass == 2 and not n.hit and dist < C.H * 1.3 then
        local x, y, ang, al, sc = pose(lane, dist)
        if y > -110 and y < C.H + 110 then
          local ms = side(lane)
          local alpha = (n.missed and 0.35 or 1) * ma * al * Mods.noteAlpha(mc, lane, dist)
          local part, tint = "note", nil
          if t then part, tint = t.part, t.color end
          if t and t.ghost then
            -- se desvanece según se acerca
            alpha = alpha * math.max(0.06, math.min(1, (dt - 130) / 330))
          end
          local strip = (skin[part] and skin[part][d]) or skin.note[d]
          local c = tint or {1, 1, 1}
          g.setColor(c[1], c[2], c[3], alpha)
          C.gfx.drawStrip(strip, C.gfx.frameAt(strip, S.time / 1000, true), x, y, k * sc * ms / strip.res, ang)
        end
      end
    end
  end
  -- hold covers mientras dura la nota larga, sus finales y los splash
  local function effect(st, lane, frame, rot, alpha)
    if not st then return end
    local c = st.tint and C.gfx.colors[lane % 4 + 1] or {1, 1, 1}
    local p = strums[lane]
    g.setColor(c[1], c[2], c[3], p[4] * alpha)
    C.gfx.drawStrip(st, frame, p[1], p[2], k * p[5] / st.res, rot)
  end
  for lane = 0, 7 do
    local n = S.held[lane]
    if n then
      local d = lane % 4 + 1
      local intro, loop = skin.coverstart[d], skin.cover[d]
      local t = math.max(0, S.time - n.t) / 1000
      local introLen = intro and intro.frames / math.max(1, intro.fps) or 0
      if intro and t < introLen then effect(intro, lane, C.gfx.frameAt(intro, t), 0, 1)
      elseif loop then effect(loop, lane, C.gfx.frameAt(loop, t - introLen, true), 0, 1) end
    end
  end
  for _, e in ipairs(S.ends) do local st = skin.coverend[e.lane % 4 + 1] if st then effect(st, e.lane, C.gfx.frameAt(st, e.t), 0, 1) end end
  for _, sp in ipairs(S.splashes) do local st = skin.splash[sp.lane % 4 + 1] if st then effect(st, sp.lane, C.gfx.frameAt(st, sp.t), sp.rot, 0.85) end end
  g.setColor(1, 1, 1)
end

-- manchas de la nota spray: tapan parte del recorrido y se van apagando
local function drawPaint()
  local q = S.paint
  if not q then return end
  local alpha = math.min(1, q.t / q.d * 1.8) * 0.94
  local rng = love.math.newRandomGenerator(q.seed)
  local age = q.d - q.t
  local grow = math.min(1, 0.55 + age * 5)
  for i = 1, 6 do
    local img, res = C.gfx.hudSprite(S.mod, "paint" .. ((i % 3) + 1))
    if img then
      local x, y = strumX(4 + (i - 1) % 4) + rng:random(-90, 90), rng:random(150, 600)
      local c = C.gfx.colors[rng:random(1, 4)]
      g.setColor(c[1], c[2], c[3], alpha)
      C.gfx.drawStrip(img, 1, x, y + age * 14, grow * (0.55 + rng:random() * 0.3) / res, rng:random() * 6.28)
    end
  end
  g.setColor(1, 1, 1)
end

local function drawFlash(under)
  local f = S.flash
  if not f or (f.layer == "fondo") ~= under then return end
  local x = 1 - f.t / f.d
  local k = f.mode == "entrada" and x or f.mode == "pulso" and math.sin(x * math.pi) or 1 - x
  g.setColor(f.c[1], f.c[2], f.c[3], k * f.a) g.rectangle("fill", -40, -40, C.W + 80, C.H + 80) g.setColor(1, 1, 1)
end
local function drawPopup()
  local q = S.popup
  if not q then return end
  local alpha, scale, y = math.min(1, q.t * 3), q.size, q.y
  local age = q.d - q.t
  if q.effect == "rebote" then scale = scale * (1 + math.max(0, 0.18 - age) * 2.2)
  elseif q.effect == "subir" then y = y - age * 60
  elseif q.effect == "ninguno" then alpha = 1 end
  C.gfx.text(q.text, q.x, y, scale, {q.color[1], q.color[2], q.color[3], alpha}, "center")
end
-- zoom alrededor del centro de la pantalla
local function zoomAt(z)
  g.translate(C.W / 2, C.H / 2) g.scale(math.max(0.2, z)) g.translate(-C.W / 2, -C.H / 2)
end
local function shakeOffset(amount)
  local q = S.shake
  if not q then return 0, 0 end
  if q.fade then amount = amount * math.max(0, q.t / q.d) end
  local n = math.floor(math.abs(amount) + 0.5)
  if n < 1 then return 0, 0 end
  return q.axis == "y" and 0 or love.math.random(-n, n), q.axis == "x" and 0 or love.math.random(-n, n)
end

local function pauseItems()
  local t = {}
  if S.paused then t[#t+1] = {"Continuar", function() P.pause() end} end
  t[#t+1] = {(S.over or S.done) and "Reintentar" or "Reiniciar", function() C.switch("play", S.args) end}
  if S.paused then t[#t+1] = {"Botplay: " .. (C.settings.botplay and "SI" or "NO"), function() C.settings.botplay = not C.settings.botplay C.sfx("scroll") end} end
  t[#t+1] = {S.args.editor and "Volver al editor" or "Salir", leave}
  return t
end

function P.draw()
  g.push()
  local mode = S.preview and S.preview.mode or "notes"
  local camX, camY = shakeOffset(S.shake and S.shake.i or 0)
  local hudX, hudY = shakeOffset(S.shake and S.shake.hud or 0)
  if S.shake and S.shake.hud == S.shake.i then hudX, hudY = camX, camY end
  local hz = S.hudBase + S.hudZoom
  g.push()
  g.translate(camX, camY)
  zoomAt(S.baseZoom + S.zoom)
  if mode == "blank" then
    for y = 0, C.H - 1, 80 do
      for x = 0, C.W - 1, 80 do
        local v = (x / 80 + y / 80) % 2 == 0 and 0.2 or 0.25
        g.setColor(v, v, v + 0.03) g.rectangle("fill", x, y, 80, 80)
      end
    end
    g.setColor(1, 1, 1)
  elseif S.bg then
    if S.oldBg then C.gfx.cover(S.oldBg, 1.03) g.setColor(1, 1, 1, S.bgAlpha) end
    C.gfx.cover(S.bg, 1.03)
    g.setColor(1, 1, 1)
  end
  drawObjects("back")
  drawObjects("front")
  g.pop()
  drawFlash(true)
  local function hudPush() g.push() g.translate(hudX, hudY) zoomAt(hz) end
  if mode == "stage" or mode == "blank" then
    hudPush()
    S.hooks.call("onDraw")
    drawPopup()
    drawObjects("hud")
    S.hooks.call("onDrawHUD")
    g.pop()
    g.pop()
    drawFlash(false)
    return
  end
  g.setColor(0, 0, 0, 0.22) g.rectangle("fill", -40, -40, C.W + 80, C.H + 80) g.setColor(1, 1, 1)
  -- notas: con el zoom del HUD salvo que se desactive en Opciones
  if C.settings.zoomSkipNotes then g.push() g.translate(hudX, hudY) else hudPush() end
  if S.hud.underlay > 0 then g.setColor(0, 0, 0, S.hud.underlay) g.rectangle("fill", strumX(4) - 70, -40, strumX(7) - strumX(4) + 140, C.H + 80) g.setColor(1, 1, 1) end
  S.hooks.call("onDraw")
  drawNotes(mode == "nonotes")
  g.pop()
  hudPush()
  drawPaint()
  for _, p in ipairs(S.pops) do
    g.setColor(1, 1, 1, math.min(1, (0.75 - p.t) * 4))
    local pop = p.s * (1 + math.max(0, 0.08 - p.t) * 2)
    C.gfx.drawStrip(p.img, 1, p.x, p.y, pop)
  end
  g.setColor(1, 1, 1)
  local hbh = C.gfx.hb.cfg.height or 72
  local barY = C.settings.downscroll and 36 or (C.gfx.hb.cfg.y or 638)
  C.gfx.drawHealthbar(S.health, barY, 0)
  local letter, fc = ranking()
  local left = S.infinite and 0 or math.max(0, math.ceil((S.length - math.max(0, S.time)) / 1000))
  S.hudRects = Hud.draw(S.hud, {barY = barY, barH = hbh, mod = S.mod,
    progress = not S.infinite and math.max(0, math.min(1, S.time / S.length)) or nil,
    vars = {score = S.score, misses = S.misses, acc = string.format("%.2f", S.acc), rank = letter, fc = fc,
      combo = S.combo, maxcombo = S.maxCombo, sick = S.count.Sick, good = S.count.Good, bad = S.count.Bad, shit = S.count.Shit,
      song = S.name, diff = S.diff ~= "" and S.diff:upper() or ("NIVEL " .. S.level),
      time = string.format("%d:%02d", math.floor(left / 60), left % 60)}})
  if C.settings.botplay and not S.preview then C.gfx.text("BOTPLAY", C.W / 2, C.settings.downscroll and 440 or 160, 0.6, {1, 1, 1, 0.65 + math.sin(C.time * 4) * 0.35}, "center") end
  local count
  if S.resume then count = ({"count1", "count2", "count3"})[math.ceil(S.resume / 0.4)]
  elseif S.time < S.offset and S.countBeat <= 4 then count = ({"go", "count1", "count2", "count3"})[S.countBeat] end
  if count and not S.paused then
    local img, res = C.gfx.hudSprite(S.mod, count)
    if img then C.gfx.drawStrip(img, 1, C.W / 2, 330, 1 / res) end
  end
  drawPopup()
  drawObjects("hud")
  S.hooks.call("onDrawHUD")
  g.pop()
  g.pop()
  drawFlash(false)

  local U = C.ui
  if not (S.paused or S.over or S.done) then
    if S.touchUsed and C.ui.button("II", C.W - 60, 8, 52, 40) then P.pause() end
    return
  end
  if not S.pauseTheme then S.pauseTheme = Theme.new("pause") end
  local th = S.pauseTheme
  th.t = th.t + love.timer.getDelta()
  th:call("onUpdate", love.timer.getDelta())
  th:background(nil, 2)
  th:draw("back")
  local entries = pauseItems()
  S.sel = math.max(1, math.min(S.sel or 1, #entries))
  S.selY = (S.selY or S.sel) + (S.sel - (S.selY or S.sel)) * 0.25
  local mx, my = C.mouse()
  local moved = mx ~= S.mx or my ~= S.my
  S.mx, S.my = mx, my
  local results = S.over or S.done
  for i, e in ipairs(entries) do
    local x, y, w, h
    local on = i == S.sel
    if results then
      -- en resultados la lista va abajo para dejar sitio a la puntuación
      x, y, w, h = 80 + (i - 1) * 16, 470 + (i - 1) * 100 + 10, C.gfx.textWidth(e[1], 0.82), 90
      C.gfx.plate(x - 28, y + 2, w + 56, 82, on, on and 1 or 0.6)
      C.gfx.text(e[1], x, y - 10, 0.82, {1, 1, 1, on and 1 or 0.55}, nil, {sel = on})
    else x, y, w, h = th:item(i, S.selY, e[1], on and 1 or 0, {on = on}) end
    if moved and U.hover(x, y, w, h) then if results then S.sel = i end end
    if U.clicked(x, y, w, h) then S.sel = i e[2]() return end
  end
  th:draw("front")
  C.gfx.hud(S.name, 0, 20, 30, nil, "right", C.W - 24)
  C.gfx.hud(S.infinite and ("NIVEL " .. S.level) or S.diff:upper(), 0, 60, 24, nil, "right", C.W - 24)
  if results then
    local letter, fc = ranking()
    C.gfx.text(S.over and "Game Over" or "Completado!", 70, 30, 1.15, S.over and {1, 0.38, 0.45} or {1, 1, 1})
    C.gfx.hud(string.format("Puntos: %d\nPrecisión: %.2f%%\nCombo máximo: %d\nFallos: %d", S.score, S.acc, S.maxCombo, S.misses), 90, 200, 30, nil, "left", 500)
    C.gfx.hud(string.format("Sicks: %d\nGoods: %d\nBads: %d\nShits: %d", S.count.Sick, S.count.Good, S.count.Bad, S.count.Shit), 560, 200, 30, nil, "left", 300)
    C.gfx.text(letter, 1060, 190, 2.2, {1, 0.88, 0.25}, "center")
    C.gfx.text(fc == "-" and "" or fc, 1060, 380, 0.9, {0.45, 0.96, 1}, "center")
    if S.record then C.gfx.text("Nuevo récord!", 1030, 500, 0.45, {0.5, 1, 0.5}, "center") end
  end
end

function P.pause()
  if S.over or S.done then return end
  S.paused = not S.paused
  for _, s in ipairs({S.inst, S.voices}) do
    if s and S.started and S.paused then s:pause() end
  end
  -- al continuar hay una cuenta atrás para recolocar los dedos
  if S.paused then S.resume = nil else S.resume = 1.2 end
end

function P.keypressed(k, rep)
  if rep then return end
  if (S.paused or S.over or S.done) then
    local n = #pauseItems()
    if k == "up" then S.sel = ((S.sel or 1) - 2) % n + 1 C.sfx("scroll")
    elseif k == "down" then S.sel = (S.sel or 1) % n + 1 C.sfx("scroll")
    elseif k == "return" then pauseItems()[S.sel or 1][2]()
    elseif k == "escape" then if S.paused then P.pause() else leave() end
    elseif k == "r" then C.switch("play", S.args) elseif k == "q" then leave() end
    return
  end
  if k == "escape" or k == "return" then S.sel, S.selY = 1, 1 P.pause() return end
  if k == "r" and not keyDir("r") then C.switch("play", S.args) return end
  local d = keyDir(k)
  if d then press(d) end
end
function P.keyreleased(k)
  local d = keyDir(k)
  if d and not bot() and not keyHeld(d) then release(d) end
end
function P.touchpressed(id, x, y)
  S.touchUsed = true
  if S.paused or S.over or S.done or y < 60 then return end
  S.touches = S.touches or {}
  local d = math.max(0, math.min(3, math.floor(x / (C.W / 4))))
  S.touches[id] = d
  press(d)
end
function P.touchreleased(id)
  if S.touches and S.touches[id] then
    local d = S.touches[id]
    S.touches[id] = nil
    if not keyHeld(d) then release(d) end
  end
end
function P.debug() return S end
return P
