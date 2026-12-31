#pragma once

#ifndef FWL_IMGEE_BINDINGS_H
#define FWL_IMGEE_BINDINGS_H

extern "C" {
#include "lua.h"
#include "lualib.h"
#include "lauxlib.h"
}

#include <string>

namespace flywithlua {

void InitImGeeSupport(lua_State* L);
void UpdateImGeeMarkdownFonts();
void ClearImGeeMarkdownTextures();
void ClearPerScriptTooltipConfigs();

class ScopedMarkdownWindowBaseDir {
public:
    ScopedMarkdownWindowBaseDir(const char* auto_base_dir, const char* explicit_base_dir);
    ~ScopedMarkdownWindowBaseDir();
    ScopedMarkdownWindowBaseDir(const ScopedMarkdownWindowBaseDir&) = delete;
    ScopedMarkdownWindowBaseDir& operator=(const ScopedMarkdownWindowBaseDir&) = delete;
private:
    const char* m_prev_base_dir = nullptr;
};

// Isolates per-script imgui.TimedTooltip.Set*() overrides to that script's own
// windows so one Lua script can never hijack Developer Console, Macros Browser,
// or other scripts' tooltip settings.
class ScopedLuaScriptTooltipConfig {
public:
    explicit ScopedLuaScriptTooltipConfig(const std::string& owner_script_key);
    ~ScopedLuaScriptTooltipConfig();
    ScopedLuaScriptTooltipConfig(const ScopedLuaScriptTooltipConfig&) = delete;
    ScopedLuaScriptTooltipConfig& operator=(const ScopedLuaScriptTooltipConfig&) = delete;
private:
    std::string m_prev_script_key;
    const void* m_prev_default_cfg = nullptr;
    int         m_prev_font_policy = 0;
};

} // namespace flywithlua

#endif // FWL_IMGEE_BINDINGS_H
