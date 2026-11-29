local steam = { name = "steam", order = -1500, version = "0.1.0" }

local LIBRARY_HELP = [[
Steamworks library not found. It is not shipped with this addon, because Valve's license does not allow redistributing it:
  1. Download the Steamworks SDK from https://partner.steamgames.com/doc/sdk (needs a Steamworks account).
  2. Copy sdk/redistributable_bin/win64/steam_api64.dll, osx/libsteam_api.dylib and linux64/libsteam_api.so into your project, for example into libs/steam/.
  3. List them in manifest.lua so sucata build copies them next to the executable:
     native = {
       steam_api = {
         windows = "src://libs/steam/win64/steam_api64.dll",
         macos = "src://libs/steam/osx/libsteam_api.dylib",
         linux = "src://libs/steam/linux64/libsteam_api.so",
       },
     },
See https://github.com/sucata-engine/sucata-steam#setup]]

local APP_ID_FILE = string.format("%s://%s", "src", "steam_appid.txt")

local INIT_ERRORS = {
  [1] = "Steam failed to initialize",
  [2] = "the Steam client is not running",
  [3] = "the Steam client is older than the Steamworks SDK in use",
}

local core = {
  lib = nil,
  pipe = 0,
  interfaces = {},
  pending = {},
  listeners = {},
  native = nil,
}
steam._core = core

local function warn(message)
  io.write("\27[33m[steam] " .. message .. "\27[0m\n")
end

local function report(where, err)
  local runtime = sucata._runtime
  if runtime and runtime.report then
    runtime.report("[steam][" .. where .. "]", err)
  else
    warn(where .. ": " .. tostring(err))
  end
end

local function emit(event, ...)
  local list = core.listeners[event]
  if not list then
    return
  end
  for i = 1, #list do
    local ok, err = xpcall(list[i], debug.traceback, ...)
    if not ok then
      report(event, err)
    end
  end
end

function core.call(handle, ctype, id, callback)
  if not core.lib or handle == 0 then
    if callback then
      callback(nil, "the request could not be sent to Steam")
    end
    return false
  end
  core.pending[tostring(handle)] = { ctype = ctype, id = id, callback = callback }
  return true
end

local function complete(handle)
  local key = tostring(handle)
  local entry = core.pending[key]
  if not entry then
    return
  end
  core.pending[key] = nil
  local ffi = core.native.ffi
  local result = ffi.new(entry.ctype)
  local failed = ffi.new("bool[1]")
  local ok = core.lib.SteamAPI_ManualDispatch_GetAPICallResult(core.pipe, handle, result, ffi.sizeof(entry.ctype), entry.id, failed)
  if not entry.callback then
    return
  end
  local value, err = result, nil
  if not ok or failed[0] then
    value, err = nil, "Steam did not answer the request"
  end
  local success, problem = xpcall(entry.callback, debug.traceback, value, err)
  if not success then
    report("callback", problem)
  end
end

local function dispatch(id, param)
  local ffi = core.native.ffi
  local CALLBACKS = core.native.CALLBACKS
  if id == CALLBACKS.call_completed then
    complete(ffi.cast("SucataSteamCallCompleted *", param).call)
  elseif id == CALLBACKS.overlay then
    emit("overlay", ffi.cast("SucataSteamOverlayActivated *", param).active ~= 0)
  elseif id == CALLBACKS.stats_stored then
    emit("stats_stored", ffi.cast("SucataSteamUserStatsStored *", param).result == 1)
  elseif id == CALLBACKS.achievement_stored then
    local stored = ffi.cast("SucataSteamAchievementStored *", param)
    emit("achievement_stored", ffi.string(stored.name), stored.current, stored.max)
  elseif id == CALLBACKS.shutdown then
    emit("shutdown")
  end
end

local function set_app_id_env(ffi, app_id)
  local value = tostring(app_id)
  if ffi.os == "Windows" then
    pcall(ffi.cdef, "int _putenv_s(const char *name, const char *value);")
    pcall(function()
      ffi.C._putenv_s("SteamAppId", value)
      ffi.C._putenv_s("SteamGameId", value)
    end)
  else
    pcall(ffi.cdef, "int setenv(const char *name, const char *value, int overwrite);")
    pcall(function()
      ffi.C.setenv("SteamAppId", value, 1)
      ffi.C.setenv("SteamGameId", value, 1)
    end)
  end
end

local function start_api(native, lib)
  local ffi = native.ffi
  if native.has_symbol(lib, "SteamAPI_InitFlat") then
    local message = ffi.new("char[1024]")
    local result = lib.SteamAPI_InitFlat(message)
    if result ~= 0 then
      local text = ffi.string(message)
      return false, text ~= "" and text or INIT_ERRORS[result] or ("error " .. tostring(result))
    end
    return true
  end
  local init = native.has_symbol(lib, "SteamAPI_InitSafe") and lib.SteamAPI_InitSafe or lib.SteamAPI_Init
  if not init() then
    return false, INIT_ERRORS[1] .. " (is Steam running and does the account own the app?)"
  end
  return true
end

local function fail(reason, quiet)
  if not quiet then
    warn(reason)
  end
  return false, reason
end

function steam.init(options)
  options = options or {}
  if core.lib then
    return true
  end
  if sucata.meta and sucata.meta.OS == "web" then
    return false, "Steam is not available on the web"
  end

  local loaded, native = pcall(function()
    return require("steam.native")
  end)
  if not loaded then
    return fail("could not set up the FFI bindings: " .. tostring(native), options.quiet)
  end
  core.native = native

  local ok, lib = pcall(native.ffi.load, options.library or "native://steam_api")
  if not ok then
    return fail(LIBRARY_HELP .. "\n(" .. tostring(lib) .. ")", options.quiet)
  end

  if options.app_id then
    if sucata.debug then
      set_app_id_env(native.ffi, options.app_id)
    elseif options.restart_if_needed and lib.SteamAPI_RestartAppIfNecessary(options.app_id) then
      sucata.window.quit()
      return false, "restarting the game through Steam"
    end
  elseif sucata.debug and not sucata.filesystem.exists(APP_ID_FILE) then
    warn("no app_id: pass steam.init({ app_id = ... }) or create steam_appid.txt in the project folder while developing")
  end

  local started, err = start_api(native, lib)
  if not started then
    return fail("could not start Steam: " .. tostring(err), options.quiet)
  end

  core.lib = lib
  lib.SteamAPI_ManualDispatch_Init()
  core.pipe = lib.SteamAPI_GetHSteamPipe()
  core.msg = native.ffi.new("SucataSteamCallbackMsg")
  for key in pairs({ user_stats = 1, user = 1, friends = 1, utils = 1, apps = 1, remote_storage = 1 }) do
    core.interfaces[key] = native.interface(lib, key)
  end

  sucata.use(steam)
  return true
end

function steam.available()
  return core.lib ~= nil
end

function steam.shutdown()
  if not core.lib then
    return
  end
  core.lib.SteamAPI_Shutdown()
  core.lib = nil
  core.interfaces = {}
  core.pending = {}
end

function steam.tick()
  local lib = core.lib
  if not lib then
    return
  end
  lib.SteamAPI_ManualDispatch_RunFrame(core.pipe)
  local msg = core.msg
  while core.lib and lib.SteamAPI_ManualDispatch_GetNextCallback(core.pipe, msg) do
    local ok, err = pcall(dispatch, msg.id, msg.param)
    lib.SteamAPI_ManualDispatch_FreeLastCallback(core.pipe)
    if not ok then
      report("dispatch", err)
    end
  end
end

function steam.free()
  steam.shutdown()
end

function steam.on(event, callback)
  if type(callback) ~= "function" then
    error("steam.on: callback must be a function", 2)
  end
  local list = core.listeners[event]
  if not list then
    list = {}
    core.listeners[event] = list
  end
  list[#list + 1] = callback
  return callback
end

function steam.off(event, callback)
  local list = core.listeners[event]
  if not list then
    return
  end
  for i = #list, 1, -1 do
    if list[i] == callback then
      table.remove(list, i)
    end
  end
end

local function api(key)
  local pointer = core.interfaces[key]
  if core.lib and pointer ~= nil then
    return core.lib, pointer
  end
end

local function steam_string(pointer)
  if pointer == nil then
    return nil
  end
  return core.native.ffi.string(pointer)
end

function steam.app_id()
  local lib, utils = api("utils")
  if lib then
    return tonumber(lib.SteamAPI_ISteamUtils_GetAppID(utils))
  end
end

function steam.language()
  local lib, apps = api("apps")
  if lib then
    return steam_string(lib.SteamAPI_ISteamApps_GetCurrentGameLanguage(apps))
  end
end

steam.user = {}

function steam.user.name()
  local lib, friends = api("friends")
  if lib then
    return steam_string(lib.SteamAPI_ISteamFriends_GetPersonaName(friends))
  end
end

function steam.user.id()
  local lib, user = api("user")
  if lib then
    return (tostring(lib.SteamAPI_ISteamUser_GetSteamID(user)):gsub("ULL$", ""))
  end
end

steam.achievements = {}

function steam.achievements.unlock(name, store)
  local lib, stats = api("user_stats")
  if not lib or not lib.SteamAPI_ISteamUserStats_SetAchievement(stats, name) then
    return false
  end
  if store ~= false then
    lib.SteamAPI_ISteamUserStats_StoreStats(stats)
  end
  return true
end

function steam.achievements.is_unlocked(name)
  local lib, stats = api("user_stats")
  if not lib then
    return false
  end
  local achieved = core.native.ffi.new("bool[1]")
  return lib.SteamAPI_ISteamUserStats_GetAchievement(stats, name, achieved) and achieved[0] or false
end

function steam.achievements.clear(name, store)
  local lib, stats = api("user_stats")
  if not lib or not lib.SteamAPI_ISteamUserStats_ClearAchievement(stats, name) then
    return false
  end
  if store ~= false then
    lib.SteamAPI_ISteamUserStats_StoreStats(stats)
  end
  return true
end

function steam.achievements.progress(name, current, max)
  local lib, stats = api("user_stats")
  return lib and lib.SteamAPI_ISteamUserStats_IndicateAchievementProgress(stats, name, current, max) or false
end

function steam.achievements.count()
  local lib, stats = api("user_stats")
  return lib and tonumber(lib.SteamAPI_ISteamUserStats_GetNumAchievements(stats)) or 0
end

steam.stats = {}

function steam.stats.get_int(name)
  local lib, stats = api("user_stats")
  if not lib then
    return nil
  end
  local value = core.native.ffi.new("int32_t[1]")
  if lib.SteamAPI_ISteamUserStats_GetStatInt32(stats, name, value) then
    return tonumber(value[0])
  end
end

function steam.stats.set_int(name, value)
  local lib, stats = api("user_stats")
  return lib and lib.SteamAPI_ISteamUserStats_SetStatInt32(stats, name, value) or false
end

function steam.stats.get_float(name)
  local lib, stats = api("user_stats")
  if not lib then
    return nil
  end
  local value = core.native.ffi.new("float[1]")
  if lib.SteamAPI_ISteamUserStats_GetStatFloat(stats, name, value) then
    return tonumber(value[0])
  end
end

function steam.stats.set_float(name, value)
  local lib, stats = api("user_stats")
  return lib and lib.SteamAPI_ISteamUserStats_SetStatFloat(stats, name, value) or false
end

function steam.stats.store()
  local lib, stats = api("user_stats")
  return lib and lib.SteamAPI_ISteamUserStats_StoreStats(stats) or false
end

function steam.stats.reset(achievements_too)
  local lib, stats = api("user_stats")
  return lib and lib.SteamAPI_ISteamUserStats_ResetAllStats(stats, achievements_too == true) or false
end

steam.cloud = {}

function steam.cloud.write(name, data)
  local lib, storage = api("remote_storage")
  if not lib then
    return false
  end
  data = tostring(data)
  return lib.SteamAPI_ISteamRemoteStorage_FileWrite(storage, name, data, #data)
end

function steam.cloud.read(name)
  local lib, storage = api("remote_storage")
  if not lib or not lib.SteamAPI_ISteamRemoteStorage_FileExists(storage, name) then
    return nil
  end
  local size = lib.SteamAPI_ISteamRemoteStorage_GetFileSize(storage, name)
  if size <= 0 then
    return ""
  end
  local buffer = core.native.ffi.new("uint8_t[?]", size)
  local read = lib.SteamAPI_ISteamRemoteStorage_FileRead(storage, name, buffer, size)
  return core.native.ffi.string(buffer, read)
end

function steam.cloud.exists(name)
  local lib, storage = api("remote_storage")
  return lib and lib.SteamAPI_ISteamRemoteStorage_FileExists(storage, name) or false
end

function steam.cloud.size(name)
  local lib, storage = api("remote_storage")
  return lib and tonumber(lib.SteamAPI_ISteamRemoteStorage_GetFileSize(storage, name)) or 0
end

function steam.cloud.delete(name)
  local lib, storage = api("remote_storage")
  return lib and lib.SteamAPI_ISteamRemoteStorage_FileDelete(storage, name) or false
end

steam.presence = {}

function steam.presence.set(key, value)
  local lib, friends = api("friends")
  return lib and lib.SteamAPI_ISteamFriends_SetRichPresence(friends, key, value ~= nil and tostring(value) or nil) or false
end

function steam.presence.clear()
  local lib, friends = api("friends")
  if lib then
    lib.SteamAPI_ISteamFriends_ClearRichPresence(friends)
  end
end

steam.overlay = {}

function steam.overlay.open(dialog)
  local lib, friends = api("friends")
  if lib then
    lib.SteamAPI_ISteamFriends_ActivateGameOverlay(friends, dialog or "")
  end
end

function steam.overlay.open_url(url, modal)
  local lib, friends = api("friends")
  if lib then
    lib.SteamAPI_ISteamFriends_ActivateGameOverlayToWebPage(friends, url, modal and 1 or 0)
  end
end

function steam.overlay.enabled()
  local lib, utils = api("utils")
  return lib and lib.SteamAPI_ISteamUtils_IsOverlayEnabled(utils) or false
end

steam.dlc = {}

function steam.dlc.installed(app_id)
  local lib, apps = api("apps")
  return lib and lib.SteamAPI_ISteamApps_BIsDlcInstalled(apps, app_id) or false
end

steam.leaderboards = require("steam.leaderboards")(core, api)

return steam
