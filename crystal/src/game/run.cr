require "./raylib_lib"
require "./raylib"
require "./ui_helpers"

class Game
  WINDOW_W = 800
  WINDOW_H = 600

  TITLE_Y    =  30
  CURRENCY_Y =  90
  PASSIVE_Y  = 140

  CLICK_BUTTON    = LibRaylib::Rectangle.new(x: 80.0_f32, y: 220.0_f32, width: 240.0_f32, height: 240.0_f32)
  CLICK_UPGRADE   = LibRaylib::Rectangle.new(x: 400.0_f32, y: 220.0_f32, width: 320.0_f32, height: 110.0_f32)
  PASSIVE_UPGRADE = LibRaylib::Rectangle.new(x: 400.0_f32, y: 350.0_f32, width: 320.0_f32, height: 110.0_f32)

  COIN_FRAMES     =         8
  COIN_FRAME_W    = 128.0_f32
  COIN_FRAME_H    = 128.0_f32
  COIN_FRAME_TIME =      0.06
  COIN_SHEET_PATH = "../assets/coin_sheet.png"

  COIN_DEST = LibRaylib::Rectangle.new(x: 125.0_f32, y: 232.0_f32, width: 150.0_f32, height: 150.0_f32)

  def initialize
    @currency = 0_i64
    @click_power = 1
    @passive_rate = 0
    @click_cost = 10
    @passive_cost = 25
    @accumulator = 0.0
    @coin = LibRaylib.load_texture(COIN_SHEET_PATH)
    @anim_playing = false
    @anim_frame = 0
    @anim_timer = 0.0
  end

  def run
    until LibRaylib.window_should_close
      update(Raylib.frame_time)
      draw
    end
  ensure
    LibRaylib.unload_texture(@coin)
  end

  private def update(dt : Float32)
    @accumulator += dt.to_f64 * @passive_rate.to_f64
    while @accumulator >= 1.0
      @currency += 1
      @accumulator -= 1.0
    end

    if @anim_playing
      @anim_timer += dt.to_f64
      while @anim_timer >= COIN_FRAME_TIME
        @anim_timer -= COIN_FRAME_TIME
        @anim_frame += 1
        if @anim_frame >= COIN_FRAMES
          @anim_frame = COIN_FRAMES - 1
          @anim_playing = false
          @currency += @click_power
          break
        end
      end
    end

    mouse = Raylib.get_mouse_position
    if Raylib.is_mouse_button_pressed(LibRaylib::MOUSE_BUTTON_LEFT)
      if Raylib.check_collision_point_rec(mouse, CLICK_BUTTON)
        @anim_playing = true
        @anim_frame = 0
        @anim_timer = 0.0
      elsif Raylib.check_collision_point_rec(mouse, CLICK_UPGRADE) && @currency >= @click_cost
        @currency -= @click_cost
        @click_power += 1
        @click_cost = next_cost(@click_cost)
      elsif Raylib.check_collision_point_rec(mouse, PASSIVE_UPGRADE) && @currency >= @passive_cost
        @currency -= @passive_cost
        @passive_rate += 1
        @passive_cost = next_cost(@passive_cost)
      end
    end
  end

  private def draw
    Raylib.begin_drawing
    Raylib.clear_background(Raylib::Colors::RAYWHITE)

    draw_centered_text("Idle Clicker", 0, WINDOW_W, TITLE_Y, FONT_TITLE, Raylib::Colors::DARKGRAY)
    draw_centered_text("Currency: #{@currency}", 0, WINDOW_W, CURRENCY_Y, FONT_LARGE, Raylib::Colors::BLACK)
    draw_centered_text("+#{@passive_rate}/sec", 0, WINDOW_W, PASSIVE_Y, FONT_MEDIUM, Raylib::Colors::DARKGREEN)

    Raylib.draw_rectangle(CLICK_BUTTON.x.to_i, CLICK_BUTTON.y.to_i,
      CLICK_BUTTON.width.to_i, CLICK_BUTTON.height.to_i, Raylib::Colors::GREEN)
    Raylib.draw_rectangle_lines_ex(CLICK_BUTTON, 3.0_f32, Raylib::Colors::DARKGREEN)

    coin_src = LibRaylib::Rectangle.new(
      x: @anim_frame.to_f32 * COIN_FRAME_W, y: 0.0_f32,
      width: COIN_FRAME_W, height: COIN_FRAME_H)
    origin = LibRaylib::Vector2.new(x: 0.0_f32, y: 0.0_f32)
    Raylib.draw_texture_pro(@coin, coin_src, COIN_DEST, origin, 0.0_f32, Raylib::Colors::WHITE)

    top_y = 388
    cx = CLICK_BUTTON.x.to_i
    cw = CLICK_BUTTON.width.to_i
    draw_centered_text("CLICK", cx, cw, top_y, FONT_TITLE, Raylib::Colors::BLACK)
    draw_centered_text("(+#{@click_power})", cx, cw, top_y + FONT_TITLE, FONT_LARGE, Raylib::Colors::BLACK)

    draw_upgrade_button(CLICK_UPGRADE, "Click Power",
      "Level: #{@click_power}", "+1 per click", "Cost: #{@click_cost}",
      @currency >= @click_cost)
    draw_upgrade_button(PASSIVE_UPGRADE, "Passive Income",
      "Level: #{@passive_rate}", "+1 per second", "Cost: #{@passive_cost}",
      @currency >= @passive_cost)

    Raylib.end_drawing
  end

  private def next_cost(c : Int32) : Int32
    (c * 3) // 2
  end
end
