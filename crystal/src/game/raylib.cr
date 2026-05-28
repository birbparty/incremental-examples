require "./raylib_lib"

module Raylib
  module Colors
    RAYWHITE  = LibRaylib::Color.new(r: 245_u8, g: 245_u8, b: 245_u8, a: 255_u8)
    BLACK     = LibRaylib::Color.new(r: 0_u8, g: 0_u8, b: 0_u8, a: 255_u8)
    DARKGRAY  = LibRaylib::Color.new(r: 80_u8, g: 80_u8, b: 80_u8, a: 255_u8)
    LIGHTGRAY = LibRaylib::Color.new(r: 200_u8, g: 200_u8, b: 200_u8, a: 255_u8)
    GREEN     = LibRaylib::Color.new(r: 0_u8, g: 228_u8, b: 48_u8, a: 255_u8)
    DARKGREEN = LibRaylib::Color.new(r: 0_u8, g: 117_u8, b: 44_u8, a: 255_u8)
    SKYBLUE   = LibRaylib::Color.new(r: 102_u8, g: 191_u8, b: 255_u8, a: 255_u8)
    RED       = LibRaylib::Color.new(r: 230_u8, g: 41_u8, b: 55_u8, a: 255_u8)
    WHITE     = LibRaylib::Color.new(r: 255_u8, g: 255_u8, b: 255_u8, a: 255_u8)
  end

  def self.window(w : Int32, h : Int32, title : String, fps = 60, &)
    LibRaylib.init_window(w, h, title)
    LibRaylib.set_target_fps(fps)
    begin
      yield
    ensure
      LibRaylib.close_window
    end
  end

  def self.begin_drawing
    LibRaylib.begin_drawing
  end

  def self.end_drawing
    LibRaylib.end_drawing
  end

  def self.clear_background(color : LibRaylib::Color)
    LibRaylib.clear_background(color)
  end

  def self.draw_rectangle(x : Int32, y : Int32, w : Int32, h : Int32, color : LibRaylib::Color)
    LibRaylib.draw_rectangle(x, y, w, h, color)
  end

  def self.draw_rectangle_lines_ex(rec : LibRaylib::Rectangle, line_thick : Float32, color : LibRaylib::Color)
    LibRaylib.draw_rectangle_lines_ex(rec, line_thick, color)
  end

  def self.draw_text(text : String, x : Int32, y : Int32, font_size : Int32, color : LibRaylib::Color)
    LibRaylib.draw_text(text, x, y, font_size, color)
  end

  def self.measure_text(text : String, font_size : Int32) : Int32
    LibRaylib.measure_text(text, font_size)
  end

  def self.draw_texture_pro(texture : LibRaylib::Texture2D, source : LibRaylib::Rectangle,
                            dest : LibRaylib::Rectangle, origin : LibRaylib::Vector2,
                            rotation : Float32, tint : LibRaylib::Color)
    LibRaylib.draw_texture_pro(texture, source, dest, origin, rotation, tint)
  end

  def self.get_mouse_position : LibRaylib::Vector2
    LibRaylib.get_mouse_position
  end

  def self.is_mouse_button_pressed(button : Int32) : Bool
    LibRaylib.is_mouse_button_pressed(button)
  end

  def self.check_collision_point_rec(point : LibRaylib::Vector2, rec : LibRaylib::Rectangle) : Bool
    LibRaylib.check_collision_point_rec(point, rec)
  end

  def self.frame_time : Float32
    LibRaylib.get_frame_time
  end
end
