local root = arg[1]
local library = arg[2]

package.path = root .. "/?.lua;" .. package.path
table.insert(package.loaders or package.searchers, 2, function(name)
  local rest = name:match("^steam%.(.+)$")
  local file = name == "steam" and root .. "/init.lua" or rest and root .. "/" .. rest:gsub("%.", "/") .. ".lua"
  if file then
    local chunk, err = loadfile(file)
    if not chunk then
      error(err)
    end
    return chunk
  end
end)

local units = {}
local quit = false
sucata = {
  debug = true,
  meta = { OS = "linux" },
  filesystem = { exists = function() return false end },
  window = { quit = function() quit = true end },
  use = function(unit) units[#units + 1] = unit end,
}

local passed, failed = 0, 0
local function check(name, ok)
  if ok then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL " .. name)
  end
end

local steam = require("steam")

check("not available before init", not steam.available())
check("calls are no-ops before init", steam.achievements.unlock("A") == false and steam.user.name() == nil)

local missing_ok, missing_err = steam.init({ library = root .. "/does-not-exist.so", quiet = true })
check("missing library fails", not missing_ok and missing_err:find("Steamworks library not found", 1, true) ~= nil)

local ok, err = steam.init({ library = library, app_id = 480 })
check("init: " .. tostring(err), ok)
check("registered as addon", units[1] == steam)
check("available", steam.available())
check("app id from SteamAppId", steam.app_id() == 480)
check("user name", steam.user.name() == "Gump")
check("user id", steam.user.id() == "76561198000000001")
check("language", steam.language() == "brazilian")
check("dlc", steam.dlc.installed(1234) and not steam.dlc.installed(1))

local stored, achieved, overlay = nil, {}, nil
steam.on("stats_stored", function(success) stored = success end)
steam.on("achievement_stored", function(name, current, max) achieved[#achieved + 1] = name .. ":" .. current .. "/" .. max end)
steam.on("overlay", function(active) overlay = active end)

check("unlock", steam.achievements.unlock("ACH_WIN"))
check("unlock missing", not steam.achievements.unlock("MISSING"))
check("is unlocked", steam.achievements.is_unlocked("ACH_WIN") and not steam.achievements.is_unlocked("OTHER"))
check("progress", steam.achievements.progress("ACH_100", 30, 100))
check("count", steam.achievements.count() == 12)
steam.tick()
check("stats_stored event", stored == true)
check("achievement events", achieved[1] == "ACH_WIN:0/0" and achieved[2] == "ACH_100:30/100")
check("clear", steam.achievements.clear("ACH_WIN") and not steam.achievements.is_unlocked("ACH_WIN"))

check("set int", steam.stats.set_int("kills", 10))
check("get int", steam.stats.get_int("kills") == 10)
check("get unknown int", steam.stats.get_int("nope") == nil)
check("get float", steam.stats.get_float("time") == 1.5)
check("store", steam.stats.store())

check("cloud write", steam.cloud.write("save.json", '{"level":3}'))
check("cloud read", steam.cloud.read("save.json") == '{"level":3}')
check("cloud exists/size", steam.cloud.exists("save.json") and steam.cloud.size("save.json") == 11)
check("cloud read missing", steam.cloud.read("other") == nil)
check("cloud delete", steam.cloud.delete("save.json") and not steam.cloud.exists("save.json"))

check("presence", steam.presence.set("status", "Fase 3"))
check("overlay enabled", steam.overlay.enabled())
steam.overlay.open("achievements")
steam.tick()
check("overlay event", overlay == true)

local board, uploaded, entries, missing_board, missing_reason
steam.leaderboards.find("best_time", function(b, e) board = b end)
steam.leaderboards.find("missing", function(b, e) missing_board, missing_reason = b, e end)
steam.tick()
check("find leaderboard", board ~= nil and board.name == "best_time")
check("missing leaderboard", missing_board == nil and missing_reason:find("not found", 1, true) ~= nil)
check("entry count", board:count() == 42)

board:upload(90, "keep_best", function(result, e) uploaded = result end, { 1, 2 })
board:entries("global", 1, 10, function(list) entries = list end)
steam.tick()
check("upload", uploaded and uploaded.score == 90 and uploaded.changed and uploaded.rank == 7 and uploaded.previous_rank == 9)
check("entries", entries and #entries == 3 and entries[1].rank == 1 and entries[1].score == 100 and entries[3].score == 80)
check("entry user and details", entries and entries[2].user == "76561190000000001" and entries[2].details[1] == 2)

local created
steam.leaderboards.find_or_create("speedrun", { sort = "ascending", display = "milliseconds" }, function(b) created = b end)
steam.tick()
check("find_or_create", created ~= nil and created.name == "speedrun")

local broken = 0
steam.on("overlay", function() error("boom") end)
sucata._runtime = { report = function() broken = broken + 1 end }
steam.overlay.open()
steam.tick()
check("listener errors are reported, not raised", broken == 1)

steam.free()
check("shutdown", not steam.available() and steam.user.name() == nil)

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
