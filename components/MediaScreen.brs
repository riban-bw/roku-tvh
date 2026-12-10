' Video and Music from a DLNA media server (see DlnaTask). Folders are shown
' as the server serves them; OK opens a folder, plays a video (in the
' player) or plays a track here, followed by the rest of the folder. Music
' keeps playing after leaving (until other playback starts or * stops it).
' On the playing track, OK opens the full-screen controls, Left/Right step
' back/forward within it and Rewind/Fast Fwd go to the previous/next track.
' Instant Replay goes to the playing track from anywhere in Music.

sub init()
    m.list = m.top.findNode("list")
    m.list.observeField("itemFocused", "onItemFocused")
    m.list.observeField("itemSelected", "onItemSelected")
    m.heading = m.top.findNode("heading")
    m.count = m.top.findNode("count")
    m.message = m.top.findNode("message")
    m.hint = m.top.findNode("hint")
    m.art = m.top.findNode("art")
    m.artPlace = m.top.findNode("artPlace")
    m.artIcon = m.top.findNode("artIcon")
    m.detTitle = m.top.findNode("detTitle")
    m.detMeta = m.top.findNode("detMeta")
    m.nowPlaying = m.top.findNode("nowPlaying")
    m.npState = m.top.findNode("npState")
    m.npTitle = m.top.findNode("npTitle")
    m.npArtist = m.top.findNode("npArtist")
    m.npFill = m.top.findNode("npFill")
    m.npTime = m.top.findNode("npTime")
    m.audio = m.top.findNode("audio")
    m.audio.notificationInterval = 1
    m.audio.observeField("state", "onAudioState")
    m.audio.observeField("position", "onAudioPosition")
    m.audio.observeField("contentIndex", "onAudioIndex")
    m.mode = "music"
    m.server = invalid
    m.stack = []        ' folders opened: { id, title, focus }
    m.items = []        ' the current folder's items
    m.total = 0
    m.task = invalid
    m.playlist = []     ' tracks playing: items
    m.playMap = []      ' list index (in the playing folder) of each of them
    m.playFolder = []   ' the folder stack they were played from
    m.playingUrl = ""
    m.pendingFocus = -1
    m.gapless = false        ' playing one joined stream from the proxy (see startStream)
    m.gaplessBroken = false  ' the proxy failed at it: use the Roku's playlist
    m.ownJump = false        ' the next focus change is this screen's own doing
    m.prevFocus = -1
    m.followSkip = false
    m.step = 30
    m.overlay = m.top.findNode("overlay")
    m.ovArt = m.top.findNode("ovArt")
    m.ovState = m.top.findNode("ovState")
    m.ovTitle = m.top.findNode("ovTitle")
    m.ovArtist = m.top.findNode("ovArtist")
    m.ovAlbum = m.top.findNode("ovAlbum")
    m.ovNext = m.top.findNode("ovNext")
    m.ovFill = m.top.findNode("ovFill")
    m.ovPos = m.top.findNode("ovPos")
    m.ovDur = m.top.findNode("ovDur")
    m.ovButtons = m.top.findNode("ovButtons")
    m.ovLabel = m.top.findNode("ovLabel")
    m.ovOpen = false
    m.focusTarget = m.list
end sub

' ---------- Public ----------

function activate(params as dynamic) as dynamic
    newMode = params.mode
    server = params.server
    same = m.server <> invalid and m.server.control = server.control and m.mode = newMode
    m.server = server
    m.mode = newMode
    m.step = getConfig().skipFwd.ToInt()
    if m.step <= 0 then m.step = 30
    closeOverlay()
    if m.mode = "video" then
        m.artIcon.uri = "pkg:/images/home_video.png"
    else
        m.artIcon.uri = "pkg:/images/home_music.png"
    end if
    if not same or m.stack.Count() = 0 then
        rootId = server.music
        title = "Music"
        if m.mode = "video" then
            rootId = server.video
            title = "Video"
        end if
        m.stack = [{ id: rootId, title: title, focus: 0 }]
        openFolder()
    else if params.fromPlayer = true then
        refreshRows()   ' back from the player
    else
        ' back from the home menu: the same folder, reloaded
        m.stack.Peek().focus = m.list.itemFocused
        openFolder()
    end if
    showNowPlaying()
    showHints()
    m.list.setFocus(true)
    return true
