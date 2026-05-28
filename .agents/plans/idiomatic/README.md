# idiomatic

Refactor each language's idle-clicker example so it reads the way a native
practitioner of that language would write it — instead of the deliberately
uniform, C-shaped port that all five currently share.

The game today is a near-line-for-line translation across cpp / crystal / nim /
odin / rust: one big `run` procedure full of mutable locals, magic constants,
and manual `int`/`float` casts. That parallelism is great for diffing the
languages against each other, but it leaves every port speaking with a C accent.
These plans let each language use its own grain: RAII and value types in C++,
classes and a thin FFI wrapper in Crystal, objects and `func` in Nim, a state
struct in Odin, and methods with correctly-typed constants in Rust.

## Deliberate divergence (read this first)

`game-run-refactor` and `animation-player` intentionally **preserve**
cross-language parallelism. These idiomatic plans intentionally **break** it.
That is the point, not an oversight — but it is a real trade-off, so the
implementer (and reviewer) should go in with eyes open:

- After this work the five ports no longer line up function-for-function. Future
  "apply the same change to every language" tasks get harder.
- If the repo's primary value is side-by-side teaching, weigh doing only the
  low-risk, low-divergence subset of each plan (naming, casts, RAII) and
  skipping the bigger structural moves (state structs, update/draw split).
- Each plan marks its steps as **Core** (small, safe, high idiom-per-line) vs.
  **Structural** (the bigger reshape) so the divergence can be dialed in.

## Assumptions / guardrails

- **Behaviour is identical post-refactor.** No gameplay, layout, window size,
  colors, costs, or animation timing change. This is a readability/structure
  refactor only.
- **No dependency or build-tooling changes.** CMake stays CMake (C++17 stays
  C++17 — `CMakeLists.txt` pins it), Crystal keeps its hand-rolled FFI (an
  explicit design choice per `shard.yml` and the README), Nim keeps naylib via
  nimble, Odin keeps `vendor:raylib`, Rust keeps cargo + `raylib = "5"`. Any
  "you could instead pull in library X" idea is logged as an explicit
  **out-of-scope alternative**, never a prerequisite.
- **One language per plan, independently shippable.** The plans share no code,
  so they can land as five separate commits / PRs in any order.
- Where a plan recommends a structure (e.g. `class Game`), the lower-churn
  alternative is named so the implementer can choose.

## Per-language plans

- [cpp.md](./cpp.md) — RAII `Texture2D` wrapper, a `GameState` struct,
  `static_cast` over C-style casts; stays header-light but stops being one giant
  `inline` blob. C++17 only.
- [crystal.md](./crystal.md) — wrap the thin `lib LibRaylib` in a higher-level
  `Raylib` module that returns Crystal types, scope the color constants, move to
  a `class Game` with `#update`/`#draw`, and guard `CloseWindow` with
  `begin/ensure`.
- [nim.md](./nim.md) — drop SCREAMING_SNAKE constants for Nim casing, `func` for
  pure helpers, a `Game` object instead of a wall of `var`, and a cleaner
  `import ./game/run`.
- [odin.md](./odin.md) — already the closest to idiomatic; the real moves are a
  `Game_State` struct (Ada_Case) and an update/draw split. Intentionally the
  shortest plan — no padding.
- [rust.md](./rust.md) — a `struct Game` with `update`/`draw` methods and
  killing the `as` cast sprawl by typing the constants correctly.

## Acceptance (same for every language)

- `scripts/build_and_run.sh` builds clean from a wiped output dir.
- The binary launches an 800×600 window titled "Idle Clicker"; clicking the coin
  plays the spin animation then awards `click_power`, and both upgrades behave
  identically to the pre-refactor build (cost scales 1.5×, affordability gating
  unchanged).
- No behavioural diff is observable: passive income rate, animation frame timing
  (`0.06s`/frame, 8 frames), and layout are pixel-identical.
- Language-native lint/format is clean where one exists (`cargo clippy`,
  `crystal tool format --check`, `nim check`, `odin check -no-entry-point`,
  `clang-tidy` optional for C++). Nim's `nimpretty` is intentionally **not** a
  gate — the Nim plan skips it to avoid reflow churn (see `nim.md`).
