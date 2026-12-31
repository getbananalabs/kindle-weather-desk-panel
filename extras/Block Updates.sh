#!/bin/sh
# Name: Block Updates
# Author: Banana Labs
# Renames the programs that download new firmware, because an update would remove the jailbreak.
# To undo it, rename otaupd.bck and otav3.bck in /usr/bin back to their old names.
if [ "$(id -u)" != 0 ] && [ -z "$AS_ROOT" ]; then
  exec /var/local/kmc/bin/su -c "AS_ROOT=1 sh '$0'"
fi

mntroot rw
for f in otaupd otav3; do
  if [ -f "/usr/bin/$f" ]; then
    mv -f "/usr/bin/$f" "/usr/bin/$f.bck" && echo "$f was renamed"
  elif [ -f "/usr/bin/$f.bck" ]; then
    echo "$f had already been renamed"
  else
    echo "This firmware has no $f"
  fi
done
mntroot ro
sync

if [ -f /usr/bin/otaupd ] || [ -f /usr/bin/otav3 ]; then
  echo "Updates are NOT blocked."
  exit 1
fi
echo "Updates are blocked. The Kindle restarts now."
sleep 5
reboot