end function

' ---------- Loading a folder (in pages, so long ones show at once) ----------

sub openFolder()
    top = m.stack.Peek()
    m.pendingFocus = top.focus   ' applied once that far has loaded
    m.items = []
    m.total = 0
    m.prevFocus = -1
    m.followSkip = false
    m.list.content = CreateObject("roSGNode", "ContentNode")
    m.message.text = "Loading..."
    m.message.visible = true
    showHeading()
    showHints()
    clearDetails()
    loadPage(0)
end sub

sub loadPage(start as integer)
    if m.task <> invalid then m.task.unobserveField("response")
    m.task = CreateObject("roSGNode", "DlnaTask")
    m.task.observeField("response", "onPage")
    count = 100
    if start > 0 then count = 500
    m.task.request = { action: "browse", control: m.server.control, id: m.stack.Peek().id, start: start, count: count }
    m.task.control = "RUN"
end sub

sub onPage(evt as object)
    if m.task = invalid or not m.task.isSameNode(evt.getRoSGNode()) then return
    res = m.task.response
    m.task = invalid
    if res = invalid then return
    if res.id <> m.stack.Peek().id then return   ' left that folder meanwhile
    if not res.ok then
        m.message.text = "Could not open this folder." + Chr(10) + res.error
        m.message.visible = true
        return
    end if
    ' A folder holding just one folder (e.g. MiniDLNA's Folders > video when it
    ' has several media folders): open that one in its place, so Back skips
    ' the whole chain. The heading still shows the path.
    if res.start = 0 and res.total = 1 and res.items.Count() = 1 and res.items[0].kind = "folder" then
        child = res.items[0]
        top = m.stack.Peek()
        top.id = child.id
        top.title = top.title + "  " + Chr(8250) + "  " + child.title
        top.focus = 0
        openFolder()
        return
    end if
    m.total = res.total
    content = m.list.content
    first = m.items.Count() = 0
    for each it in res.items
        if it.kind <> "image" and it.kind <> "other" then
            m.items.Push(it)
            c = content.createChild("ContentNode")
            fillRow(c, it)
        end if
    end for
    got = res.start + res.items.Count()
    if first then
        m.message.visible = m.items.Count() = 0 and got >= m.total
        if m.message.visible then m.message.text = "Nothing here."
        onItemFocused()
    end if
    if m.pendingFocus > 0 and m.pendingFocus < m.items.Count() then
        m.ownJump = true
        m.list.jumpToItem = m.pendingFocus
        m.pendingFocus = -1
    end if
    showHeading()
    if res.items.Count() > 0 and got < m.total then loadPage(got)
end sub

sub fillRow(c as object, it as object)
    c.title = it.title
    parts = []
    badge = ""
    if it.kind = "folder" then
        if it.count = 1 then parts.Push("1 item") else if it.count > 0 then parts.Push(it.count.ToStr() + " items")
    else if it.kind = "audio" then
        if it.artist <> "" then parts.Push(it.artist)
        if it.album <> "" then parts.Push(it.album)
        if it.duration > 0 then parts.Push(formatDuration(it.duration))
        badge = playingBadge(it)
    else if it.kind = "video" then
        if it.duration > 0 then parts.Push(formatLength(it.duration))
        if it.size > 0 then parts.Push(formatSize(it.size))
        if it.date <> "" then parts.Push(Left(it.date, 10))
        p = resumePosition({ uuid: dlnaKey(it.url) })
        if p > 0 then badge = formatDuration(p)
    end if
    fields = { line2: parts.Join("  -  "), badge: badge, badgeColor: "0x2E9BFFFF", w: 1000 }
    if c.hasField("line2") then c.setFields(fields) else c.addFields(fields)
