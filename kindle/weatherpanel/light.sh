#!/bin/sh
# Sets the front light. Usage: light.sh auto | <0 to 24>, 0 = off
powerd() { lipc-set-prop com.lab126.powerd "$1" "$2" 2>/dev/null; }

if [ "$1" = auto ]; then
  powerd flAuto 1
  exit 0
fi
powerd flAuto 0
powerd flIntensity "$1"
# On some models level 0 still glows a little, so switch the light off directly
if [ "$1" = 0 ]; then
  for f in /sys/class/backlight/*/brightness; do
    [ -w "$f" ] && echo 0 > "$f"
  done
fi
exit 0
