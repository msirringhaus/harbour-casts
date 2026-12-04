# HotPods

Native podcast player for [Sailfish OS](https://sailfishos.org/). No trackers, no ads, full offline support.

**Version:** 2.0.0 · **License:** [BSD-3-Clause](LICENSE) · **Targets:** aarch64 and armv7hl

This is a fork of [harbour-casts](https://github.com/coagulalabs/harbour-casts), which extends the UI using the private modules of Silica. So no Jolla store possible, but much nicer UX.

## Features

- **Tabbed main view:** Subscriptions, Episodes (all episodes of all podcasts, newest first) and Queue
- Subscribe via RSS URL or OPML import; refresh all feeds with a per-podcast progress indicator
- Stream or **download** episodes; delete single downloads or all played ones
- **Queue as a priority list:** the top plays next, finished episodes leave the queue;
  "Play next", "Move to top" and tap-to-place reordering
- **Show notes** with tappable links, copy to clipboard, and play / queue / download actions
- Played time and length in all lists; resume where you left off
- Variable speed (0.75×–2×) and sleep timer with countdown
- **Lock screen and Bluetooth headset controls** (MPRIS), cover actions (play/pause, skip back)
- Restores the last episode (paused) on app start
- Settings: add downloads to the queue, delete downloads when an episode finishes

## Install

Build the RPM (see below) and install it on the device:

```bash
pkcon install-local harbour-hotpods-2.0.0-1.aarch64.rpm
# or on older 32-bit devices:
pkcon install-local harbour-hotpods-2.0.0-1.armv7hl.rpm
```

HotPods can be installed next to harbour-casts; they don't share any files.

### Moving over from harbour-casts

HotPods uses its own data folders, so it starts without subscriptions. To take your
subscriptions, queue and playback positions along, copy the data once while both apps are
closed (start HotPods once first, so its folders exist):

```bash
cp ~/.local/share/harbour-casts/harbour-casts/casts.db  ~/.local/share/harbour-hotpods/harbour-hotpods/
cp ~/.local/share/harbour-casts/harbour-casts/state.ini ~/.local/share/harbour-hotpods/harbour-hotpods/
```

Cover art is fetched again. For episodes downloaded with harbour-casts (`~/Downloads/Casts/`),
either:

- **move them over:** move the files and update the stored paths once (both apps closed):

  ```bash
  mkdir -p ~/Downloads/HotPods
  mv ~/Downloads/Casts/* ~/Downloads/HotPods/
  sqlite3 ~/.local/share/harbour-hotpods/harbour-hotpods/casts.db \
    "UPDATE episodes SET local_path = replace(local_path, '/Downloads/Casts/', '/Downloads/HotPods/');"
  ```

- **or download them again** in HotPods (and delete `~/Downloads/Casts/`).

Afterwards harbour-casts can be uninstalled.

## Build

Requires the [Sailfish SDK](https://sailfishos.org/wiki/Application_SDK) (e.g. target
`SailfishOS-5.1.0.11-aarch64`) and Docker access for `sfdk`.

```bash
./scripts/build.sh          # build with sfdk
./scripts/build.sh --clean  # clean rebuild
./scripts/package.sh        # build + copy RPM to dist/
```

Override the SDK binary if needed:

```bash
SFDK=/path/to/sfdk ./scripts/build.sh
```

## Data locations

| Path | Purpose |
|------|---------|
| `~/.local/share/harbour-hotpods/harbour-hotpods/` | SQLite database (`casts.db`), settings and player state (`state.ini`) |
| `~/.cache/harbour-hotpods/harbour-hotpods/artwork/` | Cached podcast artwork |
| `~/Downloads/HotPods/` | Downloaded episodes |

## Stack

- C++ / Qt 5: RSS parser, SQLite, `QNetworkAccessManager`, `QMediaPlayer`
- Silica QML UI, Amber MPRIS
- Sailjail profile for Internet, audio, downloads and user dirs

## Credits

HotPods is a fork of [harbour-casts](https://github.com/coagulalabs/harbour-casts) by 
coagulalabs, released under the BSD 3-Clause license.

## License

[BSD 3-Clause](LICENSE)
