#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#define API __declspec(dllexport)
#pragma pack(push, 8)
#else
#define API __attribute__((visibility("default")))
#pragma pack(push, 4)
#endif
typedef struct { int32_t user; int id; uint8_t *param; int size; } CallbackMsg_t;
typedef struct { uint64_t call; int id; uint32_t size; } SteamAPICallCompleted_t;
typedef struct { uint8_t active; uint8_t user_initiated; uint32_t app_id; uint32_t pid; } GameOverlayActivated_t;
typedef struct { uint64_t board; uint8_t found; } LeaderboardFindResult_t;
typedef struct { uint64_t board; uint64_t entries; int count; } LeaderboardScoresDownloaded_t;
typedef struct { uint8_t success; uint64_t board; int32_t score; uint8_t changed; int rank_new; int rank_previous; } LeaderboardScoreUploaded_t;
typedef struct { uint64_t user; int32_t rank; int32_t score; int32_t details; uint64_t ugc; } LeaderboardEntry_t;
typedef struct { uint64_t game; int result; } UserStatsStored_t;
typedef struct { uint64_t game; bool group; char name[128]; uint32_t current; uint32_t max; } UserAchievementStored_t;
#pragma pack(pop)

typedef struct { int id; uint8_t data[256]; int size; } Event;
typedef struct { uint64_t call; int id; uint8_t data[256]; int size; } Pending;

static Event events[64];
static int event_count = 0;
static Event current;
static Pending pending[64];
static int pending_count = 0;
static uint64_t next_call = 100;
static int dummy = 1;
static bool running = false;

static char unlocked[16][128];
static int unlocked_count = 0;
static char last_unlocked[128];
static int32_t stat_ints[8];
static char stat_names[8][128];
static int stat_count = 0;
static char cloud_name[128];
static uint8_t cloud_data[4096];
static int cloud_size = -1;
static int32_t best_score = 0;

static void push_event(int id, const void *data, int size) {
	if (event_count >= 64) return;
	events[event_count].id = id;
	memcpy(events[event_count].data, data, size);
	events[event_count].size = size;
	event_count++;
}

static uint64_t push_call(int id, const void *data, int size) {
	uint64_t call = next_call++;
	pending[pending_count].call = call;
	pending[pending_count].id = id;
	memcpy(pending[pending_count].data, data, size);
	pending[pending_count].size = size;
	pending_count++;
	SteamAPICallCompleted_t done = { call, id, (uint32_t)size };
	push_event(703, &done, sizeof done);
	return call;
}

API int SteamAPI_InitFlat(char *err) {
	if (getenv("MOCK_STEAM_FAIL")) {
		strcpy(err, "mock: Steam is not running");
		return 2;
	}
	running = true;
	return 0;
}
API void SteamAPI_Shutdown(void) { running = false; }
API bool SteamAPI_IsSteamRunning(void) { return running; }
API bool SteamAPI_RestartAppIfNecessary(uint32_t app_id) { (void)app_id; return false; }
API int32_t SteamAPI_GetHSteamPipe(void) { return 1; }
API int32_t SteamAPI_GetHSteamUser(void) { return 1; }

API void SteamAPI_ManualDispatch_Init(void) {}
API void SteamAPI_ManualDispatch_RunFrame(int32_t pipe) { (void)pipe; }
API bool SteamAPI_ManualDispatch_GetNextCallback(int32_t pipe, CallbackMsg_t *msg) {
	(void)pipe;
	if (event_count == 0) return false;
	current = events[0];
	memmove(events, events + 1, sizeof(Event) * (event_count - 1));
	event_count--;
	msg->user = 1;
	msg->id = current.id;
	msg->param = current.data;
	msg->size = current.size;
	return true;
}
API void SteamAPI_ManualDispatch_FreeLastCallback(int32_t pipe) { (void)pipe; }
API bool SteamAPI_ManualDispatch_GetAPICallResult(int32_t pipe, uint64_t call, void *out, int size, int expected, bool *failed) {
	(void)pipe;
	for (int i = 0; i < pending_count; i++) {
		if (pending[i].call == call && pending[i].id == expected && pending[i].size == size) {
			memcpy(out, pending[i].data, size);
			*failed = false;
			return true;
		}
	}
	*failed = true;
	return false;
}

