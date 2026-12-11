# Tvheadend client for Roku

riban Tvheadend Client is a Roku SceneGraph channel for tvheadend. Use it to browse and watch finished recordings, manage timers, and watch live TV.

| | |
|---|---|
| ![Home menu](docs/screenshots/home.jpg) | ![Recordings](docs/screenshots/recordings.jpg) |
| Home menu | Recordings, with details and disk usage |
| ![TV guide grid](docs/screenshots/guide-grid.jpg) | ![TV guide list](docs/screenshots/guide-list.jpg) |
| TV guide, grid view (programmes on now in green) | TV guide, list view |
| ![Timers](docs/screenshots/timers.jpg) | ![New timer](docs/screenshots/new-timer.jpg) |
| Timers | New timer |

## Features

- A list of finished recordings, newest first. It reloads each time you open it, and then keeps itself current from tvheadend's push messages (the same `/comet/poll` feed its web interface uses): a recording that finishes, is deleted or renamed appears straight away, resume points saved by another Roku or Kodi update as they change, and the disk bar follows the free space. Without push messages it reloads every minute. Each row shows the title, subtitle, channel, date, length and a progress bar if you have watched part of it. A side panel shows the full details and description of the selected recording. **Left/Right** scroll the details when they don't fit (a bar at the side shows where you are). At the top of the panel is a picture, with its space kept even when there isn't one so the text doesn't jump about: tvheadend's own when the guide data has one (UK Freeview data has none), otherwise one from TMDB (themoviedb.org) if Settings → *TMDB API key* is set. TMDB is searched by title: films use the year at the start of their description, and other programmes must match the title exactly so a news bulletin doesn't get some other show's picture. Answers are cached, so each title is looked up once. The tvheadend login is only ever sent to the tvheadend server. *This product uses the TMDB API but is not endorsed or certified by TMDB.*
- Play, pause, stop, fast forward, rewind, step forward and step back, info, and delete.
- Remembers where you stopped. Picking that recording again offers **Resume from H:MM:SS** or **Play from beginning**. When you watch to the end, the saved position is cleared.
- **Video** and **Music** from a DLNA (UPnP AV) media server such as MiniDLNA/ReadyMedia, Jellyfin, Plex or Gerbera, set in Settings → *DLNA media server*. See *DLNA media server* below.
- **DVD** from a drive plugged into the server running the MPEG-2 converter, with the disc's own menus. See *DVD* below.

## Remote controls

**Home menu**

The app opens on a row of large tiles: **Live TV** (the TV guide), **Recordings**, **Timers**, **Video** and **Music** (only when a DLNA media server is set up, answering and has that kind of media) and **Settings**. Left/Right move between them and OK opens one. This menu is the only way to switch views. Back in any view (or leaving Settings) returns here with the view you were last in highlighted (Recordings at startup). Back on the home menu asks whether to exit.

**Recordings list**

| Key | Action |
|---|---|
| OK | Info and options menu (its first item is Play / Resume) |
| Play/Pause | Resume right away, with no prompt |
| Up / Down | Move; wraps from the last recording to the first and back |
| Rewind / Fast Fwd | Page up / page down. Every list in the app pages with these keys |
| Right | While searching: back to the search keyboard |
| Left | Sorted by title (A-Z or Z-A): to the **A-Z column** beside the list, once the details are scrolled back to the top. Up/Down there move through **#** (titles that start before A: digits, symbols) and the letters, wrapping round: **Down** goes to the first recording under the next letter, **Up** to the last recording under the letter above, so the list moves the way the key points. Letters without recordings are dimmed and skipped. Z-A lists the letters the other way round. Right, OK or Back return to the list; Play/Pause plays the recording shown. The letter is that of the title as sorted, so "The Kid..." is under K when *Ignore when sorting by title* has "The" |
| ✱ (Options) | Same menu: Resume / Play from beginning / Mark as not played (when it has a resume point) / Sort / Media info / Search / Delete. Up/Down choose (wrapping), Left/Right scroll the info, Back or ✱ close. Cancelling a sub-menu (delete, search, sort) returns to this menu |
| Back | End the search if one is active, otherwise return to the home menu |

The current date and time are shown at the top right of every screen except the player. The bottom of the details panel shows the number and total running time of all recordings (and of the matches while searching). Below that is the recording disk: the space used by recordings, the free space and the disk size, with a bar showing how full the disk is. The bar turns red when free space falls below Settings → *Low disk warning* (default `50GB`; also e.g. `500MB`, `1TB`, `10%` of the disk, or `off`). These figures come from tvheadend's web interface feed (`/comet/poll`). If several disks or mount points are involved, they may not match the real storage.

