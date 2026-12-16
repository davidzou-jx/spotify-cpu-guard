#!/bin/zsh
# Runs spotify-cpu-guard against a fake app made of CPU-burning processes, so no
# real app is touched, and checks what it did. Takes about two minutes.
# Needs a C compiler (Xcode or its Command Line Tools).
#
#   test/run.zsh

here=${0:A:h}
guard=${here:h}/spotify-cpu-guard
work=${$(mktemp -d):A}   # resolved, so it matches the paths ps reports
# A plain folder, not a .app: macOS stops anything from changing a .app bundle once it has run.
app=$work/FakeApp
main_exe=$app/Contents/MacOS/FakeApp
ui_exe="$app/Contents/Frameworks/FakeApp Helper (Renderer)"

stop_all() { rm -f $work/respawn; pkill -f "$app/Contents/"; sleep 0.5; pkill -9 -f "$app/Contents/"; true }
trap 'stop_all; rm -rf $work' EXIT

mkdir -p ${main_exe:h} ${ui_exe:h}
cc -O0 -o $work/burn $here/burn.c || exit 1
cp $work/burn $main_exe
cp $work/burn $ui_exe

export SCG_APP=$app SCG_NOTIFY=0 SCG_THRESHOLD=50 SCG_INTERVAL=2 SCG_STRIKES=2 SCG_ESCALATE_AFTER=60
unset SCG_DRY_RUN

# Starts the fake UI process. With a mode, also starts it again once after it is
# ended, the way Spotify does: "calm" for a reload that fixes things, "busy" for one that doesn't.
start_ui() {
  "$ui_exe" &!
  local pid=$!
  [[ -n ${1-} ]] || return 0
  touch $work/respawn
  local args=(); [[ $1 == calm ]] && args=(idle)
  ( while kill -0 $pid 2>/dev/null; do sleep 0.2; done
    [[ -e $work/respawn ]] && exec "$ui_exe" $args ) &!
}

failures=0

# Runs the guard for $2 seconds, then compares the steps it logged with $3 and
# the number of fake processes left running with $4.
check() {
  local title=$1 secs=$2 want_steps=$3 want_left=$4
  print -r -- "--- $title"
  "$guard" > $work/log 2>&1 &
  local gp=$!
  sleep $secs
  kill $gp; wait $gp 2>/dev/null
  local steps=$(grep -oE "reloading|started a new UI|didn't start a new UI|quitting|reopening|dry run: would [a-z]+" $work/log | paste -sd, -)
  local left=$(pgrep -f "$app/Contents/" | wc -l | tr -d ' ')
  if [[ $steps == $want_steps && $left == $want_left ]]; then
    print "    ok"
  else
    print "    FAILED: steps [$steps], wanted [$want_steps]; $left processes left, wanted $want_left"
    sed 's/^/      | /' $work/log
    (( failures++ ))
  fi
  stop_all
}

"$main_exe" idle &!; start_ui calm
check "a reload fixes it" 12 \
  "reloading,started a new UI" 2

"$main_exe" idle &!; start_ui busy
check "still busy after a reload: restart, then quit" 30 \
  "reloading,started a new UI,quitting,reopening,quitting" 0

"$main_exe" idle &!; start_ui
check "no new UI process appears: restart, then quit" 40 \
  "reloading,didn't start a new UI,quitting,reopening,quitting" 0

"$main_exe" &!
check "the busy process isn't the UI: restart first" 22 \
  "quitting,reopening,quitting" 0

"$main_exe" idle &!; start_ui
SCG_DRY_RUN=1 check "dry run changes nothing" 7 \
  "dry run: would reload" 2

if (( failures )); then print "$failures failed"; exit 1; fi
print "all passed"
