@[Link("raylib")]
lib LibRaylib
  struct Color
    r, g, b, a : UInt8
  end

  struct Vector2
    x, y : Float32
  end

  struct Rectangle
    x, y, width, height : Float32
  end

  fun init_window = InitWindow(width : Int32, height : Int32, title : LibC::Char*)
  fun close_window = CloseWindow
  fun window_should_close = WindowShouldClose : Bool
  fun set_target_fps = SetTargetFPS(fps : Int32)

  fun begin_drawing = BeginDrawing
  fun end_drawing = EndDrawing
  fun clear_background = ClearBackground(color : Color)

  fun draw_rectangle = DrawRectangle(x : Int32, y : Int32, w : Int32, h : Int32, color : Color)
  fun draw_rectangle_lines_ex = DrawRectangleLinesEx(rec : Rectangle, line_thick : Float32, color : Color)
  fun draw_text = DrawText(text : LibC::Char*, x : Int32, y : Int32, font_size : Int32, color : Color)
  fun measure_text = MeasureText(text : LibC::Char*, font_size : Int32) : Int32

  fun get_mouse_position = GetMousePosition : Vector2
  fun is_mouse_button_pressed = IsMouseButtonPressed(button : Int32) : Bool
  fun get_frame_time = GetFrameTime : Float32

  fun check_collision_point_rec = CheckCollisionPointRec(point : Vector2, rec : Rectangle) : Bool

  struct Texture2D
    id : UInt32
    width : Int32
    height : Int32
    mipmaps : Int32
    format : Int32
  end

  fun load_texture = LoadTexture(file_name : LibC::Char*) : Texture2D
  fun unload_texture = UnloadTexture(texture : Texture2D)
  fun draw_texture_pro = DrawTexturePro(texture : Texture2D, source : Rectangle, dest : Rectangle, origin : Vector2, rotation : Float32, tint : Color)

  MOUSE_BUTTON_LEFT = 0
end
