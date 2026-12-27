#ifndef FWL_TOAST_H_
#define FWL_TOAST_H_

#include <cstdint>
#include <functional>
#include <string>

namespace ImGui {
struct ToastRequest;
}

namespace flywithlua {
namespace toast {

// Posts a cockpit toast via FlyWithLua's shared ImgToastWindow (lazy-created,
// context-safe even when invoked from inside another ImgWindow's build callback).
// Returns the assigned toast ID (> 0), or 0 if priority-gated or ImGui isn't ready.
uint64_t Post(ImGui::ToastRequest req);

// Posts a Lua-owned toast whose optional click callback is tracked by generation
// so Lua VM reload/shutdown automatically invalidates stale Lua registry refs.
uint64_t PostFromLua(ImGui::ToastRequest req, int luaCallbackRef);

// High-level FlyWithLua engine notifications (replacing legacy XPLMSpeakString alerts):
void PostQuarantineAlert(int newlyQuarantinedCount, int totalQuarantinedCount);
void PostQuarantinePresentReminder(int totalQuarantinedCount);
void PostReloadSuccess(int activeCount, int skippedCount);

// Programmatic control (also exposed to LuiGee Lua bindings):
bool Dismiss(uint64_t id);
bool Consume(uint64_t id);
bool DismissActive();
bool ConsumeActive();
void DismissAll();
bool HasActive();
int  ActiveCount();

// Placement preview & position reset:
void SetPlacementPreview(bool enable,
                         const std::string& title = "FlyWithLua Alert Position",
                         const std::string& body  = "Drag to reposition alerts, then click Done.");
bool IsPlacementPreview();
void ResetPosition();

// Called from FlyWithLua's flight loop to sync 2D <-> VR window transitions cleanly.
void OnFlightLoopTick();

// Clears any Lua-owned on_click callbacks before lua_close() / script reload so
// clicking an existing toast after reload can never touch a dead lua_State*.
void ClearLuaCallbacks();

// Destroys the ImgToastWindow cleanly before ImgWindow::sFontAtlas is torn down.
void Shutdown();

} // namespace toast
} // namespace flywithlua

#endif // FWL_TOAST_H_
