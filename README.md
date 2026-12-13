# Tvheadend client for Roku

riban Tvheadend Client is a Roku SceneGraph channel for Tvheadend. Use it to browse and watch finished recordings, manage timers, and watch live TV.

| | |
|---|---|
| ![Home menu](docs/screenshots/home.jpg) | ![Recordings](docs/screenshots/recordings.jpg) |
| Home menu | Recordings, with details and disk usage |
| ![TV guide grid](docs/screenshots/guide-grid.jpg) | ![TV guide list](docs/screenshots/guide-list.jpg) |
| TV guide, grid view (programmes on now in green) | TV guide, list view |
| ![Timers](docs/screenshots/timers.jpg) | ![New timer](docs/screenshots/new-timer.jpg) |
| Timers | New timer |

## Features

- A list of finished recordings with configurable sort, search and fast jump navigation. A recording that finishes, is deleted or renamed appears straight away, resume points saved by another Roku or Kodi update as they change, and the disk bar follows the free space. Each row shows the title, subtitle, channel, date, length and a progress bar if you have watched part of it. A side panel shows the full details and description of the selected recording. **Left/Right** scroll the details when they don't fit (a bar at the side shows where you are). At the top of the panel is a thumbnail picture: Tvheadend's own when the guide data has one (UK Freeview data has none), otherwise one from TMDB (themoviedb.org) if *TMDB API key* is configured. (TMDB is searched by title: films use the year at the start of their description, and other programmes must match the title exactly so a news bulletin doesn't get some other show's picture.Answers are cached, so each title is looked up once.) The Tvheadend login is only ever sent to the Tvheadend server. *This product uses the TMDB API but is not endorsed or certified by TMDB.*
- Play, pause, stop, fast forward, rewind, step forward and step back, info, and delete.
- Remembers where you stopped. Picking that recording again offers **Resume from H:MM:SS** or **Play from beginning**. When you watch to the end, the saved position is cleared.
- **Video** and **Music** from a DLNA (UPnP AV) media server such as MiniDLNA/ReadyMedia, Jellyfin, Plex or Gerbera, set in Settings → *DLNA media server*. See *DLNA media server* below.
- **DVD** from a drive plugged into the server running the MPEG-2 converter, with the disc's own menus. See *DVD* below.
- The current date and time are shown at the top right of every screen except the player. 

## Remote controls

**Home menu**

The app opens on a row of large tiles: **Live TV** (the TV guide), **Recordings**, **Timers**, **Video** and **Music** (only when a DLNA media server is set up, answering and has that kind of media), **DVD** (if available) and **Settings**. **Left/Right** move between them and **OK** opens one. **BACK**in any view returns here with the view you were last in highlighted (Recordings at startup). **BACK** on the home menu asks for confirmation to exit app.

**Recordings list**

| Key | Action |
|---|---|
| OK | Info and options menu (its first item is Play / Resume) |
| Play/Pause | Resume playback |
| Up / Down | Move highlight cursor - wraps at end of list |
| Rewind / Fast Fwd | Page up / page down. |
| Right | While searching: back to the search keyboard |
| Left | Access **A-Z column** if sorted by title (A-Z or Z-A). **Up / Down** now jumps between entries starting with selected letter. Letters without recordings are dimmed and skipped. Z-A lists the letters the other way round. **Right** or **OK** return to the list.  |
| Back | End the search if one is active, otherwise return to the home menu |

The bottom of the details panel shows the quantity and total running time of all recordings (and of the matches while searching). Below that is the recording disk: the space used by recordings, the free space and the disk size, with a bar showing how full the disk is. The bar turns red when free space falls below Settings → *Low disk warning* (default `50GB`). These figures come from Tvheadend's web interface feed (`/comet/poll`). If several disks or mount points are involved, they may not match the real storage.

**Options Menu**

Press **OK** to show a context menu:

- **Play** (or **Play from beginning** if already played) starts playback from the beginning of the programme.
- **Resume from 12:32** (if already started) resumes playback from the last stopped position.
- **Markd as not played** (if already started) resets play position to start.
- **Sort** selects the list sort order: newest first, oldest first, title A-Z or Z-A (ignoring a leading "The", "A" or "An" by default - the words are set in Settings → *Ignore when sorting by title*. Episodes of the same title are shown oldest first), channel (newest first within each channel), and longest or shortest first. The chosen sort order is remembered.
- **Media info** shows information about the selected media, e.g. recorded channel, date of recording, description, etc.
- **Search** opens a keyboard in place of the details panel. The list filters as you type. It matches the title, episode and description (not the channel), ignoring case. See *Search keyboards* below.
- **Delete recording** asks for confirmation to delete the recording on the server.

