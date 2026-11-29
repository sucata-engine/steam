return {
  name = "steam-example",

  window = {
    title = "Sucata + Steam",
    width = 960,
    height = 540,
  },

  addons = {
    steam = "file:..",
  },

  native = {
    steam_api = {
      windows = "src://libs/steam/win64/steam_api64.dll",
      macos = "src://libs/steam/osx/libsteam_api.dylib",
      linux = "src://libs/steam/linux64/libsteam_api.so",
    },
  },
}
