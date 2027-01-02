-- ============================================================================
-- FlyWithLua: LuiGee Modern UI & Flight-Deck UX Demo
-- ============================================================================
-- Demonstrates:
--   1. ImGui::Markdown:: (Rich text, headers, emphasis, pills, badges, links, GFM tables)
--   2. ImGui::TimedTooltip:: (Stationary, non-jittering, reading-adaptive tooltips)
--   3. Tactile Avionics Widgets (ToggleButton, Rotary Knobs, Sliders with Reset, Pulldowns)
--   4. Smart Typography (Inline sizing tags <tiny>, <small>, <regular>, <big>, <huge>)
--   5. Semantic C++ & Lua Helpers (SmallText, TinyText, TitleText, MonoText)
--   6. Dynamic Proportional Window Zoom & Aspect Ratio Scaling (50% to 200%)
--   7. Zero-Disk In-Memory GPU Texture Service (imgui.RegisterMemoryImage)
-- ============================================================================

if not SUPPORTS_FLOATING_WINDOWS or not create_luigee_window then
    logMsg("ImGui_LuiGee_Demo.lua requires FlyWithLua v2.8.25+ with create_luigee_window().")
    return
end

local baseline_w   = 876
local baseline_h   = 684
local min_header_w = 556
local min_header_h = 374

local luigee_demo_wnd = nil
local content_zoom    = 1.0

local ui_state = {
    show_about_popup = false,
    first_run_about  = true,
    -- v1.8.0 Showcase state
    infobox_md_open      = false,
    infobox_custom_open  = false,
    infobox_preset_idx   = 0, -- 0=Auto, 1=InfoNote, 2=IdeInspector, 3=StickyNote
    toast_clicks         = 0,
    toast_last_id        = 0,
    toast_preview_on     = false,
    confirm_last_result  = "(none yet)",
    confirm_dont_ask     = false,
    dirty_draft_val      = false,
    dirty_committed      = false,
    dirty_reopen_popover = false,
    dirty_popover_open   = false,
    dirty_status         = "Clean",
    show_clickable_bubble = false,
    bubble_clicks        = 0,
    search_query         = "",
    ticker_mode_idx      = 0, -- 0=ChipShift, 1=SmoothSweep, 2=CaptionRoll, 3=VerticalStack
    ticker_atc_idx       = 0,
    ticker_atis_idx      = 0,
    ticker_cats_init     = false,
    ticker_info_open     = false,
    search_info_open     = false,
    ticker_auto_on       = false,
    ticker_auto_next_t   = 0.0,
    ticker_auto_hold_end = 0.0,
    ticker_auto_hold_idx = 1,
    ticker_auto_step     = 0,
    radio_demo_idx       = 0,
    radio_scale_val      = 0.85,
}

-- Register Semantic Style Tags & Macro Aliases
if imgui.RegisterStyleTag then
    imgui.RegisterStyleTag("cam", "green bold mono")
    imgui.RegisterStyleTag("viewmode", "mono bg=#88888840")
    imgui.RegisterStyleTag("alert", "bg=#ff4444 fg=#ffffff bold")
    imgui.RegisterStyleTag("handle", "mono fg=red bg=#ffff80")
end

if imgui.RegisterTagAlias then
    imgui.RegisterTagAlias("tip", "<style yellow><b> Tip: </b></style> %s")
    imgui.RegisterTagAlias("axis", "**Axis: <style cyan bold>%s</style>**")
end

if imgui.RegisterTag then
    imgui.RegisterTag("metric", function(inner_text, param)
        if imgui.TextStyled then
            imgui.TextStyled("<pill #3498db>%s</pill> <small color=#aaaaaa>%s</small>", inner_text, (param and param ~= "") and param or "UNITS")
        else
            imgui.TextUnformatted(inner_text .. " " .. (param or ""))
        end
    end)
end

local imgee_ver     = (imgui and imgui.IMGEE_VERSION) or "1.6.0"
local imgwindow_ver = (imgui and imgui.IMGWINDOW_VERSION) or "2.6.0"

