#!/bin/sh
# Main loop of Kindle Weather & Desk Panel. "Weather Panel.sh" in the documents folder starts it.
#
# It runs from a copy in memory, so the Kindle can still be connected to a computer, and it stops the
# Kindle interface while the panel is on the screen. Everything is put back when the panel ends.

# The tests set the PANEL_ variables to run it in a pretend Kindle
SRC=${PANEL_HOME:-/mnt/us/weatherpanel}
RUN=${PANEL_RUN:-/tmp/weatherpanel}
INPUT=${PANEL_INPUT:-/dev/input}
TOUCH_SCREEN=$INPUT/event1
PAGE_SENSORS=$INPUT/event2
WINDOW_TOUCHES=${PANEL_WINDOW_TOUCHES:-$TOUCH_SCREEN}
WINDOW_TIMEOUT=${PANEL_WINDOW_TIMEOUT:-60}
LONGEST_NAP=${PANEL_LONGEST_NAP:-10}
LIT_SECONDS=${PANEL_LIT_SECONDS:-60} # how long a touch lights the screen during LIGHT_OFF_HOURS
MENU_SECONDS=${PANEL_MENU_SECONDS:-12} # the menu of screens closes by itself
LOG=$SRC/log.txt

log() { echo "$(date -u '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG" 2>/dev/null; }
refuse() { # says on the screen why the panel cannot start and leaves the Kindle as it was
  log "cannot start: $1"
  eips 1 1 "Weather Panel cannot start: $1" >/dev/null 2>&1
  start lab126_gui >/dev/null 2>&1 # it is off when an update has just been installed
  exit 1
}

if [ "$1" != copy ]; then
  if [ -f "$RUN"/pid ] && kill -0 "$(cat "$RUN"/pid)" 2>/dev/null; then exit 0; fi
  rm -rf "$RUN"
  mkdir -p "$RUN"/state && cp -R "$SRC"/*.lua "$SRC"/*.sh "$SRC"/lang "$SRC"/assets "$RUN"/ || refuse "not enough memory"
  # Modules, books, their fingerprints and what modules keep for the next start
  for f in modules sums; do [ -e "$SRC/$f" ] && cp -R "$SRC/$f" "$RUN"/; done
  cp "$SRC"/keep/* "$RUN"/state/ 2>/dev/null
  [ -f "$SRC"/config.txt ] || cp "$SRC"/config.example.txt "$SRC"/config.txt
  cp "$SRC"/config.txt "$RUN"/
  [ -f "$SRC"/settings.txt ] && cp "$SRC"/settings.txt "$RUN"/
  for f in "$PANEL_FBINK" /var/local/kmc/bin/fbink /mnt/us/libkh/bin/fbink; do
    [ -x "$f" ] && break
  done
  cp "$f" "$RUN"/fbink 2>/dev/null && chmod +x "$RUN"/fbink || refuse "fbink is missing"
  command -v lua >/dev/null 2>&1 || refuse "lua is missing"
  [ -r "$TOUCH_SCREEN" ] || refuse "no touch screen"
  mkdir -p "$RUN"/books
  for f in "$SRC"/books/*.txt; do # the last ones, the panel works without them too
    [ -f "$f" ] && [ "$(wc -c < "$f")" -le 3000000 ] || continue
    cp "$f" "$RUN"/books/ 2>/dev/null && continue
    log "no memory for ${f##*/}"
    rm -f "$RUN/books/${f##*/}"
  done
  exec sh "$RUN"/run.sh copy
fi

cd "$RUN" || exit 1
echo $$ > pid
export PANEL_HOME="$SRC" PANEL_STATE="$RUN"/state PANEL_CONFIG="$RUN"/config.txt PANEL_SETTINGS="$RUN"/settings.txt

panel() { lua "$RUN"/main.lua "$@"; }
setting() { panel get "$1"; }
now() { date +%s; }
clock() { # in hundredths of a second
  if read -r up _ 2>/dev/null < /proc/uptime; then echo "${up%.*}${up#*.}"; else echo $(($(now) * 100)); fi
}
# shellcheck source=/dev/null
. "$RUN"/pages.sh
powerd_get() { lipc-get-prop com.lab126.powerd "$1" 2>/dev/null; }
powerd_set() { lipc-set-prop com.lab126.powerd "$1" "$2" 2>/dev/null; }
wireless() { lipc-set-prop com.lab126.cmd wirelessEnable "$1" 2>/dev/null; }

