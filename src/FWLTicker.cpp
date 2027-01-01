#include "FWLTicker.h"

#include "FlyWithLua.h"
#include "FlyWithLuaImGui.h"
#include "FWLSkunkCrafts.h"
#include "FWLWindowChrome.h"
#include "contrib/ImgTickerWindow.h"
#include "XPLMProcessing.h"

#include <memory>
#include <utility>

namespace flywithlua {
namespace ticker {

namespace {

class FWLTickerWindow : public ImgTickerWindow {
public:
    using ImgTickerWindow::ImgTickerWindow;

    void SyncVR() {
        if (GetVisible()) {
            moveForVR();
            SyncVisibility();
        }
    }
};

// Layer-2 TickerFeed & cached config live outside ImgTickerWindow so Push()/Count()/GetConfig()
// are 100% synchronous and safe from Lua buildInterface() callbacks, while all Layer-3 XPLM
// window creation, visibility, VR-move, and placement calls run strictly on the flight loop
// via ImgWindow::DeferAction() (never inside DrawWindowCB).
ImGui::TickerFeed gTickerFeed;
ImGui::TickerConfig gTickerConfigCache;
bool gConfigInitializedFromIni = false;
std::unique_ptr<FWLTickerWindow> gTickerWindow;
uint64_t gShutdownEpoch = 1;

bool gSyncQueued = false;
bool gPendingPreviewUpdate = false;
bool gDesiredPreviewEnabled = false;
std::string gDesiredPreviewTitle = "FlyWithLua Ticker Position";
std::string gDesiredPreviewBody  = "Drag to reposition ticker / captions, then click Done.";

bool gPendingHistoryOpenUpdate = false;
bool gDesiredHistoryOpen = false;
bool gDesiredOpenHistoryOnClick = true;
bool gDesiredAllowQuickConfig = true;
std::string gDesiredHistoryTitle = "Ticker History";
std::vector<std::string> gDesiredHistoryCategories;
bool gPendingHistoryCategoriesUpdate = false;

void EnsureConfigCacheFromIni() {
    if (gConfigInitializedFromIni) {
        return;
    }
    gConfigInitializedFromIni = true;
    const std::string savedState = flywithlua::ChromeDetail::ReadPrefFromIni("TickerState");
    if (!savedState.empty()) {
#if defined(IMGEE_TICKER_SERIALIZE_DEFINED)
        ImGui::DeserializeTickerConfig(savedState.c_str(), gTickerConfigCache);
#endif
    }
}

void PersistTickerState(ImgTickerWindow* win) {
    if (win) {
        flywithlua::scu::UpdatePrefInIniFile("TickerState", win->ExportStateString());
    }
}

// MUST only be called from flight-loop context (never inside DrawWindowCB / buildInterface).
ImgTickerWindow* EnsureTickerWindowOnFlightLoop() {
    if (gTickerWindow) {
        return gTickerWindow.get();
    }
    if (!ImgWindow::sFontAtlas) {
        return nullptr;
    }

    EnsureConfigCacheFromIni();
    ImGuiContext* prevCtx = ImGui::GetCurrentContext();

    auto win = std::make_unique<FWLTickerWindow>("FlyWithLua Ticker", WindowAnchor::BottomCenter(), &gTickerFeed);
    win->SetAvoidTopMenuBar(true);
    win->SetAllowRightDragMove(true);
    win->SetAllowLeftDragHandle(true);
    win->SetAllowUserQuickConfig(gDesiredAllowQuickConfig);
    win->SetOpenHistoryOnStripClick(gDesiredOpenHistoryOnClick);
    win->SetHistoryLogTitle(gDesiredHistoryTitle);
    if (!gDesiredHistoryCategories.empty()) {
        win->SetHistoryCategoryNames(gDesiredHistoryCategories);
    }

    // Apply FlyWithLua's Charcoal palette while preserving transparent outer chrome
    win->WithTickerContext([]() {
        ImGui::ApplyWindowChromeTheme(ImGui::WindowChromeTheme_Charcoal);
    });

    // Restore persisted 2D parked position & TickerConfig prefs if saved in fwl_prefs.ini
    const std::string savedState = flywithlua::ChromeDetail::ReadPrefFromIni("TickerState");
    if (!savedState.empty()) {
        win->ImportStateString(savedState.c_str());
    }
    // Re-apply any config edits made before the window was constructed
    {
        const bool prevShowCfg = win->GetConfig().show_config_button;
        const bool prevCfgOpen = win->GetConfig().config_open;
        win->GetConfig() = gTickerConfigCache;
        win->GetConfig().show_config_button = prevShowCfg;
        win->GetConfig().config_open = prevCfgOpen;
    }
    // Enforce the VR auto-hide default (overrides any legacy vrp=1 saved by earlier dev builds
    // so idle tickers never leave an invisible VR raycast box floating in the cockpit).
    win->SetVrPersistentIdle(false);

    ImgTickerWindow* rawWin = win.get();
    win->SetOnPositionChangedCallback([rawWin](int /*ax*/, int /*ay*/) {
        if (rawWin) {
            gTickerConfigCache = rawWin->GetConfig();
            PersistTickerState(rawWin);
        }
    });
    win->SetOnUserStateChangedCallback([rawWin]() {
        if (rawWin) {
            gTickerConfigCache = rawWin->GetConfig();
            PersistTickerState(rawWin);
        }
    });

    gTickerWindow = std::move(win);
    if (prevCtx != nullptr) {
        ImGui::SetCurrentContext(prevCtx);
    }
    return gTickerWindow.get();
}

void FlushTickerWindowSyncOnFlightLoop() {
    gSyncQueued = false;
    const bool applyPreview = gPendingPreviewUpdate;
    gPendingPreviewUpdate = false;
    const bool applyHistoryOpen = gPendingHistoryOpenUpdate;
    gPendingHistoryOpenUpdate = false;
    const bool applyCategories = gPendingHistoryCategoriesUpdate;
    gPendingHistoryCategoriesUpdate = false;

    const double now = static_cast<double>(XPLMGetElapsedTime());
    const bool hasLive = gTickerFeed.HasLiveItems(gTickerConfigCache.visible_categories, now);
    if (!gTickerWindow && !applyPreview && !applyHistoryOpen && !hasLive) {
        return;
    }

    ImgTickerWindow* win = EnsureTickerWindowOnFlightLoop();
    if (!win) {
        return;
    }

    {
        const bool prevShowCfg = win->GetConfig().show_config_button;
        const bool prevCfgOpen = win->GetConfig().config_open;
        win->GetConfig() = gTickerConfigCache;
        win->GetConfig().show_config_button = prevShowCfg;
        win->GetConfig().config_open = prevCfgOpen;
    }
    win->SetAllowUserQuickConfig(gDesiredAllowQuickConfig);
    win->SetOpenHistoryOnStripClick(gDesiredOpenHistoryOnClick);
    win->SetHistoryLogTitle(gDesiredHistoryTitle);
    if (applyCategories) {
        win->SetHistoryCategoryNames(gDesiredHistoryCategories);
    }
    if (applyPreview) {
        win->SetPlacementPreview(gDesiredPreviewEnabled, gDesiredPreviewTitle, gDesiredPreviewBody);
    }
    if (applyHistoryOpen) {
        win->SetHistoryLogOpen(gDesiredHistoryOpen);
    }
    if (!applyPreview && !applyHistoryOpen) {
        win->SyncVisibility(now);
    }
}

void ScheduleTickerWindowSync() {
    if (!gSyncQueued) {
        gSyncQueued = true;
        const uint64_t epoch = gShutdownEpoch;
        ImgWindow::DeferAction([epoch]() {
            if (epoch != gShutdownEpoch) return;
            FlushTickerWindowSyncOnFlightLoop();
        });
    }
}

} // namespace

uint64_t Push(ImGui::TickerItem item) {
    if (!ImgWindow::sFontAtlas) {
        return 0;
    }
    EnsureConfigCacheFromIni();
    const uint32_t itemMask = item.category_mask;
    const double now = static_cast<double>(XPLMGetElapsedTime());
    const uint64_t id = gTickerFeed.Push(std::move(item), now, gTickerConfigCache.coalesce_window_sec);
    if (id != 0 && (itemMask & gTickerConfigCache.visible_categories) != 0u) {
        ScheduleTickerWindowSync();
    }
    return id;
}

void ClearLive() {
    gTickerFeed.ClearLive(static_cast<double>(XPLMGetElapsedTime()));
    ScheduleTickerWindowSync();
}

void ClearHistory() {
    gTickerFeed.ClearHistory();
    ScheduleTickerWindowSync();
}

bool HasLiveItems() {
    EnsureConfigCacheFromIni();
    return gTickerFeed.HasLiveItems(gTickerConfigCache.visible_categories, static_cast<double>(XPLMGetElapsedTime()));
}

size_t LiveCount() {
    EnsureConfigCacheFromIni();
    return gTickerFeed.LiveCount(gTickerConfigCache.visible_categories, static_cast<double>(XPLMGetElapsedTime()));
}

size_t HistoryCount() {
    return gTickerFeed.HistoryCount();
}

void SetPaused(bool paused) {
#if defined(IMGEE_TICKER_PAUSE_BUTTON_DEFINED)
    gTickerFeed.SetPaused(paused);
#else
    (void)paused;
#endif
}

bool IsPaused() {
#if defined(IMGEE_TICKER_PAUSE_BUTTON_DEFINED)
    return gTickerFeed.IsPaused();
#else
    return false;
#endif
}

void TogglePaused() {
#if defined(IMGEE_TICKER_PAUSE_BUTTON_DEFINED)
    gTickerFeed.TogglePaused();
#endif
}

size_t PausedNewCount() {
#if defined(IMGEE_TICKER_PAUSE_BUTTON_DEFINED)
    return gTickerFeed.PausedNewCount();
#else
    return 0;
#endif
}

void ModifyConfig(const std::function<void(ImGui::TickerConfig&)>& mutator, bool persist) {
    if (!mutator) {
        return;
    }
    EnsureConfigCacheFromIni();
    mutator(gTickerConfigCache);
    const uint64_t epoch = gShutdownEpoch;
    ImgWindow::DeferAction([epoch, persist]() {
        if (epoch != gShutdownEpoch) return;
        if (ImgTickerWindow* win = EnsureTickerWindowOnFlightLoop()) {
            win->GetConfig() = gTickerConfigCache;
            win->SyncVisibility();
            if (persist) {
                PersistTickerState(win);
            }
        }
    });
}

ImGui::TickerConfig GetConfigCopy() {
    EnsureConfigCacheFromIni();
    return gTickerConfigCache;
}

void SetAllowUserQuickConfig(bool enable) {
    gDesiredAllowQuickConfig = enable;
    ScheduleTickerWindowSync();
}

bool GetAllowUserQuickConfig() {
    return gDesiredAllowQuickConfig;
}

bool IsQuickConfigOpen() {
    return gTickerWindow ? gTickerWindow->IsQuickConfigOpen() : false;
}

void SetScreenAnchor(float x, float y, int marginX, int marginY, bool persist) {
    const uint64_t epoch = gShutdownEpoch;
    ImgWindow::DeferAction([epoch, x, y, marginX, marginY, persist]() {
        if (epoch != gShutdownEpoch) return;
        if (ImgTickerWindow* win = EnsureTickerWindowOnFlightLoop()) {
            win->SetScreenAnchor(WindowAnchor{x, y}, marginX, marginY);
            gTickerConfigCache = win->GetConfig();
            if (persist) {
                PersistTickerState(win);
            }
        }
    });
}

void SetHistoryLogOpen(bool open) {
    gDesiredHistoryOpen = open;
    gPendingHistoryOpenUpdate = true;
    ScheduleTickerWindowSync();
}

bool IsHistoryLogOpen() {
    if (gPendingHistoryOpenUpdate) {
        return gDesiredHistoryOpen;
    }
    return gTickerWindow ? gTickerWindow->IsHistoryLogOpen() : gDesiredHistoryOpen;
}

void SetOpenHistoryOnStripClick(bool enable) {
    gDesiredOpenHistoryOnClick = enable;
    ScheduleTickerWindowSync();
}

bool GetOpenHistoryOnStripClick() {
    return gDesiredOpenHistoryOnClick;
}

void SetHistoryLogTitle(const std::string& title) {
    gDesiredHistoryTitle = title;
    ScheduleTickerWindowSync();
}

void SetHistoryCategoryNames(std::vector<std::string> names) {
    gDesiredHistoryCategories = std::move(names);
    gPendingHistoryCategoriesUpdate = true;
    ScheduleTickerWindowSync();
}

void SetPlacementPreview(bool enable, const std::string& title, const std::string& body) {
    gDesiredPreviewEnabled = enable;
    gDesiredPreviewTitle   = title;
    gDesiredPreviewBody    = body;
    gPendingPreviewUpdate  = true;
    ScheduleTickerWindowSync();
}

bool IsPlacementPreview() {
    if (gPendingPreviewUpdate) {
        return gDesiredPreviewEnabled;
    }
    return gTickerWindow ? gTickerWindow->IsPlacementPreview() : gDesiredPreviewEnabled;
}

void ResetPosition() {
    const uint64_t epoch = gShutdownEpoch;
    ImgWindow::DeferAction([epoch]() {
        if (epoch != gShutdownEpoch || !gTickerWindow) return;
        gTickerWindow->ResetToScreenAnchor();
        gTickerConfigCache = gTickerWindow->GetConfig();
        PersistTickerState(gTickerWindow.get());
    });
}

void OnFlightLoopTick() {
    if (gTickerWindow) {
        gTickerWindow->SyncVR();
        if (!gPendingPreviewUpdate) {
            gDesiredPreviewEnabled = gTickerWindow->IsPlacementPreview();
        }
        if (!gPendingHistoryOpenUpdate) {
            gDesiredHistoryOpen = gTickerWindow->IsHistoryLogOpen();
        }
    }
}

void Shutdown() {
    ++gShutdownEpoch;
    gTickerFeed.ClearLive(0.0);
    gTickerFeed.ClearHistory();
    gSyncQueued = false;
    gPendingPreviewUpdate = false;
    gDesiredPreviewEnabled = false;
    gPendingHistoryOpenUpdate = false;
    gDesiredHistoryOpen = false;
    gDesiredAllowQuickConfig = true;
    gPendingHistoryCategoriesUpdate = false;
    gConfigInitializedFromIni = false;
    if (gTickerWindow) {
        ImGuiContext* prevCtx = ImGui::GetCurrentContext();
        gTickerWindow.reset();
        if (prevCtx != nullptr) {
            ImGui::SetCurrentContext(prevCtx);
        }
    }
}

} // namespace ticker
} // namespace flywithlua