local about_luigee_markdown = "# About FlyWithLua LuiGee\n" ..
    "<pill color=#f39c12>v" .. imgee_ver .. "</pill> <badge green>Powered by ImGee</badge> <pill blue>ImgWindow v" .. imgwindow_ver .. "</pill>\n" .. [[

**LuiGee** -- *The Lua Companion to ImGee* -- is the turnkey Dear ImGui avionics & flight-deck UI toolkit bundled with **FlyWithLua**.

It brings physical avionics controls, hover-latching menu strips, intelligent stationary tooltips, CommonMark 4.1 Markdown, GFM callouts & floated figures, live Find-in-Doc manual viewers, two-layer zoomable viewports, sized typography, and zero-disk texture services directly to Lua script authors without low-level C++ boilerplate.

---

### Key Capabilities:
* **Tactile Avionics Widgets:** Animated toggle switches, rotary dials, mouse-wheel stepped sliders/drags/combos with 1-click Reset/Undo memory, upward-blossoming pulldown selectors, and zero-callback **Hover-Latching Menu Strips** (`imgui.BeginMenuStrip` / `BeginStripMenu`).
* **Smart Typography:** Inline sized text tags (`<tiny>`, `<small>`, `<regular>`, `<big>`, `<huge>`), direct semantic text helpers (`imgui.SmallText`, `imgui.TinyText`, `imgui.TitleText`, `imgui.MonoText`, `imgui.BoldItalicText`), and dynamic multi-size font scaling.
* **CommonMark 4.1, GFM Tables & Callout Cards:** Native blockquotes and all 5 GFM callout cards (`[!NOTE]`, `[!TIP]`, `[!IMPORTANT]`, `[!WARNING]`, `[!CAUTION]`), drag-resizable sortable data tables with per-table tooltip directives, text-wrapping floated images (`float=left|right`), captions, and in-context modal lightboxes.
* **In-Sim Manuals & Live Find-in-Doc:** `imgui.DocWindow.Create` and `imgui.DocumentViewer` include 1.0x fixed header toolbars, TOC section jumping, **Find in Doc** (magnifying glass search bar), 5 themes including **Paper Light**, and glass HUD opacity.
* **Two-Layer Zoomable Viewports:** `imgui.BeginZoomedViewport` + `imgui.ZoomViewportControls` keep header/footer chrome crisp at 1.0x while scaling scrollable inner document bodies from 50% to 250% via toolbar steppers and 1-click A/B toggle.
* **Stationary Adaptive Tooltips:** `imgui.TimedTooltip` provides jitter-free hover documentation with reading-delay adaptation, zero-arg `End()` scope pairing, and embedded Markdown.
* **Built-In ImGee Interactive Showcase:** Call `imgui.ShowImGeeDemoContent()` (inside any `float_wnd`) or `imgui.ShowImGeeDemoWindow()` to explore the upstream 8-tab C++ widget playground live in X-Plane.
* **In-Memory Image Service:** Render raw compressed image bytes (PNG/JPEG) directly into GPU VRAM with zero temporary files and zero disk I/O.
* **Proportional Canvas Zoom:** Seamlessly scale font sizes and window geometry from 50% to 200% with exact baseline preservation.

---

### Explore & Build Your Own UI!
Everything in this demo is pure Lua! Open and inspect the source code of:
`FlyWithLua/Scripts (disabled)/ImGui_LuiGee_Demo.lua`

For complete tutorials, API references, and architectural guides, see:
* **User Guide:** [FlyWithLua_LuiGee_UX_Guide.pdf](file://Resources/plugins/FlyWithLua/Documentation/Guides/FlyWithLua_LuiGee_UX_Guide.pdf)
* **ImGee Live Browser Playground (WASM):** [slgoldberg.github.io/ImGee/playground](https://slgoldberg.github.io/ImGee/playground/)
* **ImGee Visual Dashboard:** [slgoldberg.github.io/ImGee](https://slgoldberg.github.io/ImGee/)
* **ImGee C++ Architecture:** [slgoldberg/ImGee](https://github.com/slgoldberg/ImGee)

---
Created by **Steven L. Goldberg** (<handle>@slgoldberg</handle>) and the Rogers, with appreciation to **William R. Good** (<handle>@sparker256</handle>) for FlyWithLua and **Omar Cornut** (<handle>@ocornut</handle>) for Dear ImGui.
]]

local function ensure_luigee_demo_wnd()
    if not luigee_demo_wnd then
        luigee_demo_wnd = create_luigee_window({
            id               = "luigee_modern_ui_demo",
            title            = "LuiGee Modern UI Demo",
            chrome           = "panel",
            width            = baseline_w,
            height           = baseline_h,
            min_width        = min_header_w,
            min_height       = min_header_h,
            placement        = "center",
            resizable        = true,
            visible          = true,
            destroy_on_close = true,
            on_build         = luigee_demo_on_build,
            on_footer        = luigee_demo_on_footer,
            on_close         = function()
                luigee_demo_wnd = nil
            end,
        })
    end
    return luigee_demo_wnd
end

function show_luigee_demo()
    local w = ensure_luigee_demo_wnd()
    if w then
        w:show()
    end
end

function hide_luigee_demo()
    if luigee_demo_wnd then
        local w = luigee_demo_wnd
        luigee_demo_wnd = nil
        w:destroy()
    end
end

function toggle_luigee_demo()
    if not luigee_demo_wnd or not luigee_demo_wnd:is_visible() then
        show_luigee_demo()
    else
        hide_luigee_demo()
    end
end

-- Launchers for FlyWithLua's built-in native C++ ImGee Interactive Showcase & User Guide windows
function open_imgee_showcase_window()
    if imgui.OpenImGeeShowcase then
        imgui.OpenImGeeShowcase()
    else
        command_once("FlyWithLua/ImGee/toggle_demo")
    end
end

function open_luigee_user_guide()
    if imgui.OpenLuiGeeGuide then
        imgui.OpenLuiGeeGuide()
    elseif imgui.OpenDocument then
        imgui.OpenDocument("Resources/plugins/FlyWithLua/Documentation/Guides/FlyWithLua_LuiGee_UX_Guide.pdf")
    end
end

-- State variables for interactive widgets
local avionics_master_state = true
local deice_mode            = 1  -- 0 = OFF, 1 = AUTO, 2 = MAX
local throttle_trim         = 0.15
local flaps_pct             = 0.40
local hud_brightness        = 0.75
local com1_freq             = 121.50
local altimeter_setting     = 29.92
local camera_view_idx       = 1
local camera_views          = { "Cockpit 3D", "Chase Plane", "Tower View", "Fly-By Camera", "Free Cam" }
local md_button_clicks      = 0
local demo_spinner_speed    = 1.0
local demo_timer_val        = 0.65
local demo_countdown_cur    = 42.0
local demo_countdown_max    = 60.0
local baro_preset_idx       = 0  -- 0-based for ComboWithReset / MouseWheelCombo
local baro_presets          = { "STD (29.92 inHg)", "QNH 1013 hPa", "Local (30.04 inHg)", "Low (29.58 inHg)" }
local baro_tooltips         = {
    "Standard pressure datum above transition altitude (**29.92 inHg**)",
    "ICAO standard hectopascal datum (**1013.25 hPa**)",
    "Reported local station altimeter setting",
    "Low-pressure frontal trough reference"
}
local autopilot_alt_ft      = 12000
local fd_coupled            = true
local seatbelt_sign         = true

-- Avionics Rotary Knobs & Compact Sound Mixer state
local instrument_dimmer     = 0.85
local radio_volume          = 0.70
local mixer_com1            = 0.85
local mixer_nav1            = 0.60
local mixer_engines         = 0.75
local mixer_cabin           = 0.50

-- Phase 3 state variables
local nav_source_idx        = 0  -- 0-based for SelectPulldown
local nav_sources           = { "GPS 1 (Primary / WAAS)", "VOR 1 (114.70 OAK)", "LOC / ILS (Rwy 28R)", "FMS 1 (Internal RNAV)", "TACAN (Ch 47X)" }
local nav_tooltips          = { "Garmin GPS 1 with SBAS/WAAS precision guidance", "Oakland VOR/DME 114.70 MHz", "Instrument Landing System Localizer", "Flight Management System lateral route", "Tactical Air Navigation tactical channel" }
local selected_view_action  = "Cockpit 3D"
local doc_vp_zoom           = { zoom = 1.0, min_zoom = 0.5, max_zoom = 2.5, border = true }
local embedded_doc_state    = { zoom = 1.0, transparent_hud = false, theme_index = 0 }

function luigee_demo_on_footer(wnd)
    local about_clicked = false
    if imgui.SmallButtonLink then
        about_clicked = imgui.SmallButtonLink("About LuiGee...##btn_about")
    elseif imgui.SmallButton then
        about_clicked = imgui.SmallButton("About LuiGee...##btn_about")
    else
        about_clicked = imgui.Button("About LuiGee...##btn_about")
    end
    if about_clicked then
        ui_state.show_about_popup = true
    end
    if imgui.TimedTooltip and imgui.TimedTooltip.TextMD then
        imgui.TimedTooltip.TextMD("**About LuiGee**\n\nView toolkit capabilities, version info, and architecture credits.")
    end

    if imgui.DocWindow and imgui.DocWindow.Create then
        imgui.SameLine(0, 6)
        local guide_clicked = false
        if imgui.SmallButtonLink then
            guide_clicked = imgui.SmallButtonLink("User Guide##btn_live_guide")
        elseif imgui.SmallButton then
            guide_clicked = imgui.SmallButton("User Guide##btn_live_guide")
        else
            guide_clicked = imgui.Button("User Guide##btn_live_guide")
        end
        if guide_clicked then
            open_luigee_user_guide()
        end
        if imgui.TimedTooltip and imgui.TimedTooltip.TextMD then
            imgui.TimedTooltip.TextMD("**Open Live In-Sim User Guide (`ImgDocWindow`)**\n\nOpens `FlyWithLua_LuiGee_UX_Guide.md` directly inside X-Plane.")
        end
    end

    if imgui.ShowImGeeDemoContent then
        imgui.SameLine(0, 6)
        local sc_clicked = false
        if imgui.SmallButtonLink then
            sc_clicked = imgui.SmallButtonLink("8-Tab Showcase##btn_footer_showcase")
        elseif imgui.SmallButton then
            sc_clicked = imgui.SmallButton("8-Tab Showcase##btn_footer_showcase")
        else
            sc_clicked = imgui.Button("8-Tab Showcase##btn_footer_showcase")
        end
        if sc_clicked then
            open_imgee_showcase_window()
        end
        if imgui.TimedTooltip and imgui.TimedTooltip.TextMD then
            imgui.TimedTooltip.TextMD("**ImGee 8-Tab C++ Showcase**\n\nOpens the full upstream interactive ImGee showcase window.")
        end
    end

    imgui.SameLine(0, 12)
    imgui.TextDisabled("ImGee v" .. imgee_ver .. "  |  ImgWindow v" .. imgwindow_ver)

    -- Right-aligned "Made with ImGee" pill in the bottom-right footer gutter (visible across all 8 tabs)
    if imgui.ImGeeBadge then
        imgui.SameLine(0, 10)
        local badge_w = ui_state.footer_badge_w
        if not badge_w then
            local tw = (imgui.CalcTextSize and imgui.CalcTextSize("Made with ImGee")) or 96
            badge_w = (type(tw) == "number" and tw > 0 and (tw + 32)) or 128
        end
        if imgui.GetContentRegionAvail and imgui.GetCursorPosX and imgui.SetCursorPosX then
            local avail_x = imgui.GetContentRegionAvail()
            if type(avail_x) == "number" and avail_x > badge_w then
                imgui.SetCursorPosX(imgui.GetCursorPosX() + (avail_x - badge_w))
            end
        elseif imgui.GetWindowWidth and imgui.GetCursorPosX and imgui.SetCursorPosX then
            local target_x = imgui.GetWindowWidth() - badge_w - 17
            if target_x > imgui.GetCursorPosX() then
                imgui.SetCursorPosX(target_x)
            end
        end
        imgui.ImGeeBadge("##demo_footer_imgee_badge")
        if imgui.GetItemRectSize then
            local rw = imgui.GetItemRectSize()
            if type(rw) == "number" and rw > 40 and rw < 300 then
                ui_state.footer_badge_w = rw
            end
        end
    end
end

function luigee_demo_on_build(wnd, x, y)
    -- Chrome, Theme, Glass/Opacity, Zoom & Proportional Window Scaling are handled automatically
    -- by create_luigee_window({ chrome = "panel", ... })!
    content_zoom = (wnd and wnd.get_zoom and wnd:get_zoom()) or 1.0

    -- First-run: auto-display the About modal popup
    if ui_state.first_run_about then
        ui_state.show_about_popup = true
        ui_state.first_run_about = false
    end

    -- Content Tabs (body is already zoomed by create_luigee_window)
    local function begin_tab_gutter()
        if imgui.Dummy then
            imgui.Dummy(0, 6)
        else
            imgui.Spacing()
        end
        if imgui.Indent then imgui.Indent(6) end
    end
    local function end_tab_gutter()
        if imgui.Unindent then imgui.Unindent(6) end
    end

    if imgui.BeginTabBar("LuiGeeDemoTabs") then

        -- ====================================================================
        -- TAB 1: Markdown Extension (Pinned TabBar with Scrolling Child Region)
        -- ====================================================================
        if (imgui.BeginTabItemLink or imgui.BeginTabItem)("Rich Markdown") then
            if imgui.BeginChild and imgui.BeginChild("##tab1_content_scroll", 0, 0, false) then
                if imgui.SetWindowFontScale then
                    imgui.SetWindowFontScale(content_zoom)
                end
                begin_tab_gutter()
            imgui.MD.TextWrapped("The Markdown extension transforms standard Markdown text into styled Dear ImGui elements:")

            if imgui.CollapsingHeader("Headings & Typography", 32) then -- 32 = ImGuiTreeNodeFlags_DefaultOpen
                imgui.MD.Text("<code dark># Heading 1 (20px Roboto-Medium with full line beneath)</code>")
                imgui.Indent(40)
                imgui.MD.Text("# Heading 1 (20px Roboto-Medium with full line beneath)")
                imgui.Unindent(40)
                imgui.Spacing()

                imgui.MD.Text("<code dark>## Heading 2 (18px Roboto-Medium with full line beneath)</code>")
                imgui.Indent(40)
                imgui.MD.Text("## Heading 2 (18px Roboto-Medium with full line beneath)")
                imgui.Unindent(40)
                imgui.Spacing()

                imgui.MD.Text("<code dark>### Heading 3 (16px Roboto-Medium)</code>")
                imgui.Indent(40)
                imgui.MD.Text("### Heading 3 (16px Roboto-Medium)")
                imgui.Unindent(40)
                imgui.Spacing()

                imgui.MD.Text("<code dark>*italic*, _italic_, **bold**, __bold__, ***bold and italic***</code>")
                imgui.Indent(40)
                imgui.MD.TextWrapped("Body paragraph with *italic text* (using single `_` or `*`), **bold text** (using double), and ***bold and italic*** (using triple).")
                imgui.Unindent(40)
                imgui.Spacing()

                imgui.MD.Text("<code dark>`sim/cockpit2/engine/indicators/engine_speed_rpm`</code>")
                imgui.Indent(40)
                imgui.MD.TextWrapped("Monospace inline code: `sim/cockpit2/engine/indicators/engine_speed_rpm`")
                imgui.Unindent(40)
            end

            imgui.Spacing()
            if imgui.CollapsingHeader("Pills, Badges & Custom Colors", 32) then
                local tag_col2_x = math.floor(475 * content_zoom)
                imgui.MD.TextWrapped("Enhance telemetry and cockpit status displays using inline XML-style tags:")
                imgui.Spacing()
                imgui.MD.Text("Status Pills:")
                imgui.MD.Text("  `<pill green>SYSTEMS NORMAL</pill>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<pill green>SYSTEMS NORMAL</pill>")

                imgui.MD.Text("  `<pill warning>LOW FUEL</pill>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<pill warning>LOW FUEL</pill>")

                imgui.MD.Text("  `<pill error>ENGINE 2 FIRE</pill>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<pill error>ENGINE 2 FIRE</pill>")

                imgui.MD.Text("  `<pill gray>OFFLINE</pill>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<pill gray>OFFLINE</pill>")

                imgui.Spacing()
                imgui.MD.Text("Badges:")
                imgui.MD.Text("  `<badge blue>V2.2.1</badge>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<badge blue>V2.2.1</badge>")

                imgui.MD.Text("  `<badge purple>PRO</badge>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<badge purple>PRO</badge>")

                imgui.MD.Text("  `<badge green>XP12.4.4+</badge>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<badge green>XP12.4.4+</badge>")

                imgui.Spacing()
                imgui.MD.Text("Keyboard shortcuts:")
                imgui.MD.Text("  `<kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>R</kbd>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>R</kbd>")

                imgui.Spacing()
                imgui.MD.Text("Custom Hex Colors:")
                imgui.MD.Text("  `<color #00bc8c>Emerald</color>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<color #00bc8c>Emerald</color>")

                imgui.MD.Text("  `<color #3498db>Aviation Sky</color>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<color #3498db>Aviation Sky</color>")

                imgui.MD.Text("  `<color #e74c3c>Crimson Warning</color>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<color #e74c3c>Crimson Warning</color>")

                imgui.Spacing()
                imgui.MD.Text("Embedded Icons & Unary Annunciators:")
                imgui.MD.Text("  `<pill icon=avionics_beacon color=#3498db>NAV / ALT</pill>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<pill icon=avionics_beacon color=#3498db>NAV / ALT</pill>")

                imgui.MD.Text("  `<badge icon=avionics_beacon>v2.3.0</badge>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<badge icon=avionics_beacon>v2.3.0</badge>")

                imgui.MD.Text("  `<pill icon=avionics_beacon orange>ON</pill>`")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<pill icon=avionics_beacon orange>ON</pill>")

                imgui.MD.Text("  `<pill icon=avionics_beacon color=#e74c3c />` (Unary Capsule)")
                imgui.SameLine(tag_col2_x)
                imgui.MD.Text("<pill icon=avionics_beacon color=#e74c3c />")
            end

            imgui.Spacing()
            if imgui.CollapsingHeader("Strikethrough, Underline & Escaping", 32) then
                local fmt_col2_x = math.floor(475 * content_zoom)
                imgui.MD.Text("Strikethrough & Deletion Syntax:")
                imgui.MD.Text("  `~~GFM strikethrough~~`")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("~~GFM strikethrough~~")

                imgui.MD.Text("  `$$ABC legacy strike$$`")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("$$ABC legacy strike$$")

                imgui.MD.Text("  `<s>HTML strike</s>` / `<del>deletion</del>`")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("<s>HTML strike</s> / <del>deletion</del>")

                imgui.MD.Text("  `<s red>Colored strikethrough</s>`")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("<s red>Colored strikethrough</s>")

                imgui.Spacing()
                imgui.MD.Text("Underline & Insertion Syntax:")
                imgui.MD.Text("  `++CriticMarkup underline++`")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("++CriticMarkup underline++")

                imgui.MD.Text("  `<u>HTML underline</u>` / `<ins>insertion</ins>`")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("<u>HTML underline</u> / <ins>insertion</ins>")

                imgui.MD.Text("  `<u #f39c12>Warning yellow underline</u>`")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("<u #f39c12>Warning yellow underline</u>")

                imgui.Spacing()
                imgui.MD.Text("Punctuation Escaping (render formatting tokens literally):")
                imgui.TextUnformatted("  \\*not italic\\*")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("\\*not italic\\*")

                imgui.TextUnformatted("  \\[brackets\\]")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("\\[brackets\\]")

                imgui.TextUnformatted("  \\$100")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("\\$100")

                imgui.TextUnformatted("  \\# not heading")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("\\# not heading")

                imgui.Spacing()
                imgui.MD.Text("Code Spans & Backdropped Code Badges:")
                imgui.TextUnformatted("  `inline monospace`")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("`inline monospace`")

                imgui.TextUnformatted("  <code>code badge</code>")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("<code>code badge</code>")

                imgui.TextUnformatted("  <mono>mono badge</mono>")
                imgui.SameLine(fmt_col2_x)
                imgui.MD.Text("<mono>mono badge</mono>")
            end

            imgui.Spacing()
            if imgui.CollapsingHeader("Semantic Style Tags & Macro Aliases", 32) then
                imgui.MD.TextWrapped("Define declarative semantic typography tags, macro template aliases, and interactive Lua callbacks:")
                imgui.Spacing()

                local sem_col2_x = math.floor(470 * content_zoom)

                imgui.MD.Text("Semantic Style Tags (`imgui.RegisterStyleTag`):")
                imgui.MD.Text("  `<cam>roll</cam>` & `<cam>pitch</cam>` (green bold mono)")
                imgui.SameLine(sem_col2_x)
                imgui.MD.Text("<cam>roll</cam> / <cam>pitch</cam>")

                imgui.MD.Text("  `<viewmode>CHASE_CAM</viewmode>` (mono with tinted backdrop)")
                imgui.SameLine(sem_col2_x)
                imgui.MD.Text("<viewmode>CHASE_CAM</viewmode>")

                imgui.MD.Text("  `<alert>PULL UP</alert>` (red backdrop white bold)")
                imgui.SameLine(sem_col2_x)
                imgui.MD.Text("<alert>PULL UP</alert>")

                imgui.Spacing()
                imgui.MD.Text("Macro Template Aliases (`imgui.RegisterTagAlias`):")
                imgui.MD.Text("  `<tip>Check altimeter setting.</tip>`")
                imgui.SameLine(sem_col2_x)
                imgui.MD.Text("<tip>Check altimeter setting.</tip>")

                imgui.MD.Text("  `<axis>RUDDER</axis>`")
                imgui.SameLine(sem_col2_x)
                imgui.MD.Text("<axis>RUDDER</axis>")

                imgui.Spacing()
                imgui.MD.Text("Dynamic Lua Callback Tag (`imgui.RegisterTag`):")
                imgui.MD.Text("  `<metric ft>10,500</metric>`")
                imgui.SameLine(sem_col2_x)
                imgui.MD.Text("<metric ft>10,500</metric>")

                imgui.Spacing()
                imgui.MD.Text("Alpha Hex Transparency & Smart Auto-Contrast:")
                imgui.MD.Text("  `<pill #3498db88>TRANSLUCENT PILL</pill>` (Hex alpha #rrggbbaa)")
                imgui.SameLine(sem_col2_x)
                imgui.MD.Text("<pill #3498db88>TRANSLUCENT PILL</pill>")

                imgui.MD.Text("  `<pill #f1c40f>DARK CONTRAST</pill>` (Auto-contrast dark text)")
                imgui.SameLine(sem_col2_x)
                imgui.MD.Text("<pill #f1c40f>DARK CONTRAST</pill>")

                imgui.MD.Text("  `<pill #2c3e50>LIGHT CONTRAST</pill>` (Auto-contrast light text)")
                imgui.SameLine(sem_col2_x)
                imgui.MD.Text("<pill #2c3e50>LIGHT CONTRAST</pill>")

                imgui.Spacing()
                imgui.MD.Text([[
```lua
imgui.RegisterStyleTag("cam", "green bold mono")
imgui.RegisterStyleTag("viewmode", "mono bg=#88888840")
imgui.RegisterStyleTag("alert", "bg=#ff4444 fg=#ffffff bold")
imgui.RegisterTagAlias("tip", "<style yellow><b> Tip: </b></style> %s")
imgui.RegisterTagAlias("axis", "**Axis: <style cyan bold>%s</style>**")
imgui.MD.Text("<cam>roll</cam> / <cam>pitch</cam> | <viewmode>CHASE_CAM</viewmode>")
```
]])
            end

            imgui.Spacing()
            if imgui.CollapsingHeader("Lists, Tables & Variadic Formatting", 32) then
                imgui.MD.TextWrapped("Pre-flight Checklist (Unordered):")
                imgui.MD.TextWrapped("* Pitot tube covers removed\n* Flight control surfaces free and clear\n* Fuel quantity verified\n* Transponder set to <pill blue>1200 / VFR</pill>")

                imgui.Spacing()
                imgui.MD.TextWrapped("Engine Start Procedure (Ordered with Hanging Indents):")
                imgui.MD.TextWrapped("1. Parking brake: SET\n2. Beacon light: ON\n3. Starter switch: ENGAGE\n4. Engine ITT & oil pressure: MONITOR")

                imgui.Spacing()
                imgui.MD.TextWrapped("GFM Drag-Resizable Data Table with Alignment & Status Badges:")
                imgui.MD.Text([[
| Flight Parameter | Current Value | Target / Limit | Status |
| :--- | :--- | :--- | :---: |
| **Pressure Altitude** | 18,500 ft | FL240 | <pill green>CLIMB</pill> |
| **Indicated Airspeed** | 264.8 kts | 280 kts Max | <pill green>NORMAL</pill> |
| **Baro Setting (QNH)** | 29.92 inHg | Standard (29.92) | <badge blue>STD</badge> |
| **Engine 1 N1** | 92.4% | 95.0% Max | <pill green>NOMINAL</pill> |
| **Fuel Remaining** | 1,420 lbs | 500 lbs Reserve | <pill warning>BALANCED</pill> |
]])

                imgui.Spacing()
                imgui.MD.TextWrapped("Variadic string formatting (pass %s, %d, %f like string.format):")
                imgui.MD.Text("<code dark>imgui.MD.Text(\"**Alt**: %d ft | **IAS**: %.1f kts\", 18500, 264.8)</code>")
                imgui.Indent(40)
                imgui.MD.TextWrapped("Telemetry readout: **Alt**: %d ft | **IAS**: %.1f kts | **QNH**: %.2f inHg", 18500, 264.8, altimeter_setting)
                imgui.Unindent(40)
            end

            imgui.Spacing()
            if imgui.CollapsingHeader("Multi-Line Fenced Code Blocks (CommonMark)", 32) then
                imgui.MD.TextWrapped("Multi-line code snippets render in shaded charcoal containers with automatic language chips:")
                imgui.Spacing()
                imgui.MD.Text([[
```lua
-- Autopilot vertical speed calculation
if is_autopilot_engaged then
    local delta_alt = target_alt - current_alt
    local target_vvi = math.min(2000, delta_alt * 0.1)
    set("sim/cockpit2/autopilot/vvi_dial_fpm", target_vvi)
end
```
]])
                imgui.Spacing()
                imgui.MD.Text([[
```cpp
    // 1. Procedural Activity Spinner
    if (is_fms_computing) {
        ImGui::Spinner("FMS Processing", 14.0f, 3.0f, ImColor(30, 144, 255));
        ImGui::SameLine();
        ImGui::TextDisabled("Calculating RNAV approach path...");
    }

    // 2. Continuous Radial Fuel Sweep
    for (int tank = 0; tank < num_tanks; ++tank) {
        float fuel_frac = fuel_remaining[tank] / tank_capacity[tank];
        ImGui::RadialTimer("Fuel Level", fuel_frac, 16.0f, 3.5f, ImColor(50, 205, 50));
    }
```
]])
                imgui.Spacing()
                imgui.MD.Text([[
````markdown
### Embedded Checklist & Flight Telemetry
* System Status: <pill green>SYSTEMS READY</pill>
* Baro Altimeter: **29.92 inHg** | Transition: <color #f39c12>18,000 ft</color>

```lua
-- Inner nested Lua snippet inside Markdown container
local qnh = get("sim/cockpit2/gauges/actuators/barometer_setting_in_hg")
if qnh < 29.92 then set_altimeter_std() end
```
````
]])
                -- Optional untyped / unsupported code blocks (commented out per user request):
                -- imgui.Spacing()
                -- imgui.MD.Text([=[
                -- ```
                -- -- Untyped code block (no language tag after backticks)
                -- raw_telemetry_packet = {
                --     latitude = 37.6188,
                --     longitude = -122.3750,
                --     heading_deg = 280.5
                -- }
                -- ```
                -- ]=])
                -- imgui.Spacing()
                -- imgui.MD.Text([=[
                -- ```javascript
                -- // Unsupported language tag ("javascript")
                -- function calculateApproachDescent(distanceNm, currentAltitudeFt, targetAltitudeFt) {
                --     const altitudeLoss = currentAltitudeFt - targetAltitudeFt;
                --     const descentRateFpm = (altitudeLoss / distanceNm) * 3.5;
                --     return Math.min(2500, Math.round(descentRateFpm));
                -- }
                -- ```
                -- ]=])
            end

            imgui.Spacing()
            if imgui.CollapsingHeader("Clickable Links & Markdown Buttons", 32) then
                imgui.MD.Text("<code dark>[FlyWithLua GitHub Project](https://github.com/sparker256/FlyWithLua)</code>")
                imgui.Indent(40)
                imgui.MD.TextWrapped("Clickable URL Link: [FlyWithLua GitHub Project](https://github.com/sparker256/FlyWithLua)")
                imgui.MD.TextWrapped("*(Clicking the link above automatically opens your system default web browser!)*")
                imgui.Unindent(40)

                imgui.Spacing()
                imgui.MD.Text("<code dark>imgui.Markdown.ButtonMD(\"Execute Diagnostic Check##mddemo\", rich_tooltip_markdown)</code>")
                imgui.Indent(40)
                local btn_tip = string.format("### Diagnostic Check\nTotal clicks registered: **%d**\nStatus: <pill green>READY</pill>", md_button_clicks)
                if imgui.Markdown.ButtonMD(string.format("Execute Check (Clicks: %d)###mddemo", md_button_clicks), btn_tip) then
                    md_button_clicks = md_button_clicks + 1
                end
                imgui.TimedTooltip.Text("Click to advance diagnostic execution cycle.")
                imgui.MD.TextWrapped("*(Hover over the button above to view its rich Markdown tooltip!)*")
                imgui.Unindent(40)
            end

            imgui.Spacing()
            if imgui.CollapsingHeader("Blockquotes, GFM Callout Cards & Floated Figures (v1.1)", 32) then
                imgui.MD.TextWrapped([=[
> **Standard Blockquote:** Clearance delivery on `121.75 MHz` -- advise receipt of Information **BRAVO** on initial contact.
> > **Nested Quote:** Read back runway assignment and initial altitude verbatim.

> [!NOTE]
> Relative Markdown image paths automatically resolve against the owning script's subfolder (`GetWindowBaseDir`) with zero configuration.

> [!TIP]
> Use the `[-]` / `[+]` toolbar steppers, click `[100%]`, or hold <kbd>Ctrl</kbd>/<kbd>Cmd</kbd> + Mouse Wheel inside a `ZoomableViewport` to scale briefing documents smoothly.

> [!IMPORTANT]
> Cross-check barometric altimeters (`29.92 inHg` / `1013 hPa`) passing transition altitude.

> [!WARNING]
> Pitot heat must be **ON** prior to entering visible moisture below `+10 C` RAT.

> [!CAUTION]
> Terrain closure alert -- verify minimum safe altitude before descending below `4,000 ft MSL`.

<img src="avionics_beacon" width="32" height="32" float="left" lightbox /> **Text-Wrapping Floated Figure (`float="left" lightbox`):** Paragraph lines wrap cleanly beside the floated beacon texture and reclaim full column width beneath it. Click the icon to open its high-contrast in-context lightbox!
]=])
            end

            end_tab_gutter()
            if imgui.EndChild then imgui.EndChild() end
            end
            imgui.EndTabItem()
        end

        -- ====================================================================
        -- TAB 2: TimedTooltips
        -- ====================================================================
        if (imgui.BeginTabItemLink or imgui.BeginTabItem)("Timed Tooltips") then
            begin_tab_gutter()
            imgui.MD.TextWrapped("### Why TimedTooltip is Superior to Basic ImGui Tooltips:")
            imgui.MD.TextWrapped("1. **Stationary Anchor:** Does not jitter, jump, or bounce as the mouse moves over the widget.\n" ..
                                 "2. **Reading-Adaptive Timeout:** Dwell duration scales automatically with content word count.\n" ..
                                 "3. **Style Isolation:** Immune to ambient layout padding, spacing, or color push pollution.\n" ..
                                 "4. **Full Markdown Support:** Use headings, pills, badges, and colors inside tooltips!")

            imgui.Separator()
            imgui.Spacing()

            -- Demo 1: Plain stationary tooltip
            imgui.Button("Hover over me (Plain TimedTooltip)##btn1", 320, 36)
            imgui.TimedTooltip.Text("This tooltip is locked in place and will not follow the cursor around!")
            imgui.SameLine()
            imgui.MD.Text("<code dark>imgui.TimedTooltip.Text(\"...\")</code>")

            imgui.Spacing()

            -- Demo 2: Rich Markdown tooltip (Moved 2nd per feedback: "Oh my god! It's colored text!")
            imgui.Button("Hover over me (Rich Markdown Tooltip)##btn2", 320, 42)
            imgui.TimedTooltip.MD.Text("## Autopilot Flight Director\n" ..
                                       "Current status: <pill green>ARMED</pill>\n" ..
                                       "* Lateral Mode: **LNAV (GPS)**\n" ..
                                       "* Vertical Mode: **VNAV PATH**\n\n" ..
                                       "<color #b71c1c>**CAUTION: Barometric transition at 18,000 ft.**</color>")
            imgui.SameLine()
            imgui.BeginGroup()
            imgui.MD.Text("<code dark>imgui.TimedTooltip.MD.Text(\"## Autopilot Flight Director\\n\" ..</code>")
            imgui.MD.Text("<code dark>  \"Current status: <pill green>ARMED</pill>\\n* Lateral: **LNAV**...\")</code>")
            imgui.EndGroup()

            imgui.Spacing()

            -- Demo 3: Formatted stationary tooltip (Moved 3rd)
            imgui.Button("Hover over me (Variadic Formatted)##btn3", 320, 36)
            imgui.TimedTooltip.Text("Active Transponder: %04d | Mode: %s | Reply: %s", 7700, "ALT", "ENGAGED")
            imgui.SameLine()
            imgui.MD.Text("<code dark>imgui.TimedTooltip.Text(\"Active Transponder...\", 7700, ...)</code>")

            imgui.Spacing()
            imgui.Separator()
            imgui.MD.TextWrapped("Dwell timing configuration methods *(scoped per-script -- never affects other scripts or FlyWithLua windows)*:\n" ..
                          "* `imgui.TimedTooltip.SetHoverDelay(cycles)` -- Delay before appearing (default `34` = `~0.57s`)\n" ..
                          "* `imgui.TimedTooltip.SetMaxDisplay(cycles)` -- Maximum display timeout\n" ..
                          "* `imgui.TimedTooltip.SetMaxWidth(pixels)`   -- Maximum text wrap width")

            end_tab_gutter()
            imgui.EndTabItem()
        end

        -- ====================================================================
        -- TAB 3: Tactile Controls (Toggles, Resettable Sliders/Combos & Chasers)
        -- Sized to fit comfortably at default 860x620 with NO scrollbar so all
        -- mouse-wheel controls work immediately without triggering scroll-defeat.
        -- ====================================================================
        if (imgui.BeginTabItemLink or imgui.BeginTabItem)("Tactile Controls") then
            local tab3_vis = true
            if imgui.BeginChild then
                tab3_vis = imgui.BeginChild("##tab3_content_scroll", 0, 0, false)
            end
            if tab3_vis then
                if imgui.SetWindowFontScale then
                    imgui.SetWindowFontScale(content_zoom)
                end
                begin_tab_gutter()
                imgui.MD.TextWrapped("### Smooth Animated & Mouse-Wheel Controls")
                imgui.MD.TextWrapped("*(Roll wheel/thumbstick over controls; Shift = 0.25x fine, Ctrl/Cmd = 4x coarse; Ctrl/Cmd+Click slider to type)*")

                -- Row 1: Avionics Master & De-Ice System (Side-by-side)
                local toggle_changed, new_toggle = imgui.ToggleButton("Avionics Master Switch", avionics_master_state)
                if toggle_changed then
                    avionics_master_state = new_toggle
                end
                imgui.TimedTooltip.Text("Smooth animated slide toggle switch with tactile color transition.")

                imgui.SameLine()
                if avionics_master_state then
                    imgui.MD.Text("<pill green>ONLINE</pill>")
                else
                    imgui.MD.Text("<pill gray>OFFLINE</pill>")
                end

                imgui.SameLine(math.floor(420 * content_zoom))
                imgui.TextUnformatted("De-Ice System:")
                imgui.SameLine()
                local seg_changed, new_seg = imgui.ToggleButtons("##DeIceSeg", deice_mode, "OFF", "AUTO")
                if seg_changed then
                    deice_mode = new_seg
                end
                imgui.TimedTooltip.Text("Segmented multi-state toggle selector.")

                imgui.Separator()

                -- Row 2: Sliders, Drags & Combos with 1-Click Reset / Undo
                local trim_changed, new_trim = imgui.SliderWithReset("Elevator Trim", throttle_trim, -1.0, 1.0, 0.0)
                if trim_changed then
                    throttle_trim = new_trim
                end
                imgui.TimedTooltip.TextMD("Click the reset button (<icon undo />) to snap trim back to neutral (0.00).")

                local flaps_changed, new_flaps = imgui.PercentSlider("Flaps Position", flaps_pct)
                if flaps_changed then
                    flaps_pct = new_flaps
                end
                imgui.TimedTooltip.Text("Renders values normalized between 0.0 and 1.0 formatted as a clean percentage (0%..100%).")

                local hud_changed, new_hud = imgui.PercentSliderWithReset("HUD Brightness", hud_brightness, 0.50)
                if hud_changed then
                    hud_brightness = new_hud
                end
                imgui.TimedTooltip.Text("Percent slider with built-in reset button defaulting to 50%.")

                if imgui.DragIntWithReset and imgui.ComboWithReset and imgui.MouseWheelCheckbox then
                    local alt_chg, new_alt = imgui.DragIntWithReset("MCP Target Altitude", autopilot_alt_ft, 100.0, 1000, 45000, 10000, "%d ft", 0, 500, "Reset target altitude to 10,000 ft")
                    if alt_chg then
                        autopilot_alt_ft = new_alt
                    end
                    imgui.TimedTooltip.TextMD("Mouse-wheel & drag integer selector (`DragIntWithReset`) -- roll wheel to step by **500 ft**, or click <icon undo /> to reset/undo.")

                    local baro_chg, new_baro = imgui.ComboWithReset("Baro Reference", baro_preset_idx, 0, baro_presets, false, "Reset baro reference to STD (29.92)", baro_tooltips)
                    if baro_chg then
                        baro_preset_idx = new_baro
                    end
                    imgui.TimedTooltip.TextMD("Dropdown combo with 1-click Reset/Undo (`ComboWithReset`) and per-option Lens UI tooltips when scrolling open.")

                    local fd_chg, new_fd = imgui.MouseWheelCheckbox("Flight Director Coupled (Scroll or Click)", fd_coupled)
                    if fd_chg then
                        fd_coupled = new_fd
                    end
                    imgui.TimedTooltip.Text("Checkbox with Hand/ResizeNS hover affordance and mouse-wheel up/down state stepping.")
                end

                imgui.Separator()

                -- Row 3: Mouse Wheel Chasers (Side-by-side)
                imgui.MD.TextWrapped("**Mouse Wheel Chasers** *(point and roll wheel/thumbstick over either button)*:")

                local com_btn_fn = imgui.ButtonLink or imgui.Button
                com_btn_fn(string.format("COM1 Active: %.3f MHz (Scroll Wheel)###combtn", com1_freq), math.floor(360 * content_zoom), math.floor(30 * content_zoom))
                local freq_changed, new_freq = imgui.AdjustItemOnMouseWheel(com1_freq, 118.00, 136.975, 0.025)
                if freq_changed then
                    com1_freq = new_freq
                end
                imgui.TimedTooltip.Text("Scroll up/down with mouse wheel over this button to tune COM1 by 25 kHz!")

                imgui.SameLine(math.floor(400 * content_zoom))
                local cur_view_name = camera_views[camera_view_idx] or "Unknown"
                imgui.Button(string.format("Camera: [%s] (Scroll to Cycle)###cambtn", cur_view_name), math.floor(360 * content_zoom), math.floor(30 * content_zoom))
                local cam_changed, new_cam = imgui.CycleItemOnMouseWheel(camera_view_idx, #camera_views, true)
                if cam_changed then
                    camera_view_idx = new_cam
                end
                imgui.TimedTooltip.Text("Scroll mouse wheel over this button to cycle through camera views!")
                end_tab_gutter()
            end
            if imgui.BeginChild and imgui.EndChild then
                imgui.EndChild()
            end

            imgui.EndTabItem()
        end

        -- ====================================================================
        -- TAB 4: Knobs & Dials (Rotary Potentiometers, Audio Mixer & Sweep Dials)
        -- Dedicated non-scrolling tab at default 860x620 so mouse-wheel rotary
        -- tuning works immediately without parent scrollbar auto-defeat.
        -- ====================================================================
        if (imgui.BeginTabItemLink or imgui.BeginTabItem)("Knobs & Dials") then
            local tab_knobs_vis = true
            if imgui.BeginChild then
                tab_knobs_vis = imgui.BeginChild("##tab_knobs_content_scroll", 0, 0, false)
            end
            if tab_knobs_vis then
                if imgui.SetWindowFontScale then
                    imgui.SetWindowFontScale(content_zoom)
                end
                begin_tab_gutter()

                if imgui.Knob and imgui.DimmerKnob and imgui.KnobWithReset then
                    imgui.MD.TextWrapped("### Avionics Rotary Knobs & Compact Sound Mixer")
                    imgui.MD.TextWrapped("*(Roll mouse wheel or drag to adjust; Shift for fine, Ctrl/Cmd for coarse; double-click to reset or toggle OFF detent)*")
                    imgui.Spacing()

                    -- Left column: Inline Cockpit Dimmer (with 2-step OFF detente) + KnobWithReset
                    imgui.BeginGroup()
                    local dim_changed, new_dim = imgui.DimmerKnob("Instrument Backlight", instrument_dimmer, 0.05, 1.0, 1.0, "%.0f%%")
                    if dim_changed then
                        instrument_dimmer = new_dim
                    end
                    imgui.TimedTooltip.TextMD("Potentiometer dimmer with **2-step OFF detente**.\nRoll mouse wheel or drag; step past 5% to click into **OFF** (double-click toggles OFF / 100%).")

                    imgui.Spacing()
                    local rvol_changed, new_rvol = imgui.KnobWithReset("Radio Volume", radio_volume, 0.0, 1.0, 0.70, "%.0f%%", 0, 0.02, "Reset radio volume to 70%")
                    if rvol_changed then
                        radio_volume = new_rvol
                    end
                    imgui.TimedTooltip.TextMD("Compact 270-degree avionics rotary knob with 1-click vector reset (<icon undo />).")
                    imgui.EndGroup()

                    -- Right column: Compact 4-Channel Audio Mixer Strip (ValueBelow + ShowTicks)
                    imgui.SameLine(math.floor(400 * content_zoom))
                    imgui.BeginGroup()
                    if imgui.SmallText then
                        imgui.SmallText("Compact Sound Mixer Strip (Hover + Wheel / Double-Click):")
                    else
                        imgui.TextUnformatted("Compact Sound Mixer Strip:")
                    end
                    local mixer_flags = (imgui.KnobFlags and (imgui.KnobFlags.ValueBelow + imgui.KnobFlags.ShowTicks)) or 12
                    local mixer_gap   = math.floor(20 * content_zoom)

                    local c1_chg, c1_val = imgui.DimmerKnob("COM1", mixer_com1, 0.05, 1.0, 0.85, "%.0f%%", 0, 0.02, true, 0.0, mixer_flags)
                    if c1_chg then mixer_com1 = c1_val end
                    imgui.TimedTooltip.TextMD("**COM1 Audio** -- Roll wheel or drag. Step below 5% to click into **OFF** (mute); double-click for 85%.")

                    imgui.SameLine(0, mixer_gap)
                    local n1_chg, n1_val = imgui.DimmerKnob("NAV1", mixer_nav1, 0.05, 1.0, 0.60, "%.0f%%", 0, 0.02, true, 0.0, mixer_flags)
                    if n1_chg then mixer_nav1 = n1_val end
                    imgui.TimedTooltip.TextMD("**NAV1 Ident** -- Two-step mute detente below 5%; double-click resets to 60%.")

                    imgui.SameLine(0, mixer_gap)
                    local eng_chg, eng_val = imgui.KnobPercent("ENG", mixer_engines, 0.75, 0.0, 1.0, "%.0f%%", 0, 0.02, mixer_flags)
                    if eng_chg then mixer_engines = eng_val end
                    imgui.TimedTooltip.TextMD("**Engines** -- Continuous 0%..100% rotary pot; double-click resets to 75%.")

                    imgui.SameLine(0, mixer_gap)
                    local cab_chg, cab_val = imgui.KnobPercent("CABIN", mixer_cabin, 0.50, 0.0, 1.0, "%.0f%%", 0, 0.02, mixer_flags)
                    if cab_chg then mixer_cabin = cab_val end
                    imgui.TimedTooltip.TextMD("**Cabin / Intercom** -- Continuous 0%..100% rotary pot; double-click resets to 50%.")
                    imgui.EndGroup()

                    imgui.Spacing()
                    imgui.Separator()
                    imgui.Spacing()
                end

                -- Procedural Sweeping Dials (Adjustable via Sliders or Mouse Wheel)
                imgui.MD.TextWrapped("### Sweeping Progress & Countdown Dials")
                imgui.TextUnformatted("Procedural vector antialiased arcs -- drag sliders or roll mouse wheel:")
                imgui.Spacing()

                -- Radial Timer Dial: Sweeps progress clockwise from 12 o'clock
                imgui.RadialTimer(string.format("Fuel Burn Cycle (%.0f%%)", demo_timer_val * 100), demo_timer_val, math.floor(16 * content_zoom), 3.5, {0.2, 0.85, 0.3, 1.0})
                imgui.TimedTooltip.Text("Radial progress dial: sweeps from 12 o'clock clockwise based on fractional progress (0.0 .. 1.0).")

                imgui.SameLine(math.floor(400 * content_zoom))
                imgui.SetNextItemWidth(-1)
                local timer_changed, new_timer = imgui.PercentSlider("##tslider", demo_timer_val)
                if timer_changed then demo_timer_val = new_timer end

                imgui.Spacing()

                -- Countdown Timer Helper: Seconds elapsed/remaining
                imgui.CountdownTimer(string.format("Approach Timer (%.1fs / %.0fs)", demo_countdown_cur, demo_countdown_max), demo_countdown_cur, demo_countdown_max, math.floor(16 * content_zoom), 3.5, {1.0, 0.65, 0.0, 1.0})
                imgui.TimedTooltip.Text("Countdown timer: accepts remaining seconds and max seconds, sweeping down smoothly.")

                imgui.SameLine(math.floor(400 * content_zoom))
                imgui.SetNextItemWidth(-1)
                local cd_changed, new_cd = imgui.SliderWithReset("##cdslider", demo_countdown_cur, 0.0, demo_countdown_max, 42.0)
                if cd_changed then demo_countdown_cur = new_cd end
                end_tab_gutter()
            end
            if imgui.BeginChild and imgui.EndChild then
                imgui.EndChild()
            end

            imgui.EndTabItem()
        end

        -- ====================================================================
        -- TAB 5: Badges, Spinners & Links
        -- ====================================================================
        if (imgui.BeginTabItemLink or imgui.BeginTabItem)("Badges & Links") then
            begin_tab_gutter()
            imgui.MD.TextWrapped("### Standalone First-Class Widgets (No Markdown Parsing)")
            imgui.MD.TextWrapped("Call directly in pure ImGui panels without Markdown string wrapping:")
            imgui.Spacing()

            imgui.TextUnformatted("Status Badges & Tags:")
            imgui.SameLine()
            imgui.Badge("ONLINE", "success", nil, "check")
            imgui.SameLine()
            imgui.Badge("EXPIRING", "warning", nil, "warning")
            imgui.SameLine()
            imgui.Tag("FAULT", "danger")

            if imgui.Icon then
                imgui.Spacing()
                imgui.TextUnformatted("Procedural Vector Icons:")
                imgui.SameLine()
                imgui.Icon("plane", 16, "#5dade2", "Aircraft vector glyph (click to pin/dismiss tooltip)")
                imgui.SameLine()
                imgui.Icon("search", 16, "#48c9b0", "Search / Find vector glyph")
                imgui.SameLine()
                imgui.Icon("gear", 16, nil, "Settings / Systems glyph")
                imgui.SameLine()
                imgui.Icon("lightbulb", 16, "#2ecc71", "Tip / Lightbulb glyph")
                imgui.SameLine()
                imgui.Icon("important", 16, "#a569bd", "Important / Report glyph")
                imgui.SameLine()
                imgui.Icon("warning", 16, "#f39c12", "Warning triangle glyph")
                imgui.SameLine()
                imgui.Icon("caution", 16, "#e74c3c", "Caution octagon glyph")
                imgui.SameLine()
                imgui.Icon("star", 16, "#f1c40f", "Favorite / Preset glyph")
            end

            imgui.Spacing()
            imgui.TextUnformatted("Pills & Dual Colors:")
            imgui.SameLine()
            imgui.Pill("v2.2.2", "primary")
            imgui.SameLine()
            imgui.Pill("CUSTOM DUAL", {0.9, 0.7, 0.1, 1.0}, {0.0, 0.0, 0.0, 1.0})

            imgui.Spacing()
            imgui.TextUnformatted("3D Tactile Keycaps:")
            imgui.SameLine()
            imgui.Kbd("Ctrl+Shift+P")
            imgui.SameLine()
            imgui.Key("Enter")
            imgui.SameLine()
            imgui.KeyCap("Esc")

            imgui.Spacing()
            imgui.Separator()

            -- Procedural Activity Spinners
            imgui.MD.TextWrapped("### Procedural Activity Spinners")
            imgui.MD.TextWrapped("Vector antialiased paths via ImDrawList -- zero textures, zero fonts, sinusoidal organic easing:")
            imgui.Spacing()

            imgui.Spinner("FMS Navdata Ingestion (1.2x Speed)", 14, 3, {0.2, 0.7, 1.0, 1.0}, demo_spinner_speed)
            imgui.TimedTooltip.Text("Organic sinusoidal expanding/contracting arc animated automatically by ImGui::GetTime().")

            imgui.SameLine(400)
            imgui.Spinner("Background Telemetry Sync", 10, 2.0)
            imgui.TimedTooltip.Text("Compact spinner using default theme color and 1.0x animation speed.")

            imgui.Spacing()
            imgui.TextUnformatted("Spinner Aliases:")
            imgui.SameLine()
            imgui.ActivitySpinner("ActivitySpinner##alias", 10, 2.0)
            imgui.SameLine()
            imgui.ProgressDial("ProgressDial##alias", 0.75, 12, 2.5)
            imgui.SameLine()
            imgui.CountdownDial("CountdownDial##alias", 15.0, 60.0, 12, 2.5)

            imgui.Spacing()
            imgui.Separator()

            -- Dynamic ImGui Mouse Cursors & Hyperlinks
            imgui.MD.TextWrapped("### Dynamic ImGui Mouse Cursors & Hyperlinks")
            local cur_cursors = float_wnd_get_imgui_cursor_handling(wnd)
            local cursor_changed, new_cursor_state = imgui.ToggleButton("Dynamic ImGui Cursors", cur_cursors)
            if cursor_changed then
                float_wnd_set_imgui_cursor_handling(wnd, new_cursor_state)
            end
            imgui.TimedTooltip.Text("Toggles dynamic ImGui cursors (Hand over links/buttons, I-beam over text) vs native hardware mouse.")

            imgui.Spacing()
            imgui.TextUnformatted("Hyperlinks & Affordances:")
            imgui.SameLine()
            if imgui.ExternalTextLink then
                imgui.ExternalTextLink("X-Plane Official Org Portal", "https://forums.x-plane.org")
            else
                imgui.TextLink("X-Plane Official Org Portal", "https://forums.x-plane.org")
            end
            imgui.TimedTooltip.TextMD("**External Web Link (`imgui.ExternalTextLink`)**\n\nOpens `https://forums.x-plane.org` in your external web browser (leaves X-Plane).")
            imgui.SameLine()
            imgui.TextUnformatted(" | ")
            imgui.SameLine()
            imgui.ButtonLink("FlyWithLua Issues", "https://github.com/sparker256/FlyWithLua/issues")
            imgui.TimedTooltip.TextMD("**External Link Button (`imgui.ButtonLink`)**\n\nOpens `https://github.com/sparker256/FlyWithLua/issues` in your external web browser (leaves X-Plane).")
            imgui.SameLine()
            imgui.SmallButtonLink("SmallButtonLink Demo", "https://github.com/sparker256/FlyWithLua")
            imgui.TimedTooltip.TextMD("**Compact External Link Button (`imgui.SmallButtonLink`)**\n\nOpens `https://github.com/sparker256/FlyWithLua` in your external web browser (leaves X-Plane).")

            if imgui.CheckboxLink then
                imgui.Spacing()
                local sb_chg, new_sb = imgui.CheckboxLink("Fasten Seatbelt Sign (Hand Cursor)", seatbelt_sign)
                if sb_chg then seatbelt_sign = new_sb end
                imgui.TimedTooltip.TextMD("**Active-Cursor Checkbox (`imgui.CheckboxLink`)**\n\nDrop-in replacement for `imgui.Checkbox` that switches to the OS **Hand** cursor on hover.")
                imgui.SameLine(400)
                imgui.TextLink("[Click to Toggle Preflight Note]")
                imgui.TimedTooltip.TextMD({ hover_delay_cycles = -1 }, "**Click-Only Preflight Note:** Passing `{ hover_delay_cycles = -1 }` (`ImGee v1.5.1`) suppresses hover auto-pop so this note opens **only** when clicked -- click again (or scroll away) to dismiss!")
            end

            end_tab_gutter()
            imgui.EndTabItem()
        end

        -- ====================================================================
        -- TAB 5: Universal C++ & Lua Alias Matrix
        -- ====================================================================
        if (imgui.BeginTabItemLink or imgui.BeginTabItem)("C++ / Lua Aliases") then
            begin_tab_gutter()
            imgui.MD.TextWrapped("### Universal Syntax & PascalCase Parity")
            imgui.MD.TextWrapped("FlyWithLua mirrors the C++ Dear ImGui naming conventions and provides complete alias parity so script authors can write whatever feels most natural:")

            imgui.Spacing()
            imgui.TextUnformatted("All of these equivalent forms work identically:")

            -- Showcase Markdown aliases
            imgui.Bullet()
            imgui.Markdown.Text("`imgui.Markdown.Text(...)` -- Canonical PascalCase")

            imgui.Bullet()
            imgui.MD.Text("`imgui.MD.Text(...)` -- Short namespace alias")

            imgui.Bullet()
            Markdown.Text("`Markdown.Text(...)` -- Global scope PascalCase")

            imgui.Bullet()
            MD.Text("`MD.Text(...)` -- Global short alias")

            imgui.Bullet()
            imgui.TextMD("`imgui.TextMD(...)` -- Suffix alias")

            imgui.Spacing()
            imgui.Separator()
            imgui.TextUnformatted("TimedTooltip aliases (hover each bullet to preview):")

            imgui.Bullet()
            imgui.MD.Text("`<code dark>imgui.TimedTooltip.Text(...)</code>` -- Canonical namespace")
            imgui.TimedTooltip.Text("Active via imgui.TimedTooltip.Text()")

            imgui.Bullet()
            imgui.MD.Text("`<code dark>TimedTooltip.Text(...)</code>` -- Global scope alias")
            TimedTooltip.Text("Active via TimedTooltip.Text()")

            imgui.Bullet()
            imgui.MD.Text("`<code dark>imgui.TimedTooltip.MD.Text(...)</code>` -- Compound TimedTooltip Markdown")
            imgui.TimedTooltip.MD.Text("<pill green>Active</pill> via **imgui.TimedTooltip.MD.Text()**")

            imgui.Bullet()
            imgui.MD.Text("`<code dark>TimedTooltip.MD.Text(...)</code>` -- Global TimedTooltip Markdown")
            TimedTooltip.MD.Text("<pill blue>Active</pill> via **TimedTooltip.MD.Text()**")

            imgui.Spacing()
            imgui.Separator()
            imgui.TextUnformatted("Procedural Spinner & Timer aliases:")

            imgui.Bullet()
            imgui.MD.Text("`imgui.Spinner(...)` <-> `imgui.ActivitySpinner(...)` / `imgui.spinner`")

            imgui.Bullet()
            imgui.MD.Text("`imgui.RadialTimer(...)` <-> `imgui.ProgressDial(...)` / `imgui.radial_timer`")

            imgui.Bullet()
            imgui.MD.Text("`imgui.CountdownTimer(...)` <-> `imgui.CountdownDial(...)` / `imgui.countdown_timer`")

            imgui.Spacing()
            imgui.Separator()
            imgui.TextUnformatted("First-Class Badge, Pill & Keycap aliases:")

            imgui.Bullet()
            imgui.MD.Text("`imgui.Badge(text, variant)` <-> `imgui.Tag(...)` / `imgui.badge`")

            imgui.Bullet()
            imgui.MD.Text("`imgui.Pill(text, variant)` / `imgui.pill`")

            imgui.Bullet()
            imgui.MD.Text("`imgui.Kbd(key)` <-> `imgui.Key(key)` <-> `imgui.KeyCap(key)` / `imgui.kbd`")

            end_tab_gutter()
            imgui.EndTabItem()
        end

        -- ====================================================================
        -- TAB 6: Phase 3 Widgets (SelectPulldown, Anchored Popups & StyledText)
        -- ====================================================================
        if (imgui.BeginTabItemLink or imgui.BeginTabItem)("Phase 3 Widgets") then
            if imgui.BeginChild and imgui.BeginChild("##tab6_content_scroll", 0, 0, false) then
                if imgui.SetWindowFontScale then
                    imgui.SetWindowFontScale(content_zoom)
                end
                if imgui.Dummy then
                    imgui.Dummy(0, 6)
                else
                    imgui.Spacing()
                end
                if imgui.Indent then imgui.Indent(6) end
            imgui.MD.TextWrapped("### Phase 3: Directional Popups, SelectPulldown & StyledText Engine")
            imgui.MD.TextWrapped("Introduced in ImgWindow v2.3 Phase 3 and exposed to FlyWithLua via native LuiGee C++ bindings.")
            imgui.Separator()
            imgui.Spacing()

            -- 1. SelectPulldown Widget
            if imgui.CollapsingHeader("1. SelectPulldown Widget (Zero-Scroll Leak)", 32) then
                imgui.MD.TextWrapped("A compact 1-line dataref and option selector with built-in down-caret indicator:")
                imgui.Bullet()
                imgui.MD.TextWrapped("**When Closed:** Mouse-wheel events **pass through** to parent container so scrolling lists scroll smoothly without accidental setting changes.")
                imgui.Bullet()
                imgui.MD.TextWrapped("**When Open:** Mouse wheel **cycles dynamically** through the items list without closing the popup!")
                imgui.Bullet()
                imgui.MD.TextWrapped("**Tooltips Support:** Optional per-item hover tooltips.")
                imgui.Spacing()

                imgui.TextUnformatted("Active Navigation Source:")
                imgui.SameLine()
                local nav_changed, new_nav = imgui.SelectPulldown("##NavSelect", nav_source_idx, nav_sources, nav_tooltips, 320)
                if nav_changed then
                    nav_source_idx = new_nav
                end
                imgui.TimedTooltip.Text("Click to open pulldown, or spin mouse wheel while open to cycle options.")

                imgui.SameLine()
                imgui.MD.TextWrapped(string.format("Selected: <pill blue>%s</pill> (Index: %d)", nav_sources[nav_source_idx + 1] or "Unknown", nav_source_idx))

                imgui.Spacing()
                imgui.TextUnformatted("Lua Code:")
                imgui.MD.Text([[
```lua
local changed, new_idx = imgui.SelectPulldown("##NavSelect", nav_source_idx, nav_sources, nav_tooltips, 320)
if changed then
    nav_source_idx = new_idx
end
```
]])
            end

            imgui.Spacing()
            -- 2. Directional Popup Anchoring
            if imgui.CollapsingHeader("2. Directional Popup Anchoring (Blossom Up / Down)", 32) then
                imgui.MD.TextWrapped("Anchors popup windows relative to the preceding item's bounding box with sub-pixel precision:")
                imgui.Bullet()
                imgui.MD.TextWrapped("`imgui.PopupAnchor.AboveItem` -- Blossoms **UP** (essential for status bars docked at screen bottom).")
                imgui.Bullet()
                imgui.MD.TextWrapped("`imgui.PopupAnchor.BelowItem` -- Blossoms **DOWN** (standard dropdown menu).")
                imgui.Bullet()
                imgui.MD.TextWrapped("`imgui.PopupAnchor.Auto` -- Automatically chooses direction based on remaining vertical screen space.")
                imgui.Bullet()
                imgui.MD.TextWrapped("**Toggle Safety:** Clicking the opener button while open cleanly toggles it closed without re-opening flicker.")
                imgui.Bullet()
                imgui.MD.TextWrapped("**Headroom Queries:** `imgui.GetLastPopupHeight()` & `imgui.GetLastPopupSize()` report exact measured dimensions.")
                imgui.Spacing()

                -- Interactive Demo: Simulated Bottom Cockpit Toolbar
                imgui.MD.TextWrapped("#### Interactive Demonstration (Bottom Status Strip Simulator):")
                imgui.TextUnformatted("Active View Action: ")
                imgui.SameLine()
                imgui.Badge(selected_view_action, "primary")

                imgui.Spacing()
                local caret_up = (imgui.FA and imgui.FA.CARET_UP) or "^"
                local caret_dn = (imgui.FA and imgui.FA.CARET_DOWN) or "v"
                -- Button 1: Blossoms UP
                if imgui.ButtonLink("View Options (Blossoms UP " .. caret_up .. ")##btnUp") then
                    imgui.OpenPopupAtItem("##ViewOptsPopup", imgui.PopupAnchor.AboveItem, imgui.PopupAlign.Left)
                end
                imgui.TimedTooltip.Text("Anchored with PopupAnchor.AboveItem -- opens upwards above this button!")

                imgui.SameLine()
                -- Button 2: Blossoms DOWN
                if imgui.ButtonLink("Action Menu (Blossoms DOWN " .. caret_dn .. ")##btnDown") then
                    imgui.OpenPopupAtItem("##ActionMenuPopup", imgui.PopupAnchor.BelowItem, imgui.PopupAlign.Right)
                end
                imgui.TimedTooltip.Text("Anchored with PopupAnchor.BelowItem -- opens downwards below this button!")

                -- Popups
                if imgui.BeginAnchoredPopup("##ViewOptsPopup") then
                    imgui.TextDisabled("CAMERAS & VIEWS")
                    imgui.Separator()
                    if imgui.MenuItem("Cockpit 3D View") then selected_view_action = "Cockpit 3D" end
                    if imgui.MenuItem("Chase Plane Cam") then selected_view_action = "Chase Plane" end
                    if imgui.MenuItem("Tower Observer View") then selected_view_action = "Tower View" end
                    if imgui.MenuItem("Fly-By Flyover") then selected_view_action = "Fly-By Camera" end
                    imgui.Separator()
                    if imgui.MenuItem("Close Menu") then imgui.CloseCurrentPopup() end
                    imgui.EndPopup()
                end

                if imgui.BeginAnchoredPopup("##ActionMenuPopup") then
                    imgui.TextDisabled("COCKPIT ACTIONS")
                    imgui.Separator()
                    if imgui.MenuItem("Reset Flight Trim") then throttle_trim = 0.0 end
                    if imgui.MenuItem("Center Altimeter (29.92)") then altimeter_setting = 29.92 end
                    if imgui.MenuItem("Cycle Transponder (1200)") then end
                    imgui.Separator()
                    if imgui.MenuItem("Dismiss") then imgui.CloseCurrentPopup() end
                    imgui.EndPopup()
                end

                imgui.Spacing()
                local pw, ph = imgui.GetLastPopupSize("##ViewOptsPopup")
                imgui.TextUnformatted(string.format("Last Measured Size of '##ViewOptsPopup': %.0f x %.0f px (Height: %.0f px)", pw, ph, imgui.GetLastPopupHeight("##ViewOptsPopup")))

                if imgui.BeginMenuStrip and imgui.BeginStripMenu then
                    imgui.Spacing()
                    imgui.Separator()
                    imgui.Spacing()
                    imgui.MD.TextWrapped("#### Hover-Latching Menu Strip (`v1.3.0` `BeginMenuStrip` / `BeginStripMenu`):")
                    imgui.MD.TextWrapped("Click any trigger once to open, then **glide horizontally** across sibling triggers to switch menus smoothly without re-clicking:")
                    imgui.Spacing()
                    if imgui.BeginMenuStrip("##DemoCockpitStrip", {
                        anchor = imgui.PopupAnchor.AboveItem,
                        align = imgui.PopupAlign.Left,
                        show_caret = true,
                        flip_caret_on_open = true,
                    }) then
                        if imgui.BeginStripMenu("Views", "**Camera Views**\nClick to latch, then glide across adjacent menus.") then
                            if imgui.MenuItem("Cockpit 3D View", nil, selected_view_action == "Cockpit 3D") then selected_view_action = "Cockpit 3D" end
                            if imgui.MenuItem("Chase Plane Cam", nil, selected_view_action == "Chase Plane") then selected_view_action = "Chase Plane" end
                            if imgui.MenuItem("Tower Observer View", nil, selected_view_action == "Tower View") then selected_view_action = "Tower View" end
                            if imgui.MenuItem("Fly-By Flyover", nil, selected_view_action == "Fly-By Camera") then selected_view_action = "Fly-By Camera" end
                            imgui.EndStripMenu()
                        end
                        if imgui.BeginStripMenu("Flight Actions", "**Quick Flight Actions**\nReset trim or baro settings.") then
                            if imgui.MenuItem("Reset Flight Trim") then throttle_trim = 0.0 end
                            if imgui.MenuItem("Standard Baro (29.92)") then altimeter_setting = 29.92 end
                            imgui.EndStripMenu()
                        end
                        if imgui.BeginStripMenu("Nav Source", "**Active Navigation Source**\nSelect GPS / VOR / FMS.") then
                            for idx, name in ipairs(nav_sources) do
                                if imgui.MenuItem(name, nil, nav_source_idx == (idx - 1)) then
                                    nav_source_idx = idx - 1
                                end
                            end
                            imgui.EndStripMenu()
                        end
                        imgui.EndMenuStrip()
                    end
                    imgui.SameLine(0, 12)
                    local strip_open = imgui.IsMenuStripOpen("##DemoCockpitStrip")
                    local sw, sh = imgui.GetMenuStripLastPopupSize("##DemoCockpitStrip")
                    imgui.AlignTextToFramePadding()
                    imgui.TextDisabled(string.format("Strip open: %s | Last popup: %.0fx%.0f px", strip_open and "YES" or "no", sw, sh))
                end
            end

            imgui.Spacing()
            -- 3. Standalone StyledText Engine
            if imgui.CollapsingHeader("3. Standalone Inline StyledText (imgui.TextStyled)", 32) then
                imgui.MD.TextWrapped("Render rich styled text inline inside any Dear ImGui window **without** the document wrapping overhead of full Markdown:")
                imgui.Bullet()
                imgui.MD.TextWrapped("Supports `<b>bold</b>`, `<i>italic</i>`, `<mono>monospace</mono>`, headings (`<h1>`..`<h3>`), and `<color name/#hex>`.")
                imgui.Bullet()
                imgui.MD.TextWrapped("Supports inline `<pill>` and `<badge>` tags with embedded icons!")
                imgui.Bullet()
                imgui.MD.TextWrapped("Full variadic `printf`-style formatting support.")
                imgui.Spacing()

                imgui.TextUnformatted("Live Output:")
                imgui.Indent(20)
                imgui.TextStyled("Flight Mode: <b><color #2ecc71>CRUISE</color></b> | Mach: <mono>%.2f</mono> | Target: <color gold>FL%03d</color>", 0.82, 380)
                imgui.TextStyled("Altitude: <huge>%.0f</huge> <small>%s</small> | Speed: <mono>%.1f</mono> <small>KIAS</small>", 34000, "FT", 285.5)
                imgui.TextStyled("Keys & Icons: <kbd>Ctrl</kbd> + <kbd>G</kbd> | Gear: <icon green check /> <badge #27ae60>DOWN & LOCKED</badge>")
                imgui.TextStyled("Annunciators: <pill green>AP1 ENGAGED</pill> <pill blue>LNAV / VNAV</pill> <pill warning>ICE DETECTED</pill>")
                imgui.TextStyled("Alpha & Auto-Contrast: <pill #3498db88>TRANSLUCENT #rrggbbaa</pill> <pill #f1c40f>AUTO CONTRAST</pill>")
                imgui.TextStyled("Inline Sizing: <tiny color=#888888>tiny (10px)</tiny> | <small>small (12px)</small> | <regular>regular (14px)</regular> | <big>big (16px)</big> | <huge color=orange>huge (16px+ bold)</huge>")
                imgui.TextStyledWrapped("Wrapped Styled Text: <i>This is an inline styled paragraph</i> rendered with <b>imgui.TextStyledWrapped</b>. It flows smoothly, wrapping automatically when it reaches the window boundary, and supports <color #3498db>custom hex-colored highlights</color> on demand.")
                imgui.Unindent(20)

                imgui.Spacing()
                imgui.TextUnformatted("Lua Code:")
                imgui.MD.Text([[
```lua
imgui.TextStyled("Altitude: <huge>%.0f</huge> <small>%s</small> | Speed: <mono>%.1f</mono> <small>KIAS</small>", 34000, "FT", 285.5)
imgui.TextStyled("Flight Mode: <b><color #2ecc71>CRUISE</color></b> | Mach: <mono>%.2f</mono>", 0.82)
imgui.TextStyled("Inline Sizing: <tiny>tiny</tiny> | <small>small</small> | <regular>body</regular> | <big>big</big> | <huge>huge</huge>")
imgui.TextStyled("Keys & Icons: <kbd>Ctrl</kbd> + <kbd>G</kbd> | Gear: <icon green check /> <badge #27ae60>DOWN & LOCKED</badge>")
imgui.TextStyledWrapped("Wrapped text with <b>bold</b> and <color gold>gold text</color>.")
```
]])
            end

            imgui.Spacing()
            -- 4. Direct Semantic Text Helpers
            if imgui.CollapsingHeader("4. Direct Semantic Text Helpers (SmallText, TinyText, TitleText, MonoText, BoldItalicText)", 32) then
                imgui.MD.TextWrapped("Direct immediate-mode text rendering helpers mapped to the typography hierarchy:")
                imgui.Spacing()

                imgui.Indent(20)
                imgui.TitleText("TitleText: Avionics Nav Log & Route Plan")
                imgui.TextUnformatted("Regular Text: Cruising at FL340 over DLL VOR.")
                if imgui.BoldItalicText then
                    imgui.BoldItalicText("BoldItalicText: Strong soft emphasis for callouts & advisory notes.")
                end
                imgui.SmallText("SmallText (12px): Standard caption, secondary annotations, and table subtext.")
                imgui.TinyText("TinyText (10px): Micro annotations, build hashes, and footnote disclaimers.")
                imgui.MonoText("MonoText: sim/cockpit2/radios/actuators/com1_frequency_hz = 121500")
                imgui.Unindent(20)

                imgui.Spacing()
                imgui.TextUnformatted("Lua Code Example:")
                imgui.MD.Text([[
```lua
imgui.TitleText("Avionics Status: %s", "NORMAL")
imgui.BoldItalicText("Advisory: %s", "RNAV RNP 0.30 REQUIRED")
imgui.SmallText("Last GPS update: %d seconds ago", 2)
imgui.TinyText("Firmware build: %s", "v2.3.0-4268f3d")
imgui.MonoText("Active Dataref: %s", "sim/flightmodel/position/latitude")
```
]])
            end

            imgui.Spacing()
            -- 5. Turnkey In-Memory Image Service
            if imgui.CollapsingHeader("5. In-Memory Image Service (imgui.RegisterMemoryImage)", 32) then
                imgui.MD.TextWrapped("Register raw compressed image bytes (PNG/JPEG) directly into GPU VRAM with **zero disk writes and zero temp files**:")
                imgui.Bullet()
                imgui.MD.TextWrapped("Ideal for live radar tiles from web requests (`luasocket`), or self-contained single-file `.lua` distributions with embedded Base64 icons.")
                imgui.Bullet()
                imgui.MD.TextWrapped("Once registered, the texture can be rendered via `imgui.ImageNamed()`, `![Alt](name)`, `<img name=... />`, or `<pill icon=...>`!")
                imgui.Spacing()

                imgui.TextUnformatted("Lua Code Example:")
                imgui.MD.Text([[
```lua
-- Decode raw bytes directly into GPU VRAM (no temp files!)
local ok, w, h = imgui.RegisterMemoryImage("live_radar", raw_png_bytes)
if ok then
    imgui.ImageNamed("live_radar", w, h)
end

-- Also works inside Markdown and Pill icons:
imgui.MD.Text("Radar Tile: ![Radar](live_radar)")
imgui.MD.Text("Status: <pill icon=live_radar color=#3498db>ONLINE</pill>")
```
]])
            end

            if imgui.BeginZoomedViewport and imgui.ZoomViewportControls then
                imgui.Spacing()
                -- 6. Two-Layer Zoomable Viewport
                if imgui.CollapsingHeader("6. Two-Layer Zoomable Viewport (BeginZoomedViewport)", 32) then
                    imgui.AlignTextToFramePadding()
                    imgui.TextUnformatted("1.0x Fixed Toolbar Chrome:")
                    imgui.SameLine()
                    imgui.ZoomViewportControls(doc_vp_zoom, "##demo_doc_vp")
                    imgui.TimedTooltip.Text("Click [-] / [+] to step zoom, or click [100%] to toggle A/B zoom.")

                    if imgui.BeginZoomedViewport("##DemoZoomBody", doc_vp_zoom, 0, 170) then
                        imgui.MD.TextWrapped("### Scrollable Zoomed Briefing Viewport\n" ..
                            "Header controls stay at **1.0x** while this inner child scales smoothly (`" ..
                            tostring(doc_vp_zoom.zoom_percent or 100) .. "%`).\n\n" ..
                            "> [!NOTE]\n" ..
                            "> **Runway 28R Braking Action:** Reported medium-to-poor by preceding 737. Plan autobrake 3 or MAX reverse on touchdown.")
                    end
                    imgui.EndZoomedViewport()
                end
            end

            if imgui.DocumentViewer and imgui.DocWindow then
                imgui.Spacing()
                -- 7. Turnkey In-Sim Manual Viewer (DocViewer & DocWindow)
                if imgui.CollapsingHeader("7. Turnkey In-Sim Manual Viewer (DocViewer & DocWindow)", 32) then
                    imgui.MD.TextWrapped("Open full illustrated Markdown manuals in a prefab glass X-Plane window (`imgui.DocWindow.Create`) or embed `imgui.DocumentViewer` directly inside any panel:")
                    if imgui.ButtonIcon then
                        if imgui.ButtonIcon("Open Illustrated LuiGee UX Guide Window", "external-link") then
                            open_luigee_user_guide()
                        end
                    elseif imgui.Button("Open Illustrated LuiGee UX Guide Window") then
                        open_luigee_user_guide()
                    end
                    imgui.TimedTooltip.TextMD("Launches `Documentation/md/FlyWithLua_LuiGee_UX_Guide.md` in a dedicated `ImgDocWindow` with TOC jump, **Find in Doc**, opacity, themes, and Retina lightboxes.")

                    if imgui.OpenImGeeShowcase or imgui.ShowImGeeDemoContent then
                        imgui.SameLine()
                        local launch_showcase = false
                        if imgui.ButtonIcon then
                            launch_showcase = imgui.ButtonIcon("Open ImGee 8-Tab C++ Showcase", "star")
                        else
                            launch_showcase = imgui.Button("Open ImGee 8-Tab C++ Showcase")
                        end
                        if launch_showcase then
                            open_imgee_showcase_window()
                        end
                        imgui.TimedTooltip.TextMD("Opens FlyWithLua's built-in C++ `ImGee Interactive Showcase` window (`ImGee v" .. imgee_ver .. "`, command `FlyWithLua/ImGee/toggle_demo` / `imgui.OpenImGeeShowcase()`).")
                    end

                    imgui.Spacing()
                    local sample_manual = [=[# Mini Approach Manual
## 1. Lateral Guidance
Verify **LOC** frequency `108.90 MHz` and inbound course `281°` prior to the intermediate approach fix (IAF).

Maintain RNAV cross-track tolerance within `0.3 NM` during initial course alignment. Cross `WAYPT` at or above `5,000 ft MSL`.

> [!NOTE]
> Adjust **Zoom** in the toolbar, click the **Section** pulldown, click the magnifying glass for live **Find in Doc** (`Enter` / `Shift+Enter` for next/previous match), or follow [Jump to Missed Approach](#3-missed-approach-holding) to test internal `#slug` anchor scrolling!

## 2. Vertical Profile & Minima
Intercept the electronic glideslope or VNAV advisory path at `3,200 ft MSL`. Set missed approach altitude in the MCP window once glideslope is captured.

* **Decision Altitude (DA):** `250 ft MSL` (`200 ft AGL`).
* **Approach Category:** CAT C/D minimums require `1/2 SM` visibility or `2400 RVR`.
* **Temperature Compensation:** Apply cold weather altimetry corrections below `0°C`.

## 3. Missed Approach & Holding
Execute immediately on reaching DA without visual contact, or if lateral deviation exceeds 1 dot:

1. Press TOGA, advance thrust to go-around limit, and call **"Flaps 15, positive rate, gear up"**.
2. Climb straight ahead to `4,000 ft MSL`.
3. At `1,500 ft`, turn right heading `280°` to intercept and track the `OAK VOR R-300` inbound to `HOLDX`.
4. Hold northwest on the `120°` inbound course, 1-minute right-hand patterns, maintaining `4,000 ft MSL`.

> [!IMPORTANT]
> Confirm missed approach holding fuel reserves and advise ATC immediately if holding duration exceeds 15 minutes.
]=]
                    imgui.DocumentViewer("##EmbeddedMiniDoc", sample_manual, embedded_doc_state, {
                        title = "Embedded DocumentViewer",
                        show_opacity_controls = false,
                        show_theme_picker = false,
                    }, 0, 260)
                end
            end

            if imgui.Unindent then imgui.Unindent(6) end
            if imgui.EndChild then imgui.EndChild() end
            end
            imgui.EndTabItem()
        end

        -- ====================================================================
        -- TAB 8: v1.8 New! (InfoBox, ConfirmDialog, Toasts, Clickable Bubbles,
        --        Wheel Queries, Chrome MinSize & Unified Icon Resolution)
        -- ====================================================================
        if (imgui.BeginTabItemLink or imgui.BeginTabItem)("v1.8 New!") then
            if imgui.BeginChild and imgui.BeginChild("V18NewScroll", 0, 0, 0) then
                if imgui.SetWindowFontScale then imgui.SetWindowFontScale(content_zoom) end

                local function tip_md(text)
                    if imgui.TimedTooltip and imgui.TimedTooltip.TextMD then
                        imgui.TimedTooltip.TextMD(text)
                    end
                end
                local function vgap(px)
                    if imgui.Dummy then
                        imgui.Dummy(0, px)
                    else
                        imgui.Spacing()
                    end
                end

                local function draw_header_info_icon(id_str, is_open)
                    if imgui.GetCursorPosX and imgui.SetCursorPosX then
                        imgui.SameLine()
                        local avail_after = (imgui.GetContentRegionAvail and imgui.GetContentRegionAvail()) or 24
                        local info_btn_w = 20
                        if avail_after > info_btn_w + 6 then
                            imgui.SetCursorPosX(imgui.GetCursorPosX() + avail_after - info_btn_w - 6)
                        end
                    else
                        imgui.SameLine()
                    end
                    local pushed_cols = 0
                    local pushed_vars = 0
                    if imgui.PushStyleColor and imgui.constant and imgui.constant.Col then
                        local Col = imgui.constant.Col
                        imgui.PushStyleColor(Col.Button,        is_open and 0x38F8BD38 or 0x00000000)
                        imgui.PushStyleColor(Col.ButtonHovered, 0x38F8BD38)
                        imgui.PushStyleColor(Col.ButtonActive,  0x58F8BD38)
                        imgui.PushStyleColor(Col.Border,        0x00000000)
                        pushed_cols = 4
                    end
                    if imgui.PushStyleVar and imgui.constant and imgui.constant.StyleVar then
                        imgui.PushStyleVar(imgui.constant.StyleVar.FrameRounding, 10.0)
                        pushed_vars = 1
                    end
                    local clicked = false
                    if imgui.IconButton then
                        local icon_tint = is_open and "#38bdf8" or "#93c5fd"
                        clicked = imgui.IconButton(id_str, "info", 20, 20, nil, icon_tint)
                    else
                        clicked = imgui.SmallButton("i" .. id_str)
                    end
                    if pushed_vars > 0 and imgui.PopStyleVar then imgui.PopStyleVar(pushed_vars) end
                    if pushed_cols > 0 and imgui.PopStyleColor then imgui.PopStyleColor(pushed_cols) end
                    return clicked
                end

                vgap(6)
                if imgui.Indent then imgui.Indent(6) end

                local wheel_ok  = (imgui.IsMouseWheelControlActive and imgui.IsMouseWheelControlActive()) or false
                local wheel_inh = (imgui.IsMouseWheelInhibited and imgui.IsMouseWheelInhibited()) or false
                imgui.MD.Text("### ImGee v1.8.0 & ImgWindow v2.8.0 Showcase")
                imgui.SameLine()
                imgui.MD.Text(
                    "  --  Mouse-Wheel: %s  `inhibited=%s`",
                    wheel_ok and "<badge success>ACTIVE</badge>" or "<badge warning>SCROLL-DEFEATED</badge>",
                    tostring(wheel_inh)
                )
                tip_md(
                    "**Live Mouse-Wheel Auto-Defeat Status:**\n\n" ..
                    "At default 100% zoom, all 8 sections fit with zero scrollbar so Mouse-Wheel combos & sliders are **ACTIVE**.\n\n" ..
                    "Shrink the window height slightly or bump zoom to **115%+** to watch it flip live to **SCROLL-DEFEATED**!"
                )
                imgui.Separator()
                vgap(6)

                local use_grid = (imgui.BeginTable and imgui.TableNextRow and imgui.TableSetColumnIndex and imgui.EndTable)
                local grid_open = use_grid and imgui.BeginTable("##v18_grid", 2, 640) -- BordersInnerH (128) | BordersInnerV (512)

                local preset_gesture = wheel_ok
                    and "**Click to open** (then spin the mouse wheel inside to test Lens UI focus-latched tooltips!) or **spin the wheel directly** over this button"
                    or "**Click to open this menu** and choose a palette *(spin the mouse wheel while open to cycle & preview per-option tooltips)*"

                -- ============================================================
                -- ROW 1: (1) Interactive InfoBox  |  (2) Cockpit Toasts
                -- ============================================================
                if grid_open then
                    imgui.TableNextRow()
                    imgui.TableSetColumnIndex(0)
                end

                imgui.MD.Text("**1. Interactive InfoBox & Presets**")
                local preset_names = { "Auto (Theme)", "InfoNote (Light)", "IdeInspector (Dark)", "StickyNote (Yellow)" }
                local preset_tooltips = {
                    "**Auto (Theme)**\n\nAutomatically picks **InfoNote (Light)** on dark cockpit themes and **IdeInspector (Dark)** on Paper Light for maximum contrast.\n\n*Toggle either InfoBox ON below to compare all 4 palettes live!*",
                    "**InfoNote (Light)** (`InfoCardPreset::InfoNote`)\n\nCool ice-slate light card (`#E8F2FD`) with steel-blue border and deep navy ink -- ideal for structured inspectors and legends.",
                    "**IdeInspector (Dark)** (`InfoCardPreset::IdeInspector`)\n\nDeep navy-slate dark card (`#1B2432`) with crisp off-white ink -- great for low-glare night flights or contrast over light UI.",
                    "**StickyNote (Yellow)** (`InfoCardPreset::StickyNote`)\n\nClassic warm Post-it yellow (`#FFF299`) with dark ink -- unmistakable for quick callouts and reminders.",
                }
                local preset_keys  = { nil, "info_note", "ide_inspector", "sticky_note" }
                if imgui.MouseWheelCombo then
                    imgui.SetNextItemWidth(-6)
                    local chg, new_idx = imgui.MouseWheelCombo("##v18_preset", ui_state.infobox_preset_idx, preset_names, true, preset_tooltips)
                    if chg then ui_state.infobox_preset_idx = new_idx end
                    tip_md(
                        "**InfoBox Style Preset (`MouseWheelCombo` + `InfoCardPreset`)**\n\n" ..
                        preset_gesture .. " to switch between **Auto (Theme)**, **InfoNote (Light)**, **IdeInspector (Dark)**, and **StickyNote (Yellow)**.\n\n" ..
                        "**Try it live:** Toggle ON either InfoBox below (one stays open at a time) and cycle presets right here to compare all 4 palettes **in-place**!"
                    )
                end

                local active_preset = preset_keys[ui_state.infobox_preset_idx + 1]
                local ib1_chg, ib1_val = imgui.ToggleButton("Custom InfoBox##v18_ib_custom", ui_state.infobox_custom_open)
                if ib1_chg then
                    ui_state.infobox_custom_open = ib1_val
                    if ib1_val then ui_state.infobox_md_open = false end
                end
                tip_md(
                    "**Interactive Custom `InfoBox` (`BeginInfoBox` / `EndInfoBox`)**\n\n" ..
                    "Unlike hover-timed tooltips, an **InfoBox** stays open for interactive buttons, checkboxes, and links (toggling this ON closes the other InfoBox so you can view one at a time).\n\n" ..
                    "**Compare styles live:** Leave this card open and change the **Preset** dropdown above (" ..
                    (wheel_ok and "spin the mouse wheel or click" or "click to pick") ..
                    ") to watch it restyle in-place!\n\n" ..
                    "*Dismiss via this toggle, top-right `[X]`, or `Esc`.*"
                )
                if imgui.BeginInfoBox and ui_state.infobox_custom_open then
                    local ib_opts = {
                        preset                   = active_preset,
                        title                    = "Interactive InfoBox",
                        badge                    = "LUA",
                        icon                     = "avionics_beacon",
                        status                   = "LIVE CARD",
                        status_subtext           = "Switch preset above!",
                        wrap_width               = 360,
                        dismiss_on_outside_click = false,
                    }
                    local shown
                    shown, ui_state.infobox_custom_open = imgui.BeginInfoBox("##v18_custom_ib", ui_state.infobox_custom_open, ib_opts)
                    if shown then
                        imgui.MD.TextWrapped(
                            "Unlike hover-timed tooltips, an **InfoBox** stays open for buttons, checkboxes, and links.\n\n" ..
                            "Try changing the **Preset** dropdown above while this card is open! Dismiss with top-right `[X]`, `Esc`, or the toggle."
                        )
                        imgui.Spacing()
                        if imgui.ButtonLink("Fire Toast From InfoBox##v18_ib_toast") and luigee_toast then
                            ui_state.toast_last_id = luigee_toast("From InfoBox", "Triggered directly from an interactive **InfoBox** button!", {
                                severity = "success",
                                duration = 4.0,
                            })
                        end
                        tip_md("Fires a **Success** cockpit toast directly from inside this interactive `InfoBox` card.")
                        ui_state.infobox_custom_open = imgui.EndInfoBox()
                    end
                end

                imgui.SameLine()
                local ib2_chg, ib2_val = imgui.ToggleButton("Borderless Table InfoBox##v18_ib_md", ui_state.infobox_md_open)
                if ib2_chg then
                    ui_state.infobox_md_open = ib2_val
                    if ib2_val then ui_state.infobox_custom_open = false end
                end
                tip_md(
                    "**Markdown `InfoBox` (`ShowInfoBoxMD`)**\n\n" ..
                    "Opens a one-call Markdown `InfoBox` featuring a borderless, headerless GFM table (`<!-- table: borderless noheader -->`), pills, and a unified named-texture `<icon />` (toggling this ON closes Custom InfoBox).\n\n" ..
                    "**Compare styles live:** Leave this card open and change the **Preset** dropdown above (" ..
                    (wheel_ok and "spin the mouse wheel or click" or "click to pick") ..
                    ") to compare palettes in-place!\n\n" ..
                    "*Dismiss via this toggle, top-right `[X]`, or `Esc`.*"
                )
                if imgui.ShowInfoBoxMD then
                    local md_ib_text =
                        "### Quick Legend\n" ..
                        "<!-- table: borderless noheader -->\n" ..
                        "| Key | Meaning |\n" ..
                        "| :--- | :--- |\n" ..
                        "| <pill green>ON</pill> | Active & persisted across restarts |\n" ..
                        "| <pill #64748b>OFF</pill> | Disabled (click to re-enable) |\n" ..
                        "| <icon avionics_beacon /> | Unified named-texture icon |"
                    local _shown
                    _shown, ui_state.infobox_md_open = imgui.ShowInfoBoxMD("##v18_md_ib", ui_state.infobox_md_open, md_ib_text, {
                        preset                   = active_preset,
                        title                    = "ShowInfoBoxMD",
                        badge                    = "MD",
                        wrap_width               = 380,
                        dismiss_on_outside_click = false,
                    })
                end
                vgap(8)

                if grid_open then
                    imgui.TableSetColumnIndex(1)
                else
                    imgui.Separator()
                    vgap(8)
                end

                local active_toasts = (imgui.Toast and imgui.Toast.ActiveCount and imgui.Toast.ActiveCount()) or 0
                imgui.MD.Text("**2. Cockpit Toasts (`luigee_toast`)** -- <badge info>%d</badge> | Clicks: <badge success>%d</badge>",
                    active_toasts, ui_state.toast_clicks)

                local function fire_demo_toast(sev, title, body, prio)
                    if not luigee_toast then return end
                    ui_state.toast_last_id = luigee_toast(title, body, {
                        severity    = sev,
                        priority    = prio,
                        duration    = 5.0,
                        action_hint = "Click alert to test action (+1)  |  <icon close /> Dismiss",
                        on_click    = function()
                            ui_state.toast_clicks = ui_state.toast_clicks + 1
                            logMsg("LuiGee Demo: Toast body clicked! Total clicks = " .. tostring(ui_state.toast_clicks))
                        end,
                    })
                end

                if imgui.ButtonLink("Info##v18_t_info") then
                    fire_demo_toast("info", "Altimeter Reminder", "Passing transition altitude -- set **29.92 inHg** (`STD`).", 10)
                end
                tip_md("**Fire Info Toast (Priority 10)**\n\nPosts a non-intrusive blue info alert. Click the alert body to trigger its `on_click` action (`+1`), right-drag anywhere on it to move, or click `[Gear]` / right-click for inline Quick-Config (`Ctrl/Cmd + Wheel` zooms).")
                imgui.SameLine()
                if imgui.ButtonLink("Success##v18_t_ok") then
                    fire_demo_toast("success", "Flight Plan Loaded", "Route **KSFO -> KLAX** verified with `0` discontinuities.", 20)
                end
                tip_md("**Fire Success Toast (Priority 20)**\n\nPosts a green confirmation alert. Fire several severities together to see priority stacking, hover-to-pause, and `[Gear]` Quick-Config.")
                imgui.SameLine()
                if imgui.ButtonLink("Warning##v18_t_warn") then
                    fire_demo_toast("warning", "Fuel Imbalance", "Left/Right main tank delta exceeds **300 lbs**.", 50)
                end
                tip_md("**Fire Warning Toast (Priority 50)**\n\nPosts an amber warning alert that stacks above lower-priority Info/Success toasts.")
                imgui.SameLine()
                if imgui.ButtonLink("Error##v18_t_err") then
                    fire_demo_toast("error", "Hydraulic Pressure Low", "System **A** pressure dropped below `1,500 PSI`.", 90)
                end
                tip_md("**Fire Error Toast (Priority 90)**\n\nPosts a high-priority red error alert that sorts to the top of the active toast stack.")

                if imgui.Toast then
                    local prev_on = imgui.Toast.IsPlacementPreview()
                    local t_chg, new_prev = imgui.ToggleButton("Preview##v18_t_prev", prev_on)
                    if t_chg then
                        imgui.Toast.SetPlacementPreview(new_prev, "LuiGee Alert Position", "Drag this preview card anywhere on screen, then toggle off.")
                    end
                    tip_md("**Toast Placement Preview**\n\nShows a draggable placeholder card so you can position and size where all FlyWithLua cockpit toasts appear (saved automatically across restarts).")
                    imgui.SameLine()
                    if imgui.ButtonLink("Reset Pos##v18_t_rst") then
                        imgui.Toast.ResetPosition()
                    end
                    tip_md("**Reset Toast Position**\n\nRestores the shared Toast overlay to its default screen anchor and zoom scale.")
                    imgui.SameLine()
                    if imgui.ButtonLink("Dismiss All##v18_t_clr") then
                        imgui.Toast.DismissAll()
                    end
                    tip_md("**Dismiss All Active Toasts**\n\nImmediately clears every currently visible cockpit toast.")
                end
                vgap(8)

                -- ============================================================
                -- ROW 2: (3) ConfirmDialog & Dirty Guard | (4) Bubble & (5) MinSize/Icons
                -- ============================================================
                if grid_open then
                    imgui.TableNextRow()
                    imgui.TableSetColumnIndex(0)
                    vgap(8)
                else
                    imgui.Separator()
                    vgap(8)
                end

                imgui.MD.Text("**3. `ConfirmDialog` & Dirty-Popover Guard**")
                if imgui.ButtonLink("ConfirmDialog##v18_cd_open") and imgui.OpenConfirmDialog then
                    imgui.OpenConfirmDialog("v18_demo_confirm")
                end
                tip_md(
                    "**Scale-Aware Modal Confirmation (`DrawConfirmDialog`)**\n\n" ..
                    "Opens a centered modal dialog with Markdown body, semantic `danger` / `cancel` button roles, `Esc` support, and an optional *\"Don't ask me again\"* toggle."
                )
                imgui.SameLine()
                imgui.MD.Text("Last: **%s** (`%s`)", ui_state.confirm_last_result, ui_state.confirm_dont_ask and "skip" or "ask")

                if imgui.DrawConfirmDialog then
                    local choice, dont_ask, _is_open, choice_lbl = imgui.DrawConfirmDialog("v18_demo_confirm", {
                        title                = "Confirm Reset",
                        heading              = "Reset cockpit profile to factory defaults?",
                        body                 = "This will revert all **custom slider offsets** and **theme overrides** for this aircraft.",
                        tone                 = "warning",
                        dont_ask_again_label = "Don't ask me again for this session",
                        dont_ask_again       = ui_state.confirm_dont_ask,
                        buttons              = {
                            { label = "Reset Now", role = "danger",  icon = "undo",  row = 0, tooltip = "Restores all defaults immediately." },
                            { label = "Cancel",    role = "cancel",  icon = "close", row = 0, is_cancel = true },
                        },
                    })
                    ui_state.confirm_dont_ask = dont_ask
                    if choice ~= nil then
                        ui_state.confirm_last_result = choice_lbl or (choice == 0 and "Escape" or tostring(choice))
                    end
                end

                if imgui.ButtonLink("Edit Draft Popover (Dirty Guard)##v18_dirty_btn") or ui_state.dirty_reopen_popover then
                    ui_state.dirty_reopen_popover = false
                    if imgui.OpenPopupAtItem then
                        imgui.OpenPopupAtItem("##v18_dirty_popover")
                    elseif imgui.OpenPopup then
                        imgui.OpenPopup("##v18_dirty_popover")
                    end
                end
                tip_md(
                    "**Dirty-Popover Close Interception (`TrackDirtyPopoverClose`)**\n\n" ..
                    "Opens an anchored draft-settings popover. Toggle **Modify draft** ON inside, then try clicking outside or pressing `Esc` -- `TrackDirtyPopoverClose` catches the accidental dismissal and pops a confirmation dialog!"
                )
                imgui.SameLine()
                imgui.MD.Text("<badge %s>%s</badge>",
                    ui_state.dirty_draft_val and "warning" or "success", ui_state.dirty_status)

                ui_state.dirty_committed = false
                ui_state.dirty_popover_open = false
                if imgui.BeginAnchoredPopup and imgui.BeginAnchoredPopup("##v18_dirty_popover") then
                    ui_state.dirty_popover_open = true
                    imgui.MD.Text("**Draft Settings Popover**")
                    local d_chg, d_val = imgui.ToggleButton("Modify draft (marks dirty)##v18_dirty_tog", ui_state.dirty_draft_val)
                    if d_chg then
                        ui_state.dirty_draft_val = d_val
                        ui_state.dirty_status = d_val and "Unsaved edits" or "Clean"
                    end
                    tip_md("Toggle ON to simulate unsaved edits, then click outside or press `Esc` to trigger the dirty-close guard.")
                    imgui.MD.TextWrapped("*Try clicking outside or pressing `Esc` while dirty -- `TrackDirtyPopoverClose` intercepts it!*")
                    if imgui.ButtonLink("Apply & Close##v18_dirty_apply") then
                        ui_state.dirty_committed = true
                        ui_state.dirty_draft_val = false
                        ui_state.dirty_status    = "Applied"
                        imgui.CloseCurrentPopup()
                    end
                    tip_md("Commits the draft changes cleanly and closes the popover without triggering the unsaved-changes dialog.")
                    imgui.EndPopup()
                end
                if imgui.TrackDirtyPopoverClose then
                    imgui.TrackDirtyPopoverClose("v18_dirty_guard", ui_state.dirty_popover_open, ui_state.dirty_draft_val, ui_state.dirty_committed)
                end
                if imgui.DrawConfirmDialog then
                    local g_choice = imgui.DrawConfirmDialog("v18_dirty_guard", {
                        title   = "Unsaved Draft Changes",
                        heading = "You closed the popover with unsaved changes.",
                        body    = "Choose **Apply** to commit, **Discard** to drop them, or **Keep Editing** to reopen the popover.",
                        tone    = "question",
                        buttons = {
                            { label = "Apply",        role = "primary",   row = 0 },
                            { label = "Discard",      role = "danger",    row = 0 },
                            { label = "Keep Editing", role = "secondary", row = 0, is_cancel = true },
                        },
                    })
                    if g_choice == 1 then
                        ui_state.dirty_draft_val = false
                        ui_state.dirty_status    = "Applied via guard"
                    elseif g_choice == 2 then
                        ui_state.dirty_draft_val = false
                        ui_state.dirty_status    = "Discarded"
                    elseif g_choice == 3 or g_choice == 0 then
                        ui_state.dirty_reopen_popover = true
                    end
                end
                vgap(8)

                if grid_open then
                    imgui.TableSetColumnIndex(1)
                    vgap(8)
                else
                    imgui.Separator()
                    vgap(8)
                end

                imgui.MD.Text("**4. Clickable HUD Bubble** (<badge info>%d</badge>) & **5. MinSize / Icons**", ui_state.bubble_clicks)
                local b_chg, b_on = imgui.ToggleButton("Show Clickable 2D HUD Bubble##v18_bub_tog", ui_state.show_clickable_bubble)
                if b_chg then ui_state.show_clickable_bubble = b_on end
                tip_md(
                    "**Selective-Hit-Rect HUD Bubble (`ImgOverlayWindow`)**\n\n" ..
                    "Draws a live `bubble(..., { clickable = true, on_click = fn })` overlay on the left side of the screen.\n\n" ..
                    "Hovering the bubble shows a Hand cursor + outline and clicking it fires a toast, while the rest of X-Plane stays 100% click-through!"
                )
                if imgui.CalcChromeConfiguratorMinSize then
                    local cw, ch, fw, fh = imgui.CalcChromeConfiguratorMinSize()
                    imgui.MD.Text("`Gear MinSize`: Compact `%.0fx%.0f` | Full `%.0fx%.0f`", cw, ch, fw, fh)
                end
                if imgui.IsResolvableIcon and imgui.ResolveNamedIconTexture then
                    local has_beacon = imgui.IsResolvableIcon("avionics_beacon")
                    local found_tex, tw, th = imgui.ResolveNamedIconTexture("avionics_beacon")
                    imgui.MD.Text(
                        "Icons: <icon avionics_beacon /> `tex=%s %.0fx%.0f` | <icon gear /> `gear` | <icon compass /> `compass`",
                        tostring(found_tex and has_beacon), tw, th
                    )
                end
                vgap(8)

                -- ============================================================
                -- ROW 3: (6) Ephemeral Ticker Lab  |  (7) SearchFilterBar + (8) RadioButton Parity
                -- ============================================================
                if grid_open then
                    imgui.TableNextRow()
                    imgui.TableSetColumnIndex(0)
                    vgap(8)
                else
                    imgui.Separator()
                    vgap(8)
                end

                if imgui.Ticker and luigee_ticker then
                    if not ui_state.ticker_cats_init then
                        ui_state.ticker_cats_init = true
                        if imgui.Ticker.SetHistoryCategoryNames then
                            imgui.Ticker.SetHistoryCategoryNames({ "Commands", "ATC", "ATIS" })
                        end
                        if imgui.Ticker.GetConfig then
                            local tcfg = imgui.Ticker.GetConfig()
                            if type(tcfg) == "table" then
                                if tcfg.layout == "vertical" then
                                    ui_state.ticker_mode_idx = 3
                                elseif tcfg.motion_mode == "smooth_sweep" then
                                    ui_state.ticker_mode_idx = 1
                                elseif tcfg.motion_mode == "caption_roll" then
                                    ui_state.ticker_mode_idx = 2
                                else
                                    ui_state.ticker_mode_idx = 0
                                end
                            end
                        end
                    end

                    local sec6_sx, sec6_sy = 0, 0
                    local sec6_avail_w = 400
                    if imgui.GetCursorScreenPos then
                        sec6_sx, sec6_sy = imgui.GetCursorScreenPos()
                    end
                    if imgui.GetContentRegionAvail then
                        sec6_avail_w = imgui.GetContentRegionAvail()
                    end

                    local live_cnt = (imgui.Ticker.LiveCount and imgui.Ticker.LiveCount()) or 0
                    local hist_cnt = (imgui.Ticker.HistoryCount and imgui.Ticker.HistoryCount()) or 0
                    imgui.MD.Text("**6. Ephemeral Ticker & ATC** -- Live: <badge info>%d</badge> | Hist: <badge>%d</badge>",
                        live_cnt, hist_cnt)

                    -- Right-aligned frameless (i) Guide InfoBox trigger on Section 6 header row
                    if draw_header_info_icon("##v18_tk_info_btn", ui_state.ticker_info_open) then
                        ui_state.ticker_info_open = not ui_state.ticker_info_open
                        if ui_state.ticker_info_open then
                            ui_state.search_info_open = false
                        end
                    end
                    tip_md(
                        "**Ephemeral Ticker & ATC Captions Guide**\n\n" ..
                        "Click to open a side-by-side infographic over the right column explaining what the Ticker does, how all 4 modes work, and how to test coalescing & **Auto Demo** without covering these controls."
                    )

                    local ticker_modes = {
                        "ChipShift (Command Log Chips)",
                        "SmoothSweep (ATIS Marquee)",
                        "CaptionRoll (ATC Closed Captions)",
                        "VerticalStack (Compact Event Rows)",
                    }
                    local ticker_mode_tooltips = {
                        "<badge bg=#0369A1 fg=#FFFFFF>ChipShift</badge>  **Command Log Chips**\n\nHorizontal strip of compact, color-accented chips that slide in and fade out automatically.\n\n**Best for:** Live cockpit command / key-press logs showing repeat counters (`x 2`, `x 3`) and continuous hold timers (`0.8s`).",
                        "<badge bg=#B45309 fg=#FFFFFF>SmoothSweep</badge>  **ATIS Marquee**\n\nContinuous right-to-left scrolling marquee across a single clean strip.\n\n**Best for:** Long weather/ATIS broadcasts, SIGMET alerts, and multi-field status bulletins without wrapping into tall boxes.",
                        "<badge bg=#15803D fg=#FFFFFF>CaptionRoll</badge>  **ATC Closed Captions**\n\nStatic wrapped caption lines (up to 3 lines) that roll upward like broadcast closed captions.\n\n**Best for:** Live Tower / Approach / Ground ATC transcriptions with color-coded speaker tags.",
                        "<badge bg=#7E22CE fg=#FFFFFF>VerticalStack</badge>  **Compact Event Rows**\n\nTight vertical stack of recent event rows that auto-expire independently.\n\n**Best for:** Multi-event avionics telemetry, checklist confirmations, or stacked command/ATC feeds.",
                    }
                    local function apply_ticker_mode(tm_idx)
                        if tm_idx == 0 then
                            imgui.Ticker.Configure({ layout = "horizontal", motion_mode = "chip_shift", max_width = 680 })
                        elseif tm_idx == 1 then
                            imgui.Ticker.Configure({ layout = "horizontal", motion_mode = "smooth_sweep", max_width = 680, scroll_px_per_sec = 72 })
                        elseif tm_idx == 2 then
                            imgui.Ticker.Configure({ layout = "horizontal", motion_mode = "caption_roll", max_width = 640, caption_max_lines = 3 })
                        else
                            imgui.Ticker.Configure({ layout = "vertical", motion_mode = "chip_shift", max_width = 520, max_height = 200 })
                        end
                    end

                    if imgui.MouseWheelCombo then
                        imgui.SetNextItemWidth(-6)
                        local tm_chg, tm_idx = imgui.MouseWheelCombo("##v18_ticker_mode", ui_state.ticker_mode_idx, ticker_modes, true, ticker_mode_tooltips)
                        if tm_chg then
                            ui_state.ticker_mode_idx = tm_idx
                            apply_ticker_mode(tm_idx)
                            ui_state.ticker_auto_next_t = 0.0
                            ui_state.ticker_auto_hold_end = 0.0
                        end
                        tip_md(
                            "**Ticker Display Mode (`MouseWheelCombo` + `imgui.Ticker.Configure`)**\n\n" ..
                            (wheel_ok
                                and "**Spin the mouse wheel** directly over this dropdown to cycle modes live, or **click to open** and spin inside to preview each mode's Lens UI tooltip!"
                                or "**Click to open** and spin the mouse wheel inside to preview each mode's tooltip *(closed-combo wheel stepping is auto-defeated while scrollable)*.")
                        )
                    end

                    -- Reusable event pushers (shared by manual buttons & mode-aware Auto Demo)
                    local function push_atc_caption()
                        local atc_lines = {
                            { "<badge bg=#1F4E79 fg=#FFFFFF>TWR</badge> N172SP, wind 280 at 12, runway 28R cleared for takeoff.", "KSFO Tower 120.500" },
                            { "<badge bg=#6B21A8 fg=#FFFFFF>APP</badge> N172SP, radar contact, climb and maintain 5,000, turn left heading 250.", "NorCal Approach 135.100" },
                            { "<badge bg=#0F766E fg=#FFFFFF>GND</badge> N172SP, taxi to runway 28R via Bravo, Alpha, hold short runway 28L.", "KSFO Ground 121.800" },
                            { "<badge bg=#374151 fg=#FFFFFF>CTR</badge> N172SP, contact Oakland Center on 127.95, good day.", "Oakland Center 127.950" },
                        }
                        ui_state.ticker_atc_idx = (ui_state.ticker_atc_idx % #atc_lines) + 1
                        local entry = atc_lines[ui_state.ticker_atc_idx]
                        luigee_ticker(entry[1], entry[2], {
                            ttl           = 7.0,
                            category_mask = 2,
                            accent        = "#22c55e",
                        })
                    end

                    local function push_atis_bulletin()
                        local atis_lines = {
                            { "<badge bg=#B45309 fg=#FFFFFF>ATIS</badge> KSFO Info BRAVO 1956Z -- Wind 280/12G18KT, Vis 10SM, FEW025, Temp 18/11, Altimeter 29.94, ILS RWY 28R in use.", "KSFO ATIS 118.850" },
                            { "<badge bg=#B45309 fg=#FFFFFF>ATIS</badge> KJFK Info DELTA 2051Z -- Wind 310/15KT, Vis 10SM, SCT040, Temp 12/04, Altimeter 30.12, Visual RWY 31L in use.", "KJFK ATIS 128.725" },
                            { "<badge bg=#B45309 fg=#FFFFFF>METAR</badge> KSEA 2053Z 19009KT 8SM -RA BKN018 OVC026 09/07 A2986 RMK AO2 RAB24.", "KSEA Weather" },
                        }
                        ui_state.ticker_atis_idx = (ui_state.ticker_atis_idx % #atis_lines) + 1
                        local entry = atis_lines[ui_state.ticker_atis_idx]
                        luigee_ticker(entry[1], entry[2], {
                            ttl           = 12.0,
                            category_mask = 4,
                            accent        = "#f59e0b",
                        })
                    end

                    -- Row A: Discrete (Count) & Continuous (Hold) command buttons
                    if imgui.ButtonLink("Flaps +1##v18_tk_cmd") then
                        luigee_ticker("<kbd>F</kbd> Flaps Notch +1", {
                            detail        = "sim/flight_controls/flaps_down",
                            ttl           = 5.0,
                            category_mask = 1,
                            coalesce_key  = "demo_flaps_down",
                            repeat_style  = "count",
                            accent        = "#38bdf8",
                        })
                    end
                    tip_md("**Discrete Count Command (`repeat_style = \"count\"`)**\n\nClick rapidly to watch repeated presses coalesce into one chip with a live repeat counter (`x 2`, `x 3`).")

                    imgui.SameLine()
                    if imgui.ButtonLink("Ldg Lights##v18_tk_ldg") then
                        luigee_ticker("<kbd>L</kbd> Landing Lights Toggle", {
                            detail        = "sim/lights/landing_lights_toggle",
                            ttl           = 5.0,
                            category_mask = 1,
                            coalesce_key  = "demo_ldg_lights",
                            repeat_style  = "count",
                            accent        = "#a78bfa",
                        })
                    end
                    tip_md("**One-Off Toggle Command (`repeat_style = \"count\"`)**\n\nFires a discrete avionics toggle command into the ticker (clicking repeatedly increments its count badge).")

                    imgui.SameLine()
                    imgui.ButtonLink("Hold: Trim Up##v18_tk_hold")
                    if imgui.IsItemActive and imgui.IsItemActive() then
                        luigee_ticker("<icon chevron-up /> Pitch Trim Up", {
                            detail        = "sim/flight_controls/pitch_trim_up",
                            ttl           = 4.5,
                            category_mask = 1,
                            coalesce_key  = "demo_pitch_trim_up",
                            repeat_style  = "hold",
                            accent        = "#fbbf24",
                        })
                    end
                    tip_md("**Continuous Hold Command (`repeat_style = \"hold\"`)**\n\nClick and **hold** down to watch continuous input coalesce into a live duration badge (`0.4s`, `0.8s`, `1.2s`).")

                    imgui.SameLine()
                    imgui.ButtonLink("Hold: SpdBrk##v18_tk_spdb")
                    if imgui.IsItemActive and imgui.IsItemActive() then
                        luigee_ticker("<icon chevron-down /> Speedbrake Extend", {
                            detail        = "sim/flight_controls/speed_brakes_down_one",
                            ttl           = 4.5,
                            category_mask = 1,
                            coalesce_key  = "demo_speedbrake",
                            repeat_style  = "hold",
                            accent        = "#fb923c",
                        })
                    end
                    tip_md("**Continuous Hold Command (`repeat_style = \"hold\"`)**\n\nA second continuous hold example -- press and **hold** to watch its live duration badge tick up while held.")

                    -- Row B: ATC, ATIS & Mode-Aware Auto Demo toggle
                    if imgui.ButtonLink("ATC Caption##v18_tk_atc") then
                        push_atc_caption()
                    end
                    tip_md("**Push ATC Closed Caption**\n\nCycles realistic Tower / Approach / Ground / Center calls with speaker `<badge>` tags (best in **CaptionRoll** mode).")

                    imgui.SameLine()
                    if imgui.ButtonLink("ATIS Marquee##v18_tk_atis") then
                        push_atis_bulletin()
                    end
                    tip_md("**Push ATIS / METAR Broadcast**\n\nCycles long weather & runway bulletins -- switch the mode above to **SmoothSweep** to watch them scroll smoothly.")

                    imgui.SameLine()
                    local auto_chg, auto_val = imgui.ToggleButton("Auto Demo##v18_tk_auto", ui_state.ticker_auto_on)
                    if auto_chg then
                        ui_state.ticker_auto_on = auto_val
                        ui_state.ticker_auto_next_t = 0.0
                        ui_state.ticker_auto_hold_end = 0.0
                    end
                    tip_md(
                        "**Mode-Aware Auto Demo**\n\n" ..
                        "Automatically streams realistic events matched to whichever **Ticker Mode** is selected above:\n" ..
                        "- **ChipShift / VerticalStack:** Mixes discrete repeating commands (`x 2`, `x 3`) and simulated continuous holds (`0.6s`, `1.0s`)\n" ..
                        "- **CaptionRoll:** Cycles Tower / Approach / Ground / Center ATC captions\n" ..
                        "- **SmoothSweep:** Streams ATIS & METAR marquee bulletins"
                    )

                    -- Mode-aware Auto Demo driver (runs cleanly inside draw loop using imgui.GetTime())
                    if ui_state.ticker_auto_on then
                        local now_t = (imgui.GetTime and imgui.GetTime()) or os.clock()
                        local mode_i = ui_state.ticker_mode_idx
                        if (mode_i == 0 or mode_i == 3) and ui_state.ticker_auto_hold_end > now_t then
                            -- Continue simulated continuous hold command until hold window expires
                            if ui_state.ticker_auto_hold_idx == 1 then
                                luigee_ticker("<icon chevron-up /> Pitch Trim Up", {
                                    detail = "sim/flight_controls/pitch_trim_up", ttl = 4.5, category_mask = 1,
                                    coalesce_key = "demo_pitch_trim_up", repeat_style = "hold", accent = "#fbbf24",
                                })
                            else
                                luigee_ticker("<icon chevron-down /> Speedbrake Extend", {
                                    detail = "sim/flight_controls/speed_brakes_down_one", ttl = 4.5, category_mask = 1,
                                    coalesce_key = "demo_speedbrake", repeat_style = "hold", accent = "#fb923c",
                                })
                            end
                        elseif now_t >= ui_state.ticker_auto_next_t then
                            ui_state.ticker_auto_step = ui_state.ticker_auto_step + 1
                            if mode_i == 1 then
                                -- SmoothSweep: ATIS / METAR marquee bulletins
                                push_atis_bulletin()
                                ui_state.ticker_auto_next_t = now_t + 5.5
                            elseif mode_i == 2 then
                                -- CaptionRoll: ATC closed captions
                                push_atc_caption()
                                ui_state.ticker_auto_next_t = now_t + 2.6
                            else
                                -- ChipShift / VerticalStack: mix discrete repeating commands & simulated holds
                                local pattern = (ui_state.ticker_auto_step - 1) % 6
                                if pattern == 0 or pattern == 1 then
                                    luigee_ticker("<kbd>F</kbd> Flaps Notch +1", {
                                        detail = "sim/flight_controls/flaps_down", ttl = 5.0, category_mask = 1,
                                        coalesce_key = "demo_flaps_down", repeat_style = "count", accent = "#38bdf8",
                                    })
                                    ui_state.ticker_auto_next_t = now_t + (pattern == 0 and 0.45 or 1.4)
                                elseif pattern == 2 then
                                    ui_state.ticker_auto_hold_idx = 1
                                    ui_state.ticker_auto_hold_end = now_t + 0.9
                                    ui_state.ticker_auto_next_t   = now_t + 2.1
                                elseif pattern == 3 then
                                    luigee_ticker("<kbd>L</kbd> Landing Lights Toggle", {
                                        detail = "sim/lights/landing_lights_toggle", ttl = 5.0, category_mask = 1,
                                        coalesce_key = "demo_ldg_lights", repeat_style = "count", accent = "#a78bfa",
                                    })
                                    ui_state.ticker_auto_next_t = now_t + 1.5
                                elseif pattern == 4 then
                                    luigee_ticker("<kbd>B</kbd> Baro Set STD (29.92)", {
                                        detail = "sim/instruments/barometer_2992", ttl = 5.0, category_mask = 1,
                                        coalesce_key = "demo_baro_std", repeat_style = "count", accent = "#34d399",
                                    })
                                    ui_state.ticker_auto_next_t = now_t + 1.5
                                else
                                    ui_state.ticker_auto_hold_idx = 2
                                    ui_state.ticker_auto_hold_end = now_t + 0.75
                                    ui_state.ticker_auto_next_t   = now_t + 2.1
                                end
                            end
                        end
                    end

                    -- Row C: History drawer, placement preview, reset & clear
                    local hist_open = imgui.Ticker.IsHistoryLogOpen()
                    local h_chg, new_hist = imgui.ToggleButton("History##v18_tk_hist", hist_open)
                    if h_chg then imgui.Ticker.SetHistoryLogOpen(new_hist) end
                    tip_md("**Ticker History Drawer**\n\nOpens a searchable, category-filtered log (`Commands`, `ATC`, `ATIS`) of recent ticker messages -- even after the live strip fades out.")

                    imgui.SameLine()
                    local tk_prev_on = imgui.Ticker.IsPlacementPreview()
                    local tp_chg, new_tp = imgui.ToggleButton("Preview##v18_tk_prev", tk_prev_on)
                    if tp_chg then
                        imgui.Ticker.SetPlacementPreview(new_tp, "LuiGee Ticker Position", "Drag to reposition ticker / captions, then toggle off.")
                    end
                    tip_md("**Ticker Placement Preview**\n\nShows a draggable placeholder strip so you can position and size where the Ticker / ATC Captions overlay appears.")

                    imgui.SameLine()
                    if imgui.ButtonLink("Reset##v18_tk_rst") then imgui.Ticker.ResetPosition() end
                    tip_md("**Reset Ticker Position**\n\nRestores the Ticker overlay to its default screen anchor and zoom scale.")
                    imgui.SameLine()
                    if imgui.ButtonLink("Clear##v18_tk_clrl") then
                        ui_state.ticker_auto_on = false
                        ui_state.ticker_auto_hold_end = 0.0
                        imgui.Ticker.ClearLive()
                        imgui.Ticker.ClearHistory()
                    end
                    tip_md("**Clear Live & History**\n\nStops Auto Demo, immediately hides the active Ticker strip, and empties its History log.")

                    -- Side-by-side Infographic InfoBox anchored to Section 6's right edge (opens over Col 2)
                    local sec6_bot_sy = sec6_sy + 140
                    if imgui.GetCursorScreenPos then
                        local _, by = imgui.GetCursorScreenPos()
                        if by > sec6_sy then sec6_bot_sy = by end
                    end
                    if imgui.ShowInfoBoxMD then
                        local ticker_guide_md =
                            "**What it is:** An auto-hiding cockpit strip (`luigee_ticker()`) for high-frequency events that would spam Toasts -- command logs, ATC captions & ATIS.\n\n" ..
                            "**4 Display Modes** *(pick in dropdown on left)*:\n" ..
                            "<!-- table: borderless noheader -->\n" ..
                            "| Mode | Behavior |\n" ..
                            "| ---: | :--- |\n" ..
                            "| <badge bg=#0369A1 fg=#FFFFFF>ChipShift</badge> | Horizontal command chips that slide & fade |\n" ..
                            "| <badge bg=#B45309 fg=#FFFFFF>SmoothSweep</badge> | Continuous right-to-left ATIS marquee |\n" ..
                            "| <badge bg=#15803D fg=#FFFFFF>CaptionRoll</badge> | Wrapped lines for ATC closed captions |\n" ..
                            "| <badge bg=#7E22CE fg=#FFFFFF>VerticalStack</badge> | Compact stacked event rows |\n\n" ..
                            "**Smart Repeat Coalescing:**\n" ..
                            "- **Count:** Rapid taps on **Flaps +1** / **Ldg Lights** merge (`x 2`, `x 3`)\n" ..
                            "- **Hold:** Holding **Trim Up** / **SpdBrk** shows live duration (`0.8s`)\n\n" ..
                            "**Try it:** Flip **Auto Demo** ON, click **`[||]`** on the strip to freeze the live view (watching `+N` count background events still logging to **History**), right-drag to move, or click **`[Gear]`** / `Ctrl+Wheel` to resize."
                        local win_w_px = (imgui.GetWindowWidth and imgui.GetWindowWidth()) or baseline_w
                        local right_col_w = math.max(240, win_w_px - (sec6_sx + sec6_avail_w) - 24)
                        local guide_wrap_w = math.min(350, math.max(230, math.floor(right_col_w - 40)))
                        local _tshown
                        _tshown, ui_state.ticker_info_open = imgui.ShowInfoBoxMD("##v18_ticker_info_ib", ui_state.ticker_info_open, ticker_guide_md, {
                            preset                   = active_preset,
                            title                    = "Ephemeral Ticker Guide",
                            badge                    = "INFO",
                            status                   = "LIVE",
                            status_subtext           = "Try controls on left",
                            wrap_width               = guide_wrap_w,
                            max_wrap_width           = guide_wrap_w,
                            dismiss_on_outside_click = false,
                            anchor_min               = { sec6_sx, 136 },
                            anchor_max               = { sec6_sx + sec6_avail_w, sec6_bot_sy },
                        })
                    end
                end

                if grid_open then
                    imgui.TableSetColumnIndex(1)
                    vgap(8)
                else
                    imgui.Separator()
                    vgap(8)
                end

                if imgui.SearchFilterBar and imgui.PassesSearchFilter then
                    local sec7_sx, sec7_sy = 0, 0
                    local sec7_avail_w = 400
                    if imgui.GetCursorScreenPos then
                        sec7_sx, sec7_sy = imgui.GetCursorScreenPos()
                    end
                    if imgui.GetContentRegionAvail then
                        sec7_avail_w = imgui.GetContentRegionAvail()
                    end

                    imgui.MD.Text("**7. `SearchFilterBar` & `PassesSearchFilter`**")
                    if draw_header_info_icon("##v18_sf_info_btn", ui_state.search_info_open) then
                        ui_state.search_info_open = not ui_state.search_info_open
                        if ui_state.search_info_open then
                            ui_state.ticker_info_open = false
                        end
                    end
                    tip_md(
                        "**SearchFilterBar & PassesSearchFilter Guide**\n\n" ..
                        "Click to open a side-by-side guide over the left column explaining multi-term AND filtering, built-in match counting, and sample queries to try right here."
                    )

                    local sample_items = {
                        "COM1 Active (118.000 MHz)",
                        "NAV1 Localizer (284 deg)",
                        "Autopilot Heading (HDG)",
                        "Landing Gear Handle",
                        "Flaps Retracted / Full",
                        "Altimeter (29.92 inHg)",
                    }
                    local matched = {}
                    for _, item in ipairs(sample_items) do
                        if imgui.PassesSearchFilter(item, ui_state.search_query) then
                            matched[#matched + 1] = item
                        end
                    end
                    local s_chg, new_q = imgui.SearchFilterBar("##v18_search_bar", ui_state.search_query, {
                        placeholder = "Filter avionics (e.g. nav 284, gear)...",
                        width       = -6,
                        match_count = #matched,
                        total_count = #sample_items,
                    })
                    if s_chg then ui_state.search_query = new_q end
                    tip_md(
                        "**Multi-Term Filter Bar (`SearchFilterBar` + `PassesSearchFilter`)**\n\n" ..
                        "Type one or more space-separated terms (case-insensitive AND matching, e.g. `nav 284` or `gear`) to filter the list below live, with an automatic match counter and `[X]` clear button."
                    )
                    -- Render matched items in compact pairs (max 3 lines instead of 6!)
                    local i = 1
                    while i <= #matched do
                        if i + 1 <= #matched then
                            imgui.MD.Text("<small>* %s  |  * %s</small>", matched[i], matched[i + 1])
                        else
                            imgui.MD.Text("<small>* %s</small>", matched[i])
                        end
                        i = i + 2
                    end

                    -- Side-by-side Guide InfoBox anchored to Section 7's left edge (opens over Col 1)
                    local sec7_bot_sy = sec7_sy + 120
                    if imgui.GetCursorScreenPos then
                        local _, by = imgui.GetCursorScreenPos()
                        if by > sec7_sy then sec7_bot_sy = by end
                    end
                    if imgui.ShowInfoBoxMD then
                        local search_guide_md =
                            "**What it is:** A one-line reusable search bar (`imgui.SearchFilterBar()`) paired with multi-term filter logic (`imgui.PassesSearchFilter()`).\n\n" ..
                            "**Why it's handy:** Gives any list, settings panel, or dataref browser a magnifying glass, placeholder hint, live `N / M` match pill, and `[X]` clear button -- zero boilerplate.\n\n" ..
                            "**Multi-Term AND Matching:**\n" ..
                            "Space-separated words match in **any order** (case-insensitive) -- every word must appear in the row.\n\n" ..
                            "**Try typing in the box on the right:**\n" ..
                            "- `nav 284` -> narrows to **NAV1 Localizer** (`1 / 6`)\n" ..
                            "- `29.92` or `hg` -> finds **Altimeter** (`1 / 6`)\n" ..
                            "- `gear` or `hdg` -> instant single-term match\n" ..
                            "- Click **`[X]`** inside the search bar to reset to `6 / 6`."
                        local left_col_w = math.max(240, sec7_sx - 28)
                        local sf_wrap_w = math.min(350, math.max(230, math.floor(left_col_w - 40)))
                        local _sshown
                        _sshown, ui_state.search_info_open = imgui.ShowInfoBoxMD("##v18_search_info_ib", ui_state.search_info_open, search_guide_md, {
                            preset                   = active_preset,
                            title                    = "SearchFilterBar Guide",
                            badge                    = "INFO",
                            status                   = "LIVE",
                            status_subtext           = "Try typing on right",
                            wrap_width               = sf_wrap_w,
                            max_wrap_width           = sf_wrap_w,
                            dismiss_on_outside_click = false,
                            anchor_min               = { sec7_sx, 136 },
                            anchor_max               = { sec7_sx + sec7_avail_w, sec7_bot_sy },
                        })
                    end
                end

                if imgui.SetDefaultRadioButtonScale and imgui.GetDefaultRadioButtonScale and imgui.RadioButtonLink then
                    vgap(8)
                    imgui.Separator()
                    vgap(8)
                    imgui.MD.Text("**8. Proportional `RadioButtonLink` (0.85x Parity)**")
                    local cur_scale = imgui.GetDefaultRadioButtonScale()
                    ui_state.radio_scale_val = cur_scale
                    imgui.SetNextItemWidth(130)
                    local rs_chg, new_rs = imgui.SliderWithReset("##v18_radio_scale", ui_state.radio_scale_val, 0.50, 1.25, 0.85, "%.2fx")
                    if rs_chg then
                        ui_state.radio_scale_val = new_rs
                        imgui.SetDefaultRadioButtonScale(new_rs)
                    end
                    tip_md(
                        "**Proportional Radio Button Scale (`SetDefaultRadioButtonScale`)**\n\n" ..
                        (wheel_ok
                            and "Drag or **spin the mouse wheel** over this slider to scale `RadioButtonLink` controls live (`0.50x`..`1.25x`).\n\n"
                            or "Drag this slider to scale `RadioButtonLink` controls live (`0.50x`..`1.25x`) *(mouse-wheel stepping is auto-defeated while scrollable)*.\n\n") ..
                        "Click the reset button or double-click to restore the default **`0.85x`** parity with `CheckboxLink`."
                    )
                    imgui.SameLine()
                    if imgui.RadioButtonLink("2D##v18_rb0", ui_state.radio_demo_idx == 0) then ui_state.radio_demo_idx = 0 end
                    tip_md("Proportional `RadioButtonLink` (`2D` sample option) with active hand-cursor hover affordance.")
                    imgui.SameLine()
                    if imgui.RadioButtonLink("VR Mouse##v18_rb1", ui_state.radio_demo_idx == 1) then ui_state.radio_demo_idx = 1 end
                    tip_md("Proportional `RadioButtonLink` (`VR Mouse` sample option) -- scales smoothly with the slider on the left.")
                    imgui.SameLine()
                    if imgui.RadioButtonLink("VR Wand##v18_rb2", ui_state.radio_demo_idx == 2) then ui_state.radio_demo_idx = 2 end
                    tip_md("Proportional `RadioButtonLink` (`VR Wand` sample option) -- scales smoothly with the slider on the left.")
                end

                if grid_open then
                    imgui.EndTable()
                end

                if imgui.Unindent then imgui.Unindent(6) end
                if imgui.EndChild then imgui.EndChild() end
            end
            imgui.EndTabItem()
        end

        imgui.EndTabBar()
    end

    -- 3. About LuiGee Modal Popup Dialog
    if ui_state.show_about_popup then
        if imgui.OpenPopup then
            imgui.OpenPopup("About FlyWithLua LuiGee")
        end
        ui_state.show_about_popup = false
    end

    if imgui.SetNextWindowSize then
        imgui.SetNextWindowSize(640, 540, 2)
    end
    if imgui.BeginPopupModal and imgui.BeginPopupModal("About FlyWithLua LuiGee") then
        if imgui.SetWindowFontScale then
            imgui.SetWindowFontScale(1.0)
        end
        if imgui.BeginChild("AboutLuiGeeScroll", 0, -42, 1) then
            imgui.MD.TextWrapped(about_luigee_markdown)
            imgui.EndChild()
        end
        imgui.Separator()
        imgui.Spacing()

        local modal_w = (imgui.GetWindowWidth and imgui.GetWindowWidth()) or 640
        local row_y = (imgui.GetCursorPosY and imgui.GetCursorPosY()) or nil

        -- Subtle "Made with ImGee" pill tucked into bottom-left (balances User Guide Window on bottom-right)
        if imgui.ImGeeBadge then
            if row_y and imgui.SetCursorPosY then
                imgui.SetCursorPosY(row_y + 2)
            end
            imgui.ImGeeBadge("##demo_about_imgee")
        end

        -- Centered primary Close button
        local close_w = 120
        local close_x = math.max(12, math.floor((modal_w - close_w) * 0.5))
        if imgui.ImGeeBadge then
            imgui.SameLine(close_x)
        elseif imgui.SetCursorPosX then
            imgui.SetCursorPosX(close_x)
        end
        if row_y and imgui.SetCursorPosY then
            imgui.SetCursorPosY(row_y)
        end
        local close_clicked = false
        if imgui.ButtonLink then
            close_clicked = imgui.ButtonLink("  Close  ", close_w, 0)
        else
            close_clicked = imgui.Button("  Close  ", close_w, 0)
        end
        if close_clicked then
            imgui.CloseCurrentPopup()
        end

        -- Subtle smaller-font User Guide button tucked into the bottom-right corner (Horatio / BLU-fx style)
        if imgui.DocWindow and imgui.DocWindow.Create then
            if imgui.PushFont then imgui.PushFont("Roboto-Regular-13") end
            local guide_label = "User Guide Window"
            local guide_w = 122
            if imgui.CalcTextSize then
                local tw = imgui.CalcTextSize(guide_label)
                if type(tw) == "number" and tw > 0 then
                    guide_w = math.floor(tw + 14)
                end
            end
            local right_x = math.max(close_x + close_w + 16, modal_w - guide_w - 14)
            imgui.SameLine(right_x)
            if row_y and imgui.SetCursorPosY then
                imgui.SetCursorPosY(row_y + 3)
            end
            local guide_clicked = false
            if imgui.SmallButtonLink then
                guide_clicked = imgui.SmallButtonLink(guide_label .. "##about_guide_btn")
            elseif imgui.SmallButton then
                guide_clicked = imgui.SmallButton(guide_label .. "##about_guide_btn")
            else
                guide_clicked = imgui.Button(guide_label .. "##about_guide_btn")
            end
            if guide_clicked then
                imgui.CloseCurrentPopup()
                open_luigee_user_guide()
            end
            if imgui.TimedTooltip and imgui.TimedTooltip.TextMD then
                imgui.TimedTooltip.TextMD(
                    "**LuiGee User Guide Window:**\n\n" ..
                    "Opens the interactive, illustrated user manual right here inside X-Plane as a window -- " ..
                    "no need to leave the simulator or open an external PDF viewer!"
                )
            end
            if imgui.PopFont then imgui.PopFont() end
        end
        imgui.EndPopup()
    end
end

-- Optional live clickable HUD bubble overlay (only emits draw calls while toggled ON in Tab 8)
function luigee_demo_draw_clickable_bubble()
    if not ui_state.show_clickable_bubble or type(bubble) ~= "function" then
        return
    end
    bubble(
        44, 150,
        "<b>Clickable HUD Bubble</b> <color=#38bdf8>v2.8</color>",
        "Clicks received: <b>" .. tostring(ui_state.bubble_clicks) .. "</b>",
        "Click this bubble to fire a toast (rest of screen stays click-through)!",
        {
            styled    = true,
            accent    = "#38bdf8",
            clickable = true,
            id        = "luigee_demo_clickable_bubble",
            tooltip   = "**Clickable `ImgOverlayWindow` Bubble**\n\nClick to increment counter and fire a `luigee_toast`!",
            on_click  = function()
                ui_state.bubble_clicks = ui_state.bubble_clicks + 1
                if luigee_toast then
                    luigee_toast("HUD Bubble Clicked!", "Click **#" .. tostring(ui_state.bubble_clicks) .. "** received from a selective-hit-rect `FlightOverlay` bubble.", {
                        severity   = "info",
                        duration   = 3.5,
                        dedupe_key = "luigee_demo_bubble_click",
                    })
                end
            end,
        }
    )
end
do_every_draw("luigee_demo_draw_clickable_bubble()")

-- Register command & macro lazily (zero XPLM window created until the user opens the demo)
create_command(
    "FlyWithLua/LuiGee/toggle",
    "Toggle FlyWithLua LuiGee Modern UI Demo window",
    "toggle_luigee_demo()",
    "",
    ""
)
add_macro("ImGui LuiGee Demo (Modern UI)", "command_once('FlyWithLua/LuiGee/toggle')")
