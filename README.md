# sucata-steam

Steamworks for [Sucata](https://sucata.dev) games: achievements, stats, leaderboards, Steam Cloud, rich presence and the overlay, from Lua.

```lua
local steam = require("steam")

if steam.init({ app_id = 480 }) then
  print("Hello, " .. steam.user.name())
end

steam.achievements.unlock("ACH_WIN_ONE_GAME")
```

The addon talks to Valve's `steam_api` library through LuaJIT's FFI. It works on Windows, macOS and Linux. On the web, and whenever Steam isn't running, `steam.init` returns `false` and every other function does nothing, so the same code runs everywhere. `sucata build --target web` prints one `[web]` warning about the FFI in `native.lua`; it is expected, since the addon never loads the FFI on the web.

> [!IMPORTANT]
> **The Steamworks library is not included.** Valve's license doesn't let us redistribute `steam_api64.dll`, `libsteam_api.dylib` and `libsteam_api.so` in this repository. You download them from Steamworks and ship them with your game. The steps below show how.

## Setup

### 1. Add the addon

```bash
sucata add github:sucata-engine/sucata-steam
```

### 2. Download the Steamworks SDK

1. Sign in to Steamworks at [partner.steamgames.com](https://partner.steamgames.com) and download the SDK from [the SDK page](https://partner.steamgames.com/doc/sdk).
2. Unzip it. The libraries are in `sdk/redistributable_bin/`:

| Platform | File in the SDK |
|---|---|
| Windows (64-bit) | `redistributable_bin/win64/steam_api64.dll` |
| macOS | `redistributable_bin/osx/libsteam_api.dylib` |
| Linux (64-bit) | `redistributable_bin/linux64/libsteam_api.so` |

3. Copy them into your project, for example:

```text
my-game/
├── libs/steam/win64/steam_api64.dll
├── libs/steam/osx/libsteam_api.dylib
├── libs/steam/linux64/libsteam_api.so
├── main.lua
└── manifest.lua
```

Don't commit them to a public repository. Add `libs/steam/` to your `.gitignore` if your game's repository is public.

### 3. List them in `manifest.lua`

```lua
return {
  name = "my-game",

  addons = {
    steam = "github:sucata-engine/sucata-steam#^0.1.0",
  },

  native = {
    steam_api = {
      windows = "src://libs/steam/win64/steam_api64.dll",
      macos = "src://libs/steam/osx/libsteam_api.dylib",
      linux = "src://libs/steam/linux64/libsteam_api.so",
    },
  },
}
```

The addon loads the library with `ffi.load("native://steam_api")`. `sucata run` reads it from your project, and `sucata build` copies the right file **next to the executable** of each target (inside `Contents/MacOS` on macOS), which is where Steam expects it. If the library is missing, `steam.init` prints these same steps in the console.

### 4. Pick an App ID

Pass your App ID to `steam.init`. Until you have one, use `480`, Valve's public test app (Spacewar).

```lua
steam.init({ app_id = 480 })
```

While you develop, the Steam client must be running and logged in. With `sucata run` the addon hands the App ID to Steam for you, so you don't need a `steam_appid.txt`. If you prefer the file, put it in the project folder; `sucata build` never ships it.

In a built game, `restart_if_needed = true` relaunches the game through Steam when a player opens the executable directly:

```lua
steam.init({ app_id = 1234560, restart_if_needed = true })
```

## API

Every function below is safe to call before `steam.init` or when Steam isn't available: it returns `nil`, `false` or `0`. The addon registers itself with `sucata.use` and processes Steam's callbacks every frame, so there is nothing to call in your `tick`.

### Start and events

| Function | Description |
|---|---|
| `steam.init(options?) -> ok, err` | Loads the library and starts Steam. Options: `app_id`, `restart_if_needed`, `library` (default `"native://steam_api"`), `quiet` |
| `steam.available() -> boolean` | `true` after a successful `init` |
| `steam.shutdown()` | Shuts Steam down. Runs on its own when the game closes |
| `steam.on(event, fn)` / `steam.off(event, fn)` | Events: `overlay(active)`, `stats_stored(success)`, `achievement_stored(name, current, max)`, `shutdown()` |
| `steam.app_id()`, `steam.language()` | The running App ID and the game language set in Steam (`"english"`, `"brazilian"`...) |
| `steam.user.name()`, `steam.user.id()` | Persona name and SteamID64 (a string) |

```lua
steam.on("overlay", function(active)
  sucata.time.set_time_scale(active and 0 or 1)
end)
```

### Achievements and stats

Achievements and stats are created in the Steamworks app admin, then used by their API names.

| Function | Description |
|---|---|
| `steam.achievements.unlock(name, store?)` | Unlocks and, unless `store` is `false`, uploads right away so the overlay shows the notification |
| `steam.achievements.is_unlocked(name)` | |
| `steam.achievements.clear(name, store?)` | Locks it again, handy while testing |
| `steam.achievements.progress(name, current, max)` | Shows a progress notification |
| `steam.achievements.count()` | |
| `steam.stats.get_int(name)`, `set_int(name, value)` | |
| `steam.stats.get_float(name)`, `set_float(name, value)` | |
| `steam.stats.store()` | Uploads changed stats |
| `steam.stats.reset(achievements_too?)` | |

```lua
steam.stats.set_int("meteors_destroyed", state.destroyed)
if state.destroyed >= 100 then
  steam.achievements.unlock("ACH_100_METEORS")
end
```

### Leaderboards

Leaderboard calls are asynchronous: they take a callback that runs a few frames later.

```lua
steam.leaderboards.find_or_create("best_time", { sort = "ascending", display = "milliseconds" }, function(board, err)
  if not board then
    return print(err)
  end
  board:upload(state.time_ms, "keep_best", function(result)
    print("rank", result.rank, "new best", result.changed)
  end)
  board:entries("global", 1, 10, function(entries)
    for _, entry in ipairs(entries) do
      print(entry.rank, entry.user, entry.score)
    end
  end)
end)
```

| Function | Description |
|---|---|
| `steam.leaderboards.find(name, fn(board, err))` | |
| `steam.leaderboards.find_or_create(name, options?, fn(board, err))` | `sort`: `none`, `ascending`, `descending` (default). `display`: `numeric` (default), `seconds`, `milliseconds` |
| `board:upload(score, method?, fn(result, err)?, details?)` | `method`: `keep_best` (default) or `force`. `result` has `score`, `changed`, `rank`, `previous_rank` |
| `board:entries(request?, first?, last?, fn(entries, err))` | `request`: `global` (ranks, default 1 to 10), `around_user` (offsets, default -5 to 5) or `friends`. Each entry has `rank`, `score`, `user`, `details` |
| `board:count()` | Number of entries |

### Steam Cloud, rich presence, overlay and DLC

| Function | Description |
|---|---|
| `steam.cloud.write(name, data)`, `read(name)`, `exists(name)`, `size(name)`, `delete(name)` | Files in the player's Steam Cloud. Enable Steam Cloud in the app admin first |
| `steam.presence.set(key, value)`, `steam.presence.clear()` | Rich presence, such as `steam_display` with a localization token |
| `steam.overlay.open(dialog?)` | `"friends"`, `"achievements"`, `"stats"`, `"settings"`... |
| `steam.overlay.open_url(url, modal?)` | Opens a page in the overlay browser |
| `steam.overlay.enabled()` | |
| `steam.dlc.installed(app_id)` | |

## Example

`example/` is a small game that unlocks an achievement, opens the overlay and uploads a score with the Spacewar app. Copy the three libraries into `example/libs/steam/` as described above, open Steam, then:

```bash
cd example
sucata run main.lua
```

## How it works

- `native.lua` declares the flat Steamworks API (`steam_api_flat.h`) with `ffi.cdef`. Interface accessors change version between SDK releases (`SteamAPI_SteamUserStats_v012`, `v013`...), so the addon tries the known versions from newest to oldest. Callback structs follow Valve's packing: 8 bytes on Windows, 4 on macOS and Linux.
- Steam is started with `SteamAPI_InitFlat`, falling back to `SteamAPI_InitSafe` and `SteamAPI_Init` on older SDKs.
- Callbacks use manual dispatch (`SteamAPI_ManualDispatch_*`), which needs no C++ classes. The addon's `tick` drains them every frame and turns them into `steam.on` events and leaderboard callbacks.

## Tests

`test/` has a mock `steam_api` written in C that implements the functions the addon uses, and a LuaJIT script that runs the addon against it:

```bash
LUAJIT=luajit ./test/run.sh
```

Test against the real Steam client with the example before a release.

## License

MIT for this addon. The Steamworks SDK and its libraries are Valve's and are covered by the [Steamworks SDK Access Agreement](https://partner.steamgames.com/documentation/sdk_access_agreement).
