# Odin — idiomatic

## What's un-idiomatic today

Odin is the **closest to idiomatic of the five already** — snake_case procs,
`::` compile-time constants, `defer`, the per-frame `free_all(context.
temp_allocator)`, `vendor:raylib`. This plan is short on purpose; there is no
parity-padding with the longer plans.

Two real moves remain:

- **State lives as a wall of locals** in `run` (currency, click_power, …,
  anim_timer) rather than a named struct. Odin idiom for "a bag of related
  mutable fields" is a struct, conventionally `Ada_Case` (`Game_State`).
- **Update and draw are fused** into one loop body. Splitting them into
  `update :: proc(s: ^Game_State, ...)` and `draw :: proc(s: ^Game_State, ...)`
  matches how Odin games are usually structured and makes the loop read at a
  glance.

Everything else (casts like `i32(CLICK_BUTTON.x)`, the `::` consts, `fmt.
ctprintf` + temp-allocator reset) is already the right Odin and should be left
alone.

## Current layout

```
odin/
  main.odin              # InitWindow; defer CloseWindow; SetTargetFPS; game.run()
  game/
    run.odin             # :: consts + run :: proc (the whole game)
    ui_helpers.odin      # FONT_* consts + draw_centered_text / draw_upgrade_button
```

## Target layout

```
odin/
  main.odin              # unchanged
  game/
    run.odin             # :: consts; Game_State struct; run/update/draw procs
    ui_helpers.odin      # unchanged
```

Same files; the change is internal to `run.odin`.

## Steps

### Structural (the only real work here)

1. **Add `Game_State`** (Ada_Case type name) in `run.odin`:
   ```odin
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
   ```
   Promote the bare `10` / `25` initializers to `CLICK_COST_INIT` /
   `PASSIVE_COST_INIT` consts (the Rust/C++/Nim ports already name these) for
   consistency.
2. **Initialize once in `run`:**
   ```odin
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
   ```
   Zero-valued fields (currency, rates, accumulator, anim_*) drop out of the
   literal — Odin zero-inits them, matching today's `= 0` locals.
3. **`update :: proc(s: ^Game_State, dt: f64)`** — move the accumulator loop,
   the animation stepping, and the mouse / click / upgrade logic here,
   dereferencing through `s` (`s.currency += 1`, etc.). `next_cost` stays a free
   proc.
4. **`draw :: proc(s: ^Game_State)`** — move everything from `rl.BeginDrawing()`
   through `rl.EndDrawing()`, reading fields off `s`. The `fmt.ctprintf` calls
   move with it; the per-frame `free_all` stays in `run`'s loop (it must run
   once per frame, after draw, not inside `draw`).

## Things to watch

- **`dt` type.** `rl.GetFrameTime()` returns `f32`; the accumulator math casts
  to `f64`. Keep `update`'s `dt` parameter `f64` and cast at the call site
  (`update(&s, f64(rl.GetFrameTime()))`) **or** take `f32` and cast inside —
  pick one, don't double-cast. Current code does `f64(dt)` inside, so taking
  `dt: f32` and keeping the inner casts is the smaller diff.
- **Pointer receiver, not value.** `update` must take `^Game_State` so mutations
  persist; passing `Game_State` by value would silently drop every increment.
  `draw` can also take `^Game_State` (cheap, consistent) even though it only
  reads.
- **`coin` ownership.** `LoadTexture` now happens in the struct literal; the
  `defer rl.UnloadTexture(s.coin)` must reference `s.coin`, and must sit in
  `run` after the literal — not in `update`/`draw`.
- **`free_all(context.temp_allocator)` placement.** It belongs in the frame loop
  in `run`, once per iteration. The `fmt.ctprintf` allocations it frees are made
  inside `draw`, so the `free_all` must run *after* `draw` returns each frame —
  the `defer` in the loop body already guarantees this.

## Out-of-scope alternatives (do NOT do as part of this)

- **A `Game` "methods" style** via `proc(s: ^Game_State)` grouped behind a
  naming convention — Odin has no methods; free procs taking `^Game_State` *is*
  the idiom. Don't invent a fake method syntax.

## Verification

```
odin check odin/game -no-entry-point                # vet/type-check (the game
                                                    #   package has no main, so
                                                    #   -no-entry-point is required)
odin/scripts/build_and_run.sh                        # clean build + launch
grep -n 'Game_State' odin/game/run.odin              # struct exists, update/draw take ^Game_State
```

Behaviour check: coin spin awards `click_power` once per click; upgrades gate on
affordability and scale 1.5×; window 800×600 titled "Idle Clicker".
