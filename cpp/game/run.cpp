#include "run.hpp"

#include <raylib.h>
#include <string>

namespace game {

void update(GameState& state, float dt, Vector2 mouse, bool clicked) {
    // 1. Passive income accumulator
    state.accumulator += static_cast<double>(dt) * static_cast<double>(state.passive_rate);
    while (state.accumulator >= 1.0) {
        state.currency += 1;
        state.accumulator -= 1.0;
    }

    // 2. Animation stepping (may award click_power when a spin completes)
    if (state.anim_playing) {
        state.anim_timer += static_cast<double>(dt);
        while (state.anim_timer >= COIN_FRAME_TIME) {
            state.anim_timer -= COIN_FRAME_TIME;
            state.anim_frame += 1;
            if (state.anim_frame >= COIN_FRAMES) {
                state.anim_frame   = COIN_FRAMES - 1;
                state.anim_playing = false;
                state.currency    += state.click_power;
                break;
            }
        }
    }

    // 3. Click / upgrade input
    if (clicked) {
        if (CheckCollisionPointRec(mouse, CLICK_BUTTON)) {
            state.anim_playing = true;
            state.anim_frame   = 0;
            state.anim_timer   = 0.0;
        } else if (CheckCollisionPointRec(mouse, CLICK_UPGRADE) &&
                   state.currency >= state.click_cost) {
            state.currency    -= state.click_cost;
            state.click_power += 1;
            state.click_cost   = next_cost(state.click_cost);
        } else if (CheckCollisionPointRec(mouse, PASSIVE_UPGRADE) &&
                   state.currency >= state.passive_cost) {
            state.currency     -= state.passive_cost;
            state.passive_rate += 1;
            state.passive_cost  = next_cost(state.passive_cost);
        }
    }
}

void draw(const GameState& state, const Texture2D& coin) {
    ClearBackground(RAYWHITE);

    draw_centered_text("Idle Clicker", 0, WINDOW_W, TITLE_Y, FONT_TITLE, DARKGRAY);

    draw_centered_text(
        ("Currency: " + std::to_string(state.currency)).c_str(),
        0, WINDOW_W, CURRENCY_Y, FONT_LARGE, BLACK);

    draw_centered_text(
        ("+" + std::to_string(state.passive_rate) + "/sec").c_str(),
        0, WINDOW_W, PASSIVE_Y, FONT_MEDIUM, DARKGREEN);

    DrawRectangle(static_cast<int>(CLICK_BUTTON.x), static_cast<int>(CLICK_BUTTON.y),
                  static_cast<int>(CLICK_BUTTON.width), static_cast<int>(CLICK_BUTTON.height),
                  GREEN);
    DrawRectangleLinesEx(CLICK_BUTTON, 3.0f, DARKGREEN);

    Rectangle coin_src = {
        static_cast<float>(state.anim_frame) * COIN_FRAME_W,
        0.0f, COIN_FRAME_W, COIN_FRAME_H
    };
    DrawTexturePro(coin, coin_src, COIN_DEST, Vector2{ 0.0f, 0.0f }, 0.0f, WHITE);

    int top_y = 388;
    draw_centered_text("CLICK",
                       static_cast<int>(CLICK_BUTTON.x),
                       static_cast<int>(CLICK_BUTTON.width),
                       top_y, FONT_TITLE, BLACK);
    draw_centered_text(
        ("(+" + std::to_string(state.click_power) + ")").c_str(),
        static_cast<int>(CLICK_BUTTON.x),
        static_cast<int>(CLICK_BUTTON.width),
        top_y + FONT_TITLE, FONT_LARGE, BLACK);

    draw_upgrade_button(CLICK_UPGRADE, "Click Power",
                        ("Level: " + std::to_string(state.click_power)).c_str(),
                        "+1 per click",
                        ("Cost: " + std::to_string(state.click_cost)).c_str(),
                        state.currency >= state.click_cost);

    draw_upgrade_button(PASSIVE_UPGRADE, "Passive Income",
                        ("Level: " + std::to_string(state.passive_rate)).c_str(),
                        "+1 per second",
                        ("Cost: " + std::to_string(state.passive_cost)).c_str(),
                        state.currency >= state.passive_cost);
}

void run() {
    GameState state;
    Texture coin{COIN_SHEET_PATH};

    while (!WindowShouldClose()) {
        float dt      = GetFrameTime();
        Vector2 mouse = GetMousePosition();
        bool clicked  = IsMouseButtonPressed(MOUSE_BUTTON_LEFT);

        update(state, dt, mouse, clicked);

        BeginDrawing();
        draw(state, coin.get());
        EndDrawing();
    }
}

} // namespace game