read -r RELEASE RELEASED 2>/dev/null < "$SRC"/release # the version and its date
BUILD=$(cat "$SRC"/version 2>/dev/null || echo 0) # counts packages sent over Wi-Fi
REFRESH=$(setting REFRESH_MINUTES)
POWER=$(setting POWER)
ROTATE=$(setting ROTATE)
LIGHT_OFF=$(setting LIGHT_OFF_HOURS) # two times in minutes since midnight, or nothing
UPDATE_URL=$(setting UPDATE_URL)

# --- Take over the Kindle

# After an update over Wi-Fi, the light from before the panel comes from the previous version
export PANEL_LIGHT_BEFORE="${PANEL_LIGHT_BEFORE:-$(powerd_get flIntensity)}"
export PANEL_AUTO_BEFORE="${PANEL_AUTO_BEFORE:-$(powerd_get flAuto)}"

give_back() { # runs at every end of this script, even after an error
  trap '' USR1 TERM
  # shellcheck disable=SC2086 # they may be empty
  kill $TOUCH_PID $SENSORS_PID $WINDOW_PID $PAGES_PID 2>/dev/null
  [ -s touch_error ] && log "touch screen failed: $(head -c 300 touch_error)"
  [ -n "$PANEL_AUTO_BEFORE" ] && powerd_set flAuto "$PANEL_AUTO_BEFORE"
  [ -n "$PANEL_LIGHT_BEFORE" ] && powerd_set flIntensity "$PANEL_LIGHT_BEFORE"
  log "exit battery=$(powerd_get battLevel)"
  powerd_set preventScreenSaver 0
  wireless 1
  rm -f pid
  ./fbink -q -c -f >/dev/null 2>&1
  start lab126_gui >/dev/null 2>&1
}
trap give_back EXIT

trap '' TERM HUP # stopping the interface also signals this script
stop lab126_gui >/dev/null 2>&1
sleep 2
powerd_set preventScreenSaver 1
# Without the interface the page sensors on the frame are off
for k in fsrkeypadEnable fsrkeypadPrevEnable fsrkeypadNextEnable; do
  lipc-set-prop com.lab126.deviced $k 1 2>/dev/null
done
setting BRIGHTNESS > brightness
sh light.sh "$(cat brightness)"

# Once per build, note what this model can do. Useful in bug reports.
if ! grep -q "^device info $BUILD\$" "$LOG" 2>/dev/null; then
  {
    echo "device info $BUILD"
    lipc-probe -v com.lab126.deviced 2>/dev/null | grep -i fsr
    lipc-probe -v com.lab126.powerd 2>/dev/null | grep -E '[[:space:]](fl|als)[A-Z]'
    for f in /sys/class/backlight/*/brightness /sys/class/backlight/*/max_brightness; do
      [ -f "$f" ] && echo "$f $(head -1 "$f")"
    done
  } >> "$LOG" 2>/dev/null
fi

# ACTION says what to do next: tap (see the file tap), refresh or exit
ACTION=
trap 'ACTION=tap' USR1
trap 'ACTION=exit' TERM
lua input.lua "$TOUCH_SCREEN" touch $$ "$RUN" "$ROTATE" & TOUCH_PID=$!
lua input.lua "$PAGE_SENSORS" key $$ "$RUN" "$ROTATE" & SENSORS_PID=$!
log "start release=$RELEASE version=$BUILD power=$POWER refresh=$REFRESH battery=$(powerd_get battLevel)"

# --- Helpers

nap() { # sleeps, but wakes up at once on a touch
  sleep "$1" & NAP_PID=$!
  wait $NAP_PID
  kill $NAP_PID 2>/dev/null
}

