local core = require("src.core")

function love.load(args)
  core.load(args)
end
function love.update(dt) core.update(math.min(dt, 0.1)) end
function love.draw() core.draw() end
function love.keypressed(k, sc, rep) core.keypressed(k, rep) end
function love.keyreleased(k) core.call("keyreleased", k) end
function love.textinput(t) core.textinput(t) end
function love.mousepressed(x, y, b, touch) core.mousepressed(x, y, b, touch) end
function love.mousereleased(x, y, b, touch) core.mousereleased(x, y, b, touch) end
function love.wheelmoved(x, y) core.wheel(y) end
function love.filedropped(f) core.filedropped(f) end
function love.touchpressed(id, x, y) core.touch("touchpressed", id, x, y) end
function love.touchreleased(id, x, y) core.touch("touchreleased", id, x, y) end
