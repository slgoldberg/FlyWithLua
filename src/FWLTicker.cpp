#include "FWLTicker.h"

#include "FlyWithLua.h"
#include "FlyWithLuaImGui.h"
#include "FWLSkunkCrafts.h"
#include "FWLWindowChrome.h"
#include "contrib/ImgTickerWindow.h"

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

std::unique_ptr<FWLTickerWindow> gTickerWindow;

ImgTickerWindow* EnsureTickerWindow() {
    if (gTickerWindow) {
        return gTickerWindow.get();
    }
    if (!ImgWindow::sFontAtlas) {
        return nullptr;
    }

    // Preserve caller's ImGuiContext (critical when Push() or Configure() is called
    // mid-buildInterface() from a Lua window or Developer Console!).
    ImGuiContext* prevCtx = ImGui::GetCurrentContext();

    auto win = std::make_unique<FWLTickerWindow>("FlyWithLua Ticker", WindowAnchor::BottomCenter());
    win->SetAvoidTopMenuBar(true);
    win->SetAllowRightDragMove(true);
    win->SetAllowLeftDragHandle(true);
    win->SetOpenHistoryOnStripClick(true);

    // Apply FlyWithLua's Charcoal palette while preserving transparent outer chrome
    win->WithTickerContext([]() {
        ImGui::ApplyWindowChromeTheme(ImGui::WindowChromeTheme_Charcoal);
    });

    // Restore persisted 2D parked position & TickerConfig prefs if saved in fwl_prefs.ini
    const std::string savedState = flywithlua::ChromeDetail::ReadPrefFromIni("TickerState");
    if (!savedState.empty()) {
        win->ImportStateString(savedState.c_str());
    }
    // Enforce the new VR auto-hide default (overrides any legacy vrp=1 saved by earlier dev builds
    // so idle tickers never leave an invisible VR raycast box floating in the cockpit).
    win->SetVrPersistentIdle(false);

    ImgTickerWindow* rawWin = win.get();
    win->SetOnPositionChangedCallback([rawWin](int /*ax*/, int /*ay*/) {
        if (rawWin) {
            flywithlua::scu::UpdatePrefInIniFile("TickerState", rawWin->ExportStateString());
        }
    });

    gTickerWindow = std::move(win);
    ImGui::SetCurrentContext(prevCtx);
    return gTickerWindow.get();
}

void PersistTickerState(ImgTickerWindow* win) {
    if (win) {
        flywithlua::scu::UpdatePrefInIniFile("TickerState", win->ExportStateString());
    }
}

} // namespace

uint64_t Push(ImGui::TickerItem item) {
    ImgTickerWindow* win = EnsureTickerWindow();
    if (!win) {
        return 0;
    }
    return win->Push(std::move(item));
}

void ClearLive() {
    if (gTickerWindow) {
        gTickerWindow->ClearLive();
    }
}

void ClearHistory() {
    if (gTickerWindow) {
        gTickerWindow->ClearHistory();
    }
}

bool HasLiveItems() {
    return gTickerWindow ? gTickerWindow->HasLiveItems() : false;
}

size_t LiveCount() {
    return gTickerWindow ? gTickerWindow->LiveCount() : 0;
}

size_t HistoryCount() {
    return gTickerWindow ? gTickerWindow->HistoryCount() : 0;
}

void ModifyConfig(const std::function<void(ImGui::TickerConfig&)>& mutator, bool persist) {
    ImgTickerWindow* win = EnsureTickerWindow();
    if (!win || !mutator) {
        return;
    }
    mutator(win->GetConfig());
    win->SyncVisibility();
    if (persist) {
        PersistTickerState(win);
    }
}

ImGui::TickerConfig GetConfigCopy() {
    if (ImgTickerWindow* win = EnsureTickerWindow()) {
        return win->GetConfig();
    }
    return ImGui::TickerConfig{};
}

void SetScreenAnchor(float x, float y, int marginX, int marginY, bool persist) {
    ImgTickerWindow* win = EnsureTickerWindow();
    if (!win) {
        return;
    }
    win->SetScreenAnchor(WindowAnchor{x, y}, marginX, marginY);
    if (persist) {
        PersistTickerState(win);
    }
}

void SetHistoryLogOpen(bool open) {
    if (ImgTickerWindow* win = EnsureTickerWindow()) {
        win->SetHistoryLogOpen(open);
    }
}

bool IsHistoryLogOpen() {
    return gTickerWindow ? gTickerWindow->IsHistoryLogOpen() : false;
}

void SetOpenHistoryOnStripClick(bool enable) {
    if (ImgTickerWindow* win = EnsureTickerWindow()) {
        win->SetOpenHistoryOnStripClick(enable);
    }
}

bool GetOpenHistoryOnStripClick() {
    return gTickerWindow ? gTickerWindow->GetOpenHistoryOnStripClick() : true;
}

void SetHistoryLogTitle(const std::string& title) {
    if (ImgTickerWindow* win = EnsureTickerWindow()) {
        win->SetHistoryLogTitle(title);
    }
}

void SetHistoryCategoryNames(std::vector<std::string> names) {
    if (ImgTickerWindow* win = EnsureTickerWindow()) {
        win->SetHistoryCategoryNames(std::move(names));
    }
}

void SetPlacementPreview(bool enable, const std::string& title, const std::string& body) {
    if (ImgTickerWindow* win = EnsureTickerWindow()) {
        win->SetPlacementPreview(enable, title, body);
    }
}

bool IsPlacementPreview() {
    return gTickerWindow ? gTickerWindow->IsPlacementPreview() : false;
}

void ResetPosition() {
    if (gTickerWindow) {
        gTickerWindow->ResetToScreenAnchor();
        PersistTickerState(gTickerWindow.get());
    }
}

void OnFlightLoopTick() {
    if (gTickerWindow) {
        gTickerWindow->SyncVR();
    }
}

void Shutdown() {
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
