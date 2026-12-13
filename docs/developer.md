# Developer guide

riban Tvheadend Client is a Roku SceneGraph app written in BrightScript. This guide covers building and installing it, versioning and publishing, configuring the home menu, and how the code and the server-side proxy are laid out. For using the app, see the [user guide](user-guide.md).

## Build and install

1. Turn on developer mode on the Roku: press **Home** 3×, **Up** 2×, **Right**, **Left**, **Right**, **Left**, **Right**, and set a password.
2. Build and install:
   ```sh
   make install ROKU_IP=x.x.x.x ROKU_PASS=yourdevpassword
   ```
   This builds `out/tvh-recordings.zip` and installs it as squashfs (smaller on the Roku and quicker to start). `ROKU_IP` defaults to the address in the `Makefile`. Or run `make` and upload `out/tvh-recordings.zip` at `http://<roku-ip>/` with *Install with squashfs*.
3. On first start, the app opens Settings: enter the server address, port (default 9981), and the username and password if the server needs a login.

Other targets: `make images` regenerates the button and menu icons and the store poster (`tools/make_images.py`; the channel icons and splash screens are drawn by hand), and `make clean` removes `out/`.

## Versioning

The version shown in the Settings title is `major.minor.build`:

- **major.minor** come from the most recent git tag, e.g. `v0.1` gives `0.1`. Tag a release to move them on.
- **build** counts up on every build. The count is kept in `.build_number` (not in git) and restarts at 1 when the tag changes.

`make` writes these into the packaged manifest (via `out/stage/manifest`); the `manifest` in the tree is not changed. `make VERSION=1.2.3` sets the version exactly instead and leaves `.build_number` alone.

## Publishing a release

The public channel takes a package signed with your developer key. The Roku makes it from the installed app, so the Roku must hold the key.

1. Once only: create a key with `telnet <roku-ip> 8080` and `genkey`, and keep the password and Dev ID it prints in `.dev_details` (not in git) as `Password: ...` and `DevID: ...`. On another Roku, or after a factory reset, put the key back from any earlier package instead: `make rekey PKG=out/tvh-recordings-1.0.0.pkg ROKU_PASS=yourdevpassword`. Keep `.dev_details` and a package safe: updates to the channel must be signed with the same key.
2. Package the release:
   ```sh
   make package VERSION=1.2.3 ROKU_PASS=yourdevpassword
   ```
   This checks the Roku holds the key for the Dev ID, sets the version in the `manifest` in the tree, builds and installs the app with that version, has the Roku sign it, and downloads `out/tvh-recordings-1.2.3.pkg`. The version must be higher than the one published.
3. Check the version in the Settings title on the Roku, then commit the manifest and tag the release, which also moves later development builds on to `1.2.<build>`:
   ```sh
   git commit -m "Version 1.2.3" manifest && git tag v1.2.3
   ```
