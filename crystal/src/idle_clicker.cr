require "lib_c"
require "./game/raylib_lib"
require "./game/raylib"
require "./game/run"

Raylib.window(Game::WINDOW_W, Game::WINDOW_H, "Idle Clicker") do
  Game.new.run
end