**Search** (✱ → Search...) opens a keyboard in place of the details panel, and the list filters as you type. It matches the title, episode and description (not the channel), ignoring case. See *Search keyboards* below. **Sort** from the ✱ menu. The options are newest first, oldest first, title A-Z or Z-A (ignoring a leading "The", "A" or "An" by default; the words are set in Settings → *Ignore when sorting by title*; episodes of the same title oldest first), channel (newest first within each channel), and longest or shortest first. The chosen sort order is remembered.

**Search keyboards**

Searching works the same way on every screen. The keyboard sits beside the list, and the list filters as you type.
- **Moving between them:** the arrow towards the list (Left at the keyboard's left edge, or Right in the TV guide) moves to the results. The opposite arrow on the list goes back to the keyboard.
- **Back on the keyboard:** in Recordings and Timers, cancels the search and shows the full list again. In the TV guide it moves to the results and keeps them.
- **Back on the results:** ends the search.
- **Keys on the keyboard:** ✱ clears the text, Up/Down wrap between the top and bottom rows, Rewind deletes a letter and Fast Forward types a space.

In Recordings and Timers the keyboard takes the place of the details panel on the right, and stays there while you look through the results; the details come back when the search ends. In the TV guide it takes the place of the channel list on the left.

**Timers**

The Timers screen looks like Recordings. The list of upcoming and in-progress recordings is on the left; each is marked Scheduled, Recording or Disabled. The panel on the right shows the selected timer's channel, time, length, padding, priority and description. At the bottom of the panel are the number and total length of the timers, and the recording disk usage. OK opens a menu where you can:
- turn the timer on or off,
- change *Start early* / *End late* padding ("Default" uses the server's setting),
- change the priority,
- **Save changes**, or **Cancel timer** (**Cancel timer & stop recording** if it is recording now; the part recorded so far is kept).

Leaving the menu with unsaved changes asks whether to save them. Up/Down wrap, Rewind/Fast Fwd page, ✱ opens a menu with search and **New timer...**, and Back returns to the home menu. The list reloads each time you open it and then keeps itself current from tvheadend's push messages, like Recordings: timers added, changed or removed elsewhere (the web interface, Kodi, another Roku, a series rule) show up straight away.

**New timer** records a channel between two times, without a guide entry. It asks for the channel, the start (day, up to two weeks ahead, and time), the end time and an optional title, which defaults to the channel name. Changing the start keeps the length. Padding and priority can be set afterwards with the timer editor. The TV guide's ✱ menu has **New timer...** too, filled in from the selected programme.

Times are set with spin wheels: Up/Down change the selected wheel, Left/Right move between the day, hour and minute wheels, Rewind/Fast Fwd move by 10, OK sets and Back cancels. The hour wheel runs 12 AM to 11 PM, so spinning past 11 AM gives 12 PM. An end time earlier than the start means the next day, and the picker shows the resulting length as you spin.

![Time picker](docs/screenshots/time-picker.jpg)

The timer editor also has **Start** and **End** for timers made this way (only *End* while it is recording). Timers made from the guide follow the guide's times, so tvheadend would undo a change to them; use *Start early* / *End late* instead. **Search** (✱ → Search...) filters by title, episode and description.

**TV guide**

The guide has two views. **Instant Replay** switches between them, or use ✱ → *Grid view* / *List view*. Live TV always opens on the channel list.

*Grid view:* channels are in a column on the left, and each channel's programmes are blocks along a timeline to the right.
- **Layout:** the timeline covers two and a half hours, with times along the top. Blocks alternate between two shades so neighbouring programmes stand out. Programmes on now have a green background.
- **Markers:** a yellow vertical line marks the current time. A red dot marks a programme with a timer recording set, or recording now. A dim red dot means its timer is disabled.
- **Moving:** Up/Down change channel (wrapping) and Left/Right move to the previous or next programme. The timeline scrolls as needed, and you can't go back before the current half hour. Rewind/Fast Fwd jump back or forward one day.
- **Loading:** the grid loads programmes only for the channels on screen and about a day around the time shown, so it stays quick to move around.
- **Search** (✱ → Search...): the keyboard opens over the left of the grid. After a short pause in typing (2+ letters), the grid shows only the programmes whose title or description contains the text, across all channels and days, and the header gives the number found. Right or Back moves to the results. Up/Down then skip channels without matches, and Left/Right move between matches. Back ends the search; ✱ → Search... edits it. At most 500 matches are returned, shown as "500+".
- **Details:** the focused programme's title, time, length and description are shown below the grid.
- **Actions:** OK opens the programme menu (record, cancel, watch live), Play watches the channel live, and Back returns to the home menu.

*List view:* channels are on the left and the selected channel's programmes on the right. Each channel has a bar showing how far through its current programme it is, and a red dot before its name while it is recording (both update every minute). Programmes are marked Scheduled, Recording or Recorded. Right moves to the programmes, and Left or Back returns to the channels. OK (or ✱) opens the menu for what is selected. On a channel: *Watch live* and *Programmes*. On a programme: its details with *Watch live*, *Record*, *Record series* (a tvheadend series rule, using the guide's series link, else the title) or *Edit timer* / *Cancel timer*. Both menus end with the guide's own items: *New timer...* (from the programme's times when on one), *Search...*, *End search* while searching, *Grid view* / *List view* and *Refresh*. Rewind/Fast Fwd page through a list. OK on a programme shows its details with **Record**, or for one with a timer **Edit timer** and **Cancel timer** (**Cancel timer & stop recording** while it records). **Edit timer** opens the same timer editor as the Timers screen; closing it (Close or Back) returns to the guide. Back on the channel list returns to the home menu.

