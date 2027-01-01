function love.conf(t)
  t.identity = "fnf-simple-legacy"
  t.version = "11.4"
  t.window.title = "FNF Simple Project: Legacy"
  t.window.icon = "assets/icon.png"
  t.window.width, t.window.height = 1280, 720
  t.window.resizable = true
  t.window.highdpi = true -- sin esto Windows estira la ventana y todo se ve borroso
  t.window.vsync = 1
  t.modules.physics = false
end
