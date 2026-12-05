# vlc-airplay-sync

VLC 3 on macOS ignores the latency of AirPlay speakers (Sonos, HomePod, Apple TV…). Sound comes about two seconds after the picture. QuickTime handles it on its own but [VLC's audio output drops any device latency above 0.5 s](https://mailman.videolan.org/pipermail/vlc-devel/2015-June/103397.html). The usual workaround is typing `-2000` in the audio desync setting by hand, then setting it back to 0 when you switch to headphones.

This small Lua interface does it for you. Each time a file starts and every 3 seconds after that it reads the latency CoreAudio reports for the current output and sets VLC's audio delay to the opposite. Switch back to the Mac's speakers or wired headphones and it puts the delay back to 0.

Tested with VLC 3.0.24 on macOS 26 and Sonos speakers over AirPlay (CoreAudio reports 2012 ms for them).

## Install

You need the Xcode command line tools for `swiftc` (`xcode-select --install`). Quit VLC, then:

```sh
git clone https://github.com/tomlebras/vlc-airplay-sync.git
cd vlc-airplay-sync
./install.sh
```

The script compiles `audiolatency`, copies it with `airplay_sync.lua` into `~/Library/Application Support/org.videolan.vlc/lua/intf/` and adds two lines to `~/Library/Preferences/org.videolan.vlc/vlcrc` (it keeps a backup next to it):

```
extraintf=luaintf
lua-intf=airplay_sync
```

You can set the same thing in VLC: Preferences, Show All, Interface, Main interfaces, tick "Lua interpreter", then type `airplay_sync` in Main interfaces > Lua > Lua interface.

## How it works

- `audiolatency` is a tiny Swift program. It prints the default output, its transport and the latency CoreAudio reports (device latency, safety offset, buffer size and stream latency added up), for example `airplay 2012 Living Room`.
- `airplay_sync.lua` runs in the background inside VLC and calls the helper. Above 100 ms it sets both the current file's audio delay and the global `audio-desync` setting. The next file then starts in sync instead of losing a second of sound while the delay kicks in.
- Bluetooth headphones report their latency too and get the same treatment.
- If you adjust the delay by hand (J/K keys), it stays until the file or the output changes.

## Fine tuning

If sound is still a bit early or late, change `EXTRA_MS` at the top of `airplay_sync.lua` (negative = sound earlier) and run `./install.sh` again.

## Check it runs

```sh
/Applications/VLC.app/Contents/MacOS/VLC -I dummy --aout=dummy --vout=dummy --audio-desync=0 \
  --run-time=5 --play-and-exit some-video.mp4 -v 2>&1 | grep airplay_sync
```

You should see `[airplay_sync] started, helper: …`. On an AirPlay output a second line follows, like `[airplay_sync] Living Room (airplay, 2012 ms) -> audio delay -2012 ms`.

## Uninstall

Delete the two files from `~/Library/Application Support/org.videolan.vlc/lua/intf/` and remove the two lines from `vlcrc` (or restore `vlcrc.bak-airplay-sync`).

VLC 4 has [a rework of CoreAudio latency handling](https://code.videolan.org/videolan/vlc/-/merge_requests/2864) that should make this unnecessary once it ships.

## License

MIT
