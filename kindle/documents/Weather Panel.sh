#!/bin/sh
# Name: Weather Panel
# Author: Banana Labs
# The gear in the corner opens the settings. Hold a finger on the screen for 2 seconds to exit.
if [ "$(id -u)" != 0 ] && [ -z "$AS_ROOT" ]; then
  exec /var/local/kmc/bin/su -c "AS_ROOT=1 sh '$0'"
fi

PANEL=/mnt/us/weatherpanel
# The Kindle lost power in the middle of an update: go back to the previous version
[ -d $PANEL ] || mv $PANEL.old $PANEL
setsid sh $PANEL/run.sh >/dev/null 2>&1 &
exit 0