**Search** (✱ → Search...) replaces the channel list with a keyboard. After a short pause in typing (2+ letters) it lists programmes on all channels whose title or description contains the text, with their channel. With fewer than 2 letters (or after clearing the text) the list shows the selected channel's programmes again. Play or *Watch live* tunes a result that is on now.

**Live TV**

To watch a channel live from the TV guide, do any of these:
- press **Play** on a channel or programme,
- choose **Watch live** in the menu of a programme that is on now,
- choose **Watch live** in a channel's menu.

The info bar shows the current programme's start and end and how far it has got. Up/Down change channel, OK opens the control bar (channel, TV guide, channel list, stop, programme info, media info, picture size), and Back stops and returns to the guide.

**Picture in picture:** the control bar's *TV guide* and *Channel list* icons open the guide (grid or list view) with the live picture shrunk into the bottom-right corner. Browse as usual. Play (or *Watch live*) tunes the chosen channel and returns to full screen, and Back returns to full screen on the same channel. Live TV has no pause or seeking, because tvheadend timeshift isn't used. The stream reconnects automatically if it drops.

Live TV uses the **Live TV stream profile** from Settings. Choose a profile that transcodes to H.264 + AAC so MPEG-2 channels play on the Roku; see below.

**Player**

| Key | Action |
|---|---|
| Play/Pause | Pause or resume. Also confirms a scan or step |
| OK | Control bar (below). Also confirms a scan or step |
| Right / Left | Step forward / back (default 30 s). When paused, the picture moves to the new point and stays paused |
| Instant Replay | Short step back (default 10 s) |
| Rewind / Fast Fwd | Scan. Press again for 2×, 4×, … up to 128×. OK jumps to the position, Back cancels |
| Back | Hide the info bar (or control bar) if it is showing; otherwise stop and return to the list. The position is saved |

