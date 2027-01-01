local C = require("src.core")
local M = {}
local g = love.graphics
local sel, newName, confirmDel = 1, "MiMod", false

function M.enter() C.content.refresh() confirmDel = false end
function M.draw()
  local U, T = C.ui, C.content
  C.ui.editorBg()
  U.header("Mods")
  local names = {}
  for i, m in ipairs(T.mods) do names[i] = (m.enabled and "[ON]  " or "[OFF] ") .. m.name end
  local p = U.list("mods", names, sel, 20, 70, 380, 520)
  if p then sel = p confirmDel = false end
  newName = U.input("newmod", newName, 20, 625, 240, "Nuevo mod")
  if U.button("Crear", 270, 625, 130, 30) then
    local n, err = T.create(newName)
    if n then C.settings.mod = n C.save() C.toast("Mod creado: " .. n) for i, m in ipairs(T.mods) do if m.id == n then sel = i end end
    else C.toast(err) end
  end
  local m = T.mods[sel]
  if not m then U.label("Crea tu primer mod abajo a la izquierda.", 440, 100, 22) return end
  U.panel(420, 70, 840, 610, m.id)
  local dirty
  local function field(key, label, y)
    local v, ch = U.input("m_" .. m.id .. key, m[key] or "", 440, y, 800, label)
    if ch then m[key] = v dirty = true end
  end
  field("name", "Nombre", 130)
  field("author", "Autor", 190)
  field("description", "Descripción", 250)
  local en, ch = U.toggle("Activado", m.enabled, 440, 300, 240)
  if ch then m.enabled = en dirty = true end
  if dirty then
    local d = {name = m.name, author = m.author, description = m.description, enabled = m.enabled}
    C.writeJSON("mods/" .. m.id .. "/mod.json", d)
    T.refresh()
  end
  if U.button("Editar este mod", 700, 300, 240, 32) then C.settings.mod = m.id C.save() C.switch("dev") return end
  if U.button("Abrir carpeta", 960, 300, 240, 32) then C.openFolder("mods/" .. m.id) end
  U.label("Canciones del mod: " .. #T.songsOf(m.id) .. "\n\nEstructura de la carpeta:\n  songs/<canción>/  song.json, inst.ogg, voices.ogg, chart-<Dif>.json, scripts .lua/.py\n  images/   stages/   scripts/   shaders/   noteskin/   healthbar/\n  import/  (imágenes para el generador)     export/  (resultados)\n\nPara instalar un mod de otra persona, copia su carpeta dentro de 'mods' y vuelve a entrar aquí.", 440, 360, 17, {0.85, 0.85, 0.95}, 800)
  if U.button(confirmDel and "¿Seguro? Pulsa otra vez para borrar" or "Borrar mod", 440, 625, 340, 34, {color = U.colors.danger}) then
    if confirmDel then
      T.remove("mods/" .. m.id) T.refresh() sel = 1 confirmDel = false
    else confirmDel = true end
  end
end
function M.keypressed(k) if k == "escape" then C.switch("dev") end end
return M
