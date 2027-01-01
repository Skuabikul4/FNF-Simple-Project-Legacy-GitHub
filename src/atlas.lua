-- Lee hojas de sprites descritas por: spritemap JSON (Animate "ATLAS"), XML Sparrow/Starling,
-- JSON de TexturePacker/Aseprite (lista u objeto) y TXT "nombre = x y ancho alto".
-- Admite frames recortados (frameX/frameY) y girados 90° para ahorrar espacio.
local A = {}
A.extensions = {"json", "xml", "txt"}

local function unescape(s)
  return (s:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&"))
end
local function truthy(v) return v == true or v == "true" end

-- cada entrada: name, x, y, rw, rh (zona en la imagen), rot, w, h (tamaño del frame), ox, oy
local function entry(out, name, x, y, rw, rh, rot, w, h, ox, oy)
  x, y, rw, rh = tonumber(x), tonumber(y), tonumber(rw), tonumber(rh)
  if not (name and x and y and rw and rh) then return end
  local cw, ch = rot and rh or rw, rot and rw or rh
  out[#out+1] = {name = name, x = x, y = y, rw = rw, rh = rh, rot = rot, cw = cw, ch = ch,
    w = tonumber(w) or cw, h = tonumber(h) or ch, ox = tonumber(ox) or 0, oy = tonumber(oy) or 0}
end

local function xml(text, out, meta)
  for tag in text:gmatch("<SubTexture(.-)/?>") do
    local a = {}
    for k, q, v in tag:gmatch("([%w_:]+)%s*=%s*([\"'])(.-)%2") do a[k] = unescape(v) end
    entry(out, a.name, a.x, a.y, a.width, a.height, truthy(a.rotated), a.frameWidth, a.frameHeight,
      a.frameX and -tonumber(a.frameX), a.frameY and -tonumber(a.frameY))
  end
  meta.format = "xml"
end

local function json(data, out, meta)
  for k, v in pairs(type(data.meta) == "table" and data.meta or {}) do meta[k] = v end
  if data.ATLAS then
    meta.format = "atlas"
    for _, e in ipairs(data.ATLAS.SPRITES or {}) do
      local s = e.SPRITE
      if s then entry(out, s.name, s.x, s.y, s.w, s.h, truthy(s.rotated), s.frameWidth, s.frameHeight, s.frameX and -s.frameX, s.frameY and -s.frameY) end
    end
  elseif data.frames then
    meta.format = "texturepacker"
    local function one(name, f)
      local r = f.frame
      if not r then return end
      local rot = truthy(f.rotated)
      local src, size = f.spriteSourceSize or {}, f.sourceSize or {}
      -- aquí w/h son los del dibujo sin girar
      entry(out, (name:gsub("%.png$", "")), r.x, r.y, rot and r.h or r.w, rot and r.w or r.h, rot, size.w, size.h, src.x, src.y)
    end
    if data.frames[1] then for _, f in ipairs(data.frames) do one(f.filename or f.name or "frame", f) end
    else
      local names = {}
      for n in pairs(data.frames) do names[#names+1] = n end
      table.sort(names)
      for _, n in ipairs(names) do one(n, data.frames[n]) end
    end
  end
end

local function txt(text, out, meta)
  for line in text:gmatch("[^\r\n]+") do
    local n, x, y, w, h = line:match("^%s*(.-)%s*=%s*(%d+)%s+(%d+)%s+(%d+)%s+(%d+)")
    if n then entry(out, n, x, y, w, h, false) end
  end
  meta.format = "txt"
end

-- devuelve lista de entradas y meta; nil si el texto no describe frames
function A.parse(text, ext, decode)
  local out, meta = {}, {}
  text = text:gsub("^\239\187\191", "")
  if ext == "xml" then xml(text, out, meta)
  elseif ext == "txt" then txt(text, out, meta)
  else
    local ok, data = pcall(decode, text)
    if not ok or type(data) ~= "table" then return nil end
    json(data, out, meta)
  end
  if #out == 0 then return nil end
  return out, meta
end

-- nombre de animación de un frame: sin el número final ni separadores
function A.animName(n) return (n:gsub("%.png$", ""):gsub("%d+$", ""):gsub("[%s_%-%.]+$", "")) end
return A