end sub

function playingBadge(it as object) as string
    cur = currentTrack()
    if cur = invalid or cur.url <> it.url then return ""
    if m.audio.state = "paused" then return "Paused"
    return "Playing"
end function

sub refreshRows()
    content = m.list.content
    if content = invalid then return
    n = content.getChildCount()
    if n > m.items.Count() then n = m.items.Count()
    for i = 0 to n - 1
        fillRow(content.getChild(i), m.items[i])
    end for
    onItemFocused()
end sub

sub showHeading()
    names = []
    for each f in m.stack
        names.Push(f.title)
    end for
    ' the last few levels fit
    while names.Count() > 3
        names.Shift()
        names[0] = "..."
    end while
    m.heading.text = names.Join("  " + Chr(8250) + "  ")
    n = m.items.Count()
    if n = 0 then
        m.count.text = m.server.name
    else
        idx = m.list.itemFocused
        if idx < 0 then idx = 0
        m.count.text = (idx + 1).ToStr() + " of " + m.total.ToStr() + "   " + Chr(183) + "   " + m.server.name
    end if
end sub

' ---------- Details ----------

function focusedItem() as dynamic
    i = m.list.itemFocused
    if i < 0 or i >= m.items.Count() then return invalid
    return m.items[i]
end function

sub clearDetails()
    m.art.uri = ""
    m.detTitle.text = ""
    m.detMeta.text = ""
end sub

sub onItemFocused()
    ' Rewind / Fast Fwd page the list before this screen sees them: on the
    ' playing track they change track instead, so put the focus back
    idx = m.list.itemFocused
    prev = m.prevFocus
    m.prevFocus = idx
    own = m.ownJump = true
    m.ownJump = false
    if not own and prev <> invalid and prev >= 0 and prev < m.items.Count() and Abs(idx - prev) >= 2 then
        if m.mode = "music" and isPlaying(m.items[prev]) then
            m.ownJump = true
            m.list.jumpToItem = prev
            m.prevFocus = prev
            m.followSkip = true
            if idx > prev then skipTrack(1) else skipTrack(-1)
            return
        end if
    end if
    showHeading()
    showHints()
    it = focusedItem()
    if it = invalid then
        clearDetails()
        return
    end if
    m.detTitle.text = it.title
    lines = []
    if it.kind = "folder" then
        if it.count = 1 then lines.Push("1 item") else if it.count > 0 then lines.Push(it.count.ToStr() + " items")
    else
        if it.artist <> "" then lines.Push(it.artist)
        if it.album <> "" then lines.Push(it.album)
        meta = []
        if it.track > 0 then meta.Push("Track " + it.track.ToStr())
        if it.duration > 0 then meta.Push(formatDuration(it.duration))
        if it.size > 0 then meta.Push(formatSize(it.size))
        if meta.Count() > 0 then lines.Push(meta.Join("  -  "))
        meta = []
        if it.resolution <> "" then meta.Push(it.resolution.Replace("x", " x "))
        if it.date <> "" then
            if it.kind = "audio" then meta.Push(Left(it.date, 4)) else meta.Push(Left(it.date, 10))
        end if
        if it.mime <> "" then meta.Push(Mid(it.mime, Instr(1, it.mime, "/") + 1).Replace("x-", ""))
        if meta.Count() > 0 then lines.Push(meta.Join("  -  "))
        if it.kind = "video" then
            p = resumePosition({ uuid: dlnaKey(it.url) })
            if p > 0 then lines.Push("Stopped at " + formatDuration(p))
        end if
    end if
    ' leave room for what is playing
    if m.nowPlaying.visible then m.detMeta.maxLines = 4 else m.detMeta.maxLines = 9
    m.detMeta.text = lines.Join(Chr(10))
    m.art.uri = it.art   ' the frame and icon show while it loads, or without one
end sub

' ---------- Opening and playing ----------

