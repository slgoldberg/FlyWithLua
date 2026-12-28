#include "FWLImGeeShowcase.h"

#include "FlyWithLuaImGui.h"
#include "FWLSkunkCrafts.h"
#include "FWLWindowChrome.h"
#include "ImgWindow.h"
#include "contrib/ImgWindowChrome.h"
#include "contrib/imgee_demo.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <memory>
#include <string>

namespace flywithlua {
namespace imgee_showcase {

namespace {

class FWLImGeeShowcaseWindow : public ImgWindow {
public:
    FWLImGeeShowcaseWindow()
        : ImgWindow(
            InitialCenteredGeom(940, 690),
            xplm_WindowDecorationSelfDecoratedResizable,
            xplm_WindowLayerFloatingWindows,
            true)
    {
        mTitle = "ImGee Interactive Showcase";
#ifdef IMGEE_VERSION
        mTitle += " (v";
        mTitle += IMGEE_VERSION;
        mTitle += ")";
#endif
        SetWindowTitle(mTitle);
        SetWindowResizingLimits(640, 440, 10000, 10000);
        SetCaptureKeyboardOnMouseFocus(false);

        mChromeConfig.tier                 = ImGui::WindowChromeTier::Widget;
        mChromeConfig.title                = mTitle.c_str();
        mChromeConfig.enable_close_button  = true;
        mChromeConfig.enable_popout_button = true;
        mChromeConfig.enable_zoom          = false;
        mChromeConfig.enable_fit           = false;
        mChromeConfig.enable_theme         = false;
        mChromeConfig.enable_glass         = false;
        mChromeConfig.enable_opacity       = false;
        mChromeConfig.enable_cursor_toggle = false;

        ImGuiContext* prevCtx = ImGui::GetCurrentContext();
        ImGui::SetCurrentContext(GetImGuiContext());
        ImGui::ApplyWindowChromeTheme(ImGui::WindowChromeTheme_Charcoal);
        if (prevCtx != nullptr) {
            ImGui::SetCurrentContext(prevCtx);
        }

        const std::string savedState = flywithlua::ChromeDetail::ReadPrefFromIni("ImGeeShowcaseState");
        if (!savedState.empty()) {
            ImportWindowStateString(savedState.c_str());
        }

        SetOnUserStateChangedCallback([this]() {
            flywithlua::scu::UpdatePrefInIniFile("ImGeeShowcaseState", ExportWindowStateString());
        });
    }

    void SyncVR() {
        if (GetVisible()) {
            moveForVR();
        }
    }

    void SaveStateNow() {
        flywithlua::scu::UpdatePrefInIniFile("ImGeeShowcaseState", ExportWindowStateString());
    }

protected:
    ImGuiWindowFlags_ beforeBegin() override {
        auto& io = ImGui::GetIO();
        io.IniFilename = nullptr;
        io.LogFilename = nullptr;
        ImgWindowChrome::ApplySelfResizeSafePadding(*this, ImVec2(8.0f, 8.0f));
        return static_cast<ImGuiWindowFlags_>(ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoScrollWithMouse);
    }