4. In the Roku developer dashboard, open the channel, upload the package under *Package Upload*, update the store listing (what's new, screenshots) if needed, and submit it for review.

### Store artwork

- **Poster** (540×405 JPEG): `docs/store/poster_540x405.jpg`, made from `images/icon_focus_fhd.png` by `make images`.
- **Screenshots** (1920×1080 JPEG, up to six): `docs/screenshots/`, also shown in the README. With the app showing the screen you want on the Roku, run `ROKU_PASS=yourdevpassword tools/screenshot.sh NAME` to save it as `docs/screenshots/NAME.jpg`. A Roku with a 720p interface captures 1280×720, which is scaled up: a 1080p Roku gives sharper pictures. Only the app's graphics are captured, not video.

## Home menu layout

The home menu's tiles and grid are set in `config/home.xml`, which is packaged with the app and read when it starts:

```xml
<home columns="4" tileWidth="360" tileHeight="340" gap="40" iconSize="180">
    <tile id="epg" label="Live TV" icon="pkg:/images/home_live.png" />
    ...
    <tile id="video" label="Video" icon="pkg:/images/home_video.png" needs="video" />
</home>
```

- `columns`: tiles in a row; further tiles wrap onto more rows, and a short last row is centred.
- `tileWidth`, `tileHeight`, `gap`, `iconSize`: sizes in pixels on the 1920×1080 screen. The grid is centred below the title.
- Each `tile` is a view (`epg`, `recordings`, `timers`, `video`, `music`, `dvd` or `settings`), in order. `needs` (`video`, `music` or `dvd`) shows the tile only when that is available. Remove a tile to leave the view out.

If the file cannot be read, the app falls back to the standard tiles in a four-column grid.

## Memory

Rokus have little memory (a Roku Express can have well under 200 KB free for the app's data). `source/main.brs` enables Roku's memory warning (`roAppMemoryMonitor`) and low device memory (`roDeviceInfo`) events, logs the app's memory limit and use to the debug console, and sets `m.global.memoryLow` when memory runs short. Screens that cache data observe it: the TV guide then drops cached programmes for channels not on screen.

Large DLNA folders are fetched as titles only (a `Browse` with a `dc:title` filter, in pages of 2000), and full details are fetched 100 at a time for the rows around the focus, so the whole collection's details are never held at once.

## Layout

```
manifest                        app manifest (version numbers filled in by make; the last release's in git)
config/home.xml                 home menu layout: tiles, columns, tile size
source/main.brs                 entry point; memory events
components/MainScene.*          switches between screens
components/HomeScreen.*         home menu tiles
components/RecordingsScreen.*   list, details, options/info/delete
components/RecordingItem.xml    list row
components/TimersScreen.*       timers list, details, timer editing
components/EpgScreen.*          TV guide list view, search, programme menu
components/EpgGrid.brs          TV guide grid (timeline) view
components/SearchKeyboard.*     search keyboard
components/MenuDialog.*         menus and information views
components/SpinDialog.*         spin-wheel picker (timer times)
components/PlayerScreen.*       video, transport controls, resume saving
components/SettingsScreen.*     settings table (SettingItem.xml rows), DLNA server search
components/MediaScreen.*        Video and Music: DLNA folders, music playback
components/DvdScreen.*          DVD: menu pictures, buttons, options; titles play in the player
components/DlnaTask.*           DLNA: SSDP search, device description, ContentDirectory browsing
components/ApiTask.*            HTTP calls to Tvheadend, the proxy and TMDB
components/common/              shared helpers (settings, formatting, dialogs, disk usage, list navigation,
                                server change messages, timer editor, new timer, time picking)
proxy/                          MPEG-2 converter, DVD and gapless music service for the server
images/tvh_logo.png             Tvheadend logo mark (from tvheadend src/webui/static/img/logobig.png, GPL-3.0)
tools/make_images.py            regenerates button and menu icons, store poster
tools/screenshot.sh             captures a store screenshot from the Roku
docs/                           user and developer guides, privacy policy, terms, screenshots
```

Recordings and Timers follow changes on the server through Tvheadend's push messages (`/comet/poll`, as its web interface uses; see `components/common/watch.brs`), and reload each minute when those are not available.

## MPEG-2 converter (proxy)

`proxy/tvh_proxy.py` is a small HTTP service (port 9983) that runs on the Tvheadend server. `proxy/dvd.py` adds DVD playback. `proxy/install.sh` installs it as `tvh-mpeg2-proxy.service`; see the [user guide](user-guide.md#mpeg-2-converter-proxy) for installing it.

- **Codec check:** the app asks `/info/...` before first playing a `.ts` recording or live channel. The proxy checks the codec with `ffprobe`; the app remembers the answer (and, for channels, so does the server).
- **Low CPU use:** only the video is converted. The sound is passed through unchanged. Interlaced pictures are deinterlaced with `bwdif` to 50 frames a second, one per field, so motion is as smooth as broadcast TV (`--single-rate` halves that, for less CPU). The picture keeps its broadcast size, with its 16:9 shape written into the H.264 stream instead of being scaled (`--scale` scales instead, using more CPU). Recordings are converted at most 20 seconds ahead of playback (`--lead`).
- **Encoder:** the Pi 4 hardware encoder (`h264_v4l2m2m`) runs at 5 Mbit/s for TV (`--bitrate`) and 6 Mbit/s for DVDs (`--dvd-bitrate`). It is given a quality range (`-qmin`/`-qmax`), as it otherwise ignores the rate and gives about 2 Mbit/s. A Pi 4 converts 50 frame/s video at about 2.5× real time. The Pi has no MPEG-2 decoding hardware, so decoding uses the CPU.
- **Recorded lengths:** each recording is measured once with `ffprobe` in the background, at low priority. Results are cached in `~/.cache/tvh-proxy/durations.json`, keyed by file path and size.
- **Video stills** (`/thumb?u=<url>&t=<seconds>`): one JPEG frame from a DLNA video that far in (or from the start, if the video is shorter), at most 640 wide, made with ffmpeg (two at a time) and kept in `~/.cache/tvh-proxy/thumbs/` (the 1000 most recently used).
- **Gapless music** (`/music`): joins a folder's tracks into one stream; the app follows the playing track from the tracks' lengths. With `speed` (and `len` for a negative speed) it plays one track faster with `atempo` (pitch kept), or backwards with `areverse` over the `len` seconds before `start`: the music controls' rewind and fast forward. The app keeps its own queue (each entry a copy with an id, `qid`), separate from what is loaded in the Audio node (`srcQ`); when the queue is edited the stream carries on, and at the next track change, if the stream's next is not the queue's, it restarts at the queue's.
- **DVD:** the disc is read with libdvdnav, which runs the disc's own program. Menus are sent as a picture (the last frame of the menu's video with its decoded subpicture drawn on) plus the button positions. The first time a title longer than five minutes plays, about 10 s of it are sampled to find black bars to crop and whether film flagged as interlaced is really whole frames.

`tvh_proxy.py --help` lists all options.
