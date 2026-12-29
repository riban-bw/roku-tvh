# User guide

- [Home menu](#home-menu)
- [Recordings](#recordings)
- [Search keyboards](#search-keyboards)
- [Timers](#timers)
- [TV guide](#tv-guide)
- [Live TV](#live-tv)
- [Recordings player](#recordings-player)
- [Video and Music (DLNA)](#video-and-music-dlna)
- [DVD](#dvd)
- [Settings](#settings)
- [Notes](#notes)
- [Server setup](#server-setup)

The current date and time are shown at the top right of every screen except the player. Menus have no *Close* entry: **Back** closes them. A window with no entries (for example *Media info*) shows information only; **Back** or **OK** closes it.

## Home menu

The app opens on a grid of large tiles: **Live TV** (the TV guide), **Recordings**, **Timers**, **Video** and **Music** (only when a DLNA media server is set up, answering and has that kind of media), **DVD** (when the proxy has a drive) and **Settings**. The arrow keys move between them and **OK** opens one. **Back** in any view returns here, with the view you were last in highlighted (Recordings at startup). **Back** on the home menu asks before leaving the app.

## Recordings

A list of finished recordings. Each row shows the title, episode, channel, date and length, and a progress bar if you have watched part of it. A recording that finishes, is deleted or renamed appears straight away, resume points saved by another Roku or Kodi update as they change, and the disk bar follows the free space.

The panel on the right shows the full details and description of the selected recording. **Left/Right** scroll the details when they do not fit (a bar at the side shows where you are). At the top of the panel is a picture: Tvheadend's own when the guide data has one (UK Freeview data has none), otherwise one from TMDB (themoviedb.org) if *TMDB API key* is set in Settings. TMDB is searched by title: films use the year at the start of their description, and other programmes must match the title exactly so a news bulletin does not get some other show's picture. Answers are cached, so each title is looked up once. The Tvheadend login is only ever sent to the Tvheadend server. *This product uses the TMDB API but is not endorsed or certified by TMDB.*

At the bottom of the panel are the number and total running time of all recordings (and of the matches while searching), and the recording disk: the space used by recordings, the free space and the disk size, with a bar showing how full the disk is. The bar turns red when free space falls below Settings → *Low disk warning* (default `50GB`). These figures come from Tvheadend's web interface feed (`/comet/poll`); if several disks or mount points are involved, they may not match the real storage.

| Key | Action |
|---|---|
| OK | Info and options menu (its first item is Play or Resume) |
| Play/Pause | Resume playback |
| Up / Down | Move through the list; wraps at the ends |
| Rewind / Fast Fwd | Page up / page down |
| Right | Scroll the details down. While searching: back to the search keyboard |
| Left | Scroll the details back up. When sorted by title (A-Z or Z-A) and the details are at the top, moves to the **A-Z column**: **Up/Down** then jump between the letters (letters without recordings are dimmed and skipped; Z-A lists them the other way round), and **Right** or **OK** return to the list |
| ✱ | Options menu |
| Back | End the search if one is active, otherwise return to the home menu |

**Options menu** (**OK** or ✱):

- **Play** (or **Play from beginning** once started) plays from the start.
- **Resume from 12:32** (once started) carries on from where you stopped.
- **Mark as not played** (once started) forgets where you stopped.
- **Sort** chooses the order: newest first, oldest first, title A-Z or Z-A, channel (newest first within each channel), and longest or shortest first. Title sorts ignore a leading "The", "A" or "An" (set in Settings → *Ignore when sorting by title*) and show episodes of the same title oldest first. The choice is remembered.
- **Media info** lists what Tvheadend knows about the recording: episode, year, genre, age rating, recorded and scheduled times, padding, status and stream errors, file size and average bitrate, file name, recording profile, who created it, series or time rule, and comment.
- **Search...** opens a keyboard in place of the details panel; see [Search keyboards](#search-keyboards). It matches the title, episode and description (not the channel), ignoring case. **Clear search** ends it.
- **Delete recording** asks for confirmation, then deletes the recording and its file on the server.

## Search keyboards

Searching works the same way on every screen. The keyboard sits beside the list, and the list filters as you type.

- **Moving between them:** the arrow towards the list (Left at the keyboard's left edge, or Right in the TV guide) moves to the results. The opposite arrow on the list goes back to the keyboard.
- **Back on the keyboard:** in Recordings and Timers, cancels the search and shows the full list again. In the TV guide it moves to the results and keeps them.
- **Back on the results:** ends the search.
- **Keys on the keyboard:** ✱ clears the text, **Up/Down** wrap between the top and bottom rows, **Rewind** and **Fast Forward** page up and down, **Instant Replay** deletes a letter and **Play** types a space.

In Recordings and Timers the keyboard takes the place of the details panel on the right, and stays there while you look through the results; the details come back when the search ends. In the TV guide it takes the place of the channel list on the left.

## Timers

The Timers screen looks like Recordings. The list of upcoming and in-progress recordings is on the left; each is marked Scheduled, Recording or Disabled. The panel on the right shows the selected timer's channel, time, length, padding, priority and description; **Left/Right** scroll it when it does not fit. At the bottom of the panel are the number and total length of the timers, and the recording disk usage.

**OK** opens the **timer menu**:

- **Enabled** turns the timer on or off.
- **Start** / **End** set the times (manual timers only).
- **Start early** / **End late** set the padding ("Default" uses the server's setting).
- **Priority** sets the timer's priority.
- **Save changes** saves them.
- **Cancel timer** deletes the timer (**Cancel timer & stop recording** for one that is recording; the part recorded so far is kept).

Leaving the menu with unsaved changes asks whether to save them.

✱ opens the **options menu**: **Edit timer** (the timer menu above), **New timer...** (a manual timer: channel, start, end and title), **Search...** and, while searching, **End search**.

Times and dates are set with a spinner:

![Time picker](screenshots/time-picker.jpg)

## TV guide

The guide has two views, the list view and the grid view. **Instant Replay** switches between them. Live TV always opens on the list view.

**List view:** channels on the left and the selected channel's programmes on the right. Each channel has a bar showing how far through its current programme it is, and a red dot before its name when it is recording. Programmes may be labelled *Scheduled*, *Recording* or *Recorded*. **Left** and **Right** move between the channels and programmes. **OK** (or ✱) opens the channel menu on a channel, and the programme menu on a programme.

**Grid view:** channels down the left and time along the top, spanning two and a half hours. Programmes on now have a green background, and a yellow line marks the current time. A red dot before a channel's name shows it is recording, and a red dot on a programme shows it has a timer (dim if the timer is disabled). The arrow keys move around the grid, and **Rewind** and **Fast Forward** move a whole day. **OK** opens the programme menu. The highlighted programme's title, time, length and description are shown below the grid.

The recording dots and progress bars are refreshed every 30 seconds, and straight away after you change a timer.

**Channel menu:**

- **Watch live** plays the channel.
- **New timer...** adds a manual timer on this channel.
- **Search...** searches the guide.
- **Grid view** / **List view** switches view.
- **Refresh** fetches the programmes again.

**Programme menu:**

- **Watch live** (programme on now) plays the channel.
- **Record** adds a timer for the programme, recording straight away if it is on now.
- **Record series** adds a series timer.
- **Edit timer** and **Cancel timer** (when it has a timer) edit or delete the timer; **Cancel timer & stop recording** when it is recording.
- **New timer...**, **Search...**, **Grid view** / **List view** and **Refresh**, as in the channel menu.

**Search** acts after a short pause in typing (two or more letters). It finds programmes whose title or description contains the text, across all channels and days, and the header gives the number found (at most 500, shown as "500+"). **Right** or **Back** moves to the results. In the grid, **Up/Down** skip channels without matches and **Left/Right** move between matches. **Back** ends the search, and **Search...** in the programme menu edits it.

## Live TV

To watch a channel live from the TV guide, do any of these:

- Press **Play** on a channel or programme.
- Choose **Watch live** in a channel's menu, or in the menu of a programme that is on now.

**Up/Down** change channel and **Play/Pause** pauses and resumes. **OK** shows the control bar with the current programme's details and progress, and these buttons:

- **Previous / Next channel**
- **TV guide**: the grid view, with the channel playing in a corner.
- **Channel list**: the list view, with the channel playing in a corner.
- **Stop**
- **Audio**: sound options (see [MPEG-2 converter](#mpeg-2-converter-proxy)).
- **Programme info** and **Media info**.
- **Picture size** (see [MPEG-2 shown small](#mpeg-2-shown-small-with-a-green-border)).

The control bar hides itself after 10 seconds without a key press; **Back** hides it sooner.

Live TV uses the *Live TV stream profile* from Settings. If your channels are MPEG-2, choose a profile that converts to H.264 + AAC, or use the MPEG-2 converter.

## Recordings player

| Key | Action |
|---|---|
| Play/Pause | Pause or resume |
| OK | Control bar |
| Right / Left | Step forward / back (default 30 s). When paused, the picture moves to the new point and stays paused |
| Instant Replay | Short step back (default 10 s) |
| Rewind / Fast Fwd | Scan. Press again for 2×, 4×, … up to 128×. **OK** plays from there, **Back** returns to where the scan started |
| Back | Hide the control bar if it is showing, otherwise stop and return to the list. Where you stopped is saved |

The **control bar** is a row of buttons above the progress bar: step back, rewind, play/pause, fast forward, step forward, stop, audio, recording info, media info and picture size. **Left/Right** choose, **OK** presses, **Back** closes it. Recording and media info show over the playing video without pausing it. During playback, media info also shows what the Roku reports: video and audio codec, container, bitrate, network speed, audio and subtitle tracks, and the picture size setting.

While scanning, the picture jumps to the scan position every two seconds (every four through the MPEG-2 converter, which restarts at each point; the sound is muted).

Tvheadend's play tickets expire after about five minutes. If a seek is refused, or the ticket is old, the app fetches a new one and restarts the stream at the right place. Allowing plain (Basic) HTTP authentication in Tvheadend avoids tickets altogether.

## Video and Music (DLNA)

The app can play from a DLNA media server such as MiniDLNA/ReadyMedia, Jellyfin, Plex or Gerbera. This is off by default. In Settings, choose **DLNA media server**: the app searches the network (SSDP) and lists the media servers that answer. You can also type an address (e.g. `192.168.1.1:8200`, taken as MiniDLNA's `/rootDesc.xml`, or a full description URL), or turn it off.

- **Video** and **Music** tiles appear on the home menu if the server answers and has that kind of media. A server with only music shows just **Music**.
- Folders are shown as the server serves them, e.g. MiniDLNA shows *Album*, *All Music*, *Artist*, *Folders* and *Genre*. A folder holding the tracks of one album is listed, and played, in disc and track number order. A folder the server lists by title is sorted again on the Roku: leading punctuation such as quotes and brackets is ignored (*"Godfather Part II" Theme* is under G), accented letters sort as their plain letter, and titles that do not start with a letter (digits and symbols) come first, under **#** in the A-Z column. A folder holding only one folder is skipped, opening that folder in its place; the heading shows the full path and **Back** skips the whole chain. Long folders load in pages; a very large one (over 600 items, such as *All Music*) shows **Loading** with a count while it fetches all the titles (several requests at once, much quicker than with details), then shows the list in order; the details of the rows you look at follow a moment later. Playing a track in such a folder plays it and the 199 tracks after it. The side panel shows the album art, artist, album, track, length, size, year and format. Going back in from the home menu reopens the same folder.
- **✱** opens a menu: **Search titles...** (once the folder has loaded), **End search**, and **Stop music** while music is loaded. While music is loaded (playing or paused) the Roku shows its own options panel for ✱ instead, so use **Search** in the music controls (below). Search works as on the other screens (see [Search keyboards](#search-keyboards)): the keyboard takes the place of the details panel and the list shows the titles in the folder that contain the text. Opening a folder from the results ends the search; **Back** from that folder returns to the whole list.
- **Videos** play in the normal player, straight from the media server (not through Tvheadend or the MPEG-2 converter), so they must be in a format the Roku plays (MP4/MKV with H.264/HEVC, etc.). The side panel shows the video's picture from the media server, or, if it has none and the MPEG-2 converter is set up, a still from about a tenth of the way in (made by the converter, a moment after the video is highlighted, and kept for next time).
- **OK on a track** opens its menu: **Resume from** *m:ss* (where it was stopped), **Play from start** (the folder from this track on), **Add to playlist** (while music is loaded: plays after the tracks already queued), **Show playlist** (while music is loaded) and **Info** (artist, album, track, length, date, format, size and address). **Play/Pause** on a track plays it straight away. The place in a track is kept on this Roku when it is stopped, paused or left part-way, and forgotten once it has played to the end (within its last 15 seconds).
- Playing a track (from its menu or with **Play/Pause**) opens the **now playing** screen (the music controls, below). **OK** on the playing track opens it again.
- **Music** plays in the Music view, with the track name, position and track number at the bottom of the panel. Music carries on while you move around the app, until another stream starts or you stop it. While music plays, **Play/Pause** pauses it on any screen (except while typing on a search keyboard, where it types a space); with the music paused, **Play/Pause** resumes it in the Music view, and on screens that do not use the key themselves (Home, Settings).
- **Gapless:** the Roku's audio player leaves a short gap between the tracks of a playlist, which breaks seamless albums. When the MPEG-2 converter is set up, it plays a folder of tracks as one continuous stream, and the app follows which track is playing. Next/previous track and steps restart the stream at the new point (a second or so). Without the converter (or if it fails), the Roku's own playlist is used, with gaps.

The **music controls** (now playing) are a full-screen view of the track (album art, artist, album, track number, the next track and its position) with previous track, rewind, play/pause, fast forward, next track, **Shuffle**, **Search** (closes the controls and opens the search keyboard for the folder on screen, once it has loaded), **Info** (the track's details), **Playlist** (below) and **Stop**. Shuffle plays the tracks in random order (the playing track carries on and the rest are shuffled; turning it off continues in the folder's order) and is remembered: with it on, playing a track plays that one first, and Play/Pause on a folder starts at a random track. **Left/Right** choose a button, **OK** presses it, **Play/Pause** pauses, **Instant Replay** steps back (by the *Step* setting), and **Back** closes it. **Rewind/Fast Fwd** (the keys or the buttons) scan at 2×, then 4×, … up to 64× with each press (the other key slows down, then turns round). With the MPEG-2 converter set up you hear it: fast forward plays the track faster (at the same pitch) and rewind plays it backwards, faster, in pieces of up to five minutes; without it the music pauses while the position runs. **OK** or **Play** plays from there, **Back** returns to where the scan started. Fast forward past the end goes on to the next track; rewind stops at the start.

The **playlist** (the **Playlist** button, or **Show playlist** in a track's menu) lists the tracks queued, with the playing one marked. **Up/Down** move (wrapping round), **Rewind/Fast Fwd** page, **Play/Pause** pauses and resumes, **Instant Replay** goes to the playing track, and **Back** closes it (back to the music controls if it was opened from there). **OK** on a track opens its menu: **Play now** (or for the playing track **Show now playing**), **Move** (then **Up/Down** carry it, and **OK** or **Back** puts it down), **Play next**, **Remove from playlist** (removing the playing track goes on to the next), **Info**, **Shuffle** on or off, and **Clear playlist (stop)**.

In the Music list, **Rewind/Fast Fwd** always page the list. On the playing track, **Left/Right** go to the previous and next track, and **OK** opens the music controls. **Instant Replay** goes to the playing track from anywhere in Music.

While music plays, after a spell without a key press (Settings → *Show music player after*, default 20 seconds) the app goes to Music, on the playing track, and shows the music controls full screen. It does not do this while a menu, keyboard or video is showing.

## DVD

If the server has a DVD drive (e.g. USB) and runs the MPEG-2 converter, a **DVD** tile appears on the home menu. The converter reads the disc with libdvdnav, which runs the disc's own program (first play, menus, title links). Encrypted (CSS) discs need libdvdcss on the server; the app warns when it is missing, because encrypted discs then show garbled video.

- **Menus** are shown as a picture: the last frame of the menu's video with its buttons drawn on. The selected button is outlined in blue. The **arrows** move between buttons as the disc defines, and **OK** presses one. Motion menus show a single frame. A picture without buttons waits for **OK**.
- **Titles** play in the normal player. Dolby Digital (AC-3) sound is passed on as it is; DTS and LPCM become stereo AAC. Black bars recorded in the picture are cropped off, and film stored as whole frames is not deinterlaced. **Left/Right**, scan and the progress bar work as for recordings (each jump restarts the conversion at that point). **Up/Down** go to the next and previous chapter. **Back** (twice) goes to the disc's menu. When a title ends, the disc carries on by itself, to its menu or to the next title.
- **First play:** many discs go from their intro straight into the film. When a newly opened disc starts its main title (longer than ten minutes) before any key is pressed, the menu is shown instead, as a DVD player would.
- **Options (✱):** main menu, title menu, *Play a title...* (titles longer than two minutes), start the disc again, eject, leave. **Back** leaves the DVD screen; the disc stays where it was, so going back continues from there.
- **Audio** (in the control bar) lists the disc's audio tracks (e.g. *English AC-3 5.1*) and the sound mode. Subtitles are not offered.
- Only one Roku should use the DVD drive at a time.
- 25 frame/s film can judder a little on a 60 Hz TV. If the Roku offers *Auto-adjust display refresh rate* (Settings > Display type), turn it on.

## CD ripping

Audio CDs inserted in the server's drive (`/dev/sr0`) are copied to `/mnt/2TB_USB/audio/flac/<artist>/<album>/01. <track name>.flac`, then ejected. A disc that is already there is ejected without ripping; an interrupted rip continues with the missing tracks. Names come from [MusicBrainz](https://musicbrainz.org); a disc it does not know goes in `Unknown Artist`. Install on the server, from the `proxy` folder:

```sh
sudo sh install-cdrip.sh
journalctl -fu cd-rip   # progress and errors
```

## Settings

Settings are shown as a table of settings and their values, with the app's version in the title. The panel at the bottom describes the highlighted setting. **OK** changes it; changes are saved straight away. **Back** returns to the home menu.

| Setting | What it does |
|---|---|
| Server address | Your Tvheadend server: a host name or IP address, or a full URL such as `https://tvh.example.com/tvheadend` |
| Port | The Tvheadend web interface's HTTP port (default 9981); ignored if the address is a full URL |
| Username, Password | The Tvheadend login; leave the username empty if the server has no login |
| Replay step back | Seconds that **Instant Replay** steps back in the player |
| Step | Seconds that **Left/Right** step in the player |
| Live TV stream profile | The Tvheadend stream profile for live TV, chosen from the server's list (or typed) |
| Ignore when sorting by title | Leading words that title sorts skip, separated by commas (default `The, A, An`) |
| Resume points | Where the point to resume from is kept: on the Tvheadend server (shared) or on this Roku; see [Notes](#notes) |
| TMDB API key | A free v3 API key from themoviedb.org, for recording pictures; empty turns this off. It can also be sent from a computer (see below) |
| Low disk warning | Free space below which the disk bar turns red, e.g. `50GB`, `500MB`, `1TB` or `10%`; `off` never |
| DLNA media server | The media server for Video and Music; see [Video and Music](#video-and-music-dlna) |
| Show music player after | While music plays, seconds without a key press before the app goes to the playing track and shows the full-screen music player (default 20); `off` never |
| MPEG-2 converter | `auto` (the Tvheadend server, port 9983), `off`, or an address such as `192.168.1.245:9983` |

**Setting the TMDB key without typing it.** The key is 32 characters, slow to type with the remote. Instead, from a computer or phone on the same network, send it with one command (Settings shows it with this Roku's address filled in when you highlight *TMDB API key*):

```
curl -d '' "http://ROKU_ADDRESS:8060/launch/APP_ID?tmdbKey=YOUR_KEY"
```

The app opens (or, if it is open, takes the key) and Settings shows the new value. Send `tmdbKey=off` to clear it. Only a v3 API key (32 hex digits) is accepted. The Roku mobile app's keyboard can also be used to type into the on-screen keyboard. If the command does nothing, check that *Settings > System > Advanced system settings > Control by mobile apps* on the Roku is not set to *Disabled*.

## Notes

- **Resume points:**
  - **Shared** (the default): where you stopped is saved on the Tvheadend server, in the recording's play position (the same one Kodi uses), so every Roku resumes from the same point. The Tvheadend login needs permission to edit recordings. It is one position per recording, shared by all users.
  - **This Roku only**: saved on the Roku.
  - A point saved on this Roku before switching to Shared is still offered until the recording is played again.
  - Watching to the end clears the saved position.
- **Programme details** are split into lines: the episode ("8/15." becomes *Episode 8 of 15*) or film year ("(2022)" at the start or "[2002]" at the end), the description, a content warning, and flags such as *Subtitles*, *Audio description* or *Also in HD*. A title the guide cut short ("…Look..." / "...East.") is joined up again. For films, where the guide puts the description in the episode field, it is shown as the description.

## Server setup

### Tvheadend requirements

- The user needs the **Web interface** and **Video recorder** permissions. The TV guide also needs access to the channels and EPG, and deleting recordings needs permission to remove recordings.
- Authentication: the app tries digest first and then plain (Basic) authentication.
  - Video plays best if *Configuration → General → Base → HTTP authentication* allows **plain** (Basic) or **both**: the Roku's player can then send the login itself.
  - If the server accepts **digest only**, the app plays through a `/play/ticket/...` URL. Tickets expire after a few minutes; if a seek fails after that, the app gets a new ticket and continues from the same point.
- Codecs: Rokus play H.264 and HEVC in MPEG-TS or MKV. Many **cannot decode MPEG-2 video**, which is common for SD DVB/ATSC broadcasts. For those channels, use the [MPEG-2 converter](#mpeg-2-converter-proxy), record with a profile that produces H.264, or transcode after recording.

### MPEG-2 shown small with a green border

Some Rokus decode MPEG-2 but show the picture small in the top left, with green filling the rest. During playback, choose **Picture size** in the control bar:

| Key | Action |
|---|---|
| Rew / Fwd | Choose the source picture size (720×576, 720×480, …); this sets the zoom to *fit* |
| Up / Down | Zoom in / out. The picture keeps its shape; extra height is cropped evenly top and bottom |
| Play | Reset to the default |
| OK | Save |
| Back | Cancel |

MPEG-2 in MPEG-TS defaults to **704 × 576 at 188%**. The setting is saved per codec and container (e.g. `MPEG2-TS`, `MPEG2-MKV`), so it applies to all MPEG-2 recordings and live channels and leaves H.264 at normal size.

The Roku keeps the video frame's 16:9 shape and ignores attempts to scale the video sideways, so a 720×576 picture is shown slightly squashed (1.25:1). Use your TV's own zoom setting, the MPEG-2 converter, or transcode on the server for true 16:9. Any green left at the edges is covered by black bars. This is a workaround; the converter gives a better picture.

### MPEG-2 converter (proxy)

The proxy in `proxy/` runs on the Tvheadend server and converts MPEG-2 to H.264 as you watch. On a Raspberry Pi 4 it uses the hardware H.264 encoder, falling back to software if that fails (a Raspberry Pi 5 has no H.264 encoder). Recordings are read straight from disk and live channels come from Tvheadend. It also provides gapless music, DVD playback and the real lengths of recordings.

- **Which streams:** before playing a `.ts` recording or live channel for the first time, the app asks the proxy for its codec; the answer is remembered. MPEG-2 plays through the proxy, anything else direct. `.mkv`/`.mp4` files always play direct.
- **Jumps** (steps, scans, resume) restart the conversion at the new point, which can take a second or two.
- **Login:** the app passes your Tvheadend login, which the proxy checks with Tvheadend; no password is stored on the server.
- **If the proxy cannot be reached** the app plays direct, and you may need *Picture size*.
- **Recorded lengths:** Tvheadend only knows a recording's scheduled times, so one cut short still shows its full length. The proxy measures each file in the background and the app shows the real length, plus "(of 30m scheduled)" in the details when it is more than two minutes short. The first pass over a large collection takes a while (about 15 minutes for 700 recordings).
- **Sound:** **Audio** in the control bar sets the sound mode for everything played through the proxy: *Original* (as broadcast or on the disc, with its codec shown, e.g. *Original (AC-3)*; surround needs to be allowed in the Roku's Settings > Audio) or *Stereo* (converted to AAC on the server). The choice is remembered. For videos that play direct, it lists the Roku's audio tracks, and surround follows the Roku's own settings.
- **Setting:** Settings → *MPEG-2 converter*.

To install it on the server (needs Python 3, ffmpeg, and the service user in the `video` group for the hardware encoder):

```sh
mkdir -p ~/tvh-proxy && cp proxy/* ~/tvh-proxy/   # copy the files to the server
cd ~/tvh-proxy && sudo ./install.sh               # installs and starts tvh-mpeg2-proxy.service
journalctl -u tvh-mpeg2-proxy -f                  # its log
```

`install.sh` also installs `libdvdnav4` and `libdvd-pkg` (which builds libdvdcss) for DVDs. The service file runs the proxy as user `brian`, group `video` (and `cdrom` for the drive), from `/home/brian/tvh-proxy`: edit `tvh-mpeg2-proxy.service` and `install.sh` for another user or folder. `tvh_proxy.py --help` lists its options (port, Tvheadend address, bitrates, DVD drive); see the [developer guide](developer.md#mpeg-2-converter-proxy) for how it works.

### Live TV without re-encoding: the matroska profile

The *Pass* profile sends the broadcast MPEG-TS unchanged. Tvheadend's built-in **matroska** profile repackages the same video and audio into MKV without re-encoding, and MKV stores the picture's 16:9 shape separately. To try it, set *Settings → Live TV stream profile → matroska*; the app then plays the stream as MKV.

On the Roku this was tested on, live TV with the matroska profile locks up the player, so keep the *Pass* profile there. Whether a given Roku plays MPEG-2 inside MKV, or honours the 16:9 shape, is unknown: if live TV fails or looks the same, switch back to *(server default)* or *pass*.

The same works for recordings without re-encoding:

- Set *Stream profile = matroska* on the DVR profile for future recordings.
- Remux existing files with `ffmpeg -i in.ts -map 0 -c copy -aspect 16:9 out.mkv`.

### Hardware transcoding in Tvheadend on a Raspberry Pi

Tvheadend can transcode **live streams**, and recordings **while they are being recorded**. It **cannot transcode an existing recording during playback**: recordings are always served as stored.

1. *Configuration → Stream → Codec Profiles → Add*:
   - **Video**: codec `h264_v4l2m2m` (Pi 4, if your Tvheadend build lists it) or `h264_omx` (Pi 2/3 on older OS releases), about 3000–5000 kbps, with deinterlacing on for broadcast TV. A Pi 5 has no H.264 encoder, so use `libx264` (software) there.
   - **Audio**: codec `aac`, 2 channels, 128–192 kbps.
2. *Configuration → Stream → Stream Profiles → Add → Transcode/av-lib*. Name it, e.g. `roku-h264`, and choose the MPEG-TS container and the two codec profiles above.
3. If the user's access entry restricts streaming profiles, allow `roku-h264` there.
4. In this app: *Settings → Live TV stream profile → roku-h264*.
5. Optional, for **future recordings**: *Configuration → Recording → Digital Video Recorder Profiles → (your profile) → Stream profile → roku-h264*. Recordings are then stored as H.264/AAC.

The Pi's H.264 encoder is hardware, but Tvheadend decodes MPEG-2 in software, which is fine for SD but heavy for HD MPEG-2 on older Pis. The encoder handles only a few streams at once, shared by live viewing and transcoded recordings.
