-- Ejemplo de script propio de una canción: en la recta final los receptores "laten".
function onBeat(beat)
  if beat >= 208 and beat < 240 then
    local flecha = 4 + beat % 4
    setStrum(flecha, "scale", 1.3)
    setStrum(flecha, "scale", 1, 0.35, "salida")
  end
end
