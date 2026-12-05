#!/bin/sh
# Builds the helper, installs both files for VLC and enables the interface in vlcrc.
set -eu

cd "$(dirname "$0")"
INTF="$HOME/Library/Application Support/org.videolan.vlc/lua/intf"
VLCRC="$HOME/Library/Preferences/org.videolan.vlc/vlcrc"

if pgrep -xq VLC; then
  echo "Quit VLC first (it rewrites vlcrc when it quits)." >&2
  exit 1
fi
if [ ! -f "$VLCRC" ]; then
  echo "No vlcrc yet: open VLC once, quit it, then run this again." >&2
  exit 1
fi
command -v swiftc >/dev/null || { echo "swiftc not found: run xcode-select --install" >&2; exit 1; }

swiftc -O audiolatency.swift -o audiolatency
mkdir -p "$INTF"
cp airplay_sync.lua audiolatency "$INTF/"
echo "Installed in $INTF"
echo "Current output: $("$INTF/audiolatency")"

cp "$VLCRC" "$VLCRC.bak-airplay-sync"

# Only one Lua interface can run at a time.
current=$(sed -n 's/^lua-intf=//p' "$VLCRC")
if [ -n "$current" ] && [ "$current" != "airplay_sync" ]; then
  echo "vlcrc already runs the Lua interface \"$current\". Not changing it." >&2
  exit 1
fi
if [ -z "$current" ]; then
  sed -i '' 's/^#lua-intf=.*/lua-intf=airplay_sync/' "$VLCRC"
fi

extra=$(sed -n 's/^extraintf=//p' "$VLCRC")
if [ -z "$extra" ]; then
  sed -i '' 's/^#extraintf=.*/extraintf=luaintf/' "$VLCRC"
elif ! echo "$extra" | grep -q luaintf; then
  sed -i '' "s/^extraintf=.*/extraintf=$extra:luaintf/" "$VLCRC"
fi

grep -qx 'lua-intf=airplay_sync' "$VLCRC" && grep -q '^extraintf=.*luaintf' "$VLCRC" || {
  echo "Could not edit vlcrc. Set it by hand, see README." >&2
  exit 1
}
echo "vlcrc updated (backup: $VLCRC.bak-airplay-sync). Start VLC and play something."
