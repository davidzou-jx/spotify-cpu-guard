#!/bin/zsh
# Installs spotify-cpu-guard as a LaunchAgent: it starts at login and keeps running.
#
#   ./install.sh                         install (or reinstall) and start it
#   SCG_THRESHOLD=150 ./install.sh       same, with different settings (see spotify-cpu-guard)
#   ./install.sh --uninstall             stop it and remove it
#
# Log: ~/Library/Logs/spotify-cpu-guard.log
set -eu

label=local.spotify-cpu-guard
bin=$HOME/.local/bin/spotify-cpu-guard
plist=$HOME/Library/LaunchAgents/$label.plist
logfile=$HOME/Library/Logs/spotify-cpu-guard.log
domain=gui/$(id -u)

if launchctl print $domain/$label >/dev/null 2>&1; then
  launchctl bootout $domain/$label
  sleep 1
fi

if [[ ${1-} == --uninstall ]]; then
  rm -f $plist $bin
  print "Removed spotify-cpu-guard. The log is still at $logfile"
  exit 0
fi

mkdir -p ${bin:h} ${plist:h} ${logfile:h}
install -m 755 "${0:A:h}/spotify-cpu-guard" $bin

cat > $plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/zsh</string>
    <string>$bin</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>SCG_THRESHOLD</key>
    <string>${SCG_THRESHOLD:-100}</string>
    <key>SCG_INTERVAL</key>
    <string>${SCG_INTERVAL:-10}</string>
    <key>SCG_STRIKES</key>
    <string>${SCG_STRIKES:-3}</string>
    <key>SCG_ESCALATE_AFTER</key>
    <string>${SCG_ESCALATE_AFTER:-600}</string>
    <key>SCG_NOTIFY</key>
    <string>${SCG_NOTIFY:-1}</string>
    <key>SCG_APP</key>
    <string>${SCG_APP:-/Applications/Spotify.app}</string>
    <key>SCG_DRY_RUN</key>
    <string>${SCG_DRY_RUN:-0}</string>
  </dict>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>ProcessType</key>
  <string>Background</string>
  <key>StandardOutPath</key>
  <string>$logfile</string>
  <key>StandardErrorPath</key>
  <string>$logfile</string>
</dict>
</plist>
EOF
plutil -lint $plist >/dev/null

launchctl bootstrap $domain $plist
print "Installed and running. Log: $logfile"
