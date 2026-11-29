local SORT = { none = 0, ascending = 1, descending = 2 }
local DISPLAY = { numeric = 1, seconds = 2, milliseconds = 3 }
local UPLOAD = { keep_best = 1, force = 2 }
local REQUEST = { global = 0, around_user = 1, friends = 2 }

return function(core, api)
  local leaderboards = {}

  local Board = {}
  Board.__index = Board

  local function board(handle, name)
    return setmetatable({ handle = handle, name = name }, Board)
  end

  local function ids()
    return core.native.CALLBACKS
  end

  local function found(name, callback)
    return function(result, err)
      if not result then
        callback(nil, err)
      elseif result.found == 0 then
        callback(nil, "leaderboard " .. name .. " was not found")
      else
        callback(board(result.board, name))
      end
    end
  end

  function leaderboards.find(name, callback)
    local lib, stats = api("user_stats")
    if not lib then
      callback(nil, "Steam is not running")
      return
    end
    local handle = lib.SteamAPI_ISteamUserStats_FindLeaderboard(stats, name)
    core.call(handle, "SucataSteamLeaderboardFound", ids().leaderboard_found, found(name, callback))
  end

  function leaderboards.find_or_create(name, options, callback)
    if type(options) == "function" then
      options, callback = nil, options
    end
    options = options or {}
    local lib, stats = api("user_stats")
    if not lib then
      callback(nil, "Steam is not running")
      return
    end
    local sort = SORT[options.sort or "descending"]
    local display = DISPLAY[options.display or "numeric"]
    if not sort or not display then
      error("find_or_create: sort must be none, ascending or descending and display numeric, seconds or milliseconds", 2)
    end
    local handle = lib.SteamAPI_ISteamUserStats_FindOrCreateLeaderboard(stats, name, sort, display)
    core.call(handle, "SucataSteamLeaderboardFound", ids().leaderboard_found, found(name, callback))
  end

  function Board:count()
    local lib, stats = api("user_stats")
    return lib and tonumber(lib.SteamAPI_ISteamUserStats_GetLeaderboardEntryCount(stats, self.handle)) or 0
  end

  function Board:upload(score, method, callback, details)
    if type(method) == "function" then
      method, callback, details = nil, method, callback
    end
    local lib, stats = api("user_stats")
    if not lib then
      if callback then
        callback(nil, "Steam is not running")
      end
      return
    end
    local upload = UPLOAD[method or "keep_best"]
    if not upload then
      error("upload: method must be keep_best or force", 2)
    end
    local count = details and #details or 0
    local buffer = nil
    if count > 0 then
      buffer = core.native.ffi.new("int32_t[?]", count, details)
    end
    local handle = lib.SteamAPI_ISteamUserStats_UploadLeaderboardScore(stats, self.handle, upload, score, buffer, count)
    core.call(handle, "SucataSteamScoreUploaded", ids().score_uploaded, function(result, err)
      if not callback then
        return
      end
      if not result then
        callback(nil, err)
      elseif result.success == 0 then
        callback(nil, "Steam did not accept the score")
      else
        callback({
          score = tonumber(result.score),
          changed = result.changed ~= 0,
          rank = result.rank_new,
          previous_rank = result.rank_previous,
        })
      end
    end)
  end

  function Board:entries(request, first, last, callback)
    if type(request) == "function" then
      request, first, last, callback = nil, nil, nil, request
    end
    local kind = REQUEST[request or "global"]
    if not kind then
      error("entries: request must be global, around_user or friends", 2)
    end
    if request == "around_user" then
      first, last = first or -5, last or 5
    else
      first, last = first or 1, last or 10
    end
    local lib, stats = api("user_stats")
    if not lib then
      callback(nil, "Steam is not running")
      return
    end
    local handle = lib.SteamAPI_ISteamUserStats_DownloadLeaderboardEntries(stats, self.handle, kind, first, last)
    core.call(handle, "SucataSteamScoresDownloaded", ids().scores_downloaded, function(result, err)
      if not result then
        callback(nil, err)
        return
      end
      local ffi = core.native.ffi
      local entry = ffi.new("SucataSteamLeaderboardEntry")
      local details = ffi.new("int32_t[64]")
      local list = {}
      for i = 0, result.count - 1 do
        if lib.SteamAPI_ISteamUserStats_GetDownloadedLeaderboardEntry(stats, result.entries, i, entry, details, 64) then
          local extra = {}
          for d = 0, math.min(entry.details, 64) - 1 do
            extra[#extra + 1] = details[d]
          end
          list[#list + 1] = {
            rank = entry.rank,
            score = entry.score,
            user = (tostring(entry.user):gsub("ULL$", "")),
            details = extra,
          }
        end
      end
      callback(list)
    end)
  end

  return leaderboards
end
