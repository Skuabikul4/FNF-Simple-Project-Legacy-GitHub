local C = require("src.core")
local Sheet = require("src.sheet")
local Atlas = require("src.atlas")
local G_ = {}
local g = love.graphics
local S = {items = {}, sel = 1, name = "mi_sprite", fps = 24, t = 0, layout = Sheet.layouts[1], format = Sheet.formats[1], pad = 2, cols = 4, rows = 1, top = 0, raw = {}, meta = {}}

local function root() local m = C.content.current() return m and ("mods/" .. m) or "generador" end
local function push(id, anim, file)
  S.items[#S.items+1] = {data = id, image = g.newImage(id), anim = anim, file = file}
  return S.items[#S.items]
end
local function base(f) return (f:gsub("%.%w+$", "")) end

-- cuando ya están la imagen y su descripción, la hoja se separa en frames
local function trySplit(key)
  local raw, meta = S.raw[key], S.meta[key]
  if not raw or not meta then return false end
  local frames = Sheet.split(raw.data, meta.text, meta.ext)
  if not frames or #frames == 0 then C.toast("La descripción no coincide con " .. raw.file) return false end
  for i, it in ipairs(S.items) do if it == raw then table.remove(S.items, i) break end end
  for _, f in ipairs(frames) do push(f.data, f.anim, f.file) end
  S.raw[key], S.meta[key] = nil, nil
  S.sel = #S.items
  C.toast(#frames .. " frames importados de " .. raw.file)
  return true
end

local function add(data, name, filename)
  local ext = (filename:match("%.(%w+)$") or ""):lower()
  if ext == "json" or ext == "xml" or ext == "txt" then
    S.meta[base(filename)] = {text = data, ext = ext}
    if not trySplit(base(filename)) then C.toast("Ahora suelta la imagen " .. base(filename) .. ".png") end
    return
  end
  local ok, id = pcall(function() return love.image.newImageData(love.filesystem.newFileData(data, filename)) end)
  if not ok then C.toast("No es una imagen válida: " .. filename) return end
  local anim = base(filename):gsub("[_%- ]?%d+$", "")
  S.raw[base(filename)] = push(id, name or (anim ~= "" and anim or "anim"), filename)
  S.sel = #S.items
  trySplit(base(filename))
end
function G_.enter() love.filesystem.createDirectory(root() .. "/import") end
function G_.update(dt) S.t = S.t + dt end
function G_.filedropped(name, data) add(data, nil, name) end

local function export()
  local name = C.safeName(S.name) ~= "" and C.safeName(S.name) or "sprite"
  local out = root() .. "/export/" .. name
  local n, info = Sheet.export(S.items, out, name, {fps = S.fps, layout = S.layout, format = S.format, pad = S.pad})
  if n then C.toast("Generado (" .. info .. ") en " .. out) S.out, S.outName = out, name else C.toast(info) end
end

function G_.draw()
  local U = C.ui
  C.ui.editorBg()
  U.header("Generador de animaciones")
  local names = {}
  for i, it in ipairs(S.items) do names[i] = string.format("%d. [%s]  %s", i, it.anim, it.file) end
  local p = U.list("gen", names, S.sel, 10, 64, 440, 420)
  if p then S.sel = p end
  local it = S.items[S.sel]
  if it then
    local v, c = U.input("anim" .. tostring(it), it.anim, 10, 512, 440, "Nombre de animación (Enter para aplicar)")
    if c then it.anim = v end
    if U.button("Subir", 10, 550, 140, 30) and S.sel > 1 then S.items[S.sel], S.items[S.sel-1] = S.items[S.sel-1], it S.sel = S.sel - 1 end
    if U.button("Bajar", 160, 550, 140, 30) and S.sel < #S.items then S.items[S.sel], S.items[S.sel+1] = S.items[S.sel+1], it S.sel = S.sel + 1 end
    if U.button("Quitar", 310, 550, 140, 30) then table.remove(S.items, S.sel) S.sel = math.max(1, S.sel - 1) end
  end
  S.cols = U.number("gcols", S.cols, 10, 610, 130, "Columnas", 1, 1, 64)
  S.rows = U.number("grows", S.rows, 150, 610, 130, "Filas", 1, 1, 64)
  if U.button("Cortar rejilla", 290, 610, 160, 30) and it then
    local parts = Sheet.slice(it.data, S.cols, S.rows)
    if parts and #parts > 1 then
      table.remove(S.items, S.sel)
      for i, d in ipairs(parts) do
        local item = push(d, it.anim, base(it.file) .. "_" .. (i - 1))
        table.remove(S.items) table.insert(S.items, S.sel + i - 1, item)
      end
    end
  end
  if U.button("Cargar carpeta import/", 10, 648, 215, 32) then
    local d = root() .. "/import"
    local have = {}
    for _, i in ipairs(S.items) do have[i.file] = true end
    local before = #S.items
    -- primero las descripciones, así las hojas se separan solas
    for _, f in ipairs(C.files(d)) do
      local l = f:lower()
      if l:match("%.json$") or l:match("%.xml$") or l:match("%.txt$") then S.meta[base(f)] = {text = love.filesystem.read(d .. "/" .. f), ext = l:match("%.(%w+)$")} end
    end
    for _, f in ipairs(C.files(d)) do
      if (f:lower():match("%.png$") or f:lower():match("%.jpg$")) and not have[f] then add(love.filesystem.read(d .. "/" .. f), nil, f) end
    end
    C.toast(math.max(0, #S.items - before) .. " imágenes añadidas")
  end
  if U.button("Abrir import/", 235, 648, 130, 32) then C.openFolder(root() .. "/import") end
  if U.button("Vaciar", 375, 648, 75, 32) then S.items, S.sel, S.raw, S.meta = {}, 1, {}, {} end

  U.panel(465, 64, 805, 462, "Animaciones")
  local order, map = Sheet.group(S.items)
  if #order == 0 then
    U.label("Arrastra imágenes a la ventana, o ponlas en la carpeta import/ y pulsa 'Cargar'.\n\nLas que comparten nombre forman una animación.\n\nTambién puedes soltar una hoja ya hecha (PNG + XML, JSON o TXT) para separarla y volver a empaquetarla, o cortar una rejilla sin descripción.", 500, 170, 19, nil, 735, "center")
  else
    local visible, rowh = 5, 84
    if U.hover(465, 64, 805, 462) and U.wheelY ~= 0 then S.top = S.top - U.wheelY end
    S.top = math.max(0, math.min(S.top, #order - visible))
    for k = 1, math.min(visible, #order - S.top) do
      local n = order[S.top + k]
      local y = 94 + (k - 1) * rowh
      U.label(n, 478, y + 18, 15, {1, 0.85, 0.4}, 150)
      U.label(#map[n] .. " frames", 478, y + 40, 13, {1, 1, 1, 0.6}, 150)
      local step = math.min(rowh, 620 / #map[n])
      for i, e in ipairs(map[n]) do
        local x = 632 + (i - 1) * step
        g.setColor(1, 1, 1, 0.14) g.rectangle("line", x, y, rowh - 4, rowh - 4) g.setColor(1, 1, 1)
        local w, h = e.image:getDimensions()
        local s = math.min(1, (rowh - 8) / w, (rowh - 8) / h)
        g.draw(e.image, x + (rowh - 4) / 2, y + (rowh - 4) / 2, 0, s, s, w / 2, h / 2)
      end
    end
    if #order > visible then U.label((S.top + 1) .. "-" .. (S.top + visible) .. " de " .. #order .. " (rueda)", 1100, 74, 13, {1, 1, 1, 0.6}) end
  end

  S.layout = U.cycle(S.layout, Sheet.layouts, 480, 562, 250, "Disposición")
  S.format = U.cycle(S.format, Sheet.formats, 742, 562, 250, "Archivo de datos")
  S.name = U.input("gname", S.name, 480, 618, 230, "Nombre del archivo")
  S.fps = U.number("gfps", S.fps, 722, 618, 130, "FPS", 1, 1, 120)
  S.pad = U.number("gpad", S.pad, 862, 618, 130, "Margen", 1, 0, 32)
  if U.button("GENERAR", 480, 660, 512, 30, {color = U.colors.ok}) then export() end
  if S.out and U.button("Abrir resultado", 480, 694, 250, 24) then C.openFolder(S.out) end
  local m = C.content.current()
  if S.out and m and U.button("Copiar a images/", 742, 694, 250, 24) then
    for _, f in ipairs(C.files(S.out .. "/strips", "png")) do C.writeFile("mods/" .. m .. "/images/" .. f, love.filesystem.read(S.out .. "/strips/" .. f)) end
    for _, f in ipairs(C.files(S.out)) do
      if (f:match("%.png$") or f:match("%.json$") or f:match("%.xml$")) and not f:match("%-anims") then C.writeFile("mods/" .. m .. "/images/" .. f, love.filesystem.read(S.out .. "/" .. f)) end
    end
    C.gfx.clear() C.toast("Tiras y hoja copiadas a images/")
  end

  if it then
    local a = map[it.anim ~= "" and it.anim or "anim"]
    if a then
      local f = a[math.floor(S.t * S.fps) % #a + 1]
      U.label("Vista previa: " .. it.anim, 1012, 540, 15, nil, 255)
      local w, h = f.image:getDimensions()
      local k = math.min(1, 250 / w, 140 / h)
      g.draw(f.image, 1140, 640, 0, k, k, w / 2, h / 2)
    end
  end
end
function G_.keypressed(k) if k == "escape" then C.switch("dev") end end
function G_.add(data, anim, file) add(data, anim, file) end
function G_.debug() return S, export end
return G_