sub onItemSelected()
    it = focusedItem()
    if it = invalid then return
    if it.kind = "folder" then
        m.stack.Peek().focus = m.list.itemFocused
        m.stack.Push({ id: it.id, title: it.title, focus: 0 })
        openFolder()
    else if it.kind = "video" then
        playVideo(it)
    else if it.kind = "audio" then
        if isPlaying(it) then openOverlay() else playTracks(m.list.itemFocused)
    end if
end sub

sub playVideo(it as object)
    if it.url = "" then return
    m.videoItem = it
    p = resumePosition({ uuid: dlnaKey(it.url) })
    if p > 0 then
        showDialog(it.title, ["Stopped at " + formatDuration(p) + " of " + formatDuration(it.duration)], ["Resume from " + formatDuration(p), "Play from beginning"], onResumeChoice, 0)
    else
        startVideo(0)
    end if
end sub

sub onResumeChoice(idx as integer)
    if idx < 0 then return
    p = 0
    if idx = 0 then p = resumePosition({ uuid: dlnaKey(m.videoItem.url) })
    startVideo(p)
end sub

sub startVideo(startPos as integer)
    stopMusic()
    it = m.videoItem
    rec = {
        uuid: dlnaKey(it.url)   ' resume points are kept on this Roku
        title: it.title
        subtitle: m.stack.Peek().title
        description: ""
        channel: ""
        start: 0
        duration: it.duration
        sizeText: formatSize(it.size)
        streamFormat: mediaFormat(it.mime, it.url)
        directUrl: it.url
        media: []
        image: ""
    }
    m.top.playRequest = { rec: rec, start: startPos }
end sub

' streamFormat for the Roku from the DLNA mime type (or the file name).
function mediaFormat(mime as string, url as string) as string
    t = LCase(mime)
    u = LCase(url)
    if Instr(1, t, "matroska") > 0 or Right(u, 4) = ".mkv" then return "mkv"
    if Instr(1, t, "mp2t") > 0 or t = "video/mpeg" or Right(u, 3) = ".ts" then return "ts"
    if Instr(1, t, "mpegurl") > 0 then return "hls"
    if t = "audio/mpeg" or Right(u, 4) = ".mp3" then return "mp3"
    if Instr(1, t, "flac") > 0 or Right(u, 5) = ".flac" then return "flac"
    if Instr(1, t, "wav") > 0 then return "wav"
    if Instr(1, t, "wma") > 0 then return "wma"
    return "mp4"
end function

' ---------- Music ----------

' Play the folder's tracks from the one at list index idx.
sub playTracks(idx as integer)
    m.playlist = []
    m.playMap = []
    root = CreateObject("roSGNode", "ContentNode")
    startAt = 0
    for i = 0 to m.items.Count() - 1
        it = m.items[i]
        if it.kind = "audio" and it.url <> "" then
            if i = idx then startAt = m.playlist.Count()
            m.playlist.Push(it)
            m.playMap.Push(i)
            c = root.createChild("ContentNode")
            c.url = it.url
            c.title = it.title
            c.streamFormat = mediaFormat(it.mime, it.url)
            if it.art <> "" then c.HDPosterUrl = it.art
        end if
    end for
    if m.playlist.Count() = 0 then return
    m.playFolder = copyStack(m.stack)
    m.playingUrl = m.playlist[startAt].url
    m.playRoot = root
    if gaplessPossible() then
        startStream(startAt, 0)
    else
        startPlaylist(startAt)
    end if
    m.nowPlaying.visible = true
    showNowPlaying()
    showHints()
end sub

' The Roku's own playlist: a short gap between tracks.
sub startPlaylist(startAt as integer)
    m.gapless = false
    m.audio.control = "stop"
    m.audio.content = m.playRoot
    m.audio.contentIsPlaylist = true
    m.audio.nextContentIndex = startAt
    m.audio.control = "play"
end sub

' ---------- Gapless: the tracks as one stream from the converter proxy ----------
' The Roku's audio player leaves a gap between playlist items, which breaks
' albums that run on. Through the proxy the tracks are joined into one
' FLAC stream; which track is playing follows from the position and the
' tracks' lengths (exact, from the media server). Jumps restart the stream.

