local json = require("lib.json")
local C = {W = 1280, H = 720, json = json}

C.defaults = {
  downscroll = false, middlescroll = false, zoomSkipNotes = false, modchart = true, chartPreview = false, ghost = true, botplay = false, practice = false,
  music = 0.8, sfx = 0.7, offset = 0, scrollMult = 1, shaders = true, postfx = "ninguno",
  postfxIntensity = 0.6, fullscreen = false, fps = false, mod = "",
  keys = {"d", "f", "j", "k"}, keysAlt = {"left", "down", "up", "right"}, scores = {},
}

---------------------------------------------------------------- archivos
function C.readJSON(path, default)
  local s = love.filesystem.read(path)
  if not s then return default end
  local ok, v = pcall(json.decode, s)
  if ok and type(v) == "table" then return v end
  C.log("Error en " .. path .. ": " .. tostring(v))
  return default
end
function C.writeFile(path, data)
  local dir = path:match("^(.*)/")
  if dir then love.filesystem.createDirectory(dir) end
  local ok, err = love.filesystem.write(path, data)
  if not ok then C.toast("No se pudo guardar: " .. tostring(err)) end
  return ok
end
function C.writeJSON(path, t) return C.writeFile(path, json.encode(t)) end
function C.exists(path) return love.filesystem.getInfo(path) ~= nil end
function C.save() C.writeJSON("settings.json", C.settings) end
function C.safeName(s) return (s or ""):gsub("[^%w%-%_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "") end
function C.files(dir, ext)
  local out = {}
  for _, f in ipairs(love.filesystem.getDirectoryItems(dir)) do
    if not ext or f:lower():match("%." .. ext .. "$") then out[#out+1] = f end
  end
  table.sort(out)
  return out
end
function C.openFolder(dir)
  love.filesystem.createDirectory(dir)
  love.system.openURL("file://" .. love.filesystem.getSaveDirectory() .. "/" .. dir)
end

---------------------------------------------------------------- avisos
C.messages = {}
function C.toast(m) C.messages[#C.messages+1] = {text = tostring(m), t = 4} if #C.messages > 6 then table.remove(C.messages, 1) end end
function C.log(m) print(m) C.toast(m) end

---------------------------------------------------------------- sonido
local sounds = {}
C.voxCache = {}
function C.sfx(name)
  if C.muted then return end
  local mod = C.content and C.content.current()
  local key = (mod or "") .. "/" .. name
  if not sounds[key] then
    local p = "assets/sounds/" .. name .. ".ogg"
    if mod and C.exists("mods/" .. mod .. "/sounds/" .. name .. ".ogg") then p = "mods/" .. mod .. "/sounds/" .. name .. ".ogg" end
    if not C.exists(p) then return end
    sounds[key] = love.audio.newSource(p, "static")
  end
  local s = sounds[key]:clone()
  s:setVolume(C.settings.sfx)
  s:play()
end

---------------------------------------------------------------- estados
function C.switch(name, args)
  love.audio.stop()
  C.ui.reset()
  C.doc.open = false
  C.fx = {}
  love.keyboard.setKeyRepeat(name ~= "play")
  C.stateName = name
  C.gfx.refreshAlphabet()
  C.state = require("states." .. name)
  if C.state.enter then C.state.enter(args or {}) end
end
function C.call(fn, ...) if C.state and C.state[fn] then return C.state[fn](...) end end

function C.load(args)
  love.graphics.setDefaultFilter("linear", "linear")
  C.settings = C.readJSON("settings.json", {})
  for k, v in pairs(C.defaults) do if C.settings[k] == nil then C.settings[k] = v end end
  love.filesystem.createDirectory("mods")
  if C.settings.fullscreen then love.window.setFullscreen(true) end
  C.ui = require("src.ui")
  C.gfx = require("src.gfx")
  C.content = require("src.content")
  C.doc = require("src.apidoc")
  C.gfx.load()
  C.content.refresh()
  C.time, C.fx = 0, {}
  C.switch("title")
end

---------------------------------------------------------------- transformación
-- El juego se diseña en 1280x720 pero se DIBUJA a la resolución real de la ventana:
-- el lienzo mide lo mismo que la pantalla y las fuentes se rasterizan a ese tamaño.
C.K, C.px = 1, 1
function C.scissor(x, y, w, h)
  local k = C.K
  love.graphics.setScissor(math.floor(x * k), math.floor(y * k), math.max(0, math.ceil(w * k)), math.max(0, math.ceil(h * k)))
end
local function view()
  local w, h = love.graphics.getDimensions()
  local s = math.min(w / C.W, h / C.H)
  return s, math.floor((w - C.W * s) / 2), math.floor((h - C.H * s) / 2)
end
local function ensureCanvas()
  local s = view()
  local w, h = math.max(1, math.floor(C.W * s + 0.5)), math.max(1, math.floor(C.H * s + 0.5))
  local dpi = love.window.getDPIScale()
  if C.canvas and w == C.cw and h == C.ch and dpi == C.dpi then return end
  C.cw, C.ch, C.dpi = w, h, dpi
  C.K, C.px = w / C.W, math.max(0.5, w / C.W * dpi)
  local msaa = math.min(4, love.graphics.getSystemLimits().canvasmsaa)
  C.canvas = love.graphics.newCanvas(w, h, {msaa = msaa})
  C.back = love.graphics.newCanvas(w, h)
  -- las fuentes se vuelven a crear a la nueva densidad
  C.ui.fonts, C.gfx.fonts = {}, {}
  require("src.textedit").resetFonts()
end
function C.toVirtual(x, y) local s, ox, oy = view() return (x - ox) / s, (y - oy) / s end
function C.mouse() if C.fakeMouse then return unpack(C.fakeMouse) end return C.toVirtual(love.mouse.getPosition()) end

function C.update(dt)
  C.time = C.time + dt
  for i = #C.messages, 1, -1 do
    local m = C.messages[i] m.t = m.t - dt
    if m.t <= 0 then table.remove(C.messages, i) end
  end
  C.call("update", dt)
end

-- aplica la lista de efectos {nombre, intensidad}
local function present()
  local g = love.graphics
  local list = {}
  if C.settings.shaders then
    if C.settings.postfx ~= "ninguno" and (C.stateName == "play" or C.stateName == "menu" or C.stateName == "title") then
      list[#list+1] = {C.settings.postfx, C.settings.postfxIntensity}
    end
    for name, f in pairs(C.fx) do list[#list+1] = {name, f.i} end
  end
  local src, dst = C.canvas, C.back
  g.setColor(1, 1, 1)
  g.setBlendMode("alpha", "premultiplied")
  for _, e in ipairs(list) do
    local sh = C.gfx.shader(e[1])
    if sh then
      if sh:hasUniform("time") then sh:send("time", C.time) end
      if sh:hasUniform("intensity") then sh:send("intensity", e[2]) end
      g.setCanvas(dst) g.clear() g.setShader(sh) g.draw(src) g.setShader() g.setCanvas()
      src, dst = dst, src
    end
  end
  local _, ox, oy = view()
  g.draw(src, ox, oy)
  g.setBlendMode("alpha")
end

function C.draw()
  local g = love.graphics
  ensureCanvas()
  g.setCanvas({C.canvas, stencil = true})
  g.clear(0.05, 0.04, 0.09, 1)
  g.setColor(1, 1, 1)
  g.push() g.origin() g.scale(C.cw / C.W, C.ch / C.H)
  C.ui.frame()
  if C.doc.open then
    -- la pantalla de debajo se sigue viendo, pero no recibe ratón
    local click, wheel, fake = C.ui.click, C.ui.wheelY, C.fakeMouse
    C.ui.click, C.ui.wheelY, C.fakeMouse = nil, 0, {-1000, -1000}
    C.call("draw")
    g.setScissor()
    C.ui.click, C.ui.wheelY, C.fakeMouse = click, wheel, fake
    C.doc.draw()
  else C.call("draw") end
  C.ui.finish()
  g.pop()
  g.setCanvas()
  g.setScissor()
  present()
  local s, ox, oy = view()
  g.push() g.translate(ox, oy) g.scale(s)
  local y = 12
  g.setFont(C.ui.font(16))
  for _, m in ipairs(C.messages) do
    local w = math.min(900, C.ui.font(16):getWidth(m.text) + 24)
    local _, lines = C.ui.font(16):getWrap(m.text, w - 24)
    local h = #lines * 20 + 10
    g.setColor(0, 0, 0, 0.8 * math.min(1, m.t)) g.rectangle("fill", C.W - w - 12, y, w, h, 8)
    g.setColor(1, 0.9, 0.5, math.min(1, m.t)) g.printf(m.text, C.W - w, y + 5, w - 24)
    y = y + h + 6
  end
  if C.settings.fps then g.setColor(1, 1, 1) g.print(love.timer.getFPS() .. " FPS", 8, C.H - 24) end
  g.pop()
  g.setColor(1, 1, 1)
end

---------------------------------------------------------------- entrada
function C.keypressed(k, rep)
  if k == "f11" then
    C.settings.fullscreen = not C.settings.fullscreen
    love.window.setFullscreen(C.settings.fullscreen) C.save() return
  end
  if k == "f1" and C.stateName ~= "play" then C.doc.toggle() return end
  if C.doc.open then C.doc.keypressed(k) return end
  if k == "tab" then
    local editingCode = C.stateName == "code" or C.stateName == "shaderedit" or C.ui.focus ~= nil or (C.state.typing and C.state.typing())
    if not editingCode and C.stateName ~= "dev" then
      if C.call("canLeave") ~= false then C.switch("dev") end
      return
    elseif C.stateName == "dev" then C.switch("menu") return end
  end
  if C.ui.keypressed(k) then return end
  C.call("keypressed", k, rep)
end
function C.vox(name, pitch)
  local key = "vox_" .. name
  if not C.voxCache[key] then C.voxCache[key] = love.audio.newSource("assets/sounds/" .. key .. ".ogg", "static") end
  local s = C.voxCache[key]:clone()
  s:setPitch(pitch or 1) s:setVolume(C.settings.music) s:play()
end
function C.textinput(t)
  if C.doc.open then C.doc.textinput(t) return end
  if not C.ui.textinput(t) then C.call("textinput", t) end
end
function C.mousepressed(x, y, b, touch)
  local vx, vy = C.toVirtual(x, y)
  C.ui.press(vx, vy, b)
  if C.doc.open then return end
  C.call("mousepressed", vx, vy, b, touch)
end
function C.mousereleased(x, y, b, touch)
  local vx, vy = C.toVirtual(x, y)
  C.call("mousereleased", vx, vy, b, touch)
end
function C.wheel(y) C.ui.wheel(y) if not C.doc.open then C.call("wheelmoved", y) end end
function C.touch(fn, id, x, y) local vx, vy = C.toVirtual(x, y) C.call(fn, id, vx, vy) end
function C.filedropped(f)
  if not C.state or not C.state.filedropped then C.toast("Aquí no se pueden soltar archivos") return end
  local full = f:getFilename()
  local name = full:match("([^/\\]+)$") or "archivo"
  if not f:open("r") then return end
  local data = f:read()
  f:close()
  C.state.filedropped(name, data)
end
return C
