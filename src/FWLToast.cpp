#include "FWLToast.h"

#include "FlyWithLua.h"
#include "FlyWithLuaImGui.h"
#include "FWLDevConsole.h"
#include "FWLSkunkCrafts.h"
#include "FWLWindowChrome.h"
#include "contrib/ImgToastWindow.h"
#include "XPLMProcessing.h"

#include <memory>
#include <sstream>
#include <utility>
#include <vector>

namespace flywithlua {
namespace toast {

namespace {

class FWLToastWindow : public ImgToastWindow {
public:
    using ImgToastWindow::ImgToastWindow;

    void SyncVR() {
        if (GetVisible()) {
            moveForVR();
            SyncVisibility();
        }
    }
};

// Layer-2 ToastManager lives outside ImgToastWindow so Post()/Dismiss()/ActiveCount()
// are 100% synchronous and safe from any Lua buildInterface() callback, while all
// Layer-3 XPLM window creation, visibility, VR-move, and placement calls run strictly
// on the flight loop via ImgWindow::DeferAction() (never inside DrawWindowCB).
ImGui::ToastManager gToastManager;
ImGui::ToastConfig gToastConfigCache;
bool gConfigInitializedFromIni = false;
std::unique_ptr<FWLToastWindow> gToastWindow;
uint64_t gLuaCallbackGeneration = 1;
uint64_t gShutdownEpoch = 1;
std::vector<int> gLuaCallbackRefs;

bool gSyncQueued = false;
bool gPendingBringToFront = false;
bool gPendingPreviewUpdate = false;
bool gDesiredPreviewEnabled = false;
bool gDesiredAllowQuickConfig = true;
std::string gDesiredPreviewTitle = "FlyWithLua Alert Position";
std::string gDesiredPreviewBody  = "Drag to reposition alerts, then click Done.";

void InitDefaultToastConfig(ImGui::ToastConfig& cfg) {
    cfg.max_visible           = 3;
    cfg.min_width             = 220.0f;
    cfg.max_width             = 360.0f;
    cfg.zoom_scale            = 0.85f;
    cfg.force_opaque_backdrop = true;
    cfg.show_progress_bar     = true;
    cfg.show_dismiss_button   = true;
    cfg.allow_body_consume    = true;
    cfg.pause_all_on_hover    = true;
}

void EnsureConfigCacheFromIni() {
    if (gConfigInitializedFromIni) {
        return;
    }
    gConfigInitializedFromIni = true;
    InitDefaultToastConfig(gToastConfigCache);
    const std::string savedState = flywithlua::ChromeDetail::ReadPrefFromIni("ToastState");
    if (!savedState.empty()) {
#if defined(IMGEE_TOAST_SERIALIZE_DEFINED)
        ImGui::DeserializeToastConfig(savedState.c_str(), gToastConfigCache);
#endif
    }
}

void PersistToastState(ImgToastWindow* win) {
    if (win) {
        flywithlua::scu::UpdatePrefInIniFile("ToastState", win->ExportStateString());
    }
}

void InvokeLuaToastCallback(uint64_t expectedGen, int fnRef) {
    if (fnRef == LUA_NOREF || expectedGen != gLuaCallbackGeneration) {
        return;
    }
    if (!flywithlua::LuaIsRunning || flywithlua::FWLLua == nullptr) {
        return;
    }
    lua_State* L = flywithlua::FWLLua;
    const int savedTop = lua_gettop(L);
    lua_rawgeti(L, LUA_REGISTRYINDEX, fnRef);
    if (lua_isfunction(L, -1)) {
        if (lua_pcall(L, 0, 0, 0) != 0) {
            const char* err = lua_tostring(L, -1);
            std::string msg = "FlyWithLua Error: luigee_toast on_click callback failed: ";
            msg += (err ? err : "(unknown error)");
            flywithlua::logMsg(logToDevCon, msg);
        }
    }
    lua_settop(L, savedTop);
}

// MUST only be called from flight-loop context (never inside DrawWindowCB / buildInterface).
ImgToastWindow* EnsureToastWindowOnFlightLoop() {
    if (gToastWindow) {
        return gToastWindow.get();
    }
    if (!ImgWindow::sFontAtlas) {
        return nullptr;
    }

    EnsureConfigCacheFromIni();
    ImGuiContext* prevCtx = ImGui::GetCurrentContext();

    auto win = std::make_unique<FWLToastWindow>("FlyWithLua Alerts", WindowAnchor::TopCenter(), &gToastManager);
    win->SetAvoidTopMenuBar(true);
    win->SetAllowRightDragMove(true);
    win->SetAllowLeftDragHandle(true);
    win->SetAllowUserQuickConfig(gDesiredAllowQuickConfig);

    InitDefaultToastConfig(win->GetConfig());

    // Apply FlyWithLua's Charcoal palette while preserving transparent outer chrome
    win->WithToastContext([]() {
        ImGui::ApplyWindowChromeTheme(ImGui::WindowChromeTheme_Charcoal);
    });

    // Restore persisted 2D parked position & toast prefs if saved in fwl_prefs.ini
    const std::string savedState = flywithlua::ChromeDetail::ReadPrefFromIni("ToastState");
    if (!savedState.empty()) {
        win->ImportStateString(savedState.c_str());
    }
    // Re-apply any config edits made before the window was constructed (while preserving
    // runtime-only quick-config toggle state managed by ImgToastWindow).
    {
        const bool prevShowCfg = win->GetConfig().show_config_button;
        const bool prevCfgOpen = win->GetConfig().config_open;
        win->GetConfig() = gToastConfigCache;
        win->GetConfig().show_config_button = prevShowCfg;
        win->GetConfig().config_open = prevCfgOpen;
    }
    // Enforce the VR auto-hide default (overrides any legacy vrp=1 saved by earlier dev builds
    // so idle alerts never leave an invisible VR raycast box floating in the cockpit).
    win->SetVrPersistentIdle(false);

    ImgToastWindow* rawWin = win.get();
    win->SetOnPositionChangedCallback([rawWin](int /*ax*/, int /*ay*/) {
        if (rawWin) {
            gToastConfigCache = rawWin->GetConfig();
            PersistToastState(rawWin);
        }
    });
    win->SetOnUserStateChangedCallback([rawWin]() {
        if (rawWin) {
            gToastConfigCache = rawWin->GetConfig();
            PersistToastState(rawWin);
        }
    });

    gToastWindow = std::move(win);
    if (prevCtx != nullptr) {
        ImGui::SetCurrentContext(prevCtx);
    }
    return gToastWindow.get();
}

void FlushToastWindowSyncOnFlightLoop() {
    gSyncQueued = false;
    const bool bringToFront = gPendingBringToFront;
    gPendingBringToFront = false;

    const bool applyPreview = gPendingPreviewUpdate;
    gPendingPreviewUpdate = false;

    if (!gToastWindow && !applyPreview && !gToastManager.HasActive(static_cast<double>(XPLMGetElapsedTime()))) {
        return;
    }

    ImgToastWindow* win = EnsureToastWindowOnFlightLoop();
    if (!win) {
        return;
    }

    {
        const bool prevShowCfg = win->GetConfig().show_config_button;
        const bool prevCfgOpen = win->GetConfig().config_open;
        win->GetConfig() = gToastConfigCache;
        win->GetConfig().show_config_button = prevShowCfg;
        win->GetConfig().config_open = prevCfgOpen;
    }
    win->SetAllowUserQuickConfig(gDesiredAllowQuickConfig);

    if (applyPreview) {
        win->SetPlacementPreview(gDesiredPreviewEnabled, gDesiredPreviewTitle, gDesiredPreviewBody);
    } else {
        win->SyncVisibility();
    }

    if (bringToFront && win->GetVisible() && !win->IsInVR()) {
        win->BringWindowToFront();
    }
}

void ScheduleToastWindowSync(bool bringToFront) {
    gPendingBringToFront = gPendingBringToFront || bringToFront;
    if (!gSyncQueued) {
        gSyncQueued = true;
        const uint64_t epoch = gShutdownEpoch;
        ImgWindow::DeferAction([epoch]() {
            if (epoch != gShutdownEpoch) return;
            FlushToastWindowSyncOnFlightLoop();
        });
    }
}

} // namespace

uint64_t Post(ImGui::ToastRequest req) {
    if (!ImgWindow::sFontAtlas) {
        return 0;
    }
    const uint64_t id = gToastManager.Post(std::move(req), static_cast<double>(XPLMGetElapsedTime()));
    if (id != 0) {
        ScheduleToastWindowSync(false);
    }
    return id;
}

uint64_t PostFromLua(ImGui::ToastRequest req, int luaCallbackRef) {
    if (!ImgWindow::sFontAtlas) {
        if (luaCallbackRef != LUA_NOREF && flywithlua::FWLLua != nullptr) {
            luaL_unref(flywithlua::FWLLua, LUA_REGISTRYINDEX, luaCallbackRef);
        }
        return 0;
    }

    if (luaCallbackRef != LUA_NOREF) {
        const uint64_t gen = gLuaCallbackGeneration;
        gLuaCallbackRefs.push_back(luaCallbackRef);
        req.on_click = [gen, luaCallbackRef]() {
            ImgWindow::DeferAction([gen, luaCallbackRef]() {
                InvokeLuaToastCallback(gen, luaCallbackRef);
            });
        };
    }

    const uint64_t id = gToastManager.Post(std::move(req), static_cast<double>(XPLMGetElapsedTime()));
    if (id != 0) {
        ScheduleToastWindowSync(false);
    }
    return id;
}

void PostQuarantineAlert(int newlyQuarantinedCount, int totalQuarantinedCount) {
    ImGui::ToastRequest req;
    req.severity     = ImGui::ToastSeverity::Error;
    req.priority     = 90;
    req.duration_sec = 10.0f;
    req.use_markdown = true;
    req.dedupe_key   = "fwl_quarantine_bad";
    req.title        = (newlyQuarantinedCount == 1)
        ? "FlyWithLua: 1 Script Quarantined"
        : ("FlyWithLua: " + std::to_string(newlyQuarantinedCount > 0 ? newlyQuarantinedCount : 1) + " Scripts Quarantined");

    std::ostringstream body;
    if (newlyQuarantinedCount == 1) {
        body << "A failing Lua script was moved to **`Scripts (Quarantine)/`** so other scripts can keep running.";
    } else if (newlyQuarantinedCount > 1) {
        body << "**" << newlyQuarantinedCount << " failing Lua scripts** were moved to **`Scripts (Quarantine)/`**.";
    } else {
        body << "A failing Lua script was moved to **`Scripts (Quarantine)/`**.";
    }
    if (totalQuarantinedCount > newlyQuarantinedCount && totalQuarantinedCount > 0) {
        body << " (" << totalQuarantinedCount << " total quarantined.)";
    }
    req.body        = body.str();
    req.action_hint = "Click to open Developer Console  |  <icon close /> Dismiss";
    req.on_click    = []() {
        ImgWindow::DeferAction([]() {
            flywithlua::devcon::OpenWindow();
        });
    };
    Post(std::move(req));
}

void PostQuarantinePresentReminder(int totalQuarantinedCount) {
    if (totalQuarantinedCount <= 0) {
        return;
    }
    ImGui::ToastRequest req;
    req.severity     = ImGui::ToastSeverity::Warning;
    req.priority     = 50;
    req.duration_sec = 8.0f;
    req.use_markdown = true;
    req.dedupe_key   = "fwl_quarantine_present";
    req.title        = "FlyWithLua: Quarantined Scripts";

    std::ostringstream body;
    body << "**" << totalQuarantinedCount << (totalQuarantinedCount == 1 ? " script**" : " scripts**")
         << " waiting in **`Scripts (Quarantine)/`**. Use the Developer Console Quarantine menu to inspect or return them.";
    req.body        = body.str();
    req.action_hint = "Click to open Developer Console  |  <icon close /> Dismiss";
    req.on_click    = []() {
        ImgWindow::DeferAction([]() {
            flywithlua::devcon::OpenWindow();
        });
    };
    Post(std::move(req));
}

void PostReloadSuccess(int activeCount, int skippedCount) {
    ImGui::ToastRequest req;
    req.severity     = ImGui::ToastSeverity::Success;
    req.priority     = 20;
    req.duration_sec = 3.5f;
    req.use_markdown = true;
    req.dedupe_key   = "fwl_scripts_reloaded";
    req.title        = "FlyWithLua: Scripts Reloaded";

    std::ostringstream body;
    body << "**" << activeCount << (activeCount == 1 ? " script**" : " scripts**") << " active";
    if (skippedCount > 0) {
        body << " (" << skippedCount << " skipped/disabled)";
    }
    body << ".";
    req.body        = body.str();
    req.action_hint = "Click to open Developer Console";
    req.on_click    = []() {
        ImgWindow::DeferAction([]() {
            flywithlua::devcon::OpenWindow();
        });
    };
    Post(std::move(req));
}

void PostScriptMoved(const std::string& scriptLabel, bool movedToScripts, bool reloading, bool keptRunning) {
    ImGui::ToastRequest req;
    req.severity     = movedToScripts ? ImGui::ToastSeverity::Success : ImGui::ToastSeverity::Info;
    req.priority     = 25;
    req.duration_sec = 4.0f;
    req.use_markdown = true;
    req.dedupe_key   = "fwl_script_move";
    if (movedToScripts) {
        req.title = "Moved to Scripts/";
        req.body  = "**`" + scriptLabel + "`** is now in **`Scripts/`** and will auto-load on every flight.";
    } else {
        req.title = "Moved to Scripts (disabled)/";
        if (reloading) {
            req.body = "**`" + scriptLabel + "`** was moved to **`Scripts (disabled)/`**. Reloading scripts...";
        } else if (keptRunning) {
            req.body = "**`" + scriptLabel + "`** moved to **`Scripts (disabled)/`** (still running until next **Reload Scripts**).";
        } else {
            req.body = "**`" + scriptLabel + "`** moved to **`Scripts (disabled)/`**." ;
        }
    }
    Post(std::move(req));
}

bool Dismiss(uint64_t id) {
    const bool ok = gToastManager.Dismiss(id);
    if (ok) {
        ScheduleToastWindowSync(false);
    }
    return ok;
}

bool Consume(uint64_t id) {
    const bool ok = gToastManager.Consume(id);
    if (ok) {
        ScheduleToastWindowSync(false);
    }
    return ok;
}

bool DismissActive() {
    const bool ok = gToastManager.DismissActive();
    if (ok) {
        ScheduleToastWindowSync(false);
    }
    return ok;
}

bool ConsumeActive() {
    const bool ok = gToastManager.ConsumeActive();
    if (ok) {
        ScheduleToastWindowSync(false);
    }
    return ok;
}

void DismissAll() {
    gToastManager.DismissAll();
    ScheduleToastWindowSync(false);
}

bool HasActive() {
    return gToastManager.HasActive(static_cast<double>(XPLMGetElapsedTime()));
}

int ActiveCount() {
    return gToastManager.ActiveCount(static_cast<double>(XPLMGetElapsedTime()));
}

void ModifyConfig(const std::function<void(ImGui::ToastConfig&)>& mutator, bool persist) {
    if (!mutator) {
        return;
    }
    EnsureConfigCacheFromIni();
    mutator(gToastConfigCache);

    const uint64_t epoch = gShutdownEpoch;
    ImgWindow::DeferAction([epoch, persist]() {
        if (epoch != gShutdownEpoch) return;
        if (ImgToastWindow* win = gToastWindow.get()) {
            const bool prevShowCfg = win->GetConfig().show_config_button;
            const bool prevCfgOpen = win->GetConfig().config_open;
            win->GetConfig() = gToastConfigCache;
            win->GetConfig().show_config_button = prevShowCfg;
            win->GetConfig().config_open = prevCfgOpen;
            if (persist) {
                PersistToastState(win);
            }
        } else if (persist) {
            if (ImgToastWindow* created = EnsureToastWindowOnFlightLoop()) {
                PersistToastState(created);
            }
        }
    });
}

ImGui::ToastConfig GetConfigCopy() {
    EnsureConfigCacheFromIni();
    return gToastConfigCache;
}

void SetAllowUserQuickConfig(bool enable) {
    gDesiredAllowQuickConfig = enable;
    ScheduleToastWindowSync(false);
}

bool GetAllowUserQuickConfig() {
    return gDesiredAllowQuickConfig;
}

bool IsQuickConfigOpen() {
    return gToastWindow ? gToastWindow->IsQuickConfigOpen() : false;
}

void SetPlacementPreview(bool enable, const std::string& title, const std::string& body) {
    gDesiredPreviewEnabled = enable;
    gDesiredPreviewTitle   = title;
    gDesiredPreviewBody    = body;
    gPendingPreviewUpdate  = true;
    ScheduleToastWindowSync(enable);
}

bool IsPlacementPreview() {
    if (gPendingPreviewUpdate) {
        return gDesiredPreviewEnabled;
    }
    return gToastWindow ? gToastWindow->IsPlacementPreview() : gDesiredPreviewEnabled;
}

void ResetPosition() {
    const uint64_t epoch = gShutdownEpoch;
    ImgWindow::DeferAction([epoch]() {
        if (epoch != gShutdownEpoch || !gToastWindow) return;
        gToastWindow->ResetToScreenAnchor();
        gToastConfigCache = gToastWindow->GetConfig();
        PersistToastState(gToastWindow.get());
    });
}

void OnFlightLoopTick() {
    if (gToastWindow) {
        gToastWindow->SyncVR();
        if (!gPendingPreviewUpdate) {
            gDesiredPreviewEnabled = gToastWindow->IsPlacementPreview();
        }
    }
}

void ClearLuaCallbacks() {
    ++gLuaCallbackGeneration;
    if (flywithlua::FWLLua != nullptr) {
        for (int ref : gLuaCallbackRefs) {
            if (ref != LUA_NOREF) {
                luaL_unref(flywithlua::FWLLua, LUA_REGISTRYINDEX, ref);
            }
        }
    }
    gLuaCallbackRefs.clear();
}

void Shutdown() {
    ++gShutdownEpoch;
    ClearLuaCallbacks();
    gToastManager.DismissAll();
    gSyncQueued = false;
    gPendingBringToFront = false;
    gPendingPreviewUpdate = false;
    gDesiredPreviewEnabled = false;
    gDesiredAllowQuickConfig = true;
    gConfigInitializedFromIni = false;
    if (gToastWindow) {
        ImGuiContext* prevCtx = ImGui::GetCurrentContext();
        gToastWindow.reset();
        if (prevCtx != nullptr) {
            ImGui::SetCurrentContext(prevCtx);
        }
    }
}

} // namespace toast
} // namespace flywithlua
