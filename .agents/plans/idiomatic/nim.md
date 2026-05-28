# Nim — idiomatic

## What's un-idiomatic today

The procs are already `camelCase` (`drawCenteredText`, `nextCost`) — that part
is fine. The non-idiomatic bits are:

- **SCREAMING_SNAKE constants.** `WINDOW_W`, `CLICK_BUTTON`, `COIN_FRAME_TIME`,
  `FONT_TITLE`, … Nim convention is `PascalCase` for constants (and Nim is
  case/underscore-insensitive after the first letter, so the all-caps-with-
  underscores style is visibly foreign). Idiomatic: `WindowW`, `ClickButton`,
  `CoinFrameTime`, `FontTitle`.
- **The awkward import in `idle_clicker.nim`.**
  `from ./game/run as game import run, WINDOW_W, WINDOW_H` then `game.run()` is
  a contortion to dodge a name clash. A plain `import ./game/run` reads better.
- **`proc nextCost` for a pure function.** Nim has `func` for side-effect-free
  procs; `nextCost` is the textbook case.
- **A wall of `var` locals** in `run` (currency, clickPower, …, animTimer)
  instead of a `Game` object that names the state.
- **Explicit `int32(...)` / `float32(...)` conversions** all over the draw code.
  Some are unavoidable at the naylib boundary, but typing the constants
  correctly (and using the `.int32` / `.float32` postfix form) trims most.

## Constraints

- **Keep naylib via nimble.** No `.nimble` or build-script changes. `import
  raylib` stays.
- Don't rename the binary or `srcDir`.

## Current layout

```
nim/
  src/
    idle_clicker.nim       # from ./game/run as game import ...; main()
    game/
      run.nim              # const block (SCREAMING_SNAKE) + proc run (the game)
      ui_helpers.nim       # FONT_* consts + drawCenteredText / drawUpgradeButton
  idle_clicker.nimble      # naylib dep, bin = idle_clicker
```

## Target layout

```
nim/
  src/
    idle_clicker.nim       # import ./game/run; main()
    game/
      run.nim              # PascalCase consts; type Game = object; run/update/draw
      ui_helpers.nim       # PascalCase Font* consts; helpers (camelCase, unchanged)
```

Same files — the change is naming, an object type, and the entry import.

## Steps

### Core (small, safe, high idiom-per-line)

1. **Rename constants to Nim casing.** In both files:
   - `WINDOW_W → WindowW`, `WINDOW_H → WindowH`
   - `TITLE_Y/CURRENCY_Y/PASSIVE_Y → TitleY/CurrencyY/PassiveY`
   - `CLICK_COST_INIT/PASSIVE_COST_INIT → ClickCostInit/PassiveCostInit`
   - `CLICK_BUTTON/CLICK_UPGRADE/PASSIVE_UPGRADE → ClickButton/ClickUpgrade/PassiveUpgrade`
   - `COIN_FRAMES/COIN_FRAME_W/COIN_FRAME_H/COIN_FRAME_TIME/COIN_SHEET_PATH/COIN_DEST → CoinFrames/CoinFrameW/CoinFrameH/CoinFrameTime/CoinSheetPath/CoinDest`
   - `FONT_TITLE/FONT_LARGE/FONT_MEDIUM/FONT_SMALL → FontTitle/FontLarge/FontMedium/FontSmall`
   Keep the `*` export markers on the ones that are exported (`WindowW*`,
   `WindowH*`, the `Font*` consts). Because Nim identifiers are
   case/underscore-insensitive, do this as a real rename (not find/replace that
   could collide) and let `nim check` confirm.
2. **`func nextCost`.** Change `proc nextCost(c: int32): int32` →
   `func nextCost(c: int32): int32`. Same body.
