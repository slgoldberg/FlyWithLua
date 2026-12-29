#ifndef FWL_MODERN_XPLM_H_
#define FWL_MODERN_XPLM_H_

#include <lua.hpp>

namespace flywithlua {

// Registers dynamic XPLM 400-440+ Lua wrappers powered by ImgWindow/contrib/DynaXPLM
// plus native XPLMPlanes aircraft/AI/TCAS wrappers:
//   - Runtime helpers: XPLMHasSymbol, XPLMGetVersions
//   - XPLMDataAccess (400): XPLMCountDataRefs, XPLMGetDataRefsByIndex, XPLMGetDataRefInfo
//   - XPLMWeather (400/420/440): XPLMGetMETARForAirport, XPLMGetWeatherAtLocation + constants
//   - XPLMNavigation (410): all 13 XPLM*FMSFlightPlan* APIs + xplm_Fpl_* constants
//   - XPLMPlanes: XPLMCountAircraft, XPLMGetNthAircraftModel, XPLMAcquirePlanes,
//                 XPLMReleasePlanes, XPLMSetActiveAircraftCount, XPLMSetAircraftModel,
//                 XPLMDisableAIForPlane + XPLM_USER_AIRCRAFT
//   - XPLMUtilities (440): XPLMGetProLicenseStatus + xplm_ProLicense_* constants
//
// Zero load-time dependency on XPLM 400+ symbols (100% XP11 + XP12 single-binary safe).
void RegisterModernXPLMAPI(lua_State* L);

// Clears any Lua callback refs held by modern/planes XPLM wrappers before lua_close().
void ResetModernXPLMState(lua_State* L);

} // namespace flywithlua

#endif // FWL_MODERN_XPLM_H_
