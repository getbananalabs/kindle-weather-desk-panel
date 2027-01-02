#!/bin/sh
# Installs a new version over Wi-Fi. Exit code 0 = a new version was installed.
# Usage: update.sh <address> <panel folder> <working folder>
#
# Only packages signed with the private key that belongs to update.pem are accepted, and only with a higher
# build number. The new version has to draw a picture before it replaces the old one, which stays next to it.
URL=$1 SRC=$2 RUN=$3
NEW=$RUN/update

[ -n "$URL" ] && [ -f "$SRC/update.pem" ] && [ -w "$SRC" ] || exit 1
have=$(cat "$SRC/version" 2>/dev/null)
have=${have:-0}
want=$(curl -s -f --connect-timeout 3 -m 10 "$URL/version") || exit 1
case "$want" in '' | *[!0-9]*) exit 1 ;; esac

# The computer is listening: hand over the last lines of the log
{ echo "version=$have"; tail -n 200 "$SRC/log.txt" 2>/dev/null; } |
  curl -s --connect-timeout 3 -m 10 -T - "$URL/log" >/dev/null 2>&1
[ "$want" -gt "$have" ] || exit 1

log() { echo "$(date -u '+%Y-%m-%d %H:%M:%S') $*" >> "$SRC/log.txt"; }
fail() {
  log "update to $want refused: $1"
  rm -rf "$NEW"
  exit 1
}

rm -rf "$NEW"
mkdir -p "$NEW/state"
curl -s -f --connect-timeout 3 -m 120 -o "$NEW/panel.tgz" "$URL/panel.tgz" || fail download
curl -s -f --connect-timeout 3 -m 10 -o "$NEW/panel.sig" "$URL/panel.sig" || fail download
openssl dgst -sha256 -verify "$SRC/update.pem" -signature "$NEW/panel.sig" "$NEW/panel.tgz" >/dev/null 2>&1 || fail signature
tar xzf "$NEW/panel.tgz" -C "$NEW" || fail archive
PACKAGE=$NEW/weatherpanel
[ "$(cat "$PACKAGE/version")" = "$want" ] || fail version

# Try the new version
for f in "$PACKAGE"/*.sh; do sh -n "$f" || fail "${f##*/}"; done
for f in "$PACKAGE"/*.lua; do lua -e "assert(loadfile('$f'))" 2>/dev/null || fail "${f##*/}"; done
cp "$RUN"/state/* "$NEW/state/" 2>/dev/null
[ -f "$PACKAGE/config.txt" ] || cp "$SRC/config.txt" "$PACKAGE/" # a package may also bring new settings
brought=" weather "
for f in "$PACKAGE"/modules/*; do brought="$brought${f##*/} "; done
# Modules and books stay, unless the package brings them too
for f in modules books; do
  [ -d "$SRC/$f" ] || continue
  mkdir -p "$PACKAGE/$f"
  for one in "$SRC/$f"/*; do
    [ -e "$one" ] && [ ! -e "$PACKAGE/$f/${one##*/}" ] || continue
    cp -R "$one" "$PACKAGE/$f/" || fail copy
    grep "^$f/${one##*/} " "$SRC/sums" >> "$PACKAGE/sums" 2>/dev/null
  done
done
[ -d "$SRC/keep" ] && cp -R "$SRC/keep" "$PACKAGE/"
screens=$(lua "$PACKAGE/main.lua" list 2>/dev/null)
for screen in ${screens:-weather}; do # an old module that no longer works must not stop a new panel
  echo "$screen" > "$NEW/state/screen"
  rm -f "$NEW/test.pgm"
  PANEL_STATE=$NEW/state PANEL_CONFIG=$PACKAGE/config.txt PANEL_SETTINGS=$NEW/state/settings.txt \
    PANEL_HOME=$NEW/home lua "$PACKAGE/main.lua" render "$NEW/test.pgm" >/dev/null 2>&1 && [ -s "$NEW/test.pgm" ] && continue
  case "$brought" in *" $screen "*) fail "test of $screen" ;; esac
  log "the screen $screen does not work in $want"
done

# Swap the folders
rm -rf "$SRC.old" "$SRC.new"
mkdir "$SRC.new" && cp -R "$PACKAGE"/* "$SRC.new/" &&
  cp "$SRC/update.pem" "$SRC.new/" || fail copy
for f in log.txt settings.txt; do
  [ -f "$SRC/$f" ] && cp "$SRC/$f" "$SRC.new/"
done
cmp -s "$PACKAGE/assets/sprites.bin" "$SRC.new/assets/sprites.bin" || fail copy
sync # everything has to be on the disk before the old version goes away
mv "$SRC" "$SRC.old" || fail swap
if ! mv "$SRC.new" "$SRC"; then
  mv "$SRC.old" "$SRC"
  fail swap
fi
log "updated from $have to $want"
sync
rm -rf "$NEW"
exit 0