function gaplessPossible() as boolean
    if m.gaplessBroken = true or proxyBaseUrl(getConfig()) = "" then return false
    if m.playlist.Count() < 2 then return false
    fmt = mediaFormat(m.playlist[0].mime, m.playlist[0].url)
    for each it in m.playlist
        if it.secs = invalid or it.secs <= 0 then return false
        if mediaFormat(it.mime, it.url) <> fmt then return false   ' one album, one format
    end for
    return true
end function

' Play from track idx, offset seconds in, to as many following tracks as
' fit in the address (the next stream carries on from there).
sub startStream(idx as integer, offset as float)
    cfg = getConfig()
    m.gapless = true
    m.segStart = idx
    m.segOffset = offset
    m.cum = [0.0]
    url = proxyBaseUrl(cfg) + "/music?start=" + Str(offset).Trim()
    n = 0
    total = 0.0
    for i = idx to m.playlist.Count() - 1
        part = "&u=" + urlEscape(m.playlist[i].url)
        if n > 0 and Len(url) + Len(part) > 7000 then exit for
        url = url + part
        total = total + m.playlist[i].secs
        m.cum.Push(total)
        n = n + 1
    end for
    m.segEnd = idx + n
    m.lastIdx = idx
    c = CreateObject("roSGNode", "ContentNode")
    c.url = url
    c.title = m.playlist[idx].title
    c.streamFormat = "flac"
    if cfg.user <> "" then c.HttpHeaders = ["Authorization:" + basicAuthHeader(cfg)]
    m.audio.control = "stop"
    m.audio.contentIsPlaylist = false
    m.audio.content = c
    m.audio.control = "play"
end sub

function urlEscape(s as string) as string
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(s)   ' UTF-8 bytes
    safe = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"
    hex = "0123456789ABCDEF"
    out = ""
    for i = 0 to ba.Count() - 1
        b = ba[i]
        ch = Chr(b)
        if b < 128 and Instr(1, safe, ch) > 0 then
            out = out + ch
        else
            out = out + "%" + Mid(hex, (b >> 4) + 1, 1) + Mid(hex, (b and 15) + 1, 1)
        end if
    end for
    return out
end function

' Index (in m.playlist) of the track playing.
function playIndex() as integer
    if not m.gapless then return m.audio.contentIndex
    p = streamPos()
    i = m.segStart
    while i + 1 < m.segEnd and p >= m.cum[i - m.segStart + 1]
        i = i + 1
    end while
    return i
end function

' Seconds since the start of the stream's first track.
function streamPos() as float
    p = m.audio.position
    if p = invalid then p = 0
    return p + m.segOffset
end function

' Seconds into the track playing.
function trackPos() as float
    if not m.gapless then
        p = m.audio.position
        if p = invalid then return 0
        return p
    end if
    return streamPos() - m.cum[playIndex() - m.segStart]
end function

function copyStack(st as object) as object
    out = []
    for each f in st
        out.Push({ id: f.id, title: f.title, focus: f.focus })
    end for
    return out
end function

function currentTrack() as dynamic
    if m.playlist.Count() = 0 then return invalid
    st = m.audio.state
    if st = "stopped" or st = "none" or st = "finished" then return invalid
    i = playIndex()
    if i < 0 or i >= m.playlist.Count() then return invalid
    return m.playlist[i]
end function

' Whether this list item is the track playing (or paused).
function isPlaying(it as dynamic) as boolean
    if it = invalid or it.kind <> "audio" then return false
    cur = currentTrack()
    return cur <> invalid and cur.url = it.url
end function

function focusOnPlaying() as boolean
    return m.mode = "music" and isPlaying(focusedItem())
end function

' Whether the list shows the folder the music was played from.
function inPlayFolder() as boolean
    return m.playFolder.Count() > 0 and m.stack.Count() > 0 and m.playFolder.Peek().id = m.stack.Peek().id
end function