API void *SteamAPI_SteamUserStats_v012(void) { return &dummy; }
API void *SteamAPI_SteamUser_v023(void) { return &dummy; }
API void *SteamAPI_SteamFriends_v017(void) { return &dummy; }
API void *SteamAPI_SteamUtils_v010(void) { return &dummy; }
API void *SteamAPI_SteamApps_v008(void) { return &dummy; }
API void *SteamAPI_SteamRemoteStorage_v016(void) { return &dummy; }

API uint64_t SteamAPI_ISteamUser_GetSteamID(void *self) { (void)self; return 76561198000000001ULL; }
API const char *SteamAPI_ISteamFriends_GetPersonaName(void *self) { (void)self; return "Gump"; }
API void SteamAPI_ISteamFriends_ActivateGameOverlay(void *self, const char *dialog) {
	(void)self; (void)dialog;
	GameOverlayActivated_t overlay = { 1, 1, 480, 0 };
	push_event(331, &overlay, sizeof overlay);
}
API void SteamAPI_ISteamFriends_ActivateGameOverlayToWebPage(void *self, const char *url, int mode) { (void)self; (void)url; (void)mode; }
API bool SteamAPI_ISteamFriends_SetRichPresence(void *self, const char *key, const char *value) { (void)self; return key != NULL && value != NULL; }
API void SteamAPI_ISteamFriends_ClearRichPresence(void *self) { (void)self; }
API bool SteamAPI_ISteamUtils_IsOverlayEnabled(void *self) { (void)self; return true; }
API uint32_t SteamAPI_ISteamUtils_GetAppID(void *self) {
	(void)self;
	const char *id = getenv("SteamAppId");
	return id ? (uint32_t)atoi(id) : 0;
}
API const char *SteamAPI_ISteamApps_GetCurrentGameLanguage(void *self) { (void)self; return "brazilian"; }
API bool SteamAPI_ISteamApps_BIsDlcInstalled(void *self, uint32_t app_id) { (void)self; return app_id == 1234; }

API bool SteamAPI_ISteamUserStats_SetAchievement(void *self, const char *name) {
	(void)self;
	if (strcmp(name, "MISSING") == 0) return false;
	for (int i = 0; i < unlocked_count; i++) if (strcmp(unlocked[i], name) == 0) return true;
	strncpy(unlocked[unlocked_count++], name, 127);
	strncpy(last_unlocked, name, 127);
	return true;
}
API bool SteamAPI_ISteamUserStats_GetAchievement(void *self, const char *name, bool *achieved) {
	(void)self;
	*achieved = false;
	for (int i = 0; i < unlocked_count; i++) if (strcmp(unlocked[i], name) == 0) *achieved = true;
	return true;
}
API bool SteamAPI_ISteamUserStats_ClearAchievement(void *self, const char *name) {
	(void)self;
	for (int i = 0; i < unlocked_count; i++) {
		if (strcmp(unlocked[i], name) == 0) {
			strcpy(unlocked[i], unlocked[--unlocked_count]);
			return true;
		}
	}
	return true;
}
API bool SteamAPI_ISteamUserStats_IndicateAchievementProgress(void *self, const char *name, uint32_t current_progress, uint32_t max) {
	(void)self;
	UserAchievementStored_t stored = { 480, false, {0}, current_progress, max };
	strncpy(stored.name, name, 127);
	push_event(1103, &stored, sizeof stored);
	return true;
}
API uint32_t SteamAPI_ISteamUserStats_GetNumAchievements(void *self) { (void)self; return 12; }
API bool SteamAPI_ISteamUserStats_StoreStats(void *self) {
	(void)self;
	UserStatsStored_t stored = { 480, 1 };
	push_event(1102, &stored, sizeof stored);
	if (last_unlocked[0]) {
		UserAchievementStored_t achievement = { 480, false, {0}, 0, 0 };
		strncpy(achievement.name, last_unlocked, 127);
		push_event(1103, &achievement, sizeof achievement);
		last_unlocked[0] = 0;
	}
	return true;
}
API bool SteamAPI_ISteamUserStats_ResetAllStats(void *self, bool achievements_too) {
	(void)self;
	stat_count = 0;
	if (achievements_too) unlocked_count = 0;
	return true;
}
API bool SteamAPI_ISteamUserStats_SetStatInt32(void *self, const char *name, int32_t value) {
	(void)self;
	for (int i = 0; i < stat_count; i++) if (strcmp(stat_names[i], name) == 0) { stat_ints[i] = value; return true; }
	strncpy(stat_names[stat_count], name, 127);
	stat_ints[stat_count++] = value;
	return true;
}
API bool SteamAPI_ISteamUserStats_GetStatInt32(void *self, const char *name, int32_t *value) {
	(void)self;
	for (int i = 0; i < stat_count; i++) if (strcmp(stat_names[i], name) == 0) { *value = stat_ints[i]; return true; }
	return false;
}
API bool SteamAPI_ISteamUserStats_SetStatFloat(void *self, const char *name, float value) { (void)self; (void)name; (void)value; return true; }
API bool SteamAPI_ISteamUserStats_GetStatFloat(void *self, const char *name, float *value) { (void)self; (void)name; *value = 1.5f; return true; }

