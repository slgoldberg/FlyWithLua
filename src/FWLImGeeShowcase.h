#ifndef FWL_IMGEE_SHOWCASE_H_
#define FWL_IMGEE_SHOWCASE_H_

namespace flywithlua {
namespace imgee_showcase {

// Opens (or brings to front) FlyWithLua's built-in standalone ImGee Interactive Showcase
// window (C++ ImGui::ShowImGeeDemoContent harness, equivalent to ImGui::ShowDemoWindow).
// Always safe to call from Lua buildInterface() / DrawWindowCB (defers via DeferAction).
void OpenWindow();
void ToggleWindow();
void CloseWindow();
bool IsVisible();

// Called from FlyWithLua's flight loop to sync 2D <-> VR transitions cleanly.
void OnFlightLoopTick();

// Destroys the window cleanly before ImgWindow::sFontAtlas is torn down.
void Shutdown();

} // namespace imgee_showcase
} // namespace flywithlua

#endif // FWL_IMGEE_SHOWCASE_H_