is_light_off_time() {
  offset=$(cat state/offset 2>/dev/null) # local time, known after the first picture
  [ -n "$LIGHT_OFF" ] && [ -n "$offset" ] || return 1
  minute=$((($(now) + offset) % 86400 / 60))
  from=${LIGHT_OFF% *}
  to=${LIGHT_OFF#* }
  if [ "$from" -lt "$to" ]; then [ $minute -ge "$from" ] && [ $minute -lt "$to" ]
  else [ $minute -ge "$from" ] || [ $minute -lt "$to" ]; fi
}

light_for_a_minute() { LIT_UNTIL=$(($(now) + LIT_SECONDS)); }

follow_light() { # keeps the light as chosen, or off during LIGHT_OFF_HOURS
  chosen=$(cat brightness)
  if [ "$chosen" != "$SEEN" ]; then # the page sensors have just changed it
    SEEN=$chosen
    light_for_a_minute
  fi
  if is_light_off_time && [ "$(now)" -ge "$LIT_UNTIL" ]; then
    [ -n "$DARK" ] && return
    DARK=yes
    sh light.sh 0
    log "light off for the night"
    return
  fi
  case "$chosen" in
    auto*) changed=$(sh light.sh "$chosen") ;;
    *)
      changed=
      [ -n "$DARK" ] && sh light.sh "$chosen"
      ;;
  esac
  DARK=
  [ -n "$changed" ] && log "$changed"
}

connect() { # waits up to 30 seconds for Wi-Fi
  wireless 1
  n=0
  while [ $n -lt 30 ]; do
    [ "$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)" = CONNECTED ] && return 0
    n=$((n + 1))
    sleep 1
  done
  return 1
}

show_icon() { ./fbink -q -g "file=$RUN/state/$1.pgm,$(cat "state/$1.pos" 2>/dev/null)" >/dev/null 2>&1; }
show_panel() { MENU=; ./fbink -q -g file="$RUN"/panel.pgm -f -W GC16 >/dev/null 2>&1; }

