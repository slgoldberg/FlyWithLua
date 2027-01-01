#ifndef FWL_TICKER_H_
#define FWL_TICKER_H_

#include <cstddef>
#include <cstdint>
#include <functional>
#include <string>
#include <vector>

namespace ImGui {
struct TickerItem;
struct TickerConfig;
}

namespace flywithlua {
namespace ticker {

// Pushes an item into FlyWithLua's shared ImgTickerWindow (lazy-created,
// context-safe even when invoked from inside another ImgWindow's build callback).
// Returns the assigned item ID (> 0), or 0 if ImGui isn't ready.
uint64_t Push(ImGui::TickerItem item);

void ClearLive();
void ClearHistory();
bool HasLiveItems();
size_t LiveCount();
size_t HistoryCount();

// Runtime viewport pause-freeze (high-water mark; newcomers keep logging to History):
void SetPaused(bool paused);
bool IsPaused();
void TogglePaused();
size_t PausedNewCount();

// Safely mutate or inspect the shared TickerConfig (persisting to fwl_prefs.ini when requested).
void ModifyConfig(const std::function<void(ImGui::TickerConfig&)>& mutator, bool persist = true);
ImGui::TickerConfig GetConfigCopy();

// User quick-config strip ([Gear] / right-click / Ctrl+Wheel) opt-in/out & state:
void SetAllowUserQuickConfig(bool enable);
bool GetAllowUserQuickConfig();
bool IsQuickConfigOpen();

// Screen anchor & history log drawer controls:
void SetScreenAnchor(float x, float y, int marginX = 24, int marginY = 24, bool persist = true);
void SetHistoryLogOpen(bool open);
bool IsHistoryLogOpen();
void SetOpenHistoryOnStripClick(bool enable);
bool GetOpenHistoryOnStripClick();
void SetHistoryLogTitle(const std::string& title);
void SetHistoryCategoryNames(std::vector<std::string> names);

// Placement preview & position reset:
void SetPlacementPreview(bool enable,
                         const std::string& title = "FlyWithLua Ticker Position",
                         const std::string& body  = "Drag to reposition ticker / captions, then click Done.");
bool IsPlacementPreview();
void ResetPosition();

// Called from FlyWithLua's flight loop to sync 2D <-> VR window transitions cleanly.
void OnFlightLoopTick();

// Destroys the ImgTickerWindow cleanly before ImgWindow::sFontAtlas is torn down.
void Shutdown();

} // namespace ticker
} // namespace flywithlua

#endif // FWL_TICKER_H_
