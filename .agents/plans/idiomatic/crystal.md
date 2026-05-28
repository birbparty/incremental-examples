# Crystal — idiomatic

## What's un-idiomatic today

The Crystal port works, but it reads like the C FFI leaking straight into game
code:

- **`LibRaylib.foo` calls everywhere.** Idiomatic Crystal keeps the `lib` block
  thin and *wraps* it in a normal Crystal module/class that returns Crystal
  types and hides the C shapes. Game code should talk to `Raylib.draw_text`,
  not `LibRaylib.draw_text`.
- **Color constants are top-level globals.** `RAYWHITE`, `BLACK`, `GREEN`, … sit
  in the root namespace in `raylib_lib.cr`. That pollutes everything and is the
  opposite of Crystal's "namespace your constants" habit.
- **`module Game` with `self.run` / `self.next_cost`** is module-function style.
  For a thing that *is* a bundle of mutable state (currency, costs, animation),
  a `class Game` with instance vars and `#update` / `#draw` is the Crystal idiom.
- **`InitWindow` / `CloseWindow` live outside any `ensure`** in
  `src/idle_clicker.cr`. If `Game.run` raises, `CloseWindow` never runs and the
  GL context leaks. Idiomatic Crystal wraps lifetimes in `begin/ensure`.
- **`.to_i` / `.to_f32` casts** scattered through draw calls — partly
  unavoidable at the FFI boundary, but a typed wrapper can absorb most of them.

## Constraints