**Media info** (in the recordings menu, and in the player's Down menu) lists what tvheadend knows about the recording: episode, year, genre, age rating, recorded and scheduled times, padding, status and stream errors, file size and average bitrate, file name, recording profile, who created it, series or time rule, and comment. During playback it also shows what the Roku reports: video and audio codec, container, bitrate, network speed, audio and subtitle tracks, and the picture size setting.

Step presses add up: pressing Right three times quickly makes one 90-second jump.

**Control bar:** OK shows a row of icons above the progress bar: step back, rewind, play/pause, fast forward, step forward, stop, recording info, media info and picture size (for live TV: previous/next channel, stop, programme info, media info, picture size). Left/Right choose, OK selects, Back closes it; recording and media info show over the playing video without pausing it; it also closes itself after 10 seconds without a key press. (The system keeps ✱ for its own Options panel during video.)

**Live TV:** Play/Pause pauses the picture and resumes from the same point (tested for several minutes; if the stream has dropped by then it restarts at live). Up/Down change channel; press several times to skip through, and the channel is tuned after a short pause. Back returns to the TV guide with that channel selected.

While scanning, the picture jumps to the scan position every two seconds (every four through the MPEG-2 converter, which restarts at each point; sound muted). OK plays from there; Back returns to where the scan started. tvheadend's play tickets expire after about five minutes; if a seek is refused, or the ticket is old, the app fetches a new one and restarts the stream at the right place. Allowing plain (Basic) HTTP authentication in tvheadend avoids tickets altogether.

## Install (sideload)

1. Turn on developer mode on the Roku: press Home 3×, Up 2×, Right, Left, Right, Left, Right, and set a password.
2. Build and install:
   ```sh
   make install ROKU_PASS=yourdevpassword            # ROKU_IP defaults to 192.168.1.151
   ```
   This installs the app as squashfs (smaller on the Roku and quicker to start). Or run `make` and upload `out/tvh-recordings.zip` at `http://<roku-ip>/` with *Install with squashfs*.
3. On first start, enter the server address, port (default 9981), and a username and password if your server needs a login.

## tvheadend requirements

- The user needs the **Web interface** and **Video recorder** permissions. The TV guide also needs access to the channels and EPG. Deleting recordings also needs permission to remove recordings.
- Authentication: the app tries digest first and then plain (Basic) authentication.
  - Video playback works best if *Configuration → General → Base → HTTP authentication* allows **plain** (Basic) or **both**. The Roku video player can then send credentials directly.
  - If the server accepts **digest only**, the app plays through a `/play/ticket/...` URL. Tickets expire after a few minutes. If a seek fails after that, the app gets a new ticket and continues from the same spot.
- Codec: Roku devices play H.264 and HEVC in MPEG-TS or MKV. Many devices **cannot decode MPEG-2 video**, which is common for SD DVB/ATSC broadcasts. A typical symptom is a small picture in the top-left with green on the right and bottom. For those channels, record with a transcoding profile that produces H.264.

## MPEG-2 shown small with a green border

Some Rokus decode MPEG-2 but show the picture small in the top-left, with green filling the rest. During playback, press **Down** and choose **Adjust picture size**:

| Key | Action |
|---|---|
| Rew / Fwd | Choose the source picture size (720×576, 720×480, …). This sets the zoom to *fit* |
| Up / Down | Zoom in / out. The picture keeps its shape; extra height is cropped evenly top and bottom |
| Play | Reset to the default |
| OK | Save |
| Back | Cancel |

MPEG-2 in MPEG-TS defaults to **704 x 576 at 188%**. Settings are saved per codec and container (e.g. `MPEG2-TS`, `MPEG2-MKV`).

Roku keeps the video frame's 16:9 shape and ignores attempts to scale the video sideways, so a 720×576 picture is shown slightly squashed (1.25:1). The app cannot widen it. Use your TV's own zoom/stretch picture setting, or transcode on the server, for true 16:9. Any green left at the edges is covered by black bars.

Stretch it until the picture fills the screen and the green is pushed off the edges. The setting is saved per video codec, so it applies automatically to all MPEG-2 recordings and live channels and leaves H.264 at normal size.

## MPEG-2 converter (proxy)

Some Rokus show MPEG-2 small, with a green border. The optional proxy in `proxy/` runs on the tvheadend server and converts MPEG-2 to H.264 as you watch. On a Raspberry Pi 4 it uses the hardware H.264 encoder (`h264_v4l2m2m`), falling back to software if that fails. Recordings are read straight from disk; live channels come from tvheadend.

- **Which streams:** `.ts` recordings and live channels are assumed to be MPEG-2. Before playing one for the first time, the app asks the proxy (`/info/...`), which checks the codec; the answer is remembered on the Roku (and, for channels, on the server). MPEG-2 plays through the proxy, anything else direct. `.mkv`/`.mp4` files always play direct.
- **Low CPU use:** only the video is converted. The sound is passed through unchanged, interlaced pictures are deinterlaced with `bwdif` to 50 frames a second, one per field, so motion is as smooth as on broadcast TV (`--single-rate` halves that, for less CPU), and the picture keeps its broadcast size with its 16:9 shape written into the H.264 stream instead of being scaled (`--scale` scales instead, using more CPU). Recordings are converted at most 20 seconds ahead of playback (`--lead`). The hardware encoder runs at 5 Mbit/s for TV (`--bitrate`) and 6 Mbit/s for DVDs (`--dvd-bitrate`), enough to keep detail on an HD TV; it is told a quality range (`-qmin`/`-qmax`) as it otherwise ignores the rate and gives about 2 Mbit/s. A Pi 4 keeps up with 50 frame/s conversion at about 2.5x real time.
- **Jumps** (steps, scans, resume) restart the conversion at the new point, which takes a second or two.
- **Login:** the app passes your tvheadend username and password; the proxy checks them with tvheadend, so no password is stored on the server.
- **If the proxy can't be reached** the app plays direct, as before (use *Adjust picture size*).
- **Recorded lengths:** tvheadend only knows a recording's scheduled times, so one cut short still shows its full length. The proxy measures each file with `ffprobe` (once, in the background, at low priority; the first pass over ~700 recordings takes about 15 minutes) and the app shows the real length, plus "(of 30m scheduled)" in the details when it is more than two minutes short. Results are cached in `~/.cache/tvh-proxy/durations.json`, keyed by file path and size.
- **Sound:** the **Audio** button in the OK control bar sets the sound mode for everything played through the proxy: *Original*, with the codec playing in brackets, e.g. *Original (AC-3)* (as broadcast or on the disc; Dolby Digital surround needs to be allowed in the Roku's Settings > Audio) or *Stereo* (converted to AAC on the server). The choice is remembered. For videos that play direct, the button lists the Roku's audio tracks, and surround follows the Roku's own settings.
- **Setting:** Settings → *MPEG-2 converter*: `auto` (the tvheadend server, port 9983), `off`, or an address such as `192.168.1.245:9983`.

Install on the server (needs Python 3, ffmpeg, and the service user in the `video` group for the hardware encoder):

```
mkdir -p ~/tvh-proxy && cp proxy/* ~/tvh-proxy/   # copy the files to the server
cd ~/tvh-proxy && sudo ./install.sh               # installs and starts tvh-mpeg2-proxy.service
journalctl -u tvh-mpeg2-proxy -f                  # its log
```

The service file runs it as user `brian`, group `video`, from `/home/brian/tvh-proxy`; edit `tvh-mpeg2-proxy.service` for another user or folder. `tvh_proxy.py --help` lists the options (port, tvheadend address, bitrates, DVD drive). DVD support is in `proxy/dvd.py`, next to `tvh_proxy.py`. The service runs with the `cdrom` group to read the drive.

## Live TV without re-encoding: the matroska profile

The *Pass* profile sends the broadcast MPEG-TS unchanged. tvheadend's built-in **matroska** profile repackages the same video and audio into MKV without re-encoding, and MKV stores the picture's 16:9 display shape separately. To try it, set *Settings → Live TV stream profile → matroska*; the app then plays the stream as MKV.

**Tested result:** on the Roku this was tested on, live TV with the matroska profile locks up the player, so keep the *Pass* profile there.

It is unknown whether a given Roku plays MPEG-2 inside MKV or honours the 16:9 shape. If live TV fails or looks the same, switch back to *(server default)* or *pass*.

The same works for recordings without re-encoding:
- Set *Stream profile = matroska* on the DVR profile for future recordings.
- Remux existing files with `ffmpeg -i in.ts -map 0 -c copy -aspect 16:9 out.mkv`.

## Hardware transcoding on a Raspberry Pi

tvheadend can transcode **live streams**, and recordings **while they are being recorded**. It **cannot transcode an existing recording during playback**; recordings are always served as stored.

1. *Configuration → Stream → Codec Profiles → Add*:
   - **Video**: codec `h264_v4l2m2m` (Pi 4, if your tvheadend build lists it) or `h264_omx` (Pi 2/3 on older OS releases). Use about 3000–5000 kbps and turn deinterlacing on for broadcast TV. A Pi 5 has no H.264 hardware encoder, so use `libx264` (software) there.
   - **Audio**: codec `aac`, 2 channels, 128–192 kbps.
2. *Configuration → Stream → Stream Profiles → Add → Transcode/av-lib*. Name it, e.g. `roku-h264`. Choose the MPEG-TS container and the two codec profiles above.
3. If the user's access entry restricts streaming profiles, allow `roku-h264` there.
4. In this app: *Settings → Live TV stream profile → roku-h264*.
5. Optional, for **future recordings**: *Configuration → Recording → Digital Video Recorder Profiles → (your profile) → Stream profile → roku-h264*. Recordings are then stored as H.264/AAC.

Notes:
- The Pi's H.264 encoder is hardware, but tvheadend decodes MPEG-2 in software (libav). That is fine for SD but heavy for HD MPEG-2 on older Pis.
- The encoder handles only a few streams at once. Live viewing and transcoded recordings share it.

**Video and Music**

| Key | Action |
|---|---|
| OK | Open a folder; play a video (offering to resume if you stopped part way); play a track, then the rest of the folder. On the track that is playing: open the music controls |
| Play/Pause | On a music folder: play everything in it, including the folders inside it (an album; an artist's albums; at most 3000 tracks), without opening it. Elsewhere in Music: pause / resume. Otherwise the same as OK |
| Left / Right | On the playing track: back / forward by the step in Settings (default 30 s). Elsewhere, Left moves to the **A-Z column** when there is one |
| Rewind / Fast Fwd | On the playing track: previous / next track (previous restarts the track first if it is more than 5 seconds in). Elsewhere: page up / page down |
| Instant Replay | Go to the playing track, opening its folder if you have moved elsewhere |
| Back | Up a folder; at the top, back to the home menu. Music keeps playing |

**A-Z column:** folders the server lists in A-Z order and that are longer than a screen (artists, albums, genres...) get the same A-Z column as Recordings: Left moves to it, Down goes to the first item under the next letter, Up to the last under the letter above, and Right, OK or Back return (OK opens the item, Play/Pause plays it). Lists in another order, such as an album's tracks, have none.

The list follows the music to the next track when it was on the one playing. Music plays on after you leave Music, until a recording, live TV or a video starts, or you stop it.

**Music controls** (OK on the playing track): a full-screen view of the track (album art, artist, album, track number, the next track and its position) with buttons like the video player's: previous track, back and forward by the step, pause/play, next track, **Shuffle** and **Stop**. Shuffle plays the tracks in random order (the playing track carries on, the rest are shuffled; turning it off continues in the folder's order) and is remembered: with it on, playing a track plays that one first, and Play/Pause on a folder starts at a random track. Left/Right choose a button, OK presses it, Play/Pause pauses, Rewind/Fast Fwd change track, Instant Replay steps back, and Back closes it. While audio plays the Roku keeps ✱ for its own sound options, so stopping is done here.

## DLNA media server

Settings → *DLNA media server* searches the network (SSDP) and lists the media servers that answer, with **Type an address...** (e.g. `192.168.1.245:8200`, or the full description URL; a bare address is taken as MiniDLNA's `/rootDesc.xml`) and **Off**.

- **Video** and **Music** tiles appear on the home menu each time it is shown, if the server answers and has that kind of media: its top-level *Video* / *Music* folders (MiniDLNA keeps them in `2` and `1` even when it shows only one at the top). A folder with nothing in it is left out, so a MiniDLNA serving only music shows just **Music**.
- Folders are shown as the server serves them (MiniDLNA: *Album*, *All Music*, *Artist*, *Folders*, *Genre*...). A folder holding only one folder is skipped, opening that folder in its place (MiniDLNA's *Folders* adds one for each media folder, e.g. *Folders › video › Brian*); the heading shows the full path and Back skips the whole chain. Long folders load in pages of 500, so they open at once. The side panel shows the album art, artist, album, track, length, size, year and format. Coming back from the home menu reopens the same folder, reloaded.
- **Videos** play in the normal player, straight from the media server (not through tvheadend or the MPEG-2 converter), so they must be in a format the Roku plays (MP4/MKV with H.264/HEVC, etc.). Resume points are kept on this Roku only.
- **Music** plays in the Music view, with what is playing, its position and the track number in the folder at the bottom of the panel. It keeps playing while you browse other folders and stops when you leave Music.
- **Gapless:** the Roku's audio player leaves a short gap between the tracks of a playlist, which breaks albums that run on. When the MPEG-2 converter (proxy) is set up, a folder of tracks in one format plays through it instead: it joins the tracks into one continuous FLAC stream (`/music`), and the app follows which track is playing from the tracks' lengths. Next/previous track and steps restart the stream at the new point (a second or so). Without the proxy, or if it fails, the Roku's own playlist is used, with its gaps.

## DVD

A USB DVD drive on the server running the MPEG-2 converter (proxy) plays on the Roku, menus and all. The **DVD** tile appears on the home menu when the proxy finds a drive (`/dev/sr0`; `--dvd` sets another). The proxy reads the disc with libdvdnav, which runs the disc's own program (first-play, menus, title links). libdvdread decrypts CSS-protected discs when libdvdcss is installed: `install.sh` installs `libdvdnav4` and `libdvd-pkg`, which downloads and builds libdvdcss. The app warns when it is missing, because encrypted discs then show garbled video.

- **Menus** are shown as a picture of the menu: the last frame of its video, with its subpicture drawn on (decoded by the proxy). The selected button is outlined in blue. **Arrows** move between buttons as the disc defines, **OK** presses one. Motion menus show a single frame. A picture without buttons waits for **OK**.
- **Titles** play in the normal player. The proxy converts the MPEG-2 to H.264 with the hardware encoder. Dolby Digital (AC-3) is passed on as it is; DTS and LPCM become stereo AAC. The first time a title of five minutes or more plays, the proxy samples it (about 10 s, once per title while the proxy runs): black bars recorded in the picture are cropped off (a wide film letterboxed in a 4:3 frame would otherwise have borders on all four sides), and film stored as whole frames but flagged interlaced, usual on PAL discs, is not deinterlaced (that only makes it shimmer). **Left/Right**, scan and the progress bar work as for recordings: each jump restarts the conversion at that time. **Up/Down** go to the next and previous chapter. **Back** (twice) goes to the disc's menu. When a title ends, the disc carries on by itself, to its menu or to the next title.
- **First play:** many discs go from their intro straight into the film. When a newly opened disc starts its main title (ten minutes or more, at least half the longest) before any key is pressed, the proxy calls the disc's menu instead, as a player would on a disc that asks to.
- **Options (\*)**: main menu, title menu, *Play a title...* (titles of two minutes or more, the longest nine), start the disc again, eject, leave. **Back** leaves the DVD screen; the disc stays where it was, so going back continues from there.
- One disc, one viewer: the disc's position is shared, so two Rokus on the DVD screen at once would move each other.
- **Audio** (in the OK control bar) lists the disc's audio tracks (e.g. *English AC-3 5.1*) and the sound mode. Subtitles are not offered; subpictures are drawn only in menus.
- 25 frame/s film can judder a little on a TV run at 60 Hz. If the Roku offers *Auto-adjust display refresh rate* (Settings > Display type), turn it on.

## Notes

- **Resume points** (Settings → *Resume points*):
  - **Shared** (the default): where you stopped is saved on the tvheadend server, in the recording's play position (the same one Kodi uses), so every Roku resumes from the same point. The tvheadend login needs permission to edit recordings. It is one position per recording, shared by all users.
  - **This Roku only**: saved in the Roku's registry.
  - A point saved on this Roku before switching to Shared is still offered until the recording is played again.
- **Programme details** are split into lines: the episode ("8/15." becomes *Episode 8 of 15*) or film year ("(2022)" at the start or "[2002]" at the end), the description, a content warning, and flags such as *Subtitles*, *Audio description* or *Also in HD*. A title the guide cut short ("…Look..." / "...East.") is joined up again. On films the guide puts the description in the episode field; it is shown as the description.
- Fast forward and rewind move a position marker while the video is paused, then jump to it. The Roku player cannot play faster than real time.

## Layout

```
manifest
source/main.brs                 entry point
components/MainScene.*          switches between screens
components/HomeScreen.*         home menu tiles
components/RecordingsScreen.*   list, details, options/info/delete
components/RecordingItem.xml    list row
components/TimersScreen.*       timers list, details, timer editing
components/EpgScreen.*          TV guide list view, search, programme menu
components/EpgGrid.brs          TV guide grid (timeline) view
components/SearchKeyboard.*     search keyboard
components/SpinDialog.*         spin-wheel picker (timer times)
components/PlayerScreen.*       video + custom transport controls + resume saving
components/SettingsScreen.*     server / login / step sizes / DLNA server search
components/MediaScreen.*        Video and Music: DLNA folders, music playback
components/DvdScreen.*          DVD: menu pictures, buttons, options; titles play in the player
components/DlnaTask.*           DLNA: SSDP search, device description, ContentDirectory browsing
components/ApiTask.*            HTTP calls to tvheadend (list, delete, play URL)
components/common/              shared helpers (registry, formatting, dialogs, disk usage, timer editor, new timer, time picking)
tools/make_images.py            regenerates icons/splash
```

## Gratitude

If you find this app useful, feel free to make a gesture of your appreciation by [buying me a coffee](https://buymeacoffee.com/riban).
