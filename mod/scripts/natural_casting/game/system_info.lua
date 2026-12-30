-- What UEVR tells about the headset and its own settings, to compare the performance of two sessions.
local M = {}

local SETTINGS = {"VR_RenderingMethod", "VR_SyncedSequentialMethod", "VR_SynchronizationMode", "VR_NativeStereoFix",
    "VR_NativeStereoFixSamePass", "VR_GhostingFix", "OpenXR_ResolutionScale"}

-- UEVR versions differ in what they offer. What is missing is left out of the record.
local function ask(object, name, ...)
    local ok, answer = pcall(function(...) return object[name](...) end, ...)
    if ok then return answer end
end

function M.read()
    local vr, functions = uevr.params.vr, uevr.params.functions
    local info = {
        eyeWidth = ask(vr, "get_hmd_width"), eyeHeight = ask(vr, "get_hmd_height"), openxr = ask(vr, "is_openxr"),
        uevrTag = ask(functions, "get_tag_long"), uevrBuild = ask(functions, "get_build_date"),
    }
    for _, name in ipairs(SETTINGS) do
        info[name] = tostring(ask(vr, "get_mod_value", vr, name) or ""):match("^[^\0]+") -- UEVR ends it with a zero byte
    end
    return info
end

return M
