local ffi = require("ffi")

local pack = ffi.os == "Windows" and 8 or 4

ffi.cdef([[
typedef int32_t HSteamPipe;
typedef int32_t HSteamUser;
typedef uint64_t SteamAPICall_t;
typedef uint64_t SteamLeaderboard_t;
typedef uint64_t SteamLeaderboardEntries_t;
typedef struct ISteamUserStats ISteamUserStats;
typedef struct ISteamUser ISteamUser;
typedef struct ISteamFriends ISteamFriends;
typedef struct ISteamUtils ISteamUtils;
typedef struct ISteamApps ISteamApps;
typedef struct ISteamRemoteStorage ISteamRemoteStorage;

int SteamAPI_InitFlat(char *err);
bool SteamAPI_InitSafe(void);
bool SteamAPI_Init(void);
void SteamAPI_Shutdown(void);
bool SteamAPI_IsSteamRunning(void);
bool SteamAPI_RestartAppIfNecessary(uint32_t app_id);
HSteamPipe SteamAPI_GetHSteamPipe(void);
HSteamUser SteamAPI_GetHSteamUser(void);

void SteamAPI_ManualDispatch_Init(void);
void SteamAPI_ManualDispatch_RunFrame(HSteamPipe pipe);
bool SteamAPI_ManualDispatch_GetNextCallback(HSteamPipe pipe, void *msg);
void SteamAPI_ManualDispatch_FreeLastCallback(HSteamPipe pipe);
bool SteamAPI_ManualDispatch_GetAPICallResult(HSteamPipe pipe, SteamAPICall_t call, void *result, int size, int expected, bool *failed);

uint64_t SteamAPI_ISteamUser_GetSteamID(ISteamUser *self);

const char *SteamAPI_ISteamFriends_GetPersonaName(ISteamFriends *self);
void SteamAPI_ISteamFriends_ActivateGameOverlay(ISteamFriends *self, const char *dialog);
void SteamAPI_ISteamFriends_ActivateGameOverlayToWebPage(ISteamFriends *self, const char *url, int mode);
bool SteamAPI_ISteamFriends_SetRichPresence(ISteamFriends *self, const char *key, const char *value);
void SteamAPI_ISteamFriends_ClearRichPresence(ISteamFriends *self);

bool SteamAPI_ISteamUtils_IsOverlayEnabled(ISteamUtils *self);
uint32_t SteamAPI_ISteamUtils_GetAppID(ISteamUtils *self);

const char *SteamAPI_ISteamApps_GetCurrentGameLanguage(ISteamApps *self);
bool SteamAPI_ISteamApps_BIsDlcInstalled(ISteamApps *self, uint32_t app_id);

bool SteamAPI_ISteamUserStats_SetAchievement(ISteamUserStats *self, const char *name);
bool SteamAPI_ISteamUserStats_GetAchievement(ISteamUserStats *self, const char *name, bool *achieved);
bool SteamAPI_ISteamUserStats_ClearAchievement(ISteamUserStats *self, const char *name);
bool SteamAPI_ISteamUserStats_IndicateAchievementProgress(ISteamUserStats *self, const char *name, uint32_t current, uint32_t max);
uint32_t SteamAPI_ISteamUserStats_GetNumAchievements(ISteamUserStats *self);
bool SteamAPI_ISteamUserStats_StoreStats(ISteamUserStats *self);
bool SteamAPI_ISteamUserStats_ResetAllStats(ISteamUserStats *self, bool achievements_too);
bool SteamAPI_ISteamUserStats_SetStatInt32(ISteamUserStats *self, const char *name, int32_t value);
bool SteamAPI_ISteamUserStats_GetStatInt32(ISteamUserStats *self, const char *name, int32_t *value);
bool SteamAPI_ISteamUserStats_SetStatFloat(ISteamUserStats *self, const char *name, float value);
bool SteamAPI_ISteamUserStats_GetStatFloat(ISteamUserStats *self, const char *name, float *value);
SteamAPICall_t SteamAPI_ISteamUserStats_FindLeaderboard(ISteamUserStats *self, const char *name);
SteamAPICall_t SteamAPI_ISteamUserStats_FindOrCreateLeaderboard(ISteamUserStats *self, const char *name, int sort, int display);
int SteamAPI_ISteamUserStats_GetLeaderboardEntryCount(ISteamUserStats *self, SteamLeaderboard_t board);
SteamAPICall_t SteamAPI_ISteamUserStats_UploadLeaderboardScore(ISteamUserStats *self, SteamLeaderboard_t board, int method, int32_t score, const int32_t *details, int count);
SteamAPICall_t SteamAPI_ISteamUserStats_DownloadLeaderboardEntries(ISteamUserStats *self, SteamLeaderboard_t board, int request, int start, int finish);

bool SteamAPI_ISteamRemoteStorage_FileWrite(ISteamRemoteStorage *self, const char *name, const void *data, int32_t size);
int32_t SteamAPI_ISteamRemoteStorage_FileRead(ISteamRemoteStorage *self, const char *name, void *data, int32_t size);
int32_t SteamAPI_ISteamRemoteStorage_GetFileSize(ISteamRemoteStorage *self, const char *name);
bool SteamAPI_ISteamRemoteStorage_FileExists(ISteamRemoteStorage *self, const char *name);
bool SteamAPI_ISteamRemoteStorage_FileDelete(ISteamRemoteStorage *self, const char *name);
]])

