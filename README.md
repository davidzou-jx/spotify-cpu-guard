# spotify-cpu-guard

Reloads the Spotify desktop app's UI on macOS when it gets stuck burning a full CPU core.

## The problem

Spotify's desktop app sometimes gets stuck with its UI process, `Spotify Helper (Renderer)`,
using 100% or more of a CPU core indefinitely, even while playback is paused. Sampling that
process shows its main thread running JavaScript non-stop and never going idle, while nothing
is being drawn. Reports on the
[Spotify Community forum](https://community.spotify.com/forum/en/discussion/7562639/macos-desktop-app-uses-100-140-cpu-after-the-mac-sleeps-next-in-queue-card-retries-endlessly)
trace it to the "Next in queue" section of the Now Playing view retrying forever. Quitting
Spotify, or just ending that UI process, stops it until the next time.

## What this does

A small zsh script runs in the background as a LaunchAgent. Every 10 seconds it adds up the
CPU time used by every process inside Spotify.app. When the total stays above 100% (one full
core) for 3 samples in a row, about 30 seconds, it steps in, gently first:

1. **Reload:** ends the busiest UI process. Spotify starts a fresh one within a second or two,
   and the app and playback keep running.
2. **Restart:** quits Spotify and reopens it in the background. Used when it is busy again
   within 10 minutes of a reload, when no new UI process appears, or when the busy process
   isn't a UI process.
3. **Quit:** if it is busy again within 10 minutes of a restart, quits Spotify and leaves it
   closed.

Short spikes, such as Spotify starting up, are ignored, and time the Mac spends asleep never
counts as CPU use. Every fix is logged, and restarts and quits also show a notification. The
guard itself uses essentially no CPU and a few MB of memory, and needs no special permissions.

## Install

Needs macOS; everything it uses ships with it.

```sh
git clone https://github.com/davidzou-jx/spotify-cpu-guard.git
cd spotify-cpu-guard
./install.sh
```

This copies the script to `~/.local/bin/spotify-cpu-guard` and adds a LaunchAgent,
`~/Library/LaunchAgents/local.spotify-cpu-guard.plist`, that starts it at login and keeps it
running.

What it does goes to `~/Library/Logs/spotify-cpu-guard.log`:

```
2026-12-15 11:56:17 Spotify at 169% CPU (1/3)
2026-12-15 11:56:27 Spotify at 166% CPU (2/3)
2026-12-15 11:56:38 Spotify at 168% CPU (3/3)
2026-12-15 11:56:38 reloading Spotify's UI (ending pid 58928)
2026-12-15 11:56:39 Spotify started a new UI process (pid 86291)
```

## Settings

Pass settings as environment variables to the installer. Running it again replaces all of
them, so include every setting you want to keep.

```sh
SCG_THRESHOLD=150 SCG_STRIKES=6 ./install.sh
```

| Variable             | Default                     | Meaning                                                         |
| -------------------- | --------------------------- | --------------------------------------------------------------- |
| `SCG_THRESHOLD`      | `100`                       | CPU % summed over all Spotify processes; 100 = one full core    |
| `SCG_INTERVAL`       | `10`                        | Seconds between samples                                         |
| `SCG_STRIKES`        | `3`                         | Samples in a row over the threshold before stepping in          |
| `SCG_ESCALATE_AFTER` | `600`                       | Seconds after a fix during which a repeat takes the next step   |
| `SCG_NOTIFY`         | `1`                         | Notifications: `0` none, `1` restarts and quits, `2` also reloads |
| `SCG_DRY_RUN`        | `0`                         | `1` only logs what it would do                                  |
| `SCG_APP`            | `/Applications/Spotify.app` | App bundle to watch                                             |

## Uninstall

```sh
./install.sh --uninstall
```

The log stays in `~/Library/Logs` until you delete it.

## Testing

```sh
test/run.zsh
```

Runs the guard against a fake app made of CPU-burning processes and checks each path: a reload
that works, a reload that doesn't, no new UI process, a busy non-UI process, and a dry run. It
doesn't touch Spotify. It needs a C compiler (Xcode or its Command Line Tools) and takes about
two minutes.

---

Not affiliated with or endorsed by Spotify.
