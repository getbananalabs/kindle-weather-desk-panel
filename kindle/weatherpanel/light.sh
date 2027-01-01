#!/bin/sh
# Sets the front light. Usage: light.sh <0 to 24>, 0 = off
#                              light.sh auto[+N|-N] [level]
# auto+3 is always 3 levels brighter than auto. The level is where to start from.
#
# The automatic light of the Kindle hardly moves while its interface is off, so "auto" reads the light sensor
# here. run.sh calls it every few seconds. It prints what it changed, for the log.
powerd() { lipc-set-prop com.lab126.powerd "$1" "$2" 2>/dev/null; }
powerd_get() { lipc-get-prop com.lab126.powerd "$1" 2>/dev/null; }

level_for() { # $1 = light in the room in lux
  level=2
  for step in 2:4 3:6 8:9 30:12 80:14 200:16 500:18 1500:21 4000:24; do
    [ "$1" -ge "${step%:*}" ] && level=${step#*:}
  done
  echo "$level"
}

set_level() {
  powerd flIntensity "$1"
  [ "$1" = 0 ] || return 0
  # On some models level 0 still glows a little, so switch the light off directly
  for f in /sys/class/backlight/*/brightness; do
    [ -w "$f" ] && echo 0 > "$f"
  done
}

within_limits() {
  if [ "$1" -lt 0 ]; then echo 0; elif [ "$1" -gt 24 ]; then echo 24; else echo "$1"; fi
}

case "$1" in
  auto*)
    shift_by=${1#auto} # such as +3, or nothing
    [ -n "$2" ] && set_level "$2"
    lux=$(powerd_get alsLux)
    now=$(powerd_get flIntensity)
    case "$lux:$now" in
      :* | *: | *[!0-9:]*) # no sensor: leave it to the Kindle
        powerd flAuto 1
        exit 0
        ;;
    esac
    [ "$(powerd_get flAuto)" = 0 ] || powerd flAuto 0
    # Two limits a little apart, so the light does not flicker between two levels
    low=$(within_limits $(($(level_for "$lux") + ${shift_by:-0})))
    high=$(within_limits $(($(level_for $(((lux * 4 + 2) / 3))) + ${shift_by:-0})))
    new=$now
    [ "$now" -lt "$low" ] && new=$low
    [ "$now" -gt "$high" ] && new=$high
    # The page sensors may have changed the brightness in the meantime
    if [ "$new" != "$now" ] && [ "$(cat brightness 2>/dev/null)" = "$1" ]; then
      set_level "$new"
      echo "light $now>$new lux=$lux"
    fi
    ;;
  *)
    powerd flAuto 0
    set_level "$1"
    ;;
esac
exit 0
