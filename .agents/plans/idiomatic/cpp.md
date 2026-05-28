# C++ — idiomatic

## What's un-idiomatic today

`cpp/game/run.hpp` is the whole game as one `inline void run()` in a header:

- **Header-only by accident, not design.** Everything is `inline constexpr` /
  `inline void` so it can live in a `.hpp` that `main.cpp` includes. For a
  single-TU toy that compiles, but the idiomatic shape is declarations in a
  header and definitions in a `.cpp`.
- **Manual resource management.** `LoadTexture` / `UnloadTexture` are paired by
  hand at the top and bottom of `run`. If anything between them threw, the
  texture would leak — the textbook case for RAII.
- **C-style casts everywhere** — `(int)CLICK_BUTTON.x`, `(double)dt`,
  `(long long)currency`. C++ wants `static_cast`.
- **A wall of mutable locals** (`currency`, `click_power`, `click_cost`, …)
  threaded through one long loop, instead of a `struct` that names the game's
  state.
- **`char buf[64]` + `std::snprintf`** for every text line. Acceptable, but
  `std::to_string` / `std::ostringstream` is the C++ idiom on C++17.

## Constraints

- **C++17 only.** `CMakeLists.txt` pins `CMAKE_CXX_STANDARD 17`. Do **not**
  reach for `std::format` (C++20). It is listed as an out-of-scope follow-up
  below.
- No build changes beyond adding the new `.cpp` to the target.

## Current layout

```
cpp/
  main.cpp              # InitWindow → game::run() → CloseWindow
  game/
    run.hpp             # inline constexpr consts + inline void run() (the game)
    ui_helpers.hpp      # inline draw_centered_text / draw_upgrade_button
  CMakeLists.txt        # add_executable(idle_clicker main.cpp)
```

## Target layout

```
cpp/
  main.cpp              # unchanged in spirit; still owns the window lifetime
  game/
    run.hpp             # declarations: WINDOW_W/H, struct GameState, void run()
    run.cpp             # definitions: the loop, update/draw helpers
    ui_helpers.hpp      # unchanged (small inline helpers are fine in a header)
  CMakeLists.txt        # add_executable(idle_clicker main.cpp game/run.cpp)
```

`ui_helpers.hpp` stays header-only on purpose: two tiny stateless draw helpers
are exactly what inline-in-header is *for*. The change is about `run`, which is
neither tiny nor stateless.

## Steps

### Core (small, safe, high idiom-per-line)

1. **Replace every C-style cast** in `run.hpp`/`ui_helpers.hpp` with
   `static_cast<int>(...)` / `static_cast<double>(...)` / etc. This is
   mechanical and independently reviewable.
