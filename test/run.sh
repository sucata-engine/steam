#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
LUAJIT="${LUAJIT:-luajit}"
OUT="$(mktemp -d)"
case "$(uname -s)" in
  Darwin) LIB="$OUT/libsteam_api.dylib"; cc -dynamiclib -O1 -o "$LIB" mock_steam_api.c ;;
  *) LIB="$OUT/libsteam_api.so"; cc -shared -fPIC -O1 -o "$LIB" mock_steam_api.c ;;
esac
unset SteamAppId SteamGameId
"$LUAJIT" run.lua "$(cd .. && pwd)" "$LIB"