function stopAudio(params as dynamic) as dynamic
    stopMusic()
    return true
end function

sub stopMusic()
    closeOverlay()
    if m.playlist.Count() = 0 then return
    m.audio.control = "stop"
    m.playlist = []
    m.playingUrl = ""
    m.nowPlaying.visible = false
    refreshRows()
    showHints()
end sub

sub toggleMusic()
    st = m.audio.state
    if st = "playing" or st = "buffering" then
        m.audio.control = "pause"
    else if st = "paused" then
        m.audio.control = "resume"
    end if
end sub

sub skipTrack(dir as integer)
    follow = m.followSkip or focusOnPlaying()   ' the list goes with the music
    m.followSkip = false
    i = playIndex() + dir
    if dir < 0 and trackPos() > 5 then i = playIndex()   ' restart this one first
    if i < 0 then i = 0
    if i >= m.playlist.Count() then return
    if m.gapless then
        startStream(i, 0)
        if follow and inPlayFolder() and m.playMap[i] < m.items.Count() then
            m.ownJump = true
            m.list.jumpToItem = m.playMap[i]
        end if
        m.playingUrl = m.playlist[i].url
        showNowPlaying()
        refreshRows()
        return
    end if
    m.audio.nextContentIndex = i
    m.audio.control = "skipcontent"
    if m.audio.state = "paused" then m.audio.control = "resume"
end sub

' Step back (dir -1) or forward (dir 1) within the playing track.
sub stepTrack(dir as integer)
    cur = currentTrack()
    if cur = invalid then return
    target = Int(trackPos()) + dir * m.step
    dur = cur.duration
    if dur <= 0 and not m.gapless and m.audio.duration <> invalid then dur = Int(m.audio.duration)
    if target < 0 then target = 0
    if dur > 0 and target > dur - 2 then
        skipTrack(1)   ' past the end: on to the next track
        return
    end if
    if m.gapless then
        startStream(playIndex(), target)
        return
    end if
    m.audio.seek = target
end sub

' Instant Replay: show the playing track in the list (opening its folder).
sub goToPlaying()
    if m.mode <> "music" then return
    cur = currentTrack()
    if cur = invalid then return
    idx = m.playMap[playIndex()]
    if inPlayFolder() and idx < m.items.Count() then
        m.ownJump = true
        m.list.jumpToItem = idx
        return
    end if
    m.stack = copyStack(m.playFolder)
    m.stack.Peek().focus = idx
    openFolder()
end sub

sub onAudioState()
    st = m.audio.state
    if st = "finished" and m.gapless and m.segEnd < m.playlist.Count() then
        startStream(m.segEnd, 0)   ' the tracks that did not fit in the last stream
        return
    end if
    if st = "error" and m.gapless and m.playlist.Count() > 0 then
        ' the proxy could not do it: the Roku's own playlist instead
        m.gaplessBroken = true
        startPlaylist(playIndex())
        return
    end if
    if st = "finished" then
        m.playlist = []
        m.playingUrl = ""
        m.nowPlaying.visible = false
        closeOverlay()
    else if st = "error" then
        m.npState.text = "Could not play: " + m.audio.errorMsg
    end if
    showNowPlaying()
    refreshRows()
    showHints()
end sub

' The next track started: if the list was on the one before, follow it.
sub onAudioIndex()
    cur = currentTrack()
    if cur <> invalid then
        fi = focusedItem()
        if fi <> invalid and fi.url = m.playingUrl and m.playingUrl <> cur.url and inPlayFolder() then
            idx = m.playMap[playIndex()]
            if idx < m.items.Count() then
                m.ownJump = true
                m.list.jumpToItem = idx
            end if
        end if
        m.playingUrl = cur.url
    end if
    showNowPlaying()
    refreshRows()
end sub

sub onAudioPosition()
    if m.gapless and m.playlist.Count() > 0 then
        i = playIndex()
        if i <> m.lastIdx then
            m.lastIdx = i
            onAudioIndex()   ' the next track has begun within the stream
            return
        end if
    end if
    showNowPlaying()
