---@meta steam

---Steamworks for Sucata games, through LuaJIT FFI. Every function is a safe no-op when Steam is not running.
---@class steam
---@field version string Addon version
local steam = {}

---@class steam.InitOptions
---@field app_id? integer Your Steam App ID. In sucata run it is passed to Steam, so steam_appid.txt is not needed
---@field restart_if_needed? boolean In a built game, relaunch through Steam when the game was opened outside it (default: false)
---@field library? string Path given to ffi.load (default: "native://steam_api")
---@field quiet? boolean Do not print warnings when Steam can't start (default: false)

---Load the Steamworks library and start Steam. Registers the addon so callbacks run every frame
---@param options? steam.InitOptions
---@return boolean ok
---@return string? err Why Steam could not start
function steam.init(options) end

---@return boolean available True after a successful steam.init
function steam.available() end

---Shut Steam down. Called automatically when the game closes
function steam.shutdown() end

---@alias steam.Event "overlay"|"stats_stored"|"achievement_stored"|"shutdown"

---Listen to a Steam event: overlay(active), stats_stored(success), achievement_stored(name, current, max), shutdown()
---@param event steam.Event
---@param callback function
---@return function callback
function steam.on(event, callback) end

---@param event steam.Event
---@param callback function
function steam.off(event, callback) end

---@return integer? app_id
function steam.app_id() end

---@return string? language Steam language of the game, such as "english" or "brazilian"
function steam.language() end

steam.user = {}

---@return string? name Persona name of the player
function steam.user.name() end

---@return string? id SteamID64 of the player
function steam.user.id() end

steam.achievements = {}

---Unlock an achievement by its API name. Stores the stats right away unless store is false
---@param name string
---@param store? boolean (default: true)
---@return boolean ok
function steam.achievements.unlock(name, store) end

---@param name string
---@return boolean unlocked
function steam.achievements.is_unlocked(name) end

---@param name string
---@param store? boolean (default: true)
---@return boolean ok
function steam.achievements.clear(name, store) end

---Show a progress notification for a progress-based achievement
---@param name string
---@param current integer
---@param max integer
---@return boolean ok
function steam.achievements.progress(name, current, max) end

---@return integer count
function steam.achievements.count() end

steam.stats = {}

---@param name string
---@return integer? value
function steam.stats.get_int(name) end

---@param name string
---@param value integer
---@return boolean ok
function steam.stats.set_int(name, value) end

---@param name string
---@return number? value
function steam.stats.get_float(name) end

---@param name string
---@param value number
---@return boolean ok
function steam.stats.set_float(name, value) end

---Upload changed stats and achievements
---@return boolean ok
function steam.stats.store() end

---@param achievements_too? boolean
---@return boolean ok
function steam.stats.reset(achievements_too) end

steam.cloud = {}

---@param name string
---@param data string
---@return boolean ok
function steam.cloud.write(name, data) end

---@param name string
---@return string? data
function steam.cloud.read(name) end

---@param name string
---@return boolean exists
function steam.cloud.exists(name) end

---@param name string
---@return integer size
function steam.cloud.size(name) end

---@param name string
---@return boolean ok
function steam.cloud.delete(name) end

steam.presence = {}

---Set a rich presence key, such as "steam_display" or "status"
---@param key string
---@param value? string|number nil removes the key
---@return boolean ok
function steam.presence.set(key, value) end

function steam.presence.clear() end

steam.overlay = {}

---@param dialog? "friends"|"community"|"players"|"settings"|"officialgamegroup"|"stats"|"achievements"
function steam.overlay.open(dialog) end

---@param url string
---@param modal? boolean
function steam.overlay.open_url(url, modal) end

---@return boolean enabled
function steam.overlay.enabled() end

steam.dlc = {}

---@param app_id integer
---@return boolean installed
function steam.dlc.installed(app_id) end

---@class steam.Leaderboard
---@field name string
local Leaderboard = {}

---@return integer count
function Leaderboard:count() end

---@class steam.UploadResult
---@field score integer
---@field changed boolean
---@field rank integer
---@field previous_rank integer

---Upload a score. method is "keep_best" (default) or "force"
---@param score integer
---@param method? "keep_best"|"force"
---@param callback? fun(result: steam.UploadResult?, err: string?)
---@param details? integer[]
function Leaderboard:upload(score, method, callback, details) end

---@class steam.LeaderboardEntry
---@field rank integer
---@field score integer
---@field user string SteamID64
---@field details integer[]

---Download entries. global and friends use ranks (default 1..10), around_user uses offsets (default -5..5)
---@param request? "global"|"around_user"|"friends"
---@param first? integer
---@param last? integer
---@param callback fun(entries: steam.LeaderboardEntry[]?, err: string?)
function Leaderboard:entries(request, first, last, callback) end

steam.leaderboards = {}

---@param name string
---@param callback fun(board: steam.Leaderboard?, err: string?)
function steam.leaderboards.find(name, callback) end

---@param name string
---@param options? { sort?: "none"|"ascending"|"descending", display?: "numeric"|"seconds"|"milliseconds" }
---@param callback fun(board: steam.Leaderboard?, err: string?)
function steam.leaderboards.find_or_create(name, options, callback) end

return steam