**Search keyboards**

Searching works the same way on every screen. The keyboard sits beside the list, and the list filters as you type.
- **Moving between them:** the arrow towards the list (Left at the keyboard's left edge, or Right in the TV guide) moves to the results. The opposite arrow on the list goes back to the keyboard.
- **Back on the keyboard:** in Recordings and Timers, cancels the search and shows the full list again. In the TV guide it moves to the results and keeps them.
- **Back on the results:** ends the search.
- **Keys on the keyboard:** ✱ clears the text, **Up/Down** wrap between the top and bottom rows, **Rewind** and **Fast Forward** act as page up and down, **Replay** deletes a letter and **Play** types a space.

In Recordings and Timers the keyboard takes the place of the details panel on the right, and stays there while you look through the results; the details come back when the search ends. In the TV guide it takes the place of the channel list on the left.

**Timers**

The Timers screen looks similar to Recordings. The list of upcoming and in-progress recordings is on the left. Each is marked Scheduled, Recording or Disabled. The panel on the right shows the selected timer's channel, time, length, padding, priority and description. At the bottom of the panel are the quantity and total length of the timers, and the recording disk usage.

**Timer Options Menu**

Press **OK** to show a context menu:

- Toggle timer **Enabled**.
- Set **Start** / **End** times (for manual timers only).
- Set **Start early** / **End late** padding ("Default" uses the server's setting).
- Set timer priority.
- **Save changes**
- **Cancel timer** deletes the timer and stops recording for current timers.

Leaving the menu with unsaved changes asks for confirmation.

**Options Menu**

✱ opens an options menu:

- **Edit timer** opens the **Timer Options Menu** (see above).
- **New timer...** allows adding a new manual timer.
- **Search** opens the reducing search filter.

Times and dates are set with a spinner:

![Time picker](docs/screenshots/time-picker.jpg)

**TV guide**

The guide has two views: *Grid view* and *List view*. **Instant Replay** button switches between them. Live TV always opens on the *List view*.

**List view**

Two lists, channels on the left and the selected channel's programmes on the right. Each channel has a bar showing how far through its current programme it is, and a red dot before its name indicates it is recording (both update every minute). Programmes may be labelled; *Scheduled*, *Recording* or *Recorded*. Use the **Left** and **Right** buttons to move the highlight cursor between programmes and channels. Pressing **OK** (or ✱) whilst a channel is highlighted opens the **Channel Options Menu** or whilst a programme is highlighted opens the **Programme Options Menu**.

**Channel Options Menu**

- **Whatch live"** starts streaming the channel.
- **New timer...** allows adding a new manual timer, defaulting to this channel. 
- **Search** opens the reducing search filter.
- **Grid view** switches to ghe EPG grid view.
- **Refresh** forces a refresh of the programme list.

**Programme Options Menu**

- **Watch live** (only on current programme) start streaming the channel.
- **Record** adds a timer for the programme, starting recording immediately if it is the current programme.
- **Edit timer** (if timer set) edits the programme's timer.
- **Cancel timer** (if timer set) deletes the timer and stops recording.
- **Record series** adds a series timere for the programme.
- **New timer...** allows adding a new manual timer, defaulting to this channel. 
- **Search** opens the reducing search filter.
- **Grid view** switches to ghe EPG grid view.
- **Refresh** forces a refresh of the programme list.

**Grid View**

The EPG is shown as a grid with channels on the left and time along the top, spanning two and a half hours. Each programme is shown as an alternating shaded box with the current programmes shown with green background.
the right. A yellow vertical line indicates the current time. A red dot indicates a programme with a timere set (dim if disabled). Navigate the grid with the arrow keys. **Rewind** and **Fast Forward** move a whole day. Pressing **OK** shows the **Programme Options Menu** described above. The highlighted programme's title, time, length and description are shown below the grid.

The reducing search filter acts after a short pause in typing (2+ letters). The grid shows only the programmes whose title or description contains the text, across all channels and days, and the header gives the number found. **Right** or **Back** moves to the results. **Up**/**Down** skip channels without matches, and **Left**/**Right** move between matches. **Back** ends the search. **Programme Options Menu** → **Search...** edits the existing search criteria. At most 500 matches are returned, shown as "500+".

**Live TV**

To watch a channel live from the TV guide, do any of these:
- Press **Play** on a channel or programme,
- Choose **Watch live** in the menu of a programme that is on now,
- Choose **Watch live** in a channel's menu.

**Up**/**Down** change channel.

Press **OK** to show the control bar with info overlay. The current programme's details and progress are shown with action buttons:

- **Previous / Next Channel** switches channel
- **TV Guide** shows the EPG grid with Picture in Picture of the current programme.
- **Channel List** shows the channel list with Picture in Picture of the current programme.
- **Stop** stops streaming.
- **Audio Menu** allows selection of the audio decoding options.
- **Programme Info** shows details of the current programme.
- **Media Info** shows streaming info.
- **Picture Size** adjusts the scaling for this type of stream.

The control bar auto hides and can be manually hidden with the **Back** button.

Press **Play/Pause** to pause and resume live TV.

Live TV uses the **Live TV stream profile** from Settings. Choose a profile that transcodes to H.264 + AAC so MPEG-2 channels play on the Roku; see below.

**Recordings Player**

| Key | Action |
|---|---|
| Play/Pause | Pause or resume |
| OK | Control bar |
| Right / Left | Step forward / back (default 30 s). When paused, the picture moves to the new point and stays paused |
| Instant Replay | Short step back (default 10 s) |
| Rewind / Fast Fwd | Scan. Press again for 2×, 4×, … up to 128×. OK jumps to the position, Back cancels |
| Back | Hide the info bar (or control bar) if it is showing, otherwise stop and return to the list. The position is saved |

**Media info** (in the recordings menu, and in the player's Down menu) lists what Tvheadend knows about the recording: episode, year, genre, age rating, recorded and scheduled times, padding, status and stream errors, file size and average bitrate, file name, recording profile, who created it, series or time rule, and comment. During playback it also shows what the Roku reports: video and audio codec, container, bitrate, network speed, audio and subtitle tracks, and the picture size setting.

Press **OK** to show the **Control bar:**, a row of icons above the progress bar: step back, rewind, play/pause, fast forward, step forward, stop, recording info, media info and picture size (for live TV: previous/next channel, stop, programme info, media info, picture size). Left/Right choose, OK selects, Back closes it; recording and media info show over the playing video without pausing it; it also closes itself after 10 seconds without a key press.

While scanning (rew / fwd), the picture jumps to the scan position every two seconds (every four through the MPEG-2 converter, which restarts at each point; sound muted). **OK** plays from there. **Back** returns to where the scan started. Tvheadend's play tickets expire after about five minutes; if a seek is refused, or the ticket is old, the app fetches a new one and restarts the stream at the right place. Allowing plain (Basic) HTTP authentication in Tvheadend avoids tickets altogether.

## Notes

- **Resume points** (Settings → *Resume points*):
  - **Shared** (the default): where you stopped is saved on the Tvheadend server, in the recording's play position (the same one Kodi uses), so every Roku resumes from the same point. The Tvheadend login needs permission to edit recordings. It is one position per recording, shared by all users.
  - **This Roku only**: saved in the Roku's registry.
  - A point saved on this Roku before switching to Shared is still offered until the recording is played again.
- **Programme details** are split into lines: the episode ("8/15." becomes *Episode 8 of 15*) or film year ("(2022)" at the start or "[2002]" at the end), the description, a content warning, and flags such as *Subtitles*, *Audio description* or *Also in HD*. A title the guide cut short ("…Look..." / "...East.") is joined up again. On films the guide puts the description in the episode field; it is shown as the description.
- Fast forward and rewind move a position marker while the video is paused, then jump to it. The Roku player cannot play faster than real time.

## DLNA media server

The app can playback from a DLNA media server. This is disabled by default. In the **Settings** menu, select **DLNA media server** which searches the network (SSDP) and lists the media servers that answer, or you can manually enter an address (e.g. `192.168.1.1:8200`, or the full description URL. A bare address is taken as MiniDLNA's `/rootDesc.xml`). **Off** disables DLNA.

- **Video** and **Music** tiles appear on the home menu, if the server answers and has that kind of media. Empty folders are not shown, e.g. a DLNA serving only music shows just **Music**.
- Folders are shown as the server serves them, e.g. MiniDLNA shows: *Album*, *All Music*, *Artist*, *Folders*, *Genre*. A folder holding only one folder is skipped, opening that folder in its place. The heading shows the full path and **Back** skips the whole chain. Long folders load in pages of 500 to speed showing. The side panel shows the album art, artist, album, track, length, size, year and format. Re-entering from the home menu reopens the same folder.
- **Videos** play in the normal player, straight from the media server (not through Tvheadend or the MPEG-2 converter), so they must be in a format the Roku plays (MP4/MKV with H.264/HEVC, etc.).
- **Music** plays in the Music view with track name, position and track number shown at the bottom of the panel. Unlike other streams, music continues to play whilst you navigate any menus, until another stream is started of the music is stoped.
- **Gapless:** the Roku's audio player leaves a short gap between the tracks of a playlist, which breaks seamless albums. When the MPEG-2 converter (proxy) is set up, it is used to play a folder of tracks, joining the tracks into one continuous stream (`/music`), and the app follows which track is playing from the tracks' lengths. Next/previous track and steps restart the stream at the new point (a second or so). Without the proxy (or if it fails), the Roku's own playlist is used (with gaps).

Press **OK** to show the **Music controls**. A full-screen view of the track (album art, artist, album, track number, the next track and its position) with buttons like the video player's: previous track, back and forward by the step, pause/play, next track, **Shuffle** and **Stop**. Shuffle plays the tracks in random order (the playing track carries on, the rest are shuffled; turning it off continues in the folder's order) and is remembered: with it on, playing a track plays that one first, and Play/Pause on a folder starts at a random track. Left/Right choose a button, OK presses it, Play/Pause pauses, Rewind/Fast Fwd change track, Instant Replay steps back, and Back closes it.

## DVD

If the server has a DVD driver (e.g. USB) and is running the MPEG-2 converter proxy (`/dev/sr0`; `--dvd` sets another), a **DVD** tile appears on the home screen. DVD menus are shown and playback is streamed with upscaling as required. The proxy reads the disc with libdvdnav, which runs the disc's own program (first-play, menus, title links). libdvdread decrypts CSS-protected discs when libdvdcss is installed: `install.sh` installs `libdvdnav4` and `libdvd-pkg`, which downloads and builds libdvdcss. The app warns when it is missing, because encrypted discs then show garbled video.

- **Menus** are shown as a picture of the menu: the last frame of its video, with its subpicture drawn on (decoded by the proxy). The selected button is outlined in blue. **Arrows** move between buttons as the disc defines, **OK** presses one. Motion menus show a single frame. A picture without buttons waits for **OK**.
- **Titles** play in the normal player. The proxy converts the MPEG-2 to H.264 with the hardware encoder. Dolby Digital (AC-3) is passed on as it is; DTS and LPCM become stereo AAC. The first time a title longer than five minutes plays, the proxy samples it (about 10 s, once per title while the proxy runs): black bars recorded in the picture are cropped off (a wide film letterboxed in a 4:3 frame would otherwise have borders on all four sides), and film stored as whole frames but flagged interlaced (common on PAL discs) is not deinterlaced (that only makes it shimmer). **Left/Right**, scan and the progress bar work as for recordings: each jump restarts the conversion at that time. **Up/Down** go to the next and previous chapter. **Back** (twice) goes to the disc's menu. When a title ends, the disc carries on by itself, to its menu or to the next title.
- **First play:** many discs go from their intro straight into the film. When a newly opened disc starts its main title (longer than ten minutes) before any key is pressed, the proxy calls the disc's menu instead, as a DVD player would.
- **Options (\*)**: main menu, title menu, *Play a title...* (titles longer than two minutes), start the disc again, eject, leave. **Back** leaves the DVD screen; the disc stays where it was, so going back continues from there.
- Only one Roku should access the DVD player at a time.
- **Audio** (in the OK control bar) lists the disc's audio tracks (e.g. *English AC-3 5.1*) and the sound mode. Subtitles are not offered; subpictures are drawn only in menus.
- 25 frame/s film can judder a little on a 60Hz TV. If the Roku offers *Auto-adjust display refresh rate* (Settings > Display type), turn it on.


## Install (sideload)

1. Turn on developer mode on the Roku: press **Home** 3×, **Up** 2×, **Right**, **Left**, **Right**, **Left**, **Right**, and set a password.
2. Build and install:
   ```sh
   make install ROKU_IP=x.x.x.x ROKU_PASS=yourdevpassword
   ```
   This installs the app as squashfs (smaller on the Roku and quicker to start). Or run `make` and upload `out/tvh-recordings.zip` at `http://<roku-ip>/` with *Install with squashfs*.
3. On first start, enter the server address, port (default 9981), username and password if your server needs a login.

## Tvheadend requirements

- The user needs the **Web interface** and **Video recorder** permissions. The TV guide also needs access to the channels and EPG. Deleting recordings also needs permission to remove recordings.
- Authentication: the app tries digest first and then plain (Basic) authentication.
  - Video playback works best if *Configuration → General → Base → HTTP authentication* allows **plain** (Basic) or **both**. The Roku video player can then send credentials directly.
  - If the server accepts **digest only**, the app plays through a `/play/ticket/...` URL. Tickets expire after a few minutes. If a seek fails after that, the app gets a new ticket and continues from the same spot.
- Codec: Roku devices play H.264 and HEVC in MPEG-TS or MKV. Many devices **cannot decode MPEG-2 video**, which is common for SD DVB/ATSC broadcasts. For those channels, record with a transcoding profile that produces H.264, transcode as a post-recording task or use a proxy (see below).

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

Stretch it until the picture fills the screen and the green is pushed off the edges. The setting is saved per video codec, so it applies automatically to all MPEG-2 recordings and live channels and leaves H.264 at normal size. I have found this to be suboptimal but may be acceptable for some purposes.

## MPEG-2 converter (proxy)

For streams that the Roku cannot show properly, e.g. MPEG-2, it may be possible to use a the proxy application in `proxy/` to transcode the stream. This runs on the Tvheadend server and converts MPEG-2 to H.264 as you watch. On a Raspberry Pi 4 it uses the hardware H.264 encoder (`h264_v4l2m2m`), falling back to software if that fails. There is no decoding hardware so this has to be done by the CPU. (Raspberry Pi 5 does not have the encoding hardware.) Recordings are read straight from disk and live channels come from Tvheadend.

- **Which streams:** `.ts` recordings and live channels are assumed to be MPEG-2 (because the author's system has standard definition DTT receivers). Before playing one for the first time, the app asks the proxy (`/info/...`), which checks the codec; the answer is remembered on the Roku (and, for channels, on the server). MPEG-2 plays through the proxy, anything else direct. `.mkv`/`.mp4` files always play direct.
- **Low CPU use:** only the video is converted. The sound is passed through unchanged, interlaced pictures are deinterlaced with `bwdif` to 50 frames a second, one per field, so motion is as smooth as on broadcast TV (`--single-rate` halves that, for less CPU), and the picture keeps its broadcast size, e.g. with its 16:9 shape written into the H.264 stream instead of being scaled (`--scale` scales instead, using more CPU). Recordings are converted at most 20 seconds ahead of playback (`--lead`). The hardware encoder runs at 5 Mbit/s for TV (`--bitrate`) and 6 Mbit/s for DVDs (`--dvd-bitrate`), enough to keep detail on an HD TV; it is told a quality range (`-qmin`/`-qmax`) as it otherwise ignores the rate and gives about 2 Mbit/s. A Pi 4 keeps up with 50 frame/s conversion at about 2.5x real time.
- **Jumps** (steps, scans, resume) restart the conversion at the new point, which can take a second or two.
- **Login:** the app passes your Tvheadend username and password. The proxy checks them with Tvheadend, so no password is stored on the server.
- **If the proxy can't be reached** the app plays direct. You may need to use *Adjust picture size*.
- **Recorded lengths:** Tvheadend only knows a recording's scheduled times, so one cut short still shows its full length. The proxy measures each file with `ffprobe` (once, in the background, at low priority - the first pass over ~700 recordings takes about 15 minutes) and the app shows the real length, plus "(of 30m scheduled)" in the details when it is more than two minutes short. Results are cached in `~/.cache/tvh-proxy/durations.json`, keyed by file path and size.
- **Sound:** the **Audio** button in the OK control bar sets the sound mode for everything played through the proxy: *Original*, with the codec playing in brackets, e.g. *Original (AC-3)* (as broadcast or on the disc - Dolby Digital surround needs to be allowed in the Roku's Settings > Audio) or *Stereo* (e.g. converted to AAC on the server). The choice is remembered. For videos that play direct, the button lists the Roku's audio tracks, and surround follows the Roku's own settings.
- **Setting:** Settings → *MPEG-2 converter*: `auto` (the Tvheadend server, port 9983), `off`, or an address such as `192.168.1.245:9983`.

Install on the server (needs Python 3, ffmpeg, and the service user in the `video` group for the hardware encoder):

```
mkdir -p ~/tvh-proxy && cp proxy/* ~/tvh-proxy/   # copy the files to the server
cd ~/tvh-proxy && sudo ./install.sh               # installs and starts tvh-mpeg2-proxy.service
journalctl -u tvh-mpeg2-proxy -f                  # its log
```

The service file runs it as user `brian`, group `video`, from `/home/brian/tvh-proxy`; edit `tvh-mpeg2-proxy.service` for another user or folder. `tvh_proxy.py --help` lists the options (port, Tvheadend address, bitrates, DVD drive). DVD support is in `proxy/dvd.py`, next to `tvh_proxy.py`. The service runs with the `cdrom` group to read the drive.

## Live TV without re-encoding: the matroska profile

The *Pass* profile sends the broadcast MPEG-TS unchanged. Tvheadend's built-in **matroska** profile repackages the same video and audio into MKV without re-encoding, and MKV stores the picture's 16:9 display shape separately. To try it, set *Settings → Live TV stream profile → matroska*; the app then plays the stream as MKV.

**Tested result:** on the Roku this was tested on, live TV with the matroska profile locks up the player, so keep the *Pass* profile there.

It is unknown whether a given Roku plays MPEG-2 inside MKV or honours the 16:9 shape. If live TV fails or looks the same, switch back to *(server default)* or *pass*.

The same works for recordings without re-encoding:
- Set *Stream profile = matroska* on the DVR profile for future recordings.
- Remux existing files with `ffmpeg -i in.ts -map 0 -c copy -aspect 16:9 out.mkv`.

## Hardware transcoding on a Raspberry Pi

Tvheadend can transcode **live streams**, and recordings **while they are being recorded**. It **cannot transcode an existing recording during playback**; recordings are always served as stored.

1. *Configuration → Stream → Codec Profiles → Add*:
   - **Video**: codec `h264_v4l2m2m` (Pi 4, if your Tvheadend build lists it) or `h264_omx` (Pi 2/3 on older OS releases). Use about 3000–5000 kbps and turn deinterlacing on for broadcast TV. A Pi 5 has no H.264 hardware encoder, so use `libx264` (software) there.
   - **Audio**: codec `aac`, 2 channels, 128–192 kbps.
2. *Configuration → Stream → Stream Profiles → Add → Transcode/av-lib*. Name it, e.g. `roku-h264`. Choose the MPEG-TS container and the two codec profiles above.
3. If the user's access entry restricts streaming profiles, allow `roku-h264` there.
4. In this app: *Settings → Live TV stream profile → roku-h264*.
5. Optional, for **future recordings**: *Configuration → Recording → Digital Video Recorder Profiles → (your profile) → Stream profile → roku-h264*. Recordings are then stored as H.264/AAC.

Notes:
- The Pi's H.264 encoder is hardware, but Tvheadend decodes MPEG-2 in software (libav). That is fine for SD but heavy for HD MPEG-2 on older Pis.
- The encoder handles only a few streams at once. Live viewing and transcoded recordings share it.


## Layout

```
manifest
source/main.brs                 entry point
components/MainScene.*          switches between screens
components/HomeScreen.*         home menu tiles
config/home.xml                 home menu layout: tiles, columns, tile size
components/RecordingsScreen.*   list, details, options/info/delete
components/RecordingItem.xml    list row
components/TimersScreen.*       timers list, details, timer editing
components/EpgScreen.*          TV guide list view, search, programme menu
components/EpgGrid.brs          TV guide grid (timeline) view
components/SearchKeyboard.*     search keyboard
components/SpinDialog.*         spin-wheel picker (timer times)
components/PlayerScreen.*       video + custom transport controls + resume saving
components/SettingsScreen.*     settings table (SettingItem.xml rows) / DLNA server search
components/MediaScreen.*        Video and Music: DLNA folders, music playback
components/DvdScreen.*          DVD: menu pictures, buttons, options; titles play in the player
components/DlnaTask.*           DLNA: SSDP search, device description, ContentDirectory browsing
components/ApiTask.*            HTTP calls to Tvheadend (list, delete, play URL)
components/common/              shared helpers (registry, formatting, dialogs, disk usage, timer editor, new timer, time picking)
tools/make_images.py            regenerates icons/splash
```

## Gratitude

If you find this app useful, feel free to make a gesture of your appreciation by [buying me a coffee](https://buymeacoffee.com/riban).
