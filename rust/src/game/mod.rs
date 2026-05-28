use raylib::prelude::*;

mod ui_helpers;
use self::ui_helpers::*;

pub const WINDOW_W: i32 = 800;
pub const WINDOW_H: i32 = 600;

const TITLE_Y: i32 = 30;
const CURRENCY_Y: i32 = 90;
const PASSIVE_Y: i32 = 140;

const CLICK_COST_INIT: i64 = 10;
const PASSIVE_COST_INIT: i64 = 25;

const COIN_FRAMES: i32 = 8;
const COIN_FRAME_W: f32 = 128.0;
const COIN_FRAME_H: f32 = 128.0;
const COIN_FRAME_TIME: f64 = 0.06;
const COIN_SHEET_PATH: &str = "../assets/coin_sheet.png";

const COIN_DEST: Rectangle = Rectangle { x: 125.0, y: 232.0, width: 150.0, height: 150.0 };

const CLICK_BUTTON: Rectangle = Rectangle {
    x: 80.0,
    y: 220.0,
    width: 240.0,
    height: 240.0,
};
const CLICK_UPGRADE: Rectangle = Rectangle {
    x: 400.0,
    y: 220.0,
    width: 320.0,
    height: 110.0,
};
const PASSIVE_UPGRADE: Rectangle = Rectangle {
    x: 400.0,
    y: 350.0,
    width: 320.0,
    height: 110.0,
};

fn next_cost(c: i64) -> i64 {
    c * 3 / 2
}

struct Game {
    currency: i64,
    click_power: i64,
    passive_rate: i64,
    click_cost: i64,
    passive_cost: i64,
    accumulator: f64,
    coin: Texture2D,
    anim_playing: bool,
    anim_frame: i32,
    anim_timer: f64,
}

impl Game {
    fn new(rl: &mut RaylibHandle, thread: &RaylibThread) -> Self {
        let coin = rl
            .load_texture(thread, COIN_SHEET_PATH)
            .expect("load coin_sheet.png");
        Self {
            currency: 0,
            click_power: 1,
            passive_rate: 0,
            click_cost: CLICK_COST_INIT,
            passive_cost: PASSIVE_COST_INIT,
            accumulator: 0.0,
            coin,
            anim_playing: false,
            anim_frame: 0,
            anim_timer: 0.0,
        }
    }

    fn update(&mut self, rl: &RaylibHandle) {
        let dt = rl.get_frame_time();

        self.accumulator += f64::from(dt) * self.passive_rate as f64;
        while self.accumulator >= 1.0 {
            self.currency += 1;
            self.accumulator -= 1.0;
        }

        if self.anim_playing {
            self.anim_timer += f64::from(dt);
            while self.anim_timer >= COIN_FRAME_TIME {
                self.anim_timer -= COIN_FRAME_TIME;
                self.anim_frame += 1;
                if self.anim_frame >= COIN_FRAMES {
                    self.anim_frame = COIN_FRAMES - 1;
                    self.anim_playing = false;
                    self.currency += self.click_power;
                    break;
                }
            }
        }

        let mouse = rl.get_mouse_position();
        if rl.is_mouse_button_pressed(MouseButton::MOUSE_BUTTON_LEFT) {
            if CLICK_BUTTON.check_collision_point_rec(mouse) {
                self.anim_playing = true;
                self.anim_frame = 0;
                self.anim_timer = 0.0;
            } else if CLICK_UPGRADE.check_collision_point_rec(mouse)
                && self.currency >= self.click_cost
            {
                self.currency -= self.click_cost;
                self.click_power += 1;
                self.click_cost = next_cost(self.click_cost);
            } else if PASSIVE_UPGRADE.check_collision_point_rec(mouse)
                && self.currency >= self.passive_cost
            {
                self.currency -= self.passive_cost;
                self.passive_rate += 1;
                self.passive_cost = next_cost(self.passive_cost);
            }
        }
    }

    fn draw(&self, d: &mut RaylibDrawHandle) {
        d.clear_background(Color::RAYWHITE);

        draw_centered_text(
            d,
            "Idle Clicker",
            0,
            WINDOW_W,
            TITLE_Y,
            FONT_TITLE,
            Color::DARKGRAY,
        );

        let currency_text = format!("Currency: {}", self.currency);
        draw_centered_text(
            d,
            &currency_text,
            0,
            WINDOW_W,
            CURRENCY_Y,
            FONT_LARGE,
            Color::BLACK,
        );

        let passive_text = format!("+{}/sec", self.passive_rate);
        draw_centered_text(
            d,
            &passive_text,
            0,
            WINDOW_W,
            PASSIVE_Y,
            FONT_MEDIUM,
            Color::DARKGREEN,
        );

        d.draw_rectangle(
            CLICK_BUTTON.x as i32,
            CLICK_BUTTON.y as i32,
            CLICK_BUTTON.width as i32,
            CLICK_BUTTON.height as i32,
            Color::GREEN,
        );
        d.draw_rectangle_lines_ex(CLICK_BUTTON, 3.0, Color::DARKGREEN);
        {
            let source = Rectangle {
                x: self.anim_frame as f32 * COIN_FRAME_W,
                y: 0.0,
                width: COIN_FRAME_W,
                height: COIN_FRAME_H,
            };
            d.draw_texture_pro(&self.coin, source, COIN_DEST, Vector2::zero(), 0.0, Color::WHITE);
        }
        {
            let line2 = format!("(+{})", self.click_power);
            let cy = 388;
            let cx = CLICK_BUTTON.x as i32;
            let cw = CLICK_BUTTON.width as i32;
            draw_centered_text(d, "CLICK", cx, cw, cy, FONT_TITLE, Color::BLACK);
            draw_centered_text(
                d,
                &line2,
                cx,
                cw,
                cy + FONT_TITLE,
                FONT_LARGE,
                Color::BLACK,
            );
        }

        let click_affordable = self.currency >= self.click_cost;
        let click_lvl = format!("Level: {}", self.click_power);
        let click_cost_s = format!("Cost: {}", self.click_cost);
        draw_upgrade_button(
            d,
            CLICK_UPGRADE,
            "Click Power",
            &click_lvl,
            "+1 per click",
            &click_cost_s,
            click_affordable,
        );

        let passive_affordable = self.currency >= self.passive_cost;
        let passive_lvl = format!("Level: {}", self.passive_rate);
        let passive_cost_s = format!("Cost: {}", self.passive_cost);
        draw_upgrade_button(
            d,
            PASSIVE_UPGRADE,
            "Passive Income",
            &passive_lvl,
            "+1 per second",
            &passive_cost_s,
            passive_affordable,
        );
    }
}

pub fn run(rl: &mut RaylibHandle, thread: &RaylibThread) {
    let mut game = Game::new(rl, thread);
    while !rl.window_should_close() {
        game.update(rl);
        let mut d = rl.begin_drawing(thread);
        game.draw(&mut d);
    }
}