API uint64_t SteamAPI_ISteamUserStats_FindLeaderboard(void *self, const char *name) {
	(void)self;
	LeaderboardFindResult_t result = { 555, strcmp(name, "missing") != 0 };
	return push_call(1104, &result, sizeof result);
}
API uint64_t SteamAPI_ISteamUserStats_FindOrCreateLeaderboard(void *self, const char *name, int sort, int display) {
	(void)self; (void)name; (void)sort; (void)display;
	LeaderboardFindResult_t result = { 556, 1 };
	return push_call(1104, &result, sizeof result);
}
API int SteamAPI_ISteamUserStats_GetLeaderboardEntryCount(void *self, uint64_t board) { (void)self; return board == 555 ? 42 : 0; }
API uint64_t SteamAPI_ISteamUserStats_UploadLeaderboardScore(void *self, uint64_t board, int method, int32_t score, const int32_t *details, int count) {
	(void)self; (void)details; (void)count;
	bool changed = method == 2 || score > best_score;
	if (changed) best_score = score;
	LeaderboardScoreUploaded_t result = { 1, board, score, changed, 7, 9 };
	return push_call(1106, &result, sizeof result);
}
API uint64_t SteamAPI_ISteamUserStats_DownloadLeaderboardEntries(void *self, uint64_t board, int request, int start, int finish) {
	(void)self; (void)request;
	LeaderboardScoresDownloaded_t result = { board, 777, finish - start + 1 > 3 ? 3 : finish - start + 1 };
	return push_call(1105, &result, sizeof result);
}
API bool SteamAPI_ISteamUserStats_GetDownloadedLeaderboardEntry(void *self, uint64_t entries, int index, LeaderboardEntry_t *entry, int32_t *details, int max) {
	(void)self;
	if (entries != 777) return false;
	entry->user = 76561190000000000ULL + index;
	entry->rank = index + 1;
	entry->score = 100 - index * 10;
	entry->details = max > 0 ? 1 : 0;
	entry->ugc = 0;
	if (max > 0) details[0] = index * 2;
	return true;
}

API bool SteamAPI_ISteamRemoteStorage_FileWrite(void *self, const char *name, const void *data, int32_t size) {
	(void)self;
	if (size > 4096) return false;
	strncpy(cloud_name, name, 127);
	memcpy(cloud_data, data, size);
	cloud_size = size;
	return true;
}
API int32_t SteamAPI_ISteamRemoteStorage_FileRead(void *self, const char *name, void *data, int32_t size) {
	(void)self;
	if (cloud_size < 0 || strcmp(name, cloud_name) != 0) return 0;
	int n = size < cloud_size ? size : cloud_size;
	memcpy(data, cloud_data, n);
	return n;
}
API int32_t SteamAPI_ISteamRemoteStorage_GetFileSize(void *self, const char *name) {
	(void)self;
	return cloud_size >= 0 && strcmp(name, cloud_name) == 0 ? cloud_size : 0;
}
API bool SteamAPI_ISteamRemoteStorage_FileExists(void *self, const char *name) {
	(void)self;
	return cloud_size >= 0 && strcmp(name, cloud_name) == 0;
}
API bool SteamAPI_ISteamRemoteStorage_FileDelete(void *self, const char *name) {
	(void)self;
	if (strcmp(name, cloud_name) != 0) return false;
	cloud_size = -1;
	return true;
}
