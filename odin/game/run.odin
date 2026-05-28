package game

import rl "vendor:raylib"
import "core:fmt"

WINDOW_W :: 800
WINDOW_H :: 600

TITLE_Y    :: 30
CURRENCY_Y :: 90
PASSIVE_Y  :: 140

CLICK_BUTTON    :: rl.Rectangle{x =  80, y = 220, width = 240, height = 240}
CLICK_UPGRADE   :: rl.Rectangle{x = 400, y = 220, width = 320, height = 110}
PASSIVE_UPGRADE :: rl.Rectangle{x = 400, y = 350, width = 320, height = 110}

COIN_FRAMES     :: 8
COIN_FRAME_W    :: 128
COIN_FRAME_H    :: 128
COIN_FRAME_TIME :: 0.06
COIN_SHEET_PATH :: "../assets/coin_sheet.png"

COIN_DEST :: rl.Rectangle{x = 125, y = 232, width = 150, height = 150}

CLICK_COST_INIT   :: 10
PASSIVE_COST_INIT :: 25

Game_State :: struct {
	currency:     i64,
	click_power:  i32,
	passive_rate: i32,
	click_cost:   i32,
	passive_cost: i32,
	accumulator:  f64,
	coin:         rl.Texture2D,
	anim_playing: bool,
	anim_frame:   i32,
	anim_timer:   f64,
}

next_cost :: proc(c: i32) -> i32 {
	return (c * 3) / 2
}

run :: proc() {
	s := Game_State{
		click_power  = 1,
		click_cost   = CLICK_COST_INIT,
		passive_cost = PASSIVE_COST_INIT,
		coin         = rl.LoadTexture(COIN_SHEET_PATH),
	}
	defer rl.UnloadTexture(s.coin)

	for !rl.WindowShouldClose() {
		defer free_all(context.temp_allocator)
		dt := rl.GetFrameTime()
		update(&s, dt)
		draw(&s)
	}
}

update :: proc(s: ^Game_State, dt: f32) {
	s.accumulator += f64(dt) * f64(s.passive_rate)
	for s.accumulator >= 1.0 {
		s.currency    += 1
		s.accumulator -= 1.0
	}

	if s.anim_playing {
		s.anim_timer += f64(dt)
		for s.anim_timer >= COIN_FRAME_TIME {
			s.anim_timer -= COIN_FRAME_TIME
			s.anim_frame += 1
			if s.anim_frame >= COIN_FRAMES {
				s.anim_frame   = COIN_FRAMES - 1
				s.anim_playing = false
				s.currency    += i64(s.click_power)
				break
			}
		}
	}

	mouse := rl.GetMousePosition()
	if rl.IsMouseButtonPressed(.LEFT) {
		if rl.CheckCollisionPointRec(mouse, CLICK_BUTTON) {
			s.anim_playing = true
			s.anim_frame   = 0
			s.anim_timer   = 0.0
		} else if rl.CheckCollisionPointRec(mouse, CLICK_UPGRADE) && s.currency >= i64(s.click_cost) {
			s.currency    -= i64(s.click_cost)
			s.click_power += 1
			s.click_cost   = next_cost(s.click_cost)
		} else if rl.CheckCollisionPointRec(mouse, PASSIVE_UPGRADE) && s.currency >= i64(s.passive_cost) {
			s.currency     -= i64(s.passive_cost)
			s.passive_rate += 1
			s.passive_cost  = next_cost(s.passive_cost)
		}
	}
}

draw :: proc(s: ^Game_State) {
	rl.BeginDrawing()
	rl.ClearBackground(rl.RAYWHITE)

	draw_centered_text("Idle Clicker", 0, WINDOW_W, TITLE_Y, FONT_TITLE, rl.DARKGRAY)
	draw_centered_text(fmt.ctprintf("Currency: %d", s.currency),
	                   0, WINDOW_W, CURRENCY_Y, FONT_LARGE, rl.BLACK)
	draw_centered_text(fmt.ctprintf("+%d/sec", s.passive_rate),
	                   0, WINDOW_W, PASSIVE_Y, FONT_MEDIUM, rl.DARKGREEN)

	rl.DrawRectangle(i32(CLICK_BUTTON.x), i32(CLICK_BUTTON.y),
	                 i32(CLICK_BUTTON.width), i32(CLICK_BUTTON.height), rl.GREEN)
	rl.DrawRectangleLinesEx(CLICK_BUTTON, 3, rl.DARKGREEN)

	coin_src := rl.Rectangle{
		x = f32(s.anim_frame) * COIN_FRAME_W, y = 0,
		width = COIN_FRAME_W, height = COIN_FRAME_H,
	}
	rl.DrawTexturePro(s.coin, coin_src, COIN_DEST, rl.Vector2{0, 0}, 0, rl.WHITE)

	top_y   := i32(388)
	draw_centered_text("CLICK", i32(CLICK_BUTTON.x), i32(CLICK_BUTTON.width),
	                   top_y, FONT_TITLE, rl.BLACK)
	draw_centered_text(fmt.ctprintf("(+%d)", s.click_power),
	                   i32(CLICK_BUTTON.x), i32(CLICK_BUTTON.width),
	                   top_y + FONT_TITLE, FONT_LARGE, rl.BLACK)

	draw_upgrade_button(
		CLICK_UPGRADE, "Click Power",
		fmt.ctprintf("Level: %d", s.click_power),
		"+1 per click",
		fmt.ctprintf("Cost: %d", s.click_cost),
		s.currency >= i64(s.click_cost),
	)
	draw_upgrade_button(
		PASSIVE_UPGRADE, "Passive Income",
		fmt.ctprintf("Level: %d", s.passive_rate),
		"+1 per second",
		fmt.ctprintf("Cost: %d", s.passive_cost),
		s.currency >= i64(s.passive_cost),
	)

	rl.EndDrawing()
}
