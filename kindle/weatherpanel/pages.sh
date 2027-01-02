#!/bin/sh
# Pages drawn ahead, so a tap only shows a finished picture. run.sh uses these functions and starts this file as a
# program in the background: sh pages.sh <screen that is shown> <battery> <ROTATE>
#
# The folder ready has for every page: <name>.gz, the settings it was drawn with (.from) and those after it (.after),
# because a book remembers its place. The page "ahead" is what a tap on the right half shows next.
# The file working says what is being drawn. When the file last appears, nothing more is started.
# Everything is drawn with a copy of the state, so nothing changes until the page is really shown.

belongs() { # $1 = name of a page, $2 = a file with settings. Prints those that can change how the page looks
  case "$1" in
    book | ahead) grep -v '^BRIGHTNESS=' "$2" 2>/dev/null ;;
    *) grep -vE '^(BRIGHTNESS|BOOK|BOOK_PLACES)=' "$2" 2>/dev/null ;;
  esac
}

is_ready() { # $1 = name. Is the page there and would it look the same now
  [ -f "ready/$1.gz" ] || return 1
  belongs "$1" settings.txt > ready/now
  cmp -s ready/now "ready/$1.from"
}

pack() { # $1 = name, $2 = picture, $3 = folder of its state, $4 = settings before, $5 = settings after
  rm -f ready/"$1".*
  belongs "$1" "$4" > "ready/$1.from"
  belongs "$1" "$5" > "ready/$1.after"
  if [ -f "$3/menu.pgm" ]; then
    cp "$3/menu.pgm" "ready/$1.menu" && cp "$3/menu.pos" "ready/$1.pos" || return 1
  fi
  if gzip -1 -c "$2" > ready/packed 2>/dev/null; then mv ready/packed "ready/$1.gz"
  else rm -f ready/packed ready/"$1".*; return 1; fi # no space
}

[ "${0##*/}" = pages.sh ] || return 0

cd "${0%/*}" || exit 1
renice -n 10 -p $$ >/dev/null 2>&1 # a tap goes first
WORK=
trap 'kill $WORK 2>/dev/null; exit 1' TERM
export PANEL_STATE="$PWD"/ready/state PANEL_SETTINGS="$PWD"/ready/settings.txt

prepare() { # $1 = name of the page, $2 = screen
  [ -f ready/last ] && exit
  is_ready "$1" && return
  rm -f ready/"$1".*
  echo "$1" > ready/working
  rm -f ready/state/menu.pgm ready/state/*_turn ready/settings.txt ready/before.txt
  echo "$2" > ready/state/screen
  if [ -f settings.txt ]; then cp settings.txt ready/settings.txt && cp settings.txt ready/before.txt || exit 1; fi
  if [ "$1" = ahead ]; then
    if [ "$ROTATE" = left ]; then set -- "$1" 500 247; else set -- "$1" 571 1200; fi # the right half
    case "$(lua main.lua tap "$2" "$3" 2>/dev/null)" in next*) ;; *) return ;; esac
  fi
  lua main.lua render "$PWD"/ready/page.pgm "$BATTERY" 2>/dev/null & WORK=$!
  wait $WORK || return
  pack "$1" ready/page.pgm ready/state ready/before.txt ready/settings.txt || exit 1
}

SHOWN=$1 BATTERY=$2 ROTATE=$3
if [ ! -d ready/state ]; then
  mkdir -p ready/state
  for f in state/*; do
    case "$f" in
      state/picture.pgm) ln "$f" ready/state/ 2>/dev/null || cp "$f" ready/state/ ;; # large
      *) cp "$f" ready/state/ ;;
    esac || { rm -rf ready/state; exit 1; }
  done
fi
prepare ahead "$SHOWN"
for name in $(PANEL_SETTINGS="$PWD"/settings.txt lua main.lua screens); do prepare "$name" "$name"; done
rm -f ready/page.pgm
