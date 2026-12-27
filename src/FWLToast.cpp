#include "FWLToast.h"

#include "FlyWithLua.h"
#include "FlyWithLuaImGui.h"
#include "FWLDevConsole.h"
#include "FWLSkunkCrafts.h"
#include "FWLWindowChrome.h"
#include "contrib/ImgToastWindow.h"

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

std::unique_ptr<FWLToastWindow> gToastWindow;
uint64_t gLuaCallbackGeneration = 1;
std::vector<int> gLuaCallbackRefs;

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

ImgToastWindow* EnsureToastWindow() {
    if (gToastWindow) {
        return gToastWindow.get();
    }
    if (!ImgWindow::sFontAtlas) {
        return nullptr;
    }

    // Preserve caller's ImGuiContext (critical when Post() is called mid-buildInterface()
    // from a Lua window or Developer Console!).
    ImGuiContext* prevCtx = ImGui::GetCurrentContext();

    auto win = std::make_unique<FWLToastWindow>("FlyWithLua Alerts", WindowAnchor::TopCenter());
    win->SetAvoidTopMenuBar(true);
    win->SetAllowRightDragMove(true);
    win->SetAllowLeftDragHandle(true);

    auto& cfg = win->GetConfig();
    cfg.max_visible           = 3;
    cfg.min_width             = 280.0f;
    cfg.max_width             = 480.0f;
    cfg.force_opaque_backdrop = true;
    cfg.show_progress_bar     = true;
    cfg.show_dismiss_button   = true;
    cfg.allow_body_consume    = true;
    cfg.pause_all_on_hover    = true;

    // Apply FlyWithLua's Charcoal palette while preserving transparent outer chrome
    win->WithToastContext([]() {
        ImGui::ApplyWindowChromeTheme(ImGui::WindowChromeTheme_Charcoal);
    });

    // Restore persisted 2D parked position & toast prefs if saved in fwl_prefs.ini
    const std::string savedState = flywithlua::ChromeDetail::ReadPrefFromIni("ToastState");
    if (!savedState.empty()) {
        win->ImportStateString(savedState.c_str());
    }
    // Always enforce the new VR auto-hide default (overrides any legacy vrp=1 saved by earlier dev builds
    // so idle alerts never leave an invisible VR raycast box floating in the cockpit).
    win->SetVrPersistentIdle(false);

    ImgToastWindow* rawWin = win.get();
    win->SetOnPositionChangedCallback([rawWin](int /*ax*/, int /*ay*/) {
        if (rawWin) {
            flywithlua::scu::UpdatePrefInIniFile("ToastState", rawWin->ExportStateString());
        }
    });

    gToastWindow = std::move(win);
    ImGui::SetCurrentContext(prevCtx);
    return gToastWindow.get();
}

} // namespace

uint64_t Post(ImGui::ToastRequest req) {
    ImgToastWindow* win = EnsureToastWindow();
    if (!win) {
        return 0;
    }
    return win->Post(std::move(req));
}

uint64_t PostFromLua(ImGui::ToastRequest req, int luaCallbackRef) {
    ImgToastWindow* win = EnsureToastWindow();
    if (!win) {
        if (luaCallbackRef != LUA_NOREF && flywithlua::FWLLua != nullptr) {
            luaL_unref(flywithlua::FWLLua, LUA_REGISTRYINDEX, luaCallbackRef);
        }
        return 0;
    }

    if (luaCallbackRef != LUA_NOREF) {
        const uint64_t gen = gLuaCallbackGeneration;
        gLuaCallbackRefs.push_back(luaCallbackRef);
        req.on_click = [gen, luaCallbackRef]() {
            InvokeLuaToastCallback(gen, luaCallbackRef);
        };
    }

    const uint64_t id = win->Post(std::move(req));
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
        flywithlua::devcon::OpenWindow();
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
        flywithlua::devcon::OpenWindow();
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
        flywithlua::devcon::OpenWindow();
    };
    Post(std::move(req));
}

bool Dismiss(uint64_t id) {
    return gToastWindow ? gToastWindow->Dismiss(id) : false;
}

bool Consume(uint64_t id) {
    return gToastWindow ? gToastWindow->Consume(id) : false;
}

bool DismissActive() {
    return gToastWindow ? gToastWindow->DismissActive() : false;
}

bool ConsumeActive() {
    return gToastWindow ? gToastWindow->ConsumeActive() : false;
}

void DismissAll() {
    if (gToastWindow) {
        gToastWindow->DismissAll();
    }
}

bool HasActive() {
    return gToastWindow ? gToastWindow->HasActive() : false;
}

int ActiveCount() {
    return gToastWindow ? gToastWindow->ActiveCount() : 0;
}

void SetPlacementPreview(bool enable, const std::string& title, const std::string& body) {
    if (ImgToastWindow* win = EnsureToastWindow()) {
        win->SetPlacementPreview(enable, title, body);
    }
}

bool IsPlacementPreview() {
    return gToastWindow ? gToastWindow->IsPlacementPreview() : false;
}

void ResetPosition() {
    if (gToastWindow) {
        gToastWindow->ResetToScreenAnchor();
        flywithlua::scu::UpdatePrefInIniFile("ToastState", gToastWindow->ExportStateString());
    }
}

void OnFlightLoopTick() {
    if (gToastWindow) {
        gToastWindow->SyncVR();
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
    ClearLuaCallbacks();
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