2. **Add a RAII texture wrapper.** A minimal owning type so `UnloadTexture` is
   automatic:
   ```cpp
   namespace game {
   class Texture {
   public:
       explicit Texture(const char* path) : tex_(LoadTexture(path)) {}
       ~Texture() { UnloadTexture(tex_); }
       Texture(const Texture&) = delete;
       Texture& operator=(const Texture&) = delete;
       const Texture2D& get() const { return tex_; }
   private:
       Texture2D tex_;
   };
   } // namespace game
   ```
   Use `game::Texture coin{COIN_SHEET_PATH};` and `coin.get()` in
   `DrawTexturePro`. Delete the manual `UnloadTexture(coin)` at the end of `run`.
   (Window init/shutdown stays in `main.cpp`; a `Window` RAII type is a nice
   extra but optional — note it, don't require it.)
3. **String building.** Replace the `char buf[64]` + `snprintf` lines with
   `std::to_string` concatenation, e.g.
   `draw_centered_text(("Currency: " + std::to_string(currency)).c_str(), …)`.
   `Texture2D`/raylib take `const char*`, so `.c_str()` at the call boundary.
   `currency` is `int64_t`; `std::to_string` handles it without the `%lld` cast.

### Structural (the bigger reshape)

4. **Introduce `GameState`.** Group the mutable locals into a struct in
   `run.hpp`:
   ```cpp
   struct GameState {
       int64_t currency     = 0;
       int32_t click_power  = 1;
       int32_t passive_rate = 0;
       int32_t click_cost   = CLICK_COST_INIT;   // promote 10 / 25 to named consts
       int32_t passive_cost = PASSIVE_COST_INIT;
       double  accumulator  = 0.0;
       bool    anim_playing = false;
       int32_t anim_frame   = 0;
       double  anim_timer   = 0.0;
   };
   ```
   Promote the bare `10` / `25` initializers to `CLICK_COST_INIT` /
   `PASSIVE_COST_INIT` consts to match the other ports.
5. **Split update from draw** as free functions taking `GameState&` /
   `const GameState&`:
   - `void update(GameState&, float dt, Vector2 mouse, bool clicked);` — the
     accumulator, animation stepping, and click/upgrade logic.
   - `void draw(const GameState&, const Texture2D& coin);` — everything between
     `BeginDrawing()` and `EndDrawing()`.
   `run()` becomes the thin loop: read input, `update`, `BeginDrawing` /
   `draw` / `EndDrawing`. **Keep the existing per-frame ordering** —
   accumulator → animation stepping (which can award `click_power` when a spin
   completes) → click/upgrade input. That sequence is load-bearing: a click that
   re-triggers the animation must run after the frame's completion award, or the
   payout timing shifts by a frame.
6. **Move definitions to `run.cpp`.** Header keeps the consts, the `Texture`
   class, the `GameState` struct, and the three function declarations
   (`update`, `draw`, `run`). Drop the `inline` on the moved definitions. Add
   `game/run.cpp` to `add_executable(...)` in `CMakeLists.txt`. Leave
   `next_cost` as a tiny `inline` helper in the header (same rationale as
   keeping `ui_helpers.hpp` header-only) — it's pure and one line, so it doesn't
   need to move into the `.cpp`.

## Things to watch

- **`constexpr Rectangle`.** `Rectangle` is an aggregate; `inline constexpr
  Rectangle CLICK_BUTTON = {…}` stays in the header — keep it `constexpr`.
- **One-definition rule.** Once `run`/`update`/`draw` move to `run.cpp`, their
  declarations in the header must **not** be `inline` definitions, or you'll get
  ODR/duplicate-symbol errors when the header is included by both `main.cpp` and
  `run.cpp`. Declarations only in the header; bodies only in the `.cpp`.
- **`draw` needs the frame's input?** No — input is read in `run` before
  `BeginDrawing`; `draw` is pure rendering from `GameState`. Keep it that way so
  `draw` is `const`-correct.
- **Don't over-engineer the RAII type.** No move constructor needed (the texture
  lives for the whole `run`); deleting copy is enough. Adding move is fine but
  not required.

## Out-of-scope alternatives (do NOT do as part of this)

- **C++20 `std::format`** would replace the `to_string` concatenation cleanly,
  but requires bumping `CMAKE_CXX_STANDARD` to 20 — a build change. Log as a
  follow-up only.
- **A full `class Game`** with `update()`/`draw()` members instead of free
  functions + a plain `GameState` struct. Either is idiomatic; free functions
  over a data struct keep the diff smaller and the state inspectable. Mention,
  don't mandate.

## Verification

```
cpp/scripts/build_and_run.sh                       # clean build + launch
grep -rnE '\((int|double|float|long long)\)' cpp/game  # leftover C casts (expect none)
rm -rf cpp/build && cpp/scripts/build_and_run.sh    # builds from wiped dir
clang-tidy cpp/game/run.cpp -- -std=c++17 -I$(brew --prefix raylib)/include  # optional
```

Behaviour check: coin spin still awards `click_power` once per click, both
upgrades gate on affordability, costs scale 1.5×, window is 800×600 titled
"Idle Clicker".
