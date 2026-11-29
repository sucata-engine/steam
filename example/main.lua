local steam = require("steam")

local ok, err = steam.init({ app_id = 480 })
local lines = {}
local board = nil

local function log(text)
  table.insert(lines, 1, text)
  if #lines > 8 then
    table.remove(lines)
  end
end

if ok then
  log("Hello, " .. tostring(steam.user.name()) .. " (" .. tostring(steam.user.id()) .. ")")
  steam.on("overlay", function(active)
    log(active and "Overlay opened" or "Overlay closed")
  end)
  steam.on("achievement_stored", function(name)
    log("Achievement stored: " .. name)
  end)
  steam.leaderboards.find_or_create("Feet Traveled", { sort = "descending" }, function(found, reason)
    board = found
    log(found and "Leaderboard ready" or ("Leaderboard: " .. tostring(reason)))
  end)
else
  log("Steam is off: " .. tostring(err))
end

return {
  tick = function()
    if sucata.input.is_pressed("a") then
      log(steam.achievements.unlock("ACH_WIN_ONE_GAME") and "Unlocked ACH_WIN_ONE_GAME" or "Could not unlock")
    end
    if sucata.input.is_pressed("o") then
      steam.overlay.open("achievements")
    end
    if sucata.input.is_pressed("u") and board then
      board:upload(math.random(1, 1000), "force", function(result, reason)
        log(result and ("Score " .. result.score .. ", rank " .. result.rank) or tostring(reason))
      end)
    end
  end,

  draw = function()
    local g = sucata.graphic
    g.text("A: unlock achievement   O: open overlay   U: upload score", 20, 20, 18, 1)
    for i, text in ipairs(lines) do
      g.text(text, 20, 60 + (i - 1) * 26, 18, 1)
    end
  end,
}