ffi.cdef(string.format([[
#pragma pack(push, %d)
typedef struct {
  HSteamUser user;
  int id;
  uint8_t *param;
  int size;
} SucataSteamCallbackMsg;

typedef struct {
  SteamAPICall_t call;
  int id;
  uint32_t size;
} SucataSteamCallCompleted;

typedef struct {
  uint8_t active;
  uint8_t user_initiated;
  uint32_t app_id;
} SucataSteamOverlayActivated;

typedef struct {
  uint64_t game_id;
  int result;
} SucataSteamUserStatsStored;

typedef struct {
  uint64_t game_id;
  bool group_achievement;
  char name[128];
  uint32_t current;
  uint32_t max;
} SucataSteamAchievementStored;

typedef struct {
  SteamLeaderboard_t board;
  uint8_t found;
} SucataSteamLeaderboardFound;

typedef struct {
  SteamLeaderboard_t board;
  SteamLeaderboardEntries_t entries;
  int count;
} SucataSteamScoresDownloaded;

typedef struct {
  uint8_t success;
  SteamLeaderboard_t board;
  int32_t score;
  uint8_t changed;
  int rank_new;
  int rank_previous;
} SucataSteamScoreUploaded;

typedef struct {
  uint64_t user;
  int32_t rank;
  int32_t score;
  int32_t details;
  uint64_t ugc;
} SucataSteamLeaderboardEntry;
#pragma pack(pop)
]], pack))

ffi.cdef([[
bool SteamAPI_ISteamUserStats_GetDownloadedLeaderboardEntry(ISteamUserStats *self, SteamLeaderboardEntries_t entries, int index, SucataSteamLeaderboardEntry *entry, int32_t *details, int max);
]])

local CALLBACKS = {
  call_completed = 703,
  shutdown = 704,
  overlay = 331,
  stats_received = 1101,
  stats_stored = 1102,
  achievement_stored = 1103,
  leaderboard_found = 1104,
  scores_downloaded = 1105,
  score_uploaded = 1106,
}

local INTERFACES = {
  user_stats = { "SteamAPI_SteamUserStats_v013", "SteamAPI_SteamUserStats_v012", "SteamAPI_SteamUserStats_v011" },
  user = { "SteamAPI_SteamUser_v023", "SteamAPI_SteamUser_v022", "SteamAPI_SteamUser_v021" },
  friends = { "SteamAPI_SteamFriends_v018", "SteamAPI_SteamFriends_v017" },
  utils = { "SteamAPI_SteamUtils_v011", "SteamAPI_SteamUtils_v010" },
  apps = { "SteamAPI_SteamApps_v009", "SteamAPI_SteamApps_v008" },
  remote_storage = { "SteamAPI_SteamRemoteStorage_v016", "SteamAPI_SteamRemoteStorage_v014" },
}

local TYPES = {
  user_stats = "ISteamUserStats",
  user = "ISteamUser",
  friends = "ISteamFriends",
  utils = "ISteamUtils",
  apps = "ISteamApps",
  remote_storage = "ISteamRemoteStorage",
}

local declared = {}

local function has_symbol(lib, name)
  local ok = pcall(function()
    return lib[name]
  end)
  return ok
end

local function interface(lib, key)
  for _, symbol in ipairs(INTERFACES[key]) do
    if not declared[symbol] then
      ffi.cdef(string.format("%s *%s(void);", TYPES[key], symbol))
      declared[symbol] = true
    end
    if has_symbol(lib, symbol) then
      local pointer = lib[symbol]()
      if pointer ~= nil then
        return pointer, symbol
      end
    end
  end
  return nil
end

return {
  ffi = ffi,
  CALLBACKS = CALLBACKS,
  has_symbol = has_symbol,
  interface = interface,
}
