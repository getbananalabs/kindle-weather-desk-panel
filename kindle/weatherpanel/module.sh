#!/bin/sh
# Adds a module or a book to the panel, or removes it. Exit code 0 = done.
# Usage: module.sh add <path in the panel> <address> <sha256>
#        module.sh remove <path in the panel>
#
# The fingerprint comes from catalog.lua, which is a part of the panel. A file that does not match is never unpacked.
RUN=${0%/*}                             # the copy of the panel in memory
SRC=${PANEL_HOME:-/mnt/us/weatherpanel} # the panel on the disk
ACTION=$1 WHAT=$2 URL=$3 SUM=$4
NEW=$RUN/module.new.$$

case "$WHAT" in
  *..* | *//* | */) exit 2 ;;
  modules/?* | books/?*.txt) ;;
  *) exit 2 ;;
esac
log() { echo "$(date -u '+%Y-%m-%d %H:%M:%S') $*" >> "$SRC/log.txt"; }
fail() {
  log "$ACTION $WHAT failed: $1"
  rm -rf "${RUN:?}/module.new.$$" "${SRC:?}/${WHAT:?}.new" "${RUN:?}/${WHAT:?}.new"
  exit 1
}
remember() { # $1 = the panel folder, $2 = the fingerprint, nothing = forget it
  others=$(grep -v "^$WHAT " "$1/sums" 2>/dev/null)
  { [ -z "$others" ] || echo "$others"; [ -z "$2" ] || echo "$WHAT $2"; } > "$1/sums.new"
  # a full disk must not cost the other fingerprints
  [ "$(grep -v "^$WHAT " "$1/sums.new")" = "$others" ] && { [ -z "$2" ] || grep -q "^$WHAT $2\$" "$1/sums.new"; } || return 1
  mv "$1/sums.new" "$1/sums"
}
[ -d "$SRC" ] && [ -w "$SRC" ] || exit 1 # a computer has the disk now

if [ "$ACTION" = remove ]; then
  for root in "$SRC" "$RUN"; do
    rm -rf "${root:?}/${WHAT:?}"
    remember "$root" ""
  done
  log "removed $WHAT"
  exit 0
fi
[ "$ACTION" = add ] && [ ${#SUM} = 64 ] || exit 2

if command -v lipc-set-prop >/dev/null 2>&1; then # Wi-Fi is off while the panel saves the battery
  lipc-set-prop com.lab126.cmd wirelessEnable 1 2>/dev/null
  n=0
  while [ $n -lt 12 ] && [ "$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)" != CONNECTED ]; do
    n=$((n + 1))
    sleep 1
  done
fi
rm -rf "${RUN:?}"/module.new.*
mkdir -p "$NEW/files" || fail space
curl -s -f -L --connect-timeout 10 -m 40 --max-filesize 5000000 --cacert "$RUN/assets/certificates.txt" \
  -o "$NEW/file.tgz" "$URL" || fail download
got=$(openssl dgst -sha256 "$NEW/file.tgz" 2>/dev/null)
[ "${got##* }" = "$SUM" ] || fail fingerprint
tar xzf "$NEW/file.tgz" -C "$NEW/files" && [ -e "$NEW/files/$WHAT" ] || fail archive

for root in "$SRC" "$RUN"; do # the disk first, the copy in memory only when that worked
  mkdir -p "$root/${WHAT%/*}" && rm -rf "${root:?}/${WHAT:?}.new" &&
    cp -R "$NEW/files/$WHAT" "$root/$WHAT.new" && sync || fail copy
  # Without power in the middle, 0 makes the panel download it again
  remember "$root" 0 && sync && rm -rf "${root:?}/${WHAT:?}" && mv "$root/$WHAT.new" "$root/$WHAT" && sync &&
    remember "$root" "$SUM" || fail copy
done
log "added $WHAT"
rm -rf "${RUN:?}/module.new.$$"
sync
exit 0