- **Keep the hand-rolled FFI.** `shard.yml` says so explicitly ("No
  dependencies — we hand-roll the raylib FFI") and the README repeats it. Do
  **not** add the `raylib-cr` shard. The idiom work happens *on top of* the
  existing `lib LibRaylib`, not by replacing it.
- No `shard.yml` / build-script changes.

## Current layout

```
crystal/
  src/
    idle_clicker.cr         # InitWindow; SetTargetFPS; Game.run; CloseWindow
    game/
      raylib_lib.cr         # lib LibRaylib {...} + top-level color consts
      run.cr                # module Game: consts + self.run (the game)
      ui_helpers.cr         # module Game: self.draw_centered_text / button
```

## Target layout

```
crystal/
  src/
    idle_clicker.cr         # Raylib.window(...) { Game.new.run } with ensure
    game/
      raylib_lib.cr         # lib LibRaylib {...}  (unchanged: the raw FFI)
      raylib.cr             # module Raylib: thin Crystal wrappers + Colors
      run.cr                # class Game: @state ivars, #run/#update/#draw
      ui_helpers.cr         # reopened as class Game, or module Game::UI (see step 5)
```

`raylib_lib.cr` stays as the raw C surface. The new `raylib.cr` is the Crystal
face of it — that's the layer game code is allowed to call.

## Steps

### Core (small, safe, high idiom-per-line)

1. **Scope the colors.** Move the nine top-level `RAYWHITE = …` constants out of
   the root namespace. Put them in a `module Raylib::Colors` (or
   `Raylib::Color` value consts). Update references in `run.cr` / `ui_helpers.cr`
   to `Raylib::Colors::RAYWHITE` (or alias once at the top of each file). This
   alone removes the global pollution.
2. **Guard the window lifetime.** Rewrite `src/idle_clicker.cr` so `CloseWindow`
   is in an `ensure`:
   ```crystal
   require "lib_c"
   require "./game/raylib_lib"
   require "./game/raylib"
   require "./game/run"

   LibRaylib.init_window(Game::WINDOW_W, Game::WINDOW_H, "Idle Clicker")
   LibRaylib.set_target_fps(60)
   begin
     Game.new.run
   ensure
     LibRaylib.close_window
   end
   ```
   (Better still, wrap this in `Raylib.window(w, h, title) { ... }` that does
   init + `ensure close` — see step 3.)

### Structural (the bigger reshape)

3. **Add `Raylib` wrapper module** (`src/game/raylib.cr`). Thin Crystal methods
   over the FFI that take/return Crystal types and absorb the casts:
   ```crystal
   require "./raylib_lib"

   module Raylib
     module Colors
       RAYWHITE = LibRaylib::Color.new(r: 245_u8, g: 245_u8, b: 245_u8, a: 255_u8)
       # ...the rest...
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

     def self.draw_rectangle(x, y, w, h, color)
       LibRaylib.draw_rectangle(x.to_i, y.to_i, w.to_i, h.to_i, color)
     end

     def self.measure_text(text : String, size : Int32) : Int32
       LibRaylib.measure_text(text, size)
     end
     # ...wrap the ~14 calls the game uses, doing .to_i/.to_f32 here once...
   end
   ```
   The point: `.to_i` / `.to_f32` happen **once, inside the wrapper**, so game
   code passes plain numbers.
4. **`class Game`** (`src/game/run.cr`). Convert `module Game` →
   `class Game`; the consts (`WINDOW_W`, `CLICK_BUTTON`, …) stay as class
   constants. The locals in `self.run` become instance vars set in
   `initialize`:
   ```crystal
   class Game
     WINDOW_W = 800
     # ...consts unchanged...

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
         update(LibRaylib.get_frame_time)
         draw
       end
     ensure
       LibRaylib.unload_texture(@coin)
     end

     private def update(dt : Float32)
       # accumulator, animation stepping, click/upgrade logic
     end

     private def draw
       # BeginDrawing ... EndDrawing
     end

     private def next_cost(c : Int32) : Int32
       (c * 3) // 2
     end
   end
   ```
   Note the `ensure` on `#run` so the texture unloads even if the loop raises.
5. **Route draw helpers through the wrapper — and fix the namespace clash.**
   `ui_helpers.cr` *also* opens `module Game` today. Once step 4 turns `run.cr`'s
   `Game` into a **class**, this file's `module Game` becomes a compile error
   (`Error: Game is not a module, it's a class`) — Crystal won't let you reopen
   a class as a module. You must do one of:
   - **(a)** Reopen it as `class Game` here too and make the helpers private
     methods (they're game-specific layout; `#draw` calls them directly). They
     don't touch instance state, so they can be `private def self.`-style class
     methods or plain private instance methods — instance methods are simplest.
   - **(b)** Move them into a separate `module Game::UI` (a module nested under
     the class is fine) and call `UI.draw_centered_text(...)` from `#draw`.
   Either way, also switch their bodies from `LibRaylib.*` to `Raylib.*`. Pick
   one and apply it; leaving `ui_helpers.cr` as `module Game` while `run.cr` is
   `class Game` does not compile.

## Things to watch

- **FFI struct construction stays at the FFI edge.** `LibRaylib::Rectangle.new`
  / `LibRaylib::Vector2.new` are C structs; the consts like `CLICK_BUTTON`
  must remain `LibRaylib::Rectangle`. The wrapper hides *calls*, not the struct
  types those calls need.
- **`require` order.** `raylib.cr` requires `raylib_lib.cr`; `run.cr` requires
  `raylib.cr` (and the helpers). `idle_clicker.cr` requires all of them. The
  existing FFI-load-order gotcha (raylib symbols must be linked before first
  use) is unchanged — don't reorder the `@[Link("raylib")]` block.
- **Instance vars need types Crystal can infer.** Initialize every ivar in
  `initialize` (done above) so Crystal infers concrete types; an ivar only
  assigned inside `update` would be inferred as nilable and break the build.
- **`@coin` is a `LibRaylib::Texture2D`** (a struct, copied by value) — fine to
  store as an ivar; just unload it once in the `ensure`.
- **`crystal tool format`** will reflow the aligned `=` columns. Run it and
  accept its output rather than fighting the formatter.

## Out-of-scope alternatives (do NOT do as part of this)

- **The `raylib-cr` shard** would delete `raylib_lib.cr` entirely and give a
  maintained binding. Explicitly rejected by `shard.yml`/README — log only.
- **A `struct Game`** instead of `class Game`. Crystal structs are value types;
  a game loop mutating shared state wants reference semantics, so `class` is
  correct here.

## Verification

```
crystal tool format --check crystal/src                 # formatting clean
crystal/scripts/build_and_run.sh                         # clean build + launch
grep -rn 'LibRaylib\.' crystal/src/game/run.cr           # expect: only window-loop/lifecycle
                                                         #   calls (window_should_close,
                                                         #   load/unload_texture); draw/input
                                                         #   calls go through Raylib.*
grep -rn '^RAYWHITE\|^BLACK\|^GREEN' crystal/src         # expect: no top-level color consts
```

Behaviour check: clicking the coin plays the 8-frame spin then awards
`click_power`; upgrades gate on affordability and scale 1.5×; window is 800×600
titled "Idle Clicker"; `CloseWindow` runs even on an exception path.
