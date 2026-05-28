# Rust — idiomatic

## What's un-idiomatic today

`rust/src/game/mod.rs` is a faithful C port wearing Rust syntax:

- **A wall of mutable locals** (`currency`, `click_power`, …, `anim_timer`)
  threaded through one long `run`, instead of a `struct Game` with methods. The
  Rust idiom for "state + behaviour over that state" is a struct + `impl`.
- **`as` cast sprawl.** `dt as f64`, `passive_rate as f64`, `click_power as
  i64`, `CLICK_BUTTON.x as i32`, `currency >= click_cost as i64` … dozens of
  them. Most exist only because the constants are typed inconveniently. `as` is
  the lossy/footgun cast; idiomatic Rust types things so widening is implicit or
  uses `i64::from(...)`.
- **Update and draw are fused** in the loop body. Splitting into
  `Game::update(&mut self, &rl)` and `Game::draw(&self, &mut d)` reads better
  and makes the borrow of `RaylibDrawHandle` explicit.
- **No `Default`/constructor.** Initial state is set inline; a `Game::new` (or
  `Default`) is the idiom.

## Constraints

- **No dependency or edition changes.** `Cargo.toml` stays (`raylib = "5"`,
  edition 2021). Keep `src/main.rs` owning the window/handle.
- `raylib::prelude::*` already supplies `Rectangle`, `Color`, `Vector2`,
  `MouseButton`, `RaylibHandle`, `RaylibThread`, `RaylibDrawHandle` — no new
  imports needed.

## Current layout

```
rust/
  src/
    main.rs              # raylib::init()...; game::run(&mut rl, &thread)
    game/
      mod.rs             # consts + pub fn run (the whole game)
      ui_helpers.rs      # FONT_* + draw_centered_text / draw_upgrade_button
  Cargo.toml
```

## Target layout

```
rust/
  src/
    main.rs              # builds rl+thread; Game::new(&mut rl, &thread).run(...)
    game/
      mod.rs             # consts; struct Game; impl Game { new, run, update, draw }
      ui_helpers.rs      # unchanged
  Cargo.toml             # unchanged
```

`mod.rs` vs `game.rs`: a toss-up under edition 2021. `game/mod.rs` already
exists, so keep it — moving to `game.rs` is pure churn for no idiom gain.

## Steps

### Core (small, safe, high idiom-per-line)

1. **Re-type the constants so `as` mostly disappears.** Today `next_cost(c:
   i32)`, `click_cost: i32`, and comparisons `currency (i64) >= click_cost as
   i64` force casts. Two coherent options — pick one and apply it consistently:
   - **(a) Make the cost/power fields `i64`** to match `currency`. Then
     `currency >= click_cost` needs no cast, and `currency += click_power` is
     direct. `next_cost(c: i64) -> i64`. This kills the most casts.
   - **(b) Keep them `i32`** but centralize the one widening with
     `i64::from(click_cost)` instead of `click_cost as i64`.
   Recommend **(a)** — fewest casts, and the values are small enough that `i64`
   is free. For the float math, `f64::from(dt)` replaces `dt as f64` (f32→f64 is
   lossless, so `From` exists). **But** the accumulator line multiplies by
   `passive_rate`, which is now `i64` under option (a): `i64 → f64` is a
   *lossy* conversion with no `From` impl, so `f64::from(passive_rate)` does
   **not** compile — keep `passive_rate as f64` there. Net:
   `f64::from(dt) * passive_rate as f64`.
2. **Rectangle field reads.** Casts like `CLICK_BUTTON.x as i32` are genuinely
   needed (f32→i32 is a real narrowing cast). Leave those — `as` for float→int
   truncation is the idiomatic choice in Rust (there's no `From` for it). Only
   remove `as` where it was masking an integer-widening that `From`/correct
   typing handles.

### Structural (the bigger reshape)

3. **Introduce `struct Game`** in `mod.rs`:
   ```rust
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
   ```
   (Field int types per step 1 option (a).)
4. **`impl Game`** with a constructor that loads the texture:
   ```rust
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
   }
   ```
   (`CLICK_COST_INIT`/`PASSIVE_COST_INIT` already exist as consts — reuse them.)
5. **Split `update` and `draw`:**
   - `fn update(&mut self, rl: &RaylibHandle)` — frame time, accumulator,
     animation stepping, mouse + click/upgrade logic. Reads `rl.get_frame_time()`
     / `rl.get_mouse_position()` / `rl.is_mouse_button_pressed(...)`.
   - `fn draw(&self, d: &mut RaylibDrawHandle)` — everything from
     `clear_background` onward. Takes the draw handle, doesn't touch `rl`.
   The public entry stays a free `pub fn run` *or* becomes `Game::run`. Keep the
   `pub fn run(rl, thread)` signature so `main.rs` barely changes:
   ```rust
   pub fn run(rl: &mut RaylibHandle, thread: &RaylibThread) {
       let mut game = Game::new(rl, thread);
       while !rl.window_should_close() {
           game.update(rl);
           let mut d = rl.begin_drawing(thread);
           game.draw(&mut d);
       }
   }
   ```
6. **`main.rs` is unchanged** — it still calls `game::run(&mut rl, &thread)`.
   (Alternative: expose `Game::new`/`run` and call from `main`; keeping the free
   `run` wrapper is lower churn. Note, don't mandate.)

## Things to watch

- **Borrow split is the whole point.** `update` borrows `rl` immutably-ish for
  input; `draw` borrows the `RaylibDrawHandle` `d` (which itself mutably borrows
  `rl` for the duration of drawing). Because `d` is created in `run` *after*
  `update` returns, the borrows don't overlap — keep `begin_drawing` in `run`,
  not inside `update`. Don't try to hold `d` across `update`.
- **`Texture2D` field + `Drop`.** raylib-rs's `Texture2D` unloads itself on drop
  (RAII), so storing it in `Game` means the manual unload is gone *and correct*
  — the texture drops when `game` drops at the end of `run`. Don't add a manual
  unload.
- **float→int casts stay `as`.** Resist "removing all `as`": `rect.x as i32`,
  `anim_frame as f32 * COIN_FRAME_W`, `CLICK_BUTTON.width as i32` are legitimate
  numeric conversions with no `From` impl. The target is the *integer-widening*
  casts (`as i64`), not these.
- **`format!` strings** stay — they're idiomatic. The `let currency_text =
  format!(...)` locals move into `draw`.
- **Clippy.** After the reshape, run `cargo clippy -- -D warnings`; it will flag
  any leftover needless casts (`clippy::unnecessary_cast`) — a useful checklist
  for step 1.

## Out-of-scope alternatives (do NOT do as part of this)

- **`impl Default for Game`** instead of `Game::new`. `new` here *needs* the
  `RaylibHandle` to load the texture, so `Default` doesn't fit cleanly — `new`
  is correct. Skip.
- **An `enum Upgrade { Click, Passive }`** to dedupe the two upgrade branches.
  Tempting, but it diverges further from the other ports and adds indirection
  for two cases. Log as a possible future cleanup only.

## Verification

```
rust/scripts/build_and_run.sh                                  # clean build + launch
cargo clippy --manifest-path rust/Cargo.toml -- -D warnings    # no needless-cast / warnings
grep -n ' as i64' rust/src/game/mod.rs                         # expect: few/none after re-typing
grep -n 'struct Game' rust/src/game/mod.rs                     # struct + impl exist
```

Behaviour check: coin spin awards `click_power` once per click; upgrades gate on
affordability and scale 1.5×; window 800×600 titled "Idle Clicker".
