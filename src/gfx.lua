local C = require("src.core")
local Atlas = require("src.atlas")
local G = {atlases = {}, images = {}, shaders = {}, fonts = {}}
local g = love.graphics

function G.clear() G.images, G.shaders, G.atlases, G.skin, G.hb, G.hudAtlas = {}, {}, {}, nil, nil, {} G.load() end

function G.image(path)
  if not path then return nil end
  if G.images[path] == nil then
    local ok, img = pcall(g.newImage, path, {mipmaps = true})
    if ok then img:setMipmapFilter("linear", 0.6) end  -- un poco más nítido al reducir
    G.images[path] = ok and img or false
    if not ok and C.exists(path) then C.log("Imagen no válida: " .. path) end
  end
  return G.images[path] or nil
end

---------------------------------------------------------------- hojas con descripción (json / xml / txt)
function G.atlasMeta(png)
  if not png then return nil end
  for _, ext in ipairs(Atlas.extensions) do
    local p = png:gsub("%.%w+$", "." .. ext)
    if p ~= png and C.exists(p) then return p end
  end
end
function G.atlas(png, metaPath)
  metaPath = metaPath or G.atlasMeta(png)
  if not metaPath then return nil end
  local key = png .. "|" .. metaPath
  local stamp = (love.filesystem.getInfo(metaPath) or {}).modtime
  local hit = G.atlases[key]
  if hit and hit.stamp == stamp then return hit end
  local img = G.image(png)
  local text = img and love.filesystem.read(metaPath)
  if not text then return nil end
  local list, meta = Atlas.parse(text, metaPath:match("%.(%w+)$"):lower(), C.json.decode)
  if not list then return nil end
  local iw, ih = img:getDimensions()
  local a = {image = img, sprites = {}, names = {}, meta = meta, stamp = stamp}
  for _, f in ipairs(list) do
    f.quad = g.newQuad(f.x, f.y, f.rw, f.rh, iw, ih)
    a.sprites[f.name] = f
    a.names[#a.names+1] = f.name
  end
  G.atlases[key] = a
  return a
end

-- dibuja un frame: (x,y) es el punto donde cae el ancla (ax,ay) del frame sin recortar
function G.drawFrame(s, i, x, y, sx, sy, rot, ax, ay)
  local f = s.list[math.max(1, math.min(i, s.frames))]
  g.push()
  g.translate(x, y)
  if rot and rot ~= 0 then g.rotate(rot) end
  g.scale(sx, sy or sx)
  g.translate(-(ax or f.w / 2), -(ay or f.h / 2))
  if f.rot then g.draw(s.image, f.quad, f.ox, f.oy + f.ch, -math.pi / 2)
  else g.draw(s.image, f.quad, f.ox, f.oy) end
  g.pop()
end

-- franja [a,b] (0-1) de un frame sin rotar, estirada a "len" píxeles
function G.drawSlice(s, x, y, sx, len, rot, a, b)
  local f = s.list[1]
  if not f.slices then f.slices = {} end
  local key = math.floor(a * 1000) * 2000 + math.floor(b * 1000)
  local q = f.slices[key]
  local iw, ih = s.image:getDimensions()
  if not q then
    local qx, qy, qw, qh = f.quad:getViewport()
    -- la cola es vertical y repetible: basta con tomar la franja proporcional
    q = g.newQuad(qx, qy + qh * a, qw, math.max(0.5, qh * (b - a)), iw, ih)
    f.slices[key] = q
  end
  local _, _, _, qh = q:getViewport()
  g.push() g.translate(x, y) g.rotate(rot) g.scale(sx, len / qh) g.translate(-s.w / 2, 0)
  g.draw(s.image, q, f.ox, 0)
  g.pop()
end

local function animation(image, list, fps)
  return {image = image, list = list, frames = #list, fps = fps or 0, w = list[1].w, h = list[1].h}
end
local function natural(a, b)
  local pa, na = a:match("^(.-)(%d*)$")
  local pb, nb = b:match("^(.-)(%d*)$")
  if pa == pb and na ~= "" and nb ~= "" then return tonumber(na) < tonumber(nb) end
  return a < b
end
-- animación de una hoja: todos los frames cuyo nombre (sin número) es "anim"
function G.animFrom(a, anim, fps)
  if not a then return nil end
  local names = {}
  for _, n in ipairs(a.names) do
    if Atlas.animName(n) == anim or (n:sub(1, #anim) == anim and n:sub(#anim + 1):match("^[%s_%-]?%d*$")) then names[#names+1] = n end
  end
  if #names == 0 then return nil end
  table.sort(names, natural)
  local list = {}
  for i, n in ipairs(names) do list[i] = a.sprites[n] end
  return animation(a.image, list, fps or tonumber(a.meta.framerate) or 24)
end

---------------------------------------------------------------- texto con el alfabeto (letras animadas)
local function chars(str) return str:gmatch("[%z\1-\127\194-\244][\128-\191]*") end
local symbols = {period = ".", comma = ",", ["question mark"] = "?", ["exclamation point"] = "!", apostraphie = "'", ["forward slash"] = "/", heart = "♥"}
-- admite nuestro formato (A, A#1, A@sel) y el de FNF ("A bold0000")
local function loadAlphabet(png, meta)
  local a = G.atlas(png, meta)
  if not a then return nil end
  local font = {image = a.image, glyphs = {}, meta = a.meta}
  local names = {}
  for _, n in ipairs(a.names) do names[#names+1] = n end
  table.sort(names, natural)
  local heights, count = 0, 0
  for _, n in ipairs(names) do
    local c, variant
    local bold = n:match("^(.-) bold%d*$")
    if bold then c, variant = symbols[bold] or bold, "normal"
    elseif a.meta.format == "atlas" then
      local base = n:gsub("#%d+$", "")
      if base:sub(-4) == "@sel" then c, variant = base:sub(1, -5), "sel" else c, variant = base, "normal" end
    end
    if c and #c <= 4 then
      font.glyphs[c] = font.glyphs[c] or {normal = {}, sel = {}}
      table.insert(font.glyphs[c][variant], a.sprites[n])
      if c:match("^%u$") then heights, count = heights + a.sprites[n].h, count + 1 end
    end
  end
  if count == 0 then return nil end
  if not font.meta.base then
    local h = heights / count
    font.meta.base, font.meta.center, font.meta.spacing, font.meta.space = 96 / h, h / 2, 0, h * 0.4
  end
  return font
end
local function fontFor(opts)
  if opts and opts.font == "editor" then return G.editorFont end
  return G.alphabet
end
-- string.upper no convierte las letras acentuadas
local accents = {["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ", ["ü"] = "Ü"}
local function glyph(a, c)
  return a.glyphs[c] or a.glyphs[accents[c] or c:upper()]
end
function G.textWidth(str, scale, opts)
  local a, w = fontFor(opts), 0
  scale = scale or 1
  if not a then return C.ui.font(40):getWidth(str) * scale * 2 end
  for c in chars(str) do
    local gl = glyph(a, c)
    w = w + (gl and (gl.normal[1].w + (a.meta.spacing or 0)) or (a.meta.space or 32))
  end
  return w * scale * (a.meta.base or 1)
end
-- y marca la parte alta de la línea; el centro de las mayúsculas queda en y + 62*scale
-- opts.sel = variante resaltada de las letras
function G.text(str, x, y, scale, color, align, opts)
  scale = scale or 1
  local a = fontFor(opts)
  if not a then g.setFont(C.ui.font(math.floor(80 * scale))) g.print(str, x, y) return end
  if align == "center" then x = x - G.textWidth(str, scale, opts) / 2 elseif align == "right" then x = x - G.textWidth(str, scale, opts) end
  local f = scale * (a.meta.base or 1)
  local top = y + 62 * scale - (a.meta.center or 0) * f
  local tick = math.floor((C.time or 0) * (a.meta.fps or 12))
  g.setColor(color or {1, 1, 1})
  local i = 0
  local holder = {image = a.image}
  for c in chars(str) do
    local gl = glyph(a, c)
    if gl then
      i = i + 1
      local list = (opts and opts.sel and #gl.sel > 0) and gl.sel or gl.normal
      holder.list, holder.frames = list, #list
      local fr = list[(tick + i) % #list + 1]
      G.drawFrame(holder, (tick + i) % #list + 1, x, top, f, f, 0, 0, 0)
      x = x + (gl.normal[1].w + (a.meta.spacing or 0)) * f
    else x = x + (a.meta.space or 32) * f end
  end
  g.setColor(1, 1, 1)
end

---------------------------------------------------------------- tiras y rejillas sin descripción
-- cols = 1 (o nada): frames en una columna; cols = 0: en una fila; otro número: rejilla por filas
function G.strip(path, frames, fps, cols)
  local img = G.image(path)
  if not img then return nil end
  frames = math.max(1, math.floor(frames or 1))
  cols = math.floor(cols or 1)
  if cols <= 0 or cols > frames then cols = frames end
  local rows = math.ceil(frames / cols)
  local iw, ih = img:getDimensions()
  local w, h = math.floor(iw / cols), math.floor(ih / rows)
  if w < 1 or h < 1 then return nil end
  local list = {}
  for i = 1, frames do
    local x, y = ((i - 1) % cols) * w, math.floor((i - 1) / cols) * h
    list[i] = {quad = g.newQuad(x, y, w, h, iw, ih), w = w, h = h, ox = 0, oy = 0, cw = w, ch = h}
  end
  return animation(img, list, fps)
end
-- animación sacada de una imagen con su descripción al lado
function G.atlasAnim(png, anim, fps)
  if not png then return nil end
  return G.animFrom(G.atlas(png), anim, fps)
end
-- lista de animaciones de una hoja (vacía si la imagen no lo es)
function G.atlasAnims(png)
  local a = png and G.atlas(png)
  local seen, out = {}, {}
  for _, n in ipairs(a and a.names or {}) do
    local base = Atlas.animName(n)
    if not seen[base] then seen[base] = true out[#out+1] = base end
  end
  return out
end
function G.frameAt(s, t, loop)
  if s.fps <= 0 then return 1 end
  local f = math.floor(t * s.fps)
  if loop then return f % s.frames + 1 end
  return math.min(f + 1, s.frames)
end
-- al pasar el último frame vuelve a "from" (confirm de las notas largas)
function G.frameLoop(s, t, from)
  local f = math.floor(t * s.fps)
  if s.fps <= 0 then return 1 end
  if f < s.frames then return f + 1 end
  from = math.max(1, math.min(from, s.frames))
  return from + (f - s.frames) % (s.frames - from + 1)
end
function G.drawStrip(s, frame, x, y, scale, rot)
  if not s then return end
  G.drawFrame(s, frame, x, y, scale or 1, scale or 1, rot)
end

---------------------------------------------------------------- skin de notas (con sobrescritura por mod)
G.dirs = {"left", "down", "up", "right"}
G.colors = {{0.76, 0.29, 0.78}, {0.16, 0.84, 1}, {0.12, 0.9, 0.27}, {0.98, 0.24, 0.27}}
G.skinParts = {"note", "static", "press", "confirm", "hold", "holdend", "splash", "coverstart", "cover", "coverend", "gold", "ghost", "mine", "paint"}
local logical = {note = 128, static = 128, press = 128, confirm = 160, hold = 52, holdend = 52, splash = 240, coverstart = 240, cover = 240, coverend = 240, gold = 128, ghost = 128, mine = 128, paint = 128}
G.logical = logical

-- nombres que usa el FNF original, para que sus skins (PNG + XML) funcionen tal cual
local function fnfNames(part, i)
  local color = ({"purple", "blue", "green", "red"})[i]
  local Color = color:gsub("^%l", string.upper)
  local dir = G.dirs[i]
  if part == "note" then return {color}
  elseif part == "static" then return {"arrow" .. dir:upper(), "arrow static instance " .. i}
  elseif part == "press" then return {dir .. " press"}
  elseif part == "confirm" then return {dir .. " confirm"}
  elseif part == "hold" then return {color .. " hold piece"}
  elseif part == "holdend" then return {color .. " hold end", i == 1 and "pruple end hold" or (color .. " hold end")}
  elseif part == "splash" then return {"note impact 1 " .. color, "note splash " .. color .. " 1"}
  elseif part == "coverstart" then return {"holdCoverStart" .. Color}
  elseif part == "cover" then return {"holdCover" .. Color}
  elseif part == "coverend" then return {"holdCoverEnd" .. Color} end
  return {}
end

-- todas las hojas (png + descripción) de una carpeta
local function sheets(dir)
  local out = {}
  if not dir then return out end
  for _, f in ipairs(C.files(dir)) do
    if f:lower():match("%.png$") then
      local a = G.atlas(dir .. "/" .. f)
      if a then out[#out+1] = a end
    end
  end
  return out
end

function G.loadSkin(mod)
  local base = C.readJSON("assets/noteskin/noteskin.json", {size = 112, anims = {}})
  local modDir = mod and ("mods/" .. mod .. "/noteskin")
  local over = modDir and C.readJSON(modDir .. "/noteskin.json")
  local cfg = {size = over and over.size or base.size, anims = {}}
  for k, v in pairs(base.anims or {}) do cfg.anims[k] = v end
  for k, v in pairs(over and over.anims or {}) do cfg.anims[k] = v end
  local mine, theirs = sheets("assets/noteskin"), sheets(modDir)
  local skin = {size = cfg.size or 112, cfg = cfg}
  -- escala de una skin con nombres de FNF, a partir del tamaño de su nota
  local fnfRes
  for _, a in ipairs(theirs) do
    local p = G.animFrom(a, "purple")
    if p then fnfRes = p.w / 110 end
  end
  local function fromSheet(list, part, i, an, fps, fnf)
    for _, a in ipairs(list) do
      local s = G.animFrom(a, part .. "_" .. G.dirs[i], fps)
      if s then
        s.res = an.res or (s.w >= logical[part] * 1.6 and 2 or 1)
        return s
      end
      if fnf then
        for _, n in ipairs(fnfNames(part, i)) do
          s = G.animFrom(a, n, fps)
          if s then s.res = fnfRes or 1.4 return s end
        end
      end
    end
  end
  for _, part in ipairs(G.skinParts) do
    skin[part] = {}
    local def, mo = base.anims[part] or {fps = 0}, over and over.anims and over.anims[part] or {}
    for i, d in ipairs(G.dirs) do
      local file = modDir and (modDir .. "/" .. part .. "_" .. d .. ".png")
      local s, an
      if file and C.exists(file) then
        -- imagen suelta del mod: tira o rejilla según su configuración
        an = cfg.anims[part] or {frames = 1, fps = 0}
        s = G.strip(file, an.frames, an.fps, an.cols)
        if s then s.res = an.res and mo.res or (s.w >= logical[part] * 1.6 and 2 or 1) end
      else
        an = {fps = mo.fps or def.fps, loop = mo.loop or def.loop}
        s = fromSheet(theirs, part, i, an, an.fps, true)
        if not s then an.res = def.res s = fromSheet(mine, part, i, an, an.fps) end
      end
      if s then s.loop = an.loop end
      skin[part][i] = s
    end
  end
  -- compatibilidad: un mod antiguo con un único splash.png (blanco, se tiñe)
  if modDir and C.exists(modDir .. "/splash.png") and not C.exists(modDir .. "/splash_left.png") then
    local a = cfg.anims.splash or {frames = 1, fps = 24}
    local s = G.strip(modDir .. "/splash.png", a.frames, a.fps, a.cols)
    if s then s.res = s.w >= 384 and 2 or 1 s.tint = true skin.splash = {s, s, s, s} end
  end
  G.skin = skin
  return skin
end

---------------------------------------------------------------- barra de vida
function G.loadHealthbar(mod)
  local dir = "assets/healthbar"
  if mod and C.exists("mods/" .. mod .. "/healthbar/healthbar.json") then dir = "mods/" .. mod .. "/healthbar" end
  local cfg = C.readJSON(dir .. "/healthbar.json", {})
  local function pick(f) if f and C.exists(dir .. "/" .. f) then return G.image(dir .. "/" .. f) end return G.image("assets/healthbar/" .. (f == cfg.fill and "fill.png" or "frame.png")) end
  G.hb = {cfg = cfg, dir = dir, frame = pick(cfg.frame or "frame.png"), fill = pick(cfg.fill or "fill.png")}
  return G.hb
end
-- Dibujo en 3 partes: los extremos se escalan SIEMPRE proporcionalmente (según el alto)
-- y solo el centro se estira a lo ancho, así el sprite no se deforma.
function G.barSlice(cfg, img)
  local iw, ih = img:getDimensions()
  return math.floor(math.max(0, math.min(cfg.slice or math.min(ih, iw * 0.4), (iw - 2) / 2)))
end
local function draw3(img, w, h, slice)
  local iw, ih = img:getDimensions()
  local s = h / ih
  local cap = slice * s
  if cap * 2 > w then s = s * w / (cap * 2) cap = w / 2 end -- barra muy corta: se reduce todo por igual
  local y = (h - ih * s) / 2
  if slice > 0 then
    g.draw(img, g.newQuad(0, 0, slice, ih, iw, ih), 0, y, 0, s, s)
    g.draw(img, g.newQuad(iw - slice, 0, slice, ih, iw, ih), w - cap, y, 0, s, s)
  end
  if w - cap * 2 > 0 then g.draw(img, g.newQuad(slice, 0, iw - slice * 2, ih, iw, ih), cap, y, 0, (w - cap * 2) / (iw - slice * 2), s) end
end
-- el relleno es un sprite blanco: se usa como máscara y se tiñe
function G.drawHealthbar(hp, y, bump)
  local hb = G.hb
  local cfg = hb.cfg
  local w, h = cfg.width or 620, cfg.height or 40
  local x = (C.W - w) / 2
  y = y or cfg.y or 646
  g.push()
  g.translate(x + w / 2, y + h / 2) g.scale(1 + (bump or 0) * 0.03) g.translate(-w / 2, -h / 2)
  local slice = G.barSlice(cfg, hb.frame)
  -- el relleno puede medir distinto que el marco: el corte se escala en proporción
  local fslice = math.floor(slice * hb.fill:getWidth() / hb.frame:getWidth())
  local pad = (cfg.pad or 0) * h / hb.frame:getHeight()
  local split = math.floor(pad + (w - 2 * pad) * (1 - hp))
  if hp >= 1 then split = 0 elseif hp <= 0 then split = w end
  local function maskShader()
    if not G.mask then
      G.mask = g.newShader([[vec4 effect(vec4 c, Image t, vec2 uv, vec2 sc){ if (Texel(t, uv).a < 0.5) discard; return vec4(1.0); }]])
    end
    g.setShader(G.mask) draw3(hb.fill, w, h, fslice) g.setShader()
  end
  g.stencil(maskShader, "replace", 1)
  g.setStencilTest("greater", 0)
  g.setColor(cfg.left or {0.93, 0.25, 0.33}) g.rectangle("fill", 0, 0, split, h)
  g.setColor(cfg.right or {0.3, 0.92, 0.45}) g.rectangle("fill", split, 0, w - split, h)
  g.setStencilTest()
  g.setColor(1, 1, 1)
  draw3(hb.frame, w, h, slice)
  g.pop()
end

---------------------------------------------------------------- formas
-- rectángulo "abombado": el centro es un poco más grueso que los extremos
function G.bulge(mode, x, y, w, h, b, r)
  b = b or math.min(7, h * 0.11)
  r = math.min(r or h * 0.24, w / 4, (h - b * 2) / 2)
  local pts, N = {}, 18
  local function add(px, py) pts[#pts+1] = px pts[#pts+1] = py end
  local function arch(t) return math.sin(math.pi * t) * b end
  for i = 0, N do local t = i / N add(x + r + (w - 2 * r) * t, y + b - arch(t)) end
  for i = 1, 5 do local a = -math.pi / 2 + math.pi / 2 * i / 5 add(x + w - r + math.cos(a) * r, y + b + r + math.sin(a) * r) end
  for i = 0, 5 do local a = math.pi / 2 * i / 5 add(x + w - r + math.cos(a) * r, y + h - b - r + math.sin(a) * r) end
  for i = 1, N - 1 do local t = i / N add(x + w - r - (w - 2 * r) * t, y + h - b + arch(1 - t)) end
  for i = 0, 5 do local a = math.pi / 2 + math.pi / 2 * i / 5 add(x + r + math.cos(a) * r, y + h - b - r + math.sin(a) * r) end
  for i = 0, 4 do local a = math.pi + math.pi / 2 * i / 5 add(x + r + math.cos(a) * r, y + b + r + math.sin(a) * r) end
  g.polygon(mode, pts)
end
-- placa de botón grafiti: sombra de color, borde negro grueso, relleno y brillo
function G.plate(x, y, w, h, on, alpha)
  alpha = alpha or 1
  local cr, cg, cb, ca = g.getColor()
  local lw = g.getLineWidth()
  local b = math.min(9, h * 0.11)
  if on then g.setColor(0.16, 0.88, 0.92, alpha) else g.setColor(0.05, 0.01, 0.09, 0.55 * alpha) end
  G.bulge("fill", x + 8, y + 8, w, h, b)
  if on then g.setColor(0.93, 0.16, 0.55, alpha) else g.setColor(0.2, 0.09, 0.34, 0.86 * alpha) end
  G.bulge("fill", x, y, w, h, b)
  g.setColor(1, 1, 1, (on and 0.2 or 0.08) * alpha)
  G.bulge("fill", x + 10, y + 7, w - 20, h * 0.36, b * 0.6)
  g.setColor(0.06, 0.01, 0.1, alpha) g.setLineWidth(on and 6 or 4) g.setLineJoin("bevel")
  G.bulge("line", x, y, w, h, b)
  if on then
    -- gotas de pintura bajo la placa seleccionada
    for i, p in ipairs({0.13, 0.19, 0.81}) do
      local dx, len = x + w * p, ({16, 9, 13})[i] + math.sin((C.time or 0) * 3 + i) * 2
      local by = y + h - b + math.sin(math.pi * p) * b + 1
      g.setColor(0.93, 0.16, 0.55, alpha)
      g.rectangle("fill", dx - 4, by - 3, 8, len, 3)
      g.circle("fill", dx, by + len - 2, 5.5)
    end
  end
  g.setLineWidth(lw) g.setColor(cr, cg, cb, ca)
end

---------------------------------------------------------------- HUD
function G.font(file, size)
  local key = file .. size
  if not G.fonts[key] then
    G.fonts[key] = g.newFont("assets/fonts/" .. file .. ".ttf", size, "light", C.px)
  end
  return G.fonts[key]
end
-- texto de marcador: letra gruesa con borde negro, ajustada a píxeles enteros para que no se vea borrosa
function G.hud(text, x, y, size, color, align, width)
  g.setFont(G.font("bold", math.floor(size * 1.05 + 0.5)))
  local k = C.px
  local function snap(v) return math.floor(v * k + 0.5) / k end
  local o = math.max(1, math.floor(math.max(1.5, size / 11) * k + 0.5)) / k
  width = width or C.W
  x, y = snap(x), snap(y)
  g.setColor(0.05, 0.01, 0.09, color and color[4] or 1)
  for i = 0, 15 do
    local a = i * math.pi / 8
    g.printf(text, snap(x + math.cos(a) * o), snap(y + math.sin(a) * o), width, align or "left")
  end
  g.printf(text, x, snap(y + o * 2), width, align or "left")
  g.setColor(color or {1, 1, 1})
  g.printf(text, x, y, width, align or "left")
  g.setColor(1, 1, 1)
end
-- sprites del HUD (hoja assets/hud/hud.png a 2x); un mod puede traer imágenes sueltas (a 1x)
-- o su propia hoja mods/<mod>/hud/hud.png + .json/.xml
G.hudAtlas = {}
function G.hudSprite(mod, name)
  local dir = mod and ("mods/" .. mod .. "/hud/")
  if dir then
    if C.exists(dir .. name .. ".png") then return G.strip(dir .. name .. ".png", 1), 1 end
    if C.exists(dir .. "hud.png") then
      local s = G.atlasAnim(dir .. "hud.png", name)
      if s then return s, 2 end
    end
  end
  if G.hudAtlas[name] == nil then G.hudAtlas[name] = G.atlasAnim("assets/hud/hud.png", name) or false end
  return G.hudAtlas[name] or nil, 2
end

---------------------------------------------------------------- shaders
function G.shaderList(mod)
  local out, seen = {}, {}
  local dirs = {"assets/shaders"}
  if mod then dirs[#dirs+1] = "mods/" .. mod .. "/shaders" end
  for _, d in ipairs(dirs) do
    for _, f in ipairs(C.files(d, "glsl")) do
      local n = f:gsub("%.glsl$", "")
      if not seen[n] then seen[n] = true out[#out+1] = n end
    end
  end
  return out
end
function G.shaderPath(name)
  local mod = G.shaderMod
  if mod and C.exists("mods/" .. mod .. "/shaders/" .. name .. ".glsl") then return "mods/" .. mod .. "/shaders/" .. name .. ".glsl" end
  return "assets/shaders/" .. name .. ".glsl"
end
function G.shader(name)
  local path = G.shaderPath(name)
  if G.shaders[path] == nil then
    local src = love.filesystem.read(path)
    G.shaders[path] = false
    if src then
      local ok, sh = pcall(g.newShader, src)
      if ok then G.shaders[path] = sh else C.log("Shader " .. name .. ": " .. tostring(sh)) end
    end
  end
  return G.shaders[path] or nil
end

---------------------------------------------------------------- fondos y objetos de nivel
function G.cover(img, zoom, ox, oy)
  local s = math.max(C.W / img:getWidth(), C.H / img:getHeight()) * (zoom or 1)
  g.draw(img, C.W / 2 + (ox or 0), C.H / 2 + (oy or 0), 0, s, s, img:getWidth() / 2, img:getHeight() / 2)
end
function G.hex(s, a)
  s = tostring(s or ""):gsub("#", "")
  if #s < 6 then return {1, 1, 1, a or 1} end
  return {(tonumber(s:sub(1, 2), 16) or 255) / 255, (tonumber(s:sub(3, 4), 16) or 255) / 255, (tonumber(s:sub(5, 6), 16) or 255) / 255, a or 1}
end

-- un mod puede traer sus propias letras en mods/<mod>/fonts/
function G.refreshAlphabet()
  local mod = C.content.current()
  local dir = mod and ("mods/" .. mod .. "/fonts/")
  local png = "assets/fonts/Alphabet-Spritemap.png"
  if dir then
    for _, n in ipairs({"Alphabet-Spritemap.png", "alphabet.png", "Alphabet.png"}) do
      if C.exists(dir .. n) then png = dir .. n break end
    end
  end
  if png == G.alphaKey then return end
  -- la descripción puede ser Alphabet.json (nuestro nombre) o tener el mismo nombre que la imagen
  local meta = G.atlasMeta(png)
  local named = png:gsub("Alphabet%-Spritemap%.png$", "Alphabet.json")
  if named ~= png and C.exists(named) then meta = named end
  local font = meta and loadAlphabet(png, meta)
  if font then G.alphabet, G.alphaKey = font, png end
end
function G.load()
  G.alphaKey = "assets/fonts/Alphabet-Spritemap.png"
  G.alphabet = loadAlphabet(G.alphaKey, "assets/fonts/Alphabet.json")
  -- los editores conservan sus letras de siempre
  G.editorFont = loadAlphabet("assets/fonts/Editor-Spritemap.png", "assets/fonts/Editor.json") or G.alphabet
end
return G