stop_preparing() {
  [ -n "$PAGES_PID" ] || return
  kill "$PAGES_PID" 2>/dev/null
  wait "$PAGES_PID" 2>/dev/null
  PAGES_PID=
}
finish_page() { # $1 = name, $2 = image to show meanwhile. Half a picture is worth waiting for, the rest is stopped
  if [ -n "$1" ] && [ -n "$PAGES_PID" ]; then
    : > ready/last
    if [ "$(cat ready/working 2>/dev/null)" = "$1" ] && [ ! -f "ready/$1.gz" ]; then
      show_icon "$2"
      while kill -0 "$PAGES_PID" 2>/dev/null; do wait "$PAGES_PID"; done # a tap interrupts wait
    fi
  fi
  stop_preparing
}
prepare_pages() { # draws the other screens in the background
  stop_preparing
  [ -f ready/time ] || return
  rm -f ready/last ready/working
  sh "$RUN"/pages.sh "$(cat state/drawn 2>/dev/null)" "$BATTERY" "$ROTATE" >/dev/null 2>&1 & PAGES_PID=$!
}
forget_pages() { # the data or the settings have changed
  stop_preparing
  rm -rf ready
  mkdir ready && now > ready/time
}
take_page() { # $1 = name. Puts a page drawn ahead into panel.pgm
  [ -n "$1" ] && is_ready "$1" || return 1
  gunzip -c "ready/$1.gz" > panel.new 2>/dev/null || { rm -f panel.new; return 1; }
  mv panel.new panel.pgm
  if [ -f "ready/$1.menu" ]; then
    cp "ready/$1.menu" state/menu.pgm
    cp "ready/$1.pos" state/menu.pos
  fi
  if ! cmp -s "ready/$1.from" "ready/$1.after"; then # the place in a book
    { cat "ready/$1.after"; grep '^BRIGHTNESS=' settings.txt 2>/dev/null; } | sort > settings.new
    mv settings.new settings.txt
    cp "ready/$1.after" "ready/$1.from"
  fi
  rm -f state/*_turn
  if [ "$1" = ahead ]; then
    page=$(cat state/drawn)
    for f in gz from after; do mv "ready/ahead.$f" "ready/$page.$f"; done
  else
    echo "$1" > state/drawn
  fi
}

draw_panel() {
  rm -f state/menu.pgm
  panel render "$RUN"/panel.pgm "$BATTERY" 2>error
  drawn=$?
  if [ $drawn != 0 ]; then
    log "render failed: $(head -c 300 error)"
    RESULT=nodraw
  fi
  [ $drawn = 0 ] || [ $drawn = 3 ] && show_panel # 3 = there is at least a message
  [ $drawn = 0 ] && [ -d ready ] && pack "$(cat state/drawn)" panel.pgm state settings.txt settings.txt
}

save_settings() { # keeps the choices made on the screen and with the page sensors for the next start
  level=$(cat brightness 2>/dev/null)
  if [ -n "$level" ] && [ "$level" != "$(setting BRIGHTNESS)" ]; then
    { grep -v '^BRIGHTNESS=' settings.txt 2>/dev/null; echo "BRIGHTNESS=$level"; } > settings.new
    mv settings.new settings.txt
  fi
  [ -f settings.txt ] || return 0
  cmp -s settings.txt "$SRC"/settings.txt || cp settings.txt "$SRC"/settings.txt 2>/dev/null
}

open_settings() { # $1 and $2 = where the screen was tapped. Closes after a minute without a touch
  stop_preparing
  show_icon gearbusy
  : > modal
  rm -f result
  now > active
  panel_version=${RELEASE:-$BUILD}
  lua "$RUN"/main.lua settings "$WINDOW_TOUCHES" "$1" "$2" "$panel_version" "$(powerd_get battLevel)" "$BUILD" "$RELEASED" 2>error & WINDOW_PID=$!
  while kill -0 $WINDOW_PID 2>/dev/null; do
    nap 1
    [ "$ACTION" = exit ] && kill $WINDOW_PID 2>/dev/null
    active=$(cat active)
    [ $(($(now) - ${active:-0})) -gt "$WINDOW_TIMEOUT" ] && kill $WINDOW_PID 2>/dev/null
  done
  [ -s error ] && log "settings failed: $(head -c 300 error)"
  rm -f modal
  save_settings
  [ "$ACTION" = exit ] && return
  ACTION=
  REFRESH=$(setting REFRESH_MINUTES)
  case "$(cat result 2>/dev/null)" in
    exit) ACTION="exit" ;;
    refresh) ACTION=refresh ;;
    redraw)
      forget_pages
      draw_panel
      prepare_pages
      ;;
    *)
      show_panel
      prepare_pages
      ;;
  esac
}

go_to() { # $1 = name of a page that may have been drawn ahead, $2 = the image that answers the tap at once if it was not
  began=$(clock)
  finish_page "$1" "$2"
  drawn_at=$(cat ready/time 2>/dev/null)
  [ $(($(now) - ${drawn_at:-0})) -lt 3600 ] || forget_pages # the hours and the sky would be old
  if take_page "$1"; then
    show_panel
    how=ready
  else
    show_icon "$2"
    BATTERY=$(powerd_get battLevel)
    draw_panel
    how=drawn
  fi
  took=$(($(clock) - began))
  log "page $(cat state/drawn 2>/dev/null) $how in $((took / 100)).$((took / 10 % 10))s"
  prepare_pages
  save_settings # a book remembers its page
  [ "$end" -lt $(($(now) + 20)) ] && end=$(($(now) + 20)) # time to turn another one before the Kindle sleeps
}

by_midnight() { # the time in $1, or midnight if that comes first, because the date changes then
  midnight=$(cat state/midnight 2>/dev/null)
  if [ "${midnight:-0}" -gt $(($(now) + 5)) ] && [ "$midnight" -lt "$1" ]; then echo "$midnight"; else echo "$1"; fi
}

wait_until() { # serves taps until the time in $1. Ends early when ACTION is refresh or exit
  end=$1
  while :; do
    if [ "$ACTION" = tap ]; then
      ACTION=
      early=$EARLY
      EARLY=
      read -r target tap_x tap_y < tap
      log "tap $target $tap_x $tap_y"
      light_for_a_minute
      follow_light
      if [ "$target" = settings ]; then
        old_refresh=$REFRESH
        open_settings "$tap_x" "$tap_y"
        light_for_a_minute
        if [ "$old_refresh" != "$REFRESH" ] && [ $RESULT = ok ] && [ "$end" = "$NEXT" ]; then
          NEXT=$(by_midnight $((STARTED + REFRESH * 60)))
          end=$NEXT
        fi
      elif [ "$target" = next ] || [ "$target" = previous ]; then
        panel turn "$target" && go_to "$(cat state/screen)" busy
      else
        meaning=$(panel tap "$tap_x" "$tap_y" "${MENU:+open}" 2>error)
        [ -s error ] && log "tap failed: $(head -c 300 error)"
        case "$meaning" in
          draw*) go_to "$(cat state/screen)" "${meaning#draw }" ;;
          next*) go_to ahead "${meaning#next }" ;;
          redraw*) go_to "" "${meaning#redraw }" ;;
          menu)
            show_icon menu
            MENU=$(($(now) + MENU_SECONDS))
            [ "$end" -le "$MENU" ] && end=$((MENU + 1)) # it must not sleep with the menu open
            ;;
          close) show_panel ;;
          *) [ -n "$early" ] || ACTION=refresh ;;
        esac
      fi
    fi
    [ "$ACTION" = tap ] && continue # somebody touched the screen while it was being drawn
    [ -n "$ACTION" ] && return
    [ -n "$MENU" ] && [ "$(now)" -ge "$MENU" ] && show_panel # nobody chose anything
    left=$((end - $(now)))
    [ $left -le 0 ] && return
    # Short sleeps, so the automatic light follows the room and a touch right before one is not lost
    [ $left -gt "$LONGEST_NAP" ] && left=$LONGEST_NAP
    [ -n "$MENU" ] && [ "$left" -gt 2 ] && left=2
    follow_light
    [ -n "$ACTION" ] || nap "$left"
  done
}

sleep_until_next() { # saves the battery. The power button wakes the Kindle early
  wait_until $(($(now) + 20)) # time to react before it sleeps
  [ -z "$ACTION" ] && [ -n "$PAGES_PID" ] && wait "$PAGES_PID" # it would only go on after waking up
  [ -n "$ACTION" ] && return
  wireless 0
  slept_from=$(now)
  rtcwake -d /dev/rtc1 -m no -s "$WAIT" >/dev/null 2>&1 && echo mem > /sys/power/state 2>/dev/null
  slept=$(($(now) - slept_from))
  log "slept=${slept}s of ${WAIT}s"
  left=$((WAIT - slept))
  [ $left -le 30 ] && return
  if [ $slept -lt 5 ]; then wait_until $(($(now) + left)) # this model did not go to sleep
  else wait_until $(($(now) + 60)); fi                    # somebody woke it up
}

# --- Main loop

NEXT=0
EARLY= # yes when the last tap came while the data was loading
PAGES_PID= # draws pages ahead
MENU= # when the menu of screens closes, empty when it is not there
DARK= # yes when the light is off for the night
SEEN=$(cat brightness)
light_for_a_minute
while [ "$ACTION" != exit ]; do
  [ "$ACTION" = refresh ] && show_icon busy
  stop_preparing
  ACTION=
  if [ -s keys ]; then
    log "page sensors: $(tr '\n' ' ' < keys | head -c 300)"
    rm -f keys
  fi
  save_settings

  STARTED=$(now)
  follow_light
  RESULT=ok
  connect || RESULT=nowifi
  if [ $RESULT = ok ] && [ -n "$UPDATE_URL" ] && sh update.sh "$UPDATE_URL" "$SRC" "$RUN"; then
    trap '' USR1 TERM
    kill $TOUCH_PID $SENSORS_PID 2>/dev/null
    rm -f pid
    cd / || exit 1
    trap - USR1 TERM
    exec sh "$SRC"/run.sh # start the new version
  fi
  if [ $RESULT = ok ]; then panel fetch > note 2>&1 || RESULT=nodata; fi
  [ -s note ] && log "$(head -c 300 note)"
  : > note
  FETCHED=$(now)

  BATTERY=$(powerd_get battLevel)
  CHARGING=$(powerd_get isCharging)
  forget_pages
  draw_panel
  DRAWN=$(now)
  log "update=$RESULT light=$(cat brightness)/$(powerd_get flIntensity) lux=$(powerd_get alsLux) battery=$BATTERY charging=$CHARGING" \
    "fetch=$((FETCHED - STARTED))s draw=$((DRAWN - FETCHED))s"
  prepare_pages

  WAIT=300 # try again soon after a failure
  [ $RESULT = ok ] && WAIT=$((REFRESH * 60 - DRAWN + STARTED))
  [ $WAIT -lt 60 ] && WAIT=60
  NEXT=$(by_midnight $(($(now) + WAIT)))
  WAIT=$((NEXT - $(now)))

  # A tap while the data was loading does not load it again, but it can go to another screen
  EARLY=
  [ "$ACTION" = tap ] && EARLY=yes
  MODE=$POWER
  if [ "$POWER" = auto ]; then
    MODE=battery
    [ "$CHARGING" = 1 ] && MODE=awake
  fi
  if [ "$MODE" = battery ]; then sleep_until_next; else wait_until "$NEXT"; fi
done

save_settings # and give_back does the rest