    void buildInterface() override {
        mChromeConfig.title = mTitle.c_str();
        const ImGui::WindowChromeHost host = ImgWindowChrome::MakeHost(
            *this, true, false, WindowAnchor::TopLeft(), 0.0f);

        ImFont* smallFont = flywithlua::GetFontByName("Roboto-Regular-13");
        if (!smallFont) smallFont = flywithlua::GetFontByName("Roboto-Regular");
        ImFont* bodyFont = flywithlua::GetFontByName("Roboto-Regular-16");
        if (!bodyFont) bodyFont = flywithlua::GetFontByName("Roboto-Regular");

        // Row 1: Compact [X] + Draggable Title Track + [Pop-Out / Return] chrome bar
        if (smallFont) ImGui::PushFont(smallFont);
        const ImGui::WindowChromeActions act = ImGui::DrawWindowChromeBar(mChromeConfig, host, mChromeState);
        if (smallFont) ImGui::PopFont();

        ImgWindowChrome::ApplyActions(*this, mChromeConfig, host, mChromeState, act, true, false);

        if (act.close_requested) {
            SaveStateNow();
            SetVisible(false);
            return;
        }

        // Body: Built-in ImGee Interactive Showcase (handles its own Theme / Glass / Zoom / Opacity)
        if (bodyFont) ImGui::PushFont(bodyFont);
        ImGui::ImGeeDemoHostHooks hooks;
        hooks.supports_transparency = !IsPoppedOut();
        hooks.user_data = this;
        hooks.on_zoom_changed = [](float old_zoom, float new_zoom,
                                   int unscaled_chrome_w, int unscaled_chrome_h,
                                   void* user_data) {
            auto* w = static_cast<FWLImGeeShowcaseWindow*>(user_data);
            if (!w || old_zoom <= 0.05f || new_zoom <= 0.05f) {
                return;
            }
            const ImVec2 dispSz = ImGui::GetIO().DisplaySize;
            const ImVec2 hostSz = ImGui::GetWindowSize();
            const int outerW = (dispSz.x > hostSz.x) ? static_cast<int>(std::round(dispSz.x - hostSz.x)) : 0;
            const int outerH = (dispSz.y > hostSz.y) ? static_cast<int>(std::round(dispSz.y - hostSz.y)) : 0;
            w->SetUnscaledChrome(outerW + unscaled_chrome_w, outerH + unscaled_chrome_h);
            w->ScaleWindowGeometry(old_zoom, new_zoom);
        };
        ImGui::ShowImGeeDemoContent("##FWLBuiltInImGeeShowcase", hooks);
        if (bodyFont) ImGui::PopFont();
    }

private:
    static WindowGeometry InitialCenteredGeom(int w, int h) {
        int monL = 0, monT = 1080, monR = 1920, monB = 0;
        ImgWindow::GetMainMonitorBoundsGlobal(&monL, &monT, &monR, &monB);
        if (monR <= monL || monT <= monB) {
            monL = 0; monB = 0; monR = 1920; monT = 1080;
        }
        const int topMargin = ImgWindow::GetTopMenuBarMargin();
        const int effTop = monT - topMargin;
        const int left = monL + ((monR - monL) - w) / 2;
        const int top  = monB + ((effTop - monB) + h) / 2;
        return WindowGeometry(left, top, left + w, top - h);
    }

    std::string mTitle;
    ImGui::WindowChromeConfig mChromeConfig;
    ImGui::WindowChromeState  mChromeState;
};

std::unique_ptr<FWLImGeeShowcaseWindow> gShowcaseWindow;
uint64_t gShutdownEpoch = 1;

FWLImGeeShowcaseWindow* EnsureShowcaseWindowOnFlightLoop() {
    if (gShowcaseWindow) {
        return gShowcaseWindow.get();
    }
    if (!ImgWindow::sFontAtlas) {
        return nullptr;
    }
    ImGuiContext* prevCtx = ImGui::GetCurrentContext();
    gShowcaseWindow = std::make_unique<FWLImGeeShowcaseWindow>();
    if (prevCtx != nullptr) {
        ImGui::SetCurrentContext(prevCtx);
    }
    return gShowcaseWindow.get();
}

} // namespace

void OpenWindow() {
    const uint64_t epoch = gShutdownEpoch;
    ImgWindow::DeferAction([epoch]() {
        if (epoch != gShutdownEpoch) return;
        if (auto* w = EnsureShowcaseWindowOnFlightLoop()) {
            w->SetVisible(true);
            if (!w->IsInVR()) {
                w->BringWindowToFront();
            }
        }
    });
}

void ToggleWindow() {
    const uint64_t epoch = gShutdownEpoch;
    ImgWindow::DeferAction([epoch]() {
        if (epoch != gShutdownEpoch) return;
        if (gShowcaseWindow && gShowcaseWindow->GetVisible()) {
            gShowcaseWindow->SaveStateNow();
            gShowcaseWindow->SetVisible(false);
        } else if (auto* w = EnsureShowcaseWindowOnFlightLoop()) {
            w->SetVisible(true);
            if (!w->IsInVR()) {
                w->BringWindowToFront();
            }
        }
    });
}

void CloseWindow() {
    const uint64_t epoch = gShutdownEpoch;
    ImgWindow::DeferAction([epoch]() {
        if (epoch != gShutdownEpoch || !gShowcaseWindow) return;
        if (gShowcaseWindow->GetVisible()) {
            gShowcaseWindow->SaveStateNow();
            gShowcaseWindow->SetVisible(false);
        }
    });
}

bool IsVisible() {
    return gShowcaseWindow ? gShowcaseWindow->GetVisible() : false;
}

void OnFlightLoopTick() {
    if (gShowcaseWindow) {
        gShowcaseWindow->SyncVR();
    }
}

void Shutdown() {
    ++gShutdownEpoch;
    if (gShowcaseWindow) {
        gShowcaseWindow->SaveStateNow();
        ImGuiContext* prevCtx = ImGui::GetCurrentContext();
        gShowcaseWindow.reset();
        if (prevCtx != nullptr) {
            ImGui::SetCurrentContext(prevCtx);
        }
    }
}

} // namespace imgee_showcase
} // namespace flywithlua
