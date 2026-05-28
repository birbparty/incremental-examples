#pragma once

#include <raylib.h>
#include <cstdint>

#include "ui_helpers.hpp"

namespace game {

inline constexpr int WINDOW_W = 800;
inline constexpr int WINDOW_H = 600;

inline constexpr int TITLE_Y    = 30;
inline constexpr int CURRENCY_Y = 90;
inline constexpr int PASSIVE_Y  = 140;

inline constexpr Rectangle CLICK_BUTTON    = { 80.0f,  220.0f, 240.0f, 240.0f };
inline constexpr Rectangle CLICK_UPGRADE   = { 400.0f, 220.0f, 320.0f, 110.0f };
inline constexpr Rectangle PASSIVE_UPGRADE = { 400.0f, 350.0f, 320.0f, 110.0f };

inline constexpr int   COIN_FRAMES     = 8;
inline constexpr float COIN_FRAME_W    = 128.0f;
inline constexpr float COIN_FRAME_H    = 128.0f;
inline constexpr double COIN_FRAME_TIME = 0.06;
inline constexpr const char* COIN_SHEET_PATH = "../assets/coin_sheet.png";

inline constexpr Rectangle COIN_DEST = { 125.0f, 232.0f, 150.0f, 150.0f };

inline constexpr int32_t CLICK_COST_INIT   = 10;
inline constexpr int32_t PASSIVE_COST_INIT = 25;

inline int32_t next_cost(int32_t c) { return (c * 3) / 2; }

// RAII wrapper for a raylib Texture2D.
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

struct GameState {
    int64_t currency     = 0;
    int32_t click_power  = 1;
    int32_t passive_rate = 0;
    int32_t click_cost   = CLICK_COST_INIT;
    int32_t passive_cost = PASSIVE_COST_INIT;
    double  accumulator  = 0.0;
    bool    anim_playing = false;
    int32_t anim_frame   = 0;
    double  anim_timer   = 0.0;
};

void update(GameState& state, float dt, Vector2 mouse, bool clicked);
void draw(const GameState& state, const Texture2D& coin);
void run();

} // namespace game