end sub

sub showNowPlaying()
    cur = currentTrack()
    if cur = invalid then
        if m.playlist.Count() = 0 then m.nowPlaying.visible = false
        return
    end if
    m.nowPlaying.visible = true
    st = m.audio.state
    label = "Now playing"
    if st = "paused" then label = "Paused"
    if st = "buffering" then label = "Loading"
    n = m.playlist.Count()
    idx = playIndex()
    if n > 1 then label = label + "   " + Chr(183) + "   " + (idx + 1).ToStr() + " of " + n.ToStr()
    m.npState.text = label
    m.npTitle.text = cur.title
    who = []
    if cur.artist <> "" then who.Push(cur.artist)
    if cur.album <> "" then who.Push(cur.album)
    m.npArtist.text = who.Join("  " + Chr(183) + "  ")
    secs = Int(trackPos())
    dur = cur.duration
    if dur <= 0 and not m.gapless and m.audio.duration <> invalid then dur = Int(m.audio.duration)
    f = 0
    if dur > 0 then
        f = secs / dur
        if f > 1 then f = 1
        m.npTime.text = formatDuration(secs) + " / " + formatDuration(dur)
    else
        m.npTime.text = formatDuration(secs)
    end if
    m.npFill.width = Int(600 * f)
    if not m.ovOpen then return
    m.ovState.text = label
    m.ovTitle.text = cur.title
    m.ovArtist.text = cur.artist
    a = cur.album
    if cur.track > 0 then
        if a <> "" then a = a + "   " + Chr(183) + "   "
        a = a + "Track " + cur.track.ToStr()
    end if
    m.ovAlbum.text = a
    if idx + 1 < n then m.ovNext.text = "Next:  " + m.playlist[idx + 1].title else m.ovNext.text = ""
    if m.ovArt.uri <> cur.art then m.ovArt.uri = cur.art
    m.ovFill.width = Int(1030 * f)
    m.ovPos.text = formatDuration(secs)
    if dur > 0 then m.ovDur.text = formatDuration(dur) + "   (-" + formatDuration(dur - secs) + ")" else m.ovDur.text = ""
    updateOverlayButtons()
end sub

' ---------- Full-screen controls (like the video player's) ----------

sub openOverlay()
    if currentTrack() = invalid then return
    m.ovDefs = [
        { id: "prev", icon: "stepback", label: "Previous track" }
        { id: "back", icon: "rewind", label: "Back " + m.step.ToStr() + " s" }
        { id: "playpause", icon: "pause", label: "Pause" }
        { id: "fwd", icon: "ffwd", label: "Forward " + m.step.ToStr() + " s" }
        { id: "next", icon: "stepfwd", label: "Next track" }
        { id: "stop", icon: "stop", label: "Stop" }
    ]
    m.ovButtons.removeChildrenIndex(m.ovButtons.getChildCount(), 0)
    n = m.ovDefs.Count()
    x0 = (1920 - (n * 100 - 20)) / 2
    m.ovBg = []
    m.ovIcon = []
    for i = 0 to n - 1
        g = m.ovButtons.createChild("Group")
        g.translation = [x0 + i * 100, 0]
        bg = g.createChild("Rectangle")
        bg.width = 80
        bg.height = 80
        icon = g.createChild("Poster")
        icon.translation = [12, 12]
        icon.width = 56
        icon.height = 56
        icon.uri = "pkg:/images/ctl_" + m.ovDefs[i].icon + ".png"
        m.ovBg.Push(bg)
        m.ovIcon.Push(icon)
    end for
    m.ovIdx = 2
    m.ovOpen = true
    m.overlay.visible = true
    m.overlay.setFocus(true)   ' its keys, not the list's
    m.ovOpened = CreateObject("roTimespan")   ' the OK that opened it may arrive here too
    showNowPlaying()
    showHints()
end sub

sub closeOverlay()
    if not m.ovOpen then return
    m.ovOpen = false
    m.overlay.visible = false
    if m.top.visible then m.list.setFocus(true)
    showHints()