3. **Fix the entry import.** In `idle_clicker.nim`:
   ```nim
   import raylib
   import ./game/run

   proc main() =
     initWindow(WindowW, WindowH, "Idle Clicker")
     setTargetFps(60)
     run()
     closeWindow()

   when isMainModule:
     main()
   ```
   `import ./game/run` brings `run`, `WindowW`, `WindowH` into scope directly;
   the `as game` alias and the `game.` qualifier go away. (If a name actually
   clashes with a naylib symbol, qualify just that one — but `run`/`WindowW`
   don't clash.)

### Structural (the bigger reshape)

4. **Introduce a `Game` object.** In `run.nim`, replace the `var` block with a
   type and an `initGame`:
   ```nim
   type
     Game = object
       currency: int64
       clickPower: int32
       passiveRate: int32
       clickCost: int32
       passiveCost: int32
       accumulator: float64
       coin: Texture2D
       animPlaying: bool
       animFrame: int32
       animTimer: float64

   proc initGame(): Game =
     result = Game(
       clickPower: 1,
       clickCost: ClickCostInit,
       passiveCost: PassiveCostInit,
       coin: loadTexture(CoinSheetPath),
     )
   ```
   (Fields left out default to `0`/`false`, which is exactly the current init.)
5. **Split `update` and `draw`** as procs taking `var Game` / `Game`:
   - `proc update(g: var Game; dt: float32)` — accumulator, animation stepping,
     click/upgrade logic (reads `getMousePosition()` /
     `isMouseButtonPressed`).
   - `proc draw(g: Game)` — everything between `beginDrawing()` /
     `endDrawing()`.
   `run` becomes:
   ```nim
   proc run*() =
     var g = initGame()
     while not windowShouldClose():
       g.update(getFrameTime())
       g.draw()
   ```
   naylib gives `Texture` a `=destroy` hook that calls raylib's unload when the
   value goes out of scope, so the texture is freed automatically when `g` drops
   at the end of `run` — no explicit unload needed. (naylib doesn't even export
   an `unloadTexture` proc, so there is nothing to call manually; don't try to
   add a `try/finally` unload for "symmetry" with the other ports — it won't
   compile.)

## Things to watch

- **`drawRectangleLines` vs `drawRectangleLinesEx`.** The current code calls
  `drawRectangleLines(rec, 3.0'f32, …)` — naylib's name. Don't "fix" it to the C
  name; leave naylib's API calls exactly as-is. This refactor touches *our*
  names, not the binding's.
- **Case-insensitive identifiers cut both ways.** After renaming, `WindowW`
  and `WINDOW_W` are the *same identifier* to Nim — so a half-done rename won't
  error, it'll just look inconsistent. Grep for the underscore forms to confirm
  the rename is total.
- **`object` is a value type, and the `coin: Texture` field makes `Game`
  move-only.** naylib marks `Texture`'s `=copy`/`=dup` as `{.error.}`, so a
  `Game` value cannot be copied — any `let g2 = g`, by-value return into a
  `var`, or other implicit copy fails to compile. The shape in this plan is
  fine: `initGame` constructs into `result` (a sink, no copy),
  `update(g: var Game)` mutates in place, and `draw(g: Game)` takes a non-`var`
  param that Nim passes by hidden reference — a read-only borrow, **not** a copy.
  Just don't introduce code that copies a `Game`, and don't take `var Game` in
  `draw` (it only reads).
- **`&"..."` strformat** stays — it's already idiomatic. Keep `import
  std/strformat`.
- **naylib `Texture2D` field in the object** must be initialized via
  `loadTexture` after `initWindow` has run. Since `initGame` runs inside `run`
  (called after `initWindow` in `main`), ordering is preserved — don't construct
  a `Game` at module top level.

## Out-of-scope alternatives (do NOT do as part of this)

- **`ref object` instead of `object`.** A `ref Game` (heap, reference
  semantics) is also idiomatic and avoids the `var Game` parameter, but a plain
  value `object` is lighter for a single-instance game. Mention, don't mandate.
- **`nimpretty` whole-file reflow.** Run `nim check` for correctness; a full
  `nimpretty` pass would reflow the aligned columns and balloon the diff. Leave
  formatting cosmetics out of this change.

## Verification

```
nim check nim/src/idle_clicker.nim                 # type-checks, catches half-renames
nim/scripts/build_and_run.sh                        # clean build + launch
grep -rn '[A-Z]_[A-Z]' nim/src                      # expect: no SCREAMING_SNAKE consts left
grep -rn 'as game import\|game\.' nim/src           # expect: gone from idle_clicker.nim
```

Behaviour check: coin spin awards `clickPower` once per click; upgrades gate on
affordability and scale 1.5×; window 800×600 titled "Idle Clicker".