end sub

sub updateOverlayButtons()
    if not m.ovOpen then return
    paused = m.audio.state = "paused"
    for i = 0 to m.ovDefs.Count() - 1
        d = m.ovDefs[i]
        if d.id = "playpause" then
            if paused then
                m.ovIcon[i].uri = "pkg:/images/ctl_play.png"
                d.label = "Play"
            else
                m.ovIcon[i].uri = "pkg:/images/ctl_pause.png"
                d.label = "Pause"
            end if
        end if
        if i = m.ovIdx then m.ovBg[i].color = "0x2E9BFFFF" else m.ovBg[i].color = "0xFFFFFF26"
    end for
    m.ovLabel.text = m.ovDefs[m.ovIdx].label
end sub

function onOverlayKey(key as string) as boolean
    n = m.ovDefs.Count()
    if key = "back" then
        closeOverlay()
    else if key = "left" then
        m.ovIdx = (m.ovIdx + n - 1) mod n
    else if key = "right" then
        m.ovIdx = (m.ovIdx + 1) mod n
    else if key = "OK" then
        if m.ovOpened.TotalMilliseconds() < 400 then return true
        id = m.ovDefs[m.ovIdx].id
        if id = "prev" then
            skipTrack(-1)
        else if id = "back" then
            stepTrack(-1)
        else if id = "playpause" then
            toggleMusic()
        else if id = "fwd" then
            stepTrack(1)
        else if id = "next" then
            skipTrack(1)
        else if id = "stop" then
            stopMusic()
            return true
        end if
    else if key = "play" then
        toggleMusic()
    else if key = "rewind" then
        skipTrack(-1)
    else if key = "fastforward" then
        skipTrack(1)
    else if key = "replay" then
        stepTrack(-1)
    else if key = "options" then
        stopMusic()
        return true
    end if
    updateOverlayButtons()
    return true   ' nothing reaches the list underneath
end function

' ---------- Hints and keys ----------

sub showHints()
    if m.ovOpen then
        showHint(m.hint, "{left}{right}  choose      OK  select      {play}  pause / resume      {rew}{fwd}  previous / next track      {replay}  back " + m.step.ToStr() + " s      {back}  close")
        return
    end if
    back = "{back}  Up a folder"
    if m.stack.Count() <= 1 then back = "{back}  Home"
    if m.mode <> "music" or m.playlist.Count() = 0 then
        showHint(m.hint, "OK  Open / play      {rew}{fwd}  Page      " + back)
    else if focusOnPlaying() then
        showHint(m.hint, "OK  Controls      {play}  Pause / resume      {left}{right}  Back / forward " + m.step.ToStr() + " s      {rew}{fwd}  Previous / next track      " + back)
    else
        showHint(m.hint, "OK  Open / play      {play}  Pause / resume      {replay}  Go to playing track      {rew}{fwd}  Page      " + back)
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.ovOpen then return onOverlayKey(key)
    music = m.mode = "music" and m.playlist.Count() > 0
    onTrack = focusOnPlaying()
    if key = "back" then
        if m.stack.Count() > 1 then
            m.stack.Pop()
            openFolder()
            showHints()
        else
            m.top.exitRequest = true   ' the music plays on
        end if
        return true
    else if key = "play" then
        if music then toggleMusic() else onItemSelected()
        return true
    else if key = "options" then
        stopMusic()
        return true
    else if key = "replay" then
        goToPlaying()
        return true
    else if key = "left" or key = "right" then
        if onTrack then
            if key = "left" then stepTrack(-1) else stepTrack(1)
        end if
        return true
    else if key = "rewind" or key = "fastforward" then
        dir = 1
        if key = "rewind" then dir = -1
        if onTrack then skipTrack(dir) else listPage(m.list, dir, 7)
        return true
    else if key = "up" or key = "down" then
        m.ownJump = listWrapKey(m.list, key)
        return m.ownJump
    end if
    return false
end function
