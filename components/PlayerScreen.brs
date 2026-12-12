' Video player with custom transport controls:
'   OK / Play-Pause : pause / resume (or confirm a scan / pending skip)
'   Left / Right    : step back / forward (presses accumulate, seek after 0.8 s)
'   Instant replay  : step back
'   Rewind / FF     : scan backwards / forwards, press again for faster speeds;
'                     OK or Play jumps to the scanned position, Back cancels
'   * (options)     : recording info
'   Back            : stop and return to the list (position is remembered)

sub init()
    m.video = m.top.findNode("video")
    m.video.notificationInterval = 1
    m.video.observeField("state", "onVideoState")
    m.video.observeField("position", "onVideoPosition")

    m.loading = m.top.findNode("loading")
    m.osd = m.top.findNode("osd")
    m.osdTitle = m.top.findNode("osdTitle")
    m.osdSub = m.top.findNode("osdSub")
    m.osdClock = m.top.findNode("osdClock")
    m.osdState = m.top.findNode("osdState")
    m.osdTarget = m.top.findNode("osdTarget")
    m.barBg = m.top.findNode("barBg")
    m.barPos = m.top.findNode("barPos")
    m.barMark = m.top.findNode("barMark")
    m.posLabel = m.top.findNode("posLabel")
    m.durLabel = m.top.findNode("durLabel")
    m.hint = m.top.findNode("hint")
    m.zoomPanel = m.top.findNode("zoomPanel")
    m.zoomTitle = m.top.findNode("zoomTitle")
    m.zoomValue = m.top.findNode("zoomValue")
    m.maskL = m.top.findNode("maskL")
    m.maskR = m.top.findNode("maskR")
    m.maskT = m.top.findNode("maskT")
    m.maskB = m.top.findNode("maskB")
    ' Source picture sizes. Roku places such a picture in the top-left of a
    ' 1920x1080 frame (rest green) and keeps the frame's 16:9 shape.
    m.zoomPresets = [
        { label: "Normal", w: 1920, h: 1080 }
        { label: "720 x 576", w: 720, h: 576 }
        { label: "720 x 480", w: 720, h: 480 }
        { label: "704 x 576", w: 704, h: 576 }
        { label: "544 x 576", w: 544, h: 576 }
        { label: "480 x 576", w: 480, h: 576 }
        { label: "1280 x 720", w: 1280, h: 720 }
    ]
    m.vodHint = "OK  controls     {play}  pause / resume     {left}{right}  step     {replay}  short step back     {rew}{fwd}  scan     {back}  hide (again to stop)"
    showHint(m.hint, m.vodHint)
    m.dvdHint = "OK  controls     {play}  pause     {left}{right}  step     {up}{down}  chapter     {rew}{fwd}  scan     {back}  hide (again: DVD menu)"
    showHint(m.top.findNode("zoomHint"), "{rew}{fwd}  source size      {up}{down}  zoom      {play}  default      OK  save      {back}  cancel")
    m.liveHint = "OK  controls     {play}  pause / resume     {up}{down}  change channel     {back}  hide (again to stop)"
    m.ctlHint = "{left}{right}  choose     OK  select     {play}  pause / resume     {back}  close"
    m.ctlPanel = m.top.findNode("ctlPanel")
    m.controls = m.top.findNode("controls")
    m.ctlLabel = m.top.findNode("ctlLabel")
    m.ctlOpen = false
    m.zapTimer = m.top.findNode("zapTimer")
    m.zapTimer.observeField("fire", "onZapTimer")

    m.osdTimer = m.top.findNode("osdTimer")
    m.osdTimer.observeField("fire", "onOsdTimer")
    m.scanTimer = m.top.findNode("scanTimer")
    m.scanTimer.observeField("fire", "onScanTick")
    m.seekTimer = m.top.findNode("seekTimer")
    m.seekTimer.observeField("fire", "onSeekTimer")

    m.barWidth = 1740
    m.focusTarget = m.top
    m.active = false
end sub

' ---------- Start / stop ----------

' req: { rec, start } for a recording, or
'      { live: true, channel: uuid, rec: {title, subtitle, channel, start, finish, ...} }
function start(req as object) as dynamic
    m.rec = req.rec
    m.live = false
    lt = type(req.live)
    if lt = "Boolean" or lt = "roBoolean" then m.live = req.live
    m.channel = ""
    m.channels = []
    m.chanIdx = -1
    if m.live then
        m.channel = req.channel
        m.top.lastChannel = m.channel
        if type(req.channels) = "roArray" then m.channels = req.channels
        for i = 0 to m.channels.Count() - 1
            if m.channels[i].uuid = m.channel then m.chanIdx = i
        end for
        ' tvheadend's "matroska" profile remuxes (no re-encode) into MKV
        prof = LCase(getConfig().liveProfile)
        if Instr(1, prof, "matroska") > 0 or Instr(1, prof, "mkv") > 0 then
            m.rec.streamFormat = "mkv"
        else
            m.rec.streamFormat = "ts"
        end if
    end if
    cfg = getConfig()
    m.cfg = cfg
    m.skipBack = cfg.skipBack.ToInt()
    if m.skipBack <= 0 then m.skipBack = 10
    m.skipFwd = cfg.skipFwd.ToInt()
    if m.skipFwd <= 0 then m.skipFwd = 30

    m.duration = m.rec.duration
    startPos = 0
    if not m.live then startPos = req.start
    m.position = startPos
    m.lastSaved = startPos
    m.scanSpeed = 0
    m.scanPos = 0
    m.scanWasPlaying = false
    m.scanWasMuted = false
    m.scanPreviewSeeking = false
    m.pendingSeek = -1
    m.seekVerify = -1
    m.seekChecks = 0
    m.paused = false
    m.playing = false
    m.retries = 0
    m.usingTicket = false
    m.ticketAge = CreateObject("roTimespan")
    m.video.mute = false
    ' MPEG-2 goes through the converter proxy once it is known to be MPEG-2
    m.proxyBase = proxyBaseUrl(cfg)
    ' a DLNA video plays straight from its server (not via tvheadend)
    m.directUrl = ""
    if not m.live and m.rec.directUrl <> invalid then m.directUrl = m.rec.directUrl
    if m.directUrl <> "" then m.proxyBase = ""
    ' a DVD title: always through the proxy, which reads the disc
    m.dvdPath = ""
    if not m.live and isStr(m.rec.proxyPath) then m.dvdPath = m.rec.proxyPath
    m.chapters = []
    if m.dvdPath <> "" and type(m.rec.chapters) = "roArray" then m.chapters = m.rec.chapters
    ' DVD audio tracks ({ n, lang, format, channels }) and the one chosen (-1: the disc's)
    m.dvdTracks = []
    if m.dvdPath <> "" and type(m.rec.audioTracks) = "roArray" then m.dvdTracks = m.rec.audioTracks
    m.dvdTrack = -1
    if m.dvdPath <> "" and m.rec.audioActive <> invalid then m.dvdTrack = toInt(m.rec.audioActive)
    m.top.userStopped = false
    m.reloading = false
    if m.live then m.mpegKey = "ch:" + m.channel else m.mpegKey = m.rec.uuid
    m.viaProxy = false
    m.proxyBroken = false
    m.proxyStart = 0
    m.proxyRetries = 0
    m.pauseOnPlay = false
    m.infoTask = invalid
    closeControls()
    m.active = true
    m.adjusting = false
    m.zoomPanel.visible = false
    m.zoomKey = ""
    m.zoom = { preset: 0, scale: 100 }
    applyZoom()

    m.osdTitle.text = m.rec.title
    m.osdSub.text = m.rec.subtitle
    setHint()
    m.loading.visible = true
    m.top.setFocus(true)
    showOsd()
    chooseRoute(startPos)
    return true
end function

' .ts recordings and live channels are normally MPEG-2: ask the proxy (once;
' the answer is remembered) and play MPEG-2 through it, the rest direct.
sub chooseRoute(startPos as integer)
    m.viaProxy = false
    if m.dvdPath <> "" then
        if m.proxyBase = "" then
            fail("DVDs play through the converter proxy, which is turned off in Settings.")
            return
        end if
        m.viaProxy = true
        loadStream(startPos)
        return
    end if
    if m.proxyBase = "" or not (m.live or m.rec.streamFormat = "ts") then
        loadStream(startPos)
        return
    end if
    known = knownCodec(m.mpegKey)
    if known <> "" then
        m.viaProxy = (known = "mpeg2")
        loadStream(startPos)
        return
    end if
    m.routeStart = startPos
    if m.infoTask <> invalid then m.infoTask.unobserveField("response")
    m.infoTask = CreateObject("roSGNode", "ApiTask")
    m.infoTask.observeField("response", "onProxyInfo")
    kind = "recording"
    id = m.rec.uuid
    if m.live then
        kind = "channel"
        id = m.channel
    end if
    m.infoTask.request = { action: "proxyinfo", cfg: m.cfg, base: m.proxyBase, kind: kind, id: id }
    m.infoTask.control = "RUN"
end sub

sub onProxyInfo(evt as object)
    ' only the current request counts (an older one may answer late)
    if m.infoTask = invalid or not m.infoTask.isSameNode(evt.getRoSGNode()) then return
    res = m.infoTask.response
    m.infoTask = invalid
    if not m.active or res = invalid then return
    if res.ok and res.codec <> "" then
        if res.codec = "mpeg2video" then
            rememberCodec(m.mpegKey, "mpeg2")
            m.viaProxy = true
        else
            rememberCodec(m.mpegKey, "other")
        end if
    end if
    ' proxy not reachable: play direct (and switch if the Roku sees MPEG-2)
    loadStream(m.routeStart)
end sub

sub loadStream(startPos as integer)
    m.loadStart = startPos
    if m.viaProxy then
        playProxy(startPos)
        return
    end if
    if m.urlTask <> invalid then m.urlTask.unobserveField("response")
    if m.directUrl <> "" then
        m.urlTask = invalid
        playUrl({ ok: true, url: m.directUrl, ticket: false, headers: [] })
        return
    end if
    m.urlTask = CreateObject("roSGNode", "ApiTask")
    m.urlTask.observeField("response", "onUrlResponse")
    if m.live then
        m.urlTask.request = { action: "liveurl", cfg: m.cfg, channel: m.channel, profile: m.cfg.liveProfile }
    else
        m.urlTask.request = { action: "playurl", cfg: m.cfg, uuid: m.rec.uuid }
    end if
    m.urlTask.control = "RUN"
end sub

sub onUrlResponse(evt as object)
    ' only the current request counts (an older one may answer late)
    if m.urlTask = invalid or not m.urlTask.isSameNode(evt.getRoSGNode()) then return
    res = m.urlTask.response
    m.urlTask = invalid
    if not m.active or res = invalid then return
    playUrl(res)
end sub

sub playUrl(res as object)
    if not res.ok then
        fail("Could not start playback." + Chr(10) + res.error)
        return
    end if
    m.usingTicket = res.ticket
    m.ticketAge.Mark()

    c = CreateObject("roSGNode", "ContentNode")
    c.url = res.url
    c.title = m.rec.title
    c.streamFormat = m.rec.streamFormat
    if m.live then c.Live = true
    ' a DLNA server's length may be missing or wrong: the Roku reads the file's
    if m.duration > 0 and not m.live and m.directUrl = "" then c.length = m.duration
    if res.headers.Count() > 0 then c.HttpHeaders = res.headers
    if LCase(Left(res.url, 6)) = "https:" then c.HttpCertificatesFile = "common:/certs/ca-bundle.crt"
    if m.loadStart > 0 and not m.live then c.PlayStart = m.loadStart

    setVideoContent(c)
end sub

' A fresh HTTP agent for each stream: the Roku adds a stream's HttpHeaders
' to the player's agent and keeps sending them, so the proxy's login would
' go with a later tvheadend ticket URL, which tvheadend then refuses (401).
sub setVideoContent(c as object)
    m.reloading = true   ' until it buffers: the old stream's "finished" is not ours
    m.video.setHttpAgent(CreateObject("roHttpAgent"))
    m.video.content = c
    m.video.control = "play"
end sub

' Play through the converter proxy; recordings start at startPos (the
' proxy cannot seek inside its output, so every jump restarts it there).
sub playProxy(startPos as integer)
    c = CreateObject("roSGNode", "ContentNode")
    if m.live then
        c.url = m.proxyBase + "/channel/" + m.channel
        if m.cfg.audioMode = "stereo" then c.url = c.url + "?audio=stereo"
        c.Live = true
        m.proxyStart = 0
    else if m.dvdPath <> "" then
        c.url = m.proxyBase + m.dvdPath + "&start=" + startPos.ToStr()
        if m.dvdTrack >= 0 then c.url = c.url + "&track=" + m.dvdTrack.ToStr()
        if m.cfg.audioMode = "stereo" then c.url = c.url + "&audio=stereo"
        m.proxyStart = startPos
    else
        c.url = m.proxyBase + "/recording/" + m.rec.uuid + "?start=" + startPos.ToStr()
        if m.cfg.audioMode = "stereo" then c.url = c.url + "&audio=stereo"
        m.proxyStart = startPos
    end if
    c.title = m.rec.title
    c.streamFormat = "ts"
    if m.cfg.user <> "" then c.HttpHeaders = ["Authorization:" + basicAuthHeader(m.cfg)]
    m.usingTicket = false
    setVideoContent(c)
end sub

' The Roku reported MPEG-2: remember it and continue through the proxy.
sub switchToProxy()
    rememberCodec(m.mpegKey, "mpeg2")
    m.viaProxy = true
    m.zoomKey = ""
    m.zoom = { preset: 0, scale: 100 }
    applyZoom()
    reloadAt(m.position)
end sub

' Back pressed: remember where we were and leave.
sub stopPlayback()
    m.top.userStopped = true
    savePos()
    closePlayer()
end sub

sub closePlayer()
    if not m.active then return
    m.active = false
    m.scanTimer.control = "stop"
    m.seekTimer.control = "stop"
    m.osdTimer.control = "stop"
    m.zapTimer.control = "stop"
    closeControls()
    m.video.control = "stop"
    m.video.content = invalid
    m.urlTask = invalid
    m.top.finished = true
end sub

sub fail(msg as string)
    m.loading.visible = false
    showDialog("Playback error", [msg], ["OK"], onFailClosed)
end sub

sub onFailClosed(idx as integer)
    stopPlayback()
end sub

' ---------- Position persistence ----------

sub savePos()
    if m.live or m.dvdPath <> "" then return   ' the DVD player keeps its own place
    secs = Int(m.position)
    m.lastSaved = secs
    if secs < 5 then return
    if m.duration > 0 and secs >= m.duration - 30 then
        clearPosition(m.rec.uuid)   ' watched to the end
    else
        savePosition(m.rec.uuid, secs)
    end if
end sub

' ---------- Video events ----------

sub onVideoState()
    if not m.active then return
    state = m.video.state
    if state = "buffering" or state = "playing" or state = "error" then m.reloading = false
    ' after an error the Roku also reports "finished": while the retry is
    ' starting that is the old stream, not the end of this one
    if m.reloading and (state = "finished" or state = "stopped") then return
    if state = "playing" then
        if not m.viaProxy and m.proxyBase <> "" and not m.proxyBroken and Instr(1, LCase(m.video.videoFormat), "mpeg2") > 0 then
            switchToProxy()
            return
        end if
        m.proxyRetries = 0
        if m.zoomKey = "" then loadZoom()
        if m.pauseOnPlay then
            ' A seek preview must stop on the requested frame.
            m.pauseOnPlay = false
            m.video.control = "pause"
        end if
        m.playing = true
        m.paused = false
        m.loading.visible = false
        m.retries = 0
    else if state = "paused" then
        m.paused = true
        m.scanPreviewSeeking = false
        m.loading.visible = false
        savePos()
    else if state = "buffering" then
        m.loading.visible = (m.scanSpeed = 0)   ' no spinner for scan previews
    else if state = "finished" and m.live then
        handleVideoError()   ' a live stream should not end: reconnect
        return
    else if state = "finished" and m.dvdPath <> "" then
        closePlayer()   ' the title ended: the disc goes on (menu or next title)
        return
    else if state = "finished" then
        ' Treat as watched only if we really got near the end; a stream that
        ' ends early (e.g. network drop) keeps its resume point.
        if m.duration > 0 and m.position < m.duration - 120 then
            savePos()
        else
            clearPosition(m.rec.uuid)
        end if
        closePlayer()
        return
    else if state = "error" then
        handleVideoError()
        return
    end if
    showOsd()
end sub

sub handleVideoError()
    if m.dvdPath <> "" then
        msg = m.video.errorMsg
        if msg = "" then msg = "The proxy could not play this title."
        fail(msg + " (code " + m.video.errorCode.ToStr() + ")")
        return
    end if
    if m.viaProxy then
        ' a live conversion that ended: reconnect a couple of times
        if m.live and m.video.state = "finished" and m.proxyRetries < 2 then
            m.proxyRetries = m.proxyRetries + 1
            reloadAt(0)
            return
        end if
        ' proxy unreachable or failed: play direct (as before) instead
        m.viaProxy = false
        m.proxyBroken = true
        m.zoomKey = ""
        reloadAt(m.position)
        return
    end if
    ' Ticket URLs expire; a seek after that fails, so get a fresh one and
    ' carry on from where we were (or where the user was seeking to).
    if (m.usingTicket or m.live) and m.retries < 2 then
        m.retries = m.retries + 1
        target = m.position
        if m.pendingSeek >= 0 then target = m.pendingSeek
        m.pendingSeek = -1
        m.video.control = "stop"
        m.loading.visible = true
        loadStream(Int(target))
        return
    end if
    msg = m.video.errorMsg
    if msg = "" then msg = "The video could not be played."
    info = msg + " (code " + m.video.errorCode.ToStr() + ")"
    if m.live then
        info = info + Chr(10) + "Check the live TV stream profile in Settings."
    else if m.rec.streamFormat = "ts" then
        info = info + Chr(10) + "If this recording is MPEG-2, your Roku may not be able to decode it."
    end if
    fail(info)
end sub

sub onVideoPosition()
    if not m.active then return
    if m.live then
        if m.osd.visible then updateOsd()
        return
    end if
    if m.video.state <> "playing" then return
    m.position = m.proxyStart + m.video.position
    if m.seekVerify >= 0 then
        ' Did the last seek land? If not (e.g. the server refused the
        ' range request), restart the stream at the target instead.
        if Abs(m.position - m.seekVerify) < 30 then
            m.seekVerify = -1
        else
            m.seekChecks = m.seekChecks + 1
            if m.seekChecks >= 3 then reloadAt(m.seekVerify)
            return
        end if
    end if
    vd = m.video.duration
    if not m.viaProxy and (vd > m.duration or (m.directUrl <> "" and vd > 0)) then m.duration = vd
    if Abs(m.position - m.lastSaved) >= 15 then savePos()
    if m.osd.visible then updateOsd()
end sub

' ---------- Keys ----------

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or not m.active then return false
    if dialogOpen() then return false
    if m.adjusting then return onAdjustKey(key)
    if m.ctlOpen then return onControlsKey(key)
    if m.live then return onLiveKey(key)

    if key = "back" then
        if m.scanSpeed <> 0 then
            cancelScan()
        else if m.pendingSeek >= 0 then
            m.seekTimer.control = "stop"
            m.pendingSeek = -1
        else if m.osd.visible then
            hideOsd()   ' first Back hides the info bar, the next one stops
            return true
        else
            stopPlayback()
            return true
        end if
    else if key = "OK" then
        if m.scanSpeed <> 0 then
            commitScan()
        else if m.pendingSeek >= 0 then
            commitSeek()
        else
            openControls()
            return true
        end if
    else if key = "play" then
        togglePause()
    else if key = "fastforward" then
        scan(1)
    else if key = "rewind" then
        scan(-1)
    else if key = "right" then
        stepBy(m.skipFwd)
    else if key = "left" then
        stepBy(-m.skipFwd)
    else if key = "replay" then
        stepBy(-m.skipBack)
    else if (key = "up" or key = "down") and m.chapters.Count() > 1 then
        skipChapter(key = "up")
    end if
    showOsd()
    return true
end function

' DVD: Up / Down go to the next / previous chapter (Down within the first
' seconds of a chapter goes to the one before, as on a DVD player).
sub skipChapter(forward as boolean)
    if m.scanSpeed <> 0 then cancelScan()
    m.seekTimer.control = "stop"
    m.pendingSeek = -1
    here = m.position
    cur = 0
    for i = 0 to m.chapters.Count() - 1
        if m.chapters[i] <= here + 1 then cur = i
    end for
    if forward then
        if cur + 1 >= m.chapters.Count() then return
        target = m.chapters[cur + 1]
    else if here - m.chapters[cur] > 5 or cur = 0 then
        target = m.chapters[cur]
    else
        target = m.chapters[cur - 1]
    end if
    reloadAt(target)
end sub

' Play: pause / resume (or finish a scan or step).
sub togglePause()
    if m.live then
        ' the stream waits while paused (the Roku and server buffer it);
        ' if it has dropped by the time it resumes, it restarts at live
        if m.paused then
            m.video.control = "resume"
        else if m.playing then
            m.video.control = "pause"
        end if
        return
    end if
    if m.scanSpeed <> 0 then
        ' Play ends preview and restores the state from before scanning.
        commitScan()
    else if m.pendingSeek >= 0 then
        commitSeek()
    else if m.paused then
        m.video.control = "resume"
    else if m.playing then
        m.video.control = "pause"
    end if
end sub

' Live TV: pause/resume, no seeking (tvheadend timeshift is not used).
function onLiveKey(key as string) as boolean
    if key = "back" then
        if m.osd.visible then hideOsd() else stopPlayback()
        return true
    else if key = "OK" then
        openControls()
        return true
    else if key = "up" then
        changeChannel(1)
        return true
    else if key = "down" then
        changeChannel(-1)
        return true
    else if key = "play" then
        togglePause()
    end if
    showOsd()
    return true
end function

' ---------- Control bar ----------

sub buildControls()
    if m.live then
        m.ctlDefs = [
            { id: "chdown", icon: "chdown", label: "Previous channel" }
            { id: "chup", icon: "chup", label: "Next channel" }
            { id: "guide", icon: "guide", label: "TV guide (picture in picture)" }
            { id: "channels", icon: "channels", label: "Channel list (picture in picture)" }
            { id: "stop", icon: "stop", label: "Stop" }
            { id: "audio", icon: "audio", label: "Audio" }
            { id: "info", icon: "info", label: "Programme info" }
            { id: "media", icon: "media", label: "Media info" }
            { id: "size", icon: "size", label: "Picture size" }
        ]
        m.ctlDefault = 6   ' Programme info
    else
        m.ctlDefs = [
            { id: "stepback", icon: "stepback", label: "Back " + m.skipFwd.ToStr() + " s" }
            { id: "rewind", icon: "rewind", label: "Rewind" }
            { id: "playpause", icon: "pause", label: "Pause" }
            { id: "ffwd", icon: "ffwd", label: "Fast forward" }
            { id: "stepfwd", icon: "stepfwd", label: "Forward " + m.skipFwd.ToStr() + " s" }
            { id: "stop", icon: "stop", label: "Stop" }
            { id: "audio", icon: "audio", label: "Audio" }
            { id: "info", icon: "info", label: "Recording info" }
            { id: "media", icon: "media", label: "Media info" }
            { id: "size", icon: "size", label: "Picture size" }
        ]
        m.ctlDefault = 2
    end if
    m.controls.removeChildrenIndex(m.controls.getChildCount(), 0)
    n = m.ctlDefs.Count()
    x0 = (1920 - (n * 100 - 20)) / 2
    m.ctlBg = []
    m.ctlIcon = []
    for i = 0 to n - 1
        g = m.controls.createChild("Group")
        g.translation = [x0 + i * 100, 0]
        bg = g.createChild("Rectangle")
        bg.width = 80
        bg.height = 80
        icon = g.createChild("Poster")
        icon.translation = [12, 12]
        icon.width = 56
        icon.height = 56
        icon.uri = "pkg:/images/ctl_" + m.ctlDefs[i].icon + ".png"
        m.ctlBg.Push(bg)
        m.ctlIcon.Push(icon)
    end for
end sub

sub openControls()
    if not m.ctlOpen then
        buildControls()
        m.ctlIdx = m.ctlDefault
    end if
    m.ctlOpen = true
    m.ctlPanel.visible = true
    m.controls.visible = true
    m.ctlLabel.visible = true
    m.osdTimer.duration = 10
    setHint()
    showOsd()
end sub

sub closeControls()
    m.ctlOpen = false
    m.ctlPanel.visible = false
    m.controls.visible = false
    m.ctlLabel.visible = false
    m.osdTimer.duration = 5
    setHint()
end sub

sub setHint()
    if m.ctlOpen then
        showHint(m.hint, m.ctlHint)
    else if m.live then
        showHint(m.hint, m.liveHint)
    else if m.dvdPath <> "" and m.chapters.Count() > 1 then
        showHint(m.hint, m.dvdHint)
    else
        showHint(m.hint, m.vodHint)
    end if
end sub

' Highlight and labels (play/pause follows the player's state).
sub updateControls()
    if not m.ctlOpen then return
    for i = 0 to m.ctlDefs.Count() - 1
        d = m.ctlDefs[i]
        if d.id = "playpause" then
            if m.paused then
                m.ctlIcon[i].uri = "pkg:/images/ctl_play.png"
                d.label = "Play"
            else
                m.ctlIcon[i].uri = "pkg:/images/ctl_pause.png"
                d.label = "Pause"
            end if
        end if
        if i = m.ctlIdx then m.ctlBg[i].color = "0x2E9BFFFF" else m.ctlBg[i].color = "0xFFFFFF26"
    end for
    m.ctlLabel.text = m.ctlDefs[m.ctlIdx].label
end sub

function onControlsKey(key as string) as boolean
    n = m.ctlDefs.Count()
    if key = "back" then
        if m.scanSpeed <> 0 then cancelScan()
        hideOsd()   ' close the control bar and the info bar
        return true
    else if key = "left" then
        m.ctlIdx = (m.ctlIdx + n - 1) mod n
    else if key = "right" then
        m.ctlIdx = (m.ctlIdx + 1) mod n
    else if key = "OK" then
        runControl(m.ctlDefs[m.ctlIdx].id)
        return true
    else if key = "play" then
        togglePause()
    else if m.live and key = "up" then
        changeChannel(1)
    else if m.live and key = "down" then
        changeChannel(-1)
    else if not m.live and key = "rewind" then
        scan(-1)
    else if not m.live and key = "fastforward" then
        scan(1)
    else if not m.live and key = "replay" then
        stepBy(-m.skipBack)
    end if
    showOsd()
    return true
end function

sub runControl(id as string)
    if id = "stop" then
        stopPlayback()
        return
    else if id = "playpause" then
        togglePause()
    else if id = "stepback" then
        stepBy(-m.skipFwd)
    else if id = "stepfwd" then
        stepBy(m.skipFwd)
    else if id = "rewind" then
        scan(-1)
    else if id = "ffwd" then
        scan(1)
    else if id = "chup" then
        changeChannel(1)
    else if id = "chdown" then
        changeChannel(-1)
    else if id = "guide" or id = "channels" then
        hideOsd()
        if id = "guide" then m.top.pipRequest = "grid" else m.top.pipRequest = "list"
        return
    else if id = "audio" then
        showAudio()
        return
    else if id = "info" then
        showInfo()
        return
    else if id = "media" then
        showMediaInfo()
        return
    else if id = "size" then
        closeControls()
        m.resumeAfterInfo = false
        startAdjust()
        return
    end if
    showOsd()
end sub

' ---------- Live TV: changing channel ----------

' Up/Down: show the new channel at once, tune after a short pause so
' several presses skip straight through.
sub changeChannel(dir as integer)
    n = m.channels.Count()
    if n = 0 then return
    if m.chanIdx < 0 then m.chanIdx = 0
    m.chanIdx = (m.chanIdx + dir + n) mod n
    ch = m.channels[m.chanIdx]
    t = ch.name
    if ch.number > 0 then t = ch.number.ToStr() + "  " + ch.name
    m.osdTitle.text = t
    m.osdSub.text = "Changing channel..."
    showOsd()
    m.zapTimer.control = "stop"
    m.zapTimer.control = "start"
end sub

sub onZapTimer()
    if not m.active or m.chanIdx < 0 then return
    ch = m.channels[m.chanIdx]
    if ch.uuid = m.channel then return
    ' forget requests made for the previous channel
    if m.urlTask <> invalid then m.urlTask.unobserveField("response")
    m.urlTask = invalid
    if m.infoTask <> invalid then m.infoTask.unobserveField("response")
    m.infoTask = invalid
    m.channel = ch.uuid
    m.top.lastChannel = ch.uuid
    m.mpegKey = "ch:" + ch.uuid
    m.rec = { uuid: "", title: ch.name, subtitle: "", description: "", channel: ch.name, start: 0, finish: 0, duration: 0, sizeText: "", streamFormat: m.rec.streamFormat }
    m.osdTitle.text = ch.name
    m.osdSub.text = ""
    m.viaProxy = false
    m.proxyBroken = false
    m.retries = 0
    m.proxyRetries = 0
    m.zoomKey = ""
    m.zoom = { preset: 0, scale: 100 }
    applyZoom()
    m.video.control = "stop"
    m.loading.visible = true
    chooseRoute(0)
    loadNowEvent(ch.uuid)
end sub

' The programme on air now, for the info bar.
sub loadNowEvent(chUuid as string)
    m.nowTask = CreateObject("roSGNode", "ApiTask")
    m.nowTask.observeField("response", "onNowEvent")
    m.nowTask.request = { action: "epg", cfg: m.cfg, channel: chUuid }
    m.nowTask.control = "RUN"
end sub

sub onNowEvent()
    res = m.nowTask.response
    m.nowTask = invalid
    if not m.active or not res.ok or res.channel <> m.channel then return
    now = nowSeconds()
    for each ev in res.events
        if ev.start <= now and ev.finish > now then
            m.rec.title = ev.title
            sub2 = m.rec.channel + "  -  " + formatTime(ev.start) + " - " + formatTime(ev.finish)
            if ev.subtitle <> "" then sub2 = sub2 + "  -  " + ev.subtitle
            m.rec.subtitle = sub2
            m.rec.description = ev.description
            m.rec.start = ev.start
            m.rec.finish = ev.finish
            m.rec.duration = ev.finish - ev.start
            m.osdTitle.text = m.rec.title
            m.osdSub.text = sub2
            updateOsd()
            exit for
        end if
    end for
end sub

' ---------- Stepping ----------

function clampPos(t as float) as float
    if t < 0 then return 0
    if m.duration > 5 and t > m.duration - 5 then return m.duration - 5
    return t
end function

sub stepBy(delta as integer)
    if m.scanSpeed <> 0 then
        m.scanPos = clampPos(m.scanPos + delta)
        return
    end if
    base = m.position
    if m.pendingSeek >= 0 then base = m.pendingSeek
    m.pendingSeek = clampPos(base + delta)
    m.seekTimer.control = "stop"
    m.seekTimer.control = "start"
end sub

sub onSeekTimer()
    if m.pendingSeek >= 0 then commitSeek()
end sub

sub commitSeek()
    m.seekTimer.control = "stop"
    t = m.pendingSeek
    m.pendingSeek = -1
    doSeek(t, m.paused)
end sub

sub doSeek(t as float, keepPaused = false as boolean)
    m.position = t
    m.loading.visible = false
    m.pauseOnPlay = keepPaused
    if not canSeek() then
        ' tvheadend play ticket may have expired
        reloadAt(t)
    else
        m.seekVerify = t
        m.seekChecks = 0
        m.video.seek = t
        if m.paused then m.video.control = "resume"
    end if
    savePos()
    showOsd()
end sub

' True if the player can seek within the current stream URL.
function canSeek() as boolean
    if m.viaProxy then return false   ' the proxy restarts at the new point instead
    if m.urlTask <> invalid then return false   ' already reloading
    return not (m.usingTicket and m.ticketAge.TotalSeconds() > 240)
end function

' Restart the stream at t with a fresh URL.
sub reloadAt(t as float)
    m.seekVerify = -1
    m.position = t
    m.paused = false
    m.retries = 0
    m.loading.visible = true
    m.video.control = "stop"
    loadStream(Int(t))
end sub

' ---------- Scanning (FF / RW) ----------

' Rewind and fast-forward share the same preview seek mechanism as step.
' The player is paused between previews
sub scan(dir as integer)
    if m.scanSpeed = 0 then
        ' Not seekding - remember whether playback was running before the first preview.
        m.scanWasPlaying = m.playing and not m.paused
        m.scanWasMuted = m.video.mute
        m.scanPos = m.position
        if m.pendingSeek >= 0 then m.scanPos = m.pendingSeek
        m.scanFrom = m.scanPos
        m.pendingSeek = -1
        m.seekTimer.control = "stop"
        m.seekVerify = -1
        m.scanPreviewSeeking = false
        if dir > 0 then
            m.scanSpeed = 2
        else
            m.scanSpeed = -1
        endif

        ' Stop playback before beginning the sequence of still-frame seeks.
        if m.playing and not m.paused then m.video.control = "pause"
        m.video.mute = true
        m.scanTimer.control = "stop"
        m.scanTimer.control = "start"
    else if dir > 0 then
        if m.scanSpeed > 0 then
            if m.scanSpeed >= 128 then return
            m.scanSpeed = m.scanSpeed * 2
        else if m.scanSpeed < -1 then
            m.scanSpeed = m.ScanSpeed / 2
        else
            m.scanSpeed = 2
        end if
    else
        if m.scanSpeed < 0 then
            if m.scanSpeed >= -128 then return
            m.scanSpeed = m.ScanSpeed * 2
        else if m.scanSpeed > 2
            m.scanSpeed = m.scanSpeed / 2
        else
            m.scanSpeed = -1
        end if
    end if
    updateOsd()
end sub

sub onScanTick()
    if m.scanSpeed = 0 or not m.active then return

    ' Do not issue another seek while the Roku is still completing the last one
    ' The next timer tick will try again.
    if m.scanPreviewSeeking then return

    nextPos = clampPos(m.scanPos + m.scanSpeed)
    if nextPos = m.scanPos then
        commitScan()
        return
    end if

    m.scanPos = nextPos
    m.scanPreviewSeeking = true
    doSeek(m.scanPos, true)
    updateOsd()
end sub

' OK confirms the preview. Preserve whether playback was running beforehand.
sub commitScan()
    if m.scanSpeed = 0 then return
    target = m.scanPos
    wasPlaying = m.scanWasPlaying
    wasMuted = m.scanWasMuted

    m.scanSpeed = 0
    m.scanTimer.control = "stop"
    m.scanPreviewSeeking = false
    doSeek(target, not wasPlaying)
    m.video.mute = wasMuted
    updateOsd()
end sub

' Back cancels the preview and returns to the original position/state.
sub cancelScan()
    if m.scanSpeed = 0 then return
    target = m.scanFrom
    wasPlaying = m.scanWasPlaying

    m.scanSpeed = 0
    m.scanTimer.control = "stop"
    m.scanPreviewSeeking = false
    doSeek(target, not wasPlaying)
    updateOsd()
end sub

' ---------- Info ----------

sub showInfo()
    m.resumeAfterInfo = false   ' info is shown over the playing video
    showDialog(m.rec.title, buildInfoLines(m.rec, Int(m.position)), ["Close"], onInfoClosed)
end sub

' File details from tvheadend plus what the Roku reports about the stream.
' ---------- Audio ----------

' The sound mode (through the converter: as broadcast / on the disc, or
' stereo AAC) and the audio track (a DVD's, or the Roku's own list for
' videos that play direct).
sub showAudio()
    m.audioOpts = []
    labels = []
    lines = []
    if m.dvdPath <> "" and m.dvdTracks.Count() > 1 then
        for each t in m.dvdTracks
            l = trackName(toStr(t.lang), toStr(t.format), toInt(t.channels))
            if toInt(t.n) = m.dvdTrack then l = l + "   (on)"
            labels.Push(l)
            m.audioOpts.Push({ kind: "dvd", n: toInt(t.n) })
        end for
    else if not m.viaProxy then
        tracks = m.video.availableAudioTracks
        if type(tracks) = "roArray" and tracks.Count() > 1 then
            for each t in tracks
                n = toStr(t.Language)
                if toStr(t.Name) <> "" then n = n + " " + toStr(t.Name)
                if toStr(t.Format) <> "" then n = n + " (" + toStr(t.Format) + ")"
                n = n.Trim()
                if toStr(t.Track) = toStr(m.video.currentAudioTrack) then n = n + "   (on)"
                labels.Push(n)
                m.audioOpts.Push({ kind: "roku", track: toStr(t.Track) })
            end for
        end if
    end if
    if m.viaProxy then
        modes = [
            { v: "original", label: "Original" + originalCodec() }
            { v: "stereo", label: "Stereo" }
        ]
        for each md in modes
            l = md.label
            if m.cfg.audioMode = md.v then l = l + "   (on)"
            labels.Push(l)
            m.audioOpts.Push({ kind: "mode", v: md.v })
        end for
        lines.Push("Original passes the sound on as it is (surround needs the Roku's Settings > Audio to allow it). Stereo is converted on the server.")
    else
        lines.Push("This video plays direct from the server, so surround or stereo follows the Roku's own Settings > Audio.")
    end if
    if labels.Count() = 0 then
        showDialog("Audio", lines, ["Back"], onAudioClosed)
        return
    end if
    m.resumeAfterInfo = false
    labels.Push("Back")
    m.audioOpts.Push({ kind: "back" })
    showDialog("Audio", lines, labels, onAudioChosen, 0)
end sub

' " (AC-3)": the original sound's codec, when known.
function originalCodec() as string
    f = ""
    if m.dvdPath <> "" then
        for each t in m.dvdTracks
            if toInt(t.n) = m.dvdTrack then f = toStr(t.format)
        end for
    else if m.cfg.audioMode <> "stereo" then
        f = toStr(m.video.audioFormat)
    end if
    f = LCase(f)
    names = { ac3: "AC-3", eac3: "E-AC-3", aac: "AAC", aac_adts: "AAC", mp2: "MP2", mpeg: "MP2", mp3: "MP3", lpcm: "PCM", dts: "DTS" }
    if f = "" or f = "none" then return ""
    if names[f] <> invalid then return " (" + names[f] + ")"
    return " (" + UCase(f) + ")"
end function

function trackName(lang as string, format as string, channels as integer) as string
    names = { en: "English", fr: "French", de: "German", es: "Spanish", it: "Italian", nl: "Dutch", pt: "Portuguese", sv: "Swedish", da: "Danish", no: "Norwegian", fi: "Finnish", pl: "Polish", ru: "Russian", ja: "Japanese", zh: "Chinese", ko: "Korean", el: "Greek", tr: "Turkish", cs: "Czech", hu: "Hungarian", he: "Hebrew", ar: "Arabic", hi: "Hindi" }
    n = lang
    if names[LCase(lang)] <> invalid then n = names[LCase(lang)]
    if n = "" then n = "Unknown language"
    f = UCase(format)
    if format = "ac3" then f = "AC-3"
    if format = "mp2" then f = "MP2"
    if format = "lpcm" then f = "PCM"
    out = n + "  " + f
    if channels = 6 then
        out = out + " 5.1"
    else if channels = 2 then
        out = out + " 2.0"
    else if channels = 1 then
        out = out + " mono"
    else if channels > 0 then
        out = out + " " + channels.ToStr() + " ch"
    end if
    return out
end function

sub onAudioChosen(idx as integer)
    if idx < 0 or idx >= m.audioOpts.Count() then
        onAudioClosed(idx)
        return
    end if
    o = m.audioOpts[idx]
    if o.kind = "dvd" then
        if o.n <> m.dvdTrack then
            m.dvdTrack = o.n
            reloadAt(m.position)
        end if
    else if o.kind = "roku" then
        m.video.audioTrack = o.track
    else if o.kind = "mode" then
        if o.v <> m.cfg.audioMode then
            setConfigValue("audioMode", o.v)
            m.cfg.audioMode = o.v
            if m.live then reloadAt(0) else reloadAt(m.position)
        end if
    end if
    showOsd()
end sub

sub onAudioClosed(idx as integer)
    showOsd()   ' back to the control bar
end sub

sub showMediaInfo()
    m.resumeAfterInfo = false   ' info is shown over the playing video
    lines = []
    lines.Push("Playing on the Roku:")
    addLine(lines, "Video codec", codecName(toStr(m.video.videoFormat)))
    addLine(lines, "Audio codec", codecName(toStr(m.video.audioFormat)))
    addLine(lines, "Container", UCase(m.rec.streamFormat))
    if m.viaProxy then addLine(lines, "Conversion", "MPEG-2 converted to H.264 by the proxy")
    si = m.video.streamInfo
    if type(si) = "roAssociativeArray" then
        br = toNum(si.streamBitrate)
        if br > 0 and not m.viaProxy then
            brm = brm / 1000000.0
            addLine(lines, "Stream bitrate", fmt1(brm) + " Mbit/s")
        endif
        mb = toNum(si.measuredBitrate)
        if mb > 0 then
            mbm = mb / 1000000.0
            addLine(lines, "Network speed", fmt1(mbm) + " Mbit/s")
        endif
    end if
    tracks = m.video.availableAudioTracks
    if type(tracks) = "roArray" and tracks.Count() > 0 then
        names = []
        for each t in tracks
            n = toStr(t.Language)
            if toStr(t.Name) <> "" then n = n + " " + toStr(t.Name)
            if toStr(t.Format) <> "" then n = n + " (" + toStr(t.Format) + ")"
            names.Push(n.Trim())
        end for
        addLine(lines, "Audio tracks", names.Join(", "))
    end if
    subs = m.video.availableSubtitleTracks
    if type(subs) = "roArray" and subs.Count() > 0 then addLine(lines, "Subtitle tracks", subs.Count().ToStr())
    if m.zoomKey <> "" then addLine(lines, "Picture size", zoomText().Replace("     ", ", "))
    if not m.live then
        lines.Push("")
        lines.Push("Recording:")
        for each l in mediaInfoLines(m.rec)
            lines.Push(l)
        end for
    end if
    showDialog("Media info  -  " + m.rec.title, lines, ["Back"], onMediaInfoClosed)
end sub

' Roku's codec ids as the names people know.
function codecName(f as string) as string
    names = { mpeg4_10b: "H.264 (AVC)", mpeg2: "MPEG-2", hevc: "H.265 (HEVC)", aac_adts: "AAC", aac: "AAC", mpeg: "MPEG audio (MP2)", mp2: "MPEG audio (MP2)", mp3: "MP3", ac3: "Dolby Digital (AC-3)", eac3: "Dolby Digital Plus (E-AC-3)" }
    n = names[LCase(f)]
    if n <> invalid then return n
    return UCase(f)
end function

sub addLine(lines as object, k as string, v as string)
    if v.Trim() <> "" then lines.Push(k + ":  " + v)
end sub

sub onMediaInfoClosed(idx as integer)
    if m.resumeAfterInfo then m.video.control = "resume"
    showOsd()   ' back to the control bar
end sub

sub onInfoClosed(idx as integer)
    if m.resumeAfterInfo then m.video.control = "resume"
    showOsd()   ' back to the control bar
end sub

' ---------- OSD ----------

' ---------- Picture in picture (live TV under the guide) ----------

' MainScene shows the guide and calls this: on shrinks the video to
' params.rect and hides everything else here; off restores full screen.
function setPip(params as object) as dynamic
    if params.on = true then
        hideOsd()
        m.pip = true
        m.pipRect = params.rect
        m.top.findNode("bg").visible = false
        r = m.pipRect
        m.loading.translation = [r[0] + r[2] / 2 - 150, r[1] + r[3] / 2 - 40]
        applyZoom()
    else
        m.pip = false
        m.top.findNode("bg").visible = true
        m.loading.translation = [810, 500]
        applyZoom()
        m.top.setFocus(true)
        showOsd()
    end if
    return true
end function

' Tune a channel picked in the guide.
function tune(params as object) as dynamic
    for i = 0 to m.channels.Count() - 1
        if m.channels[i].uuid = params.channel then m.chanIdx = i
    end for
    m.zapTimer.control = "stop"
    onZapTimer()
    return true
end function

sub showOsd()
    if m.pip = true then return
    m.osd.visible = true
    m.osdTimer.control = "stop"
    m.osdTimer.control = "start"
    updateOsd()
end sub

sub hideOsd()
    m.osdTimer.control = "stop"
    m.osd.visible = false
    closeControls()
end sub

sub onOsdTimer()
    ' keep the OSD up while paused, scanning or about to skip
    if m.paused or m.scanSpeed <> 0 or m.pendingSeek >= 0 or not m.playing or dialogOpen() then
        m.osdTimer.control = "start"
        return
    end if
    m.osd.visible = false
    closeControls()
end sub

sub updateOsd()
    updateControls()
    if m.live then
        updateLiveOsd()
        return
    end if
    shown = m.position
    target = -1
    if m.scanSpeed <> 0 then
        target = m.scanPos
        if m.scanSpeed > 0 then
            m.osdState.text = "Fast forward  " + m.scanSpeed.ToStr() + "x"
        else
            m.osdState.text = "Rewind  " + (-m.scanSpeed).ToStr() + "x"
        end if
    else if m.pendingSeek >= 0 then
        target = m.pendingSeek
        delta = Int(m.pendingSeek - m.position)
        if delta >= 0 then
            m.osdState.text = "Skip forward " + formatDuration(delta)
        else
            m.osdState.text = "Skip back " + formatDuration(-delta)
        end if
    else if m.loading.visible and m.scanSpeed = 0 then
        m.osdState.text = "Loading"
    else if m.paused then
        m.osdState.text = "Paused"
    else
        m.osdState.text = "Playing"
    end if

    if target >= 0 then
        m.osdTarget.text = "Go to " + formatDuration(target) + "   (OK)"
    else
        m.osdTarget.text = ""
    end if

    m.barBg.visible = true
    m.barPos.visible = true
    m.posLabel.text = formatDuration(shown)
    if m.duration > 0 then
        m.durLabel.text = formatDuration(m.duration) + "   (-" + formatDuration(m.duration - shown) + ")"
        frac = shown / m.duration
        if frac > 1 then frac = 1
        if frac < 0 then frac = 0
        m.barPos.width = m.barWidth * frac
        if target >= 0 then
            tf = target / m.duration
            if tf > 1 then tf = 1
            m.barMark.translation = [90 + m.barWidth * tf - 3, 913]
            m.barMark.visible = true
        else
            m.barMark.visible = false
        end if
    else
        m.durLabel.text = ""
        m.barPos.width = 0
        m.barMark.visible = false
    end if

    now = localTime()
    h = now.GetHours() mod 12
    if h = 0 then h = 12
    m.osdClock.text = h.ToStr() + ":" + pad2(now.GetMinutes())
end sub

sub updateLiveOsd()
    if m.loading.visible then m.osdState.text = "Loading" else m.osdState.text = "Live"
    m.osdTarget.text = ""
    m.barMark.visible = false
    st = m.rec.start
    en = m.rec.finish
    now = nowSeconds()
    if st > 0 and en > st then
        frac = (now - st) / (en - st)
        if frac < 0 then frac = 0
        if frac > 1 then frac = 1
        m.barPos.width = m.barWidth * frac
        m.barBg.visible = true
        m.barPos.visible = true
        m.posLabel.text = formatTime(st)
        m.durLabel.text = formatTime(en)
    else
        m.barBg.visible = false
        m.barPos.visible = false
        m.posLabel.text = ""
        m.durLabel.text = ""
    end if
    dt = localTime()
    h = dt.GetHours() mod 12
    if h = 0 then h = 12
    m.osdClock.text = h.ToStr() + ":" + pad2(dt.GetMinutes())
end sub

' ---------- Picture size ----------
' Some Rokus show MPEG-2 video small in the top-left of a green frame. The
' Video node keeps a 16:9 shape whatever its width/height, and Roku ignores
' the node's scale field for video, so the picture cannot be stretched.
' Instead: size the node uniformly (zoom), centre the real picture, and cover
' remaining green with black bars (UI graphics draw over video). Saved per
' video codec as "preset,zoom%" (older saves may carry a third value, ignored).

function zoomCodec() as string
    f = LCase(m.video.videoFormat)
    if f = "" then f = "unknown"
    return f
end function

function zoomFit(p as object) as integer
    a = 1920.0 / p.w
    b = 1080.0 / p.h
    if a < b then return Int(a * 100 + 0.5)
    return Int(b * 100 + 0.5)
end function

' Settings are kept per codec and container ("mpeg2-ts", "mpeg2-mkv", ...):
' the small-picture problem may depend on the container.
sub loadZoom()
    m.zoomKey = zoomCodec() + "-" + m.rec.streamFormat
    m.zoom = defaultZoom()
    parts = regRead("tvh_zoom2", m.zoomKey, "").Split(",")
    if parts.Count() >= 2 then
        i = parts[0].ToInt()
        sc = parts[1].ToInt()
        if i > 0 and i < m.zoomPresets.Count() and sc >= 50 then m.zoom = { preset: i, scale: sc }
    end if
    applyZoom()
end sub

' Built-in default: MPEG-2 in MPEG-TS shows a 704x576 picture area, which
' fits best at 188% (whole picture, black bars at the sides).
function defaultZoom() as object
    if m.rec.streamFormat = "ts" and Instr(1, zoomCodec(), "mpeg2") > 0 then
        for i = 0 to m.zoomPresets.Count() - 1
            if m.zoomPresets[i].label = "704 x 576" then return { preset: i, scale: 188 }
        end for
    end if
    return { preset: 0, scale: 100 }
end function

sub setMask(r as object, x as float, y as float, w as float, h as float)
    if w < 1 or h < 1 then
        r.visible = false
        return
    end if
    r.translation = [x, y]
    r.width = w
    r.height = h
    r.visible = true
end sub

sub applyZoom()
    if m.pip = true then
        ' picture in picture: the guide is on screen, the video in a corner
        r = m.pipRect
        m.video.translation = [r[0], r[1]]
        m.video.width = r[2]
        m.video.height = r[3]
        for each mk in [m.maskL, m.maskR, m.maskT, m.maskB]
            mk.visible = false
        end for
        return
    end if
    if m.zoom.preset = 0 then
        ' 0x0 = native full-screen playback
        m.video.width = 0
        m.video.height = 0
        m.video.translation = [0, 0]
        for each r in [m.maskL, m.maskR, m.maskT, m.maskB]
            r.visible = false
        end for
        return
    end if
    p = m.zoomPresets[m.zoom.preset]
    sc = m.zoom.scale / 100.0
    w = p.w * sc            ' picture size on screen
    h = p.h * sc
    tx = (1920 - w) / 2     ' centre the picture; overflow is cropped evenly
    ty = (1080 - h) / 2
    m.video.width = 1920 * sc
    m.video.height = 1080 * sc
    m.video.translation = [tx, ty]
    ' Bars reach slightly into the picture: SD broadcasts have a few unused
    ' pixels at the edges, which otherwise show as a green line.
    ix = w * 0.015
    iy = h * 0.01
    setMask(m.maskL, 0, 0, tx + ix, 1080)
    setMask(m.maskR, tx + w - ix, 0, 1920 - (tx + w - ix), 1080)
    setMask(m.maskT, 0, 0, 1920, ty + iy)
    setMask(m.maskB, 0, ty + h - iy, 1920, 1080 - (ty + h - iy))
end sub

sub startAdjust()
    if m.zoomKey = "" then m.zoomKey = zoomCodec() + "-" + m.rec.streamFormat
    m.zoomBefore = { preset: m.zoom.preset, scale: m.zoom.scale }
    m.adjusting = true
    m.osd.visible = false
    if m.resumeAfterInfo then m.video.control = "resume"
    updateZoomPanel()
    m.zoomPanel.visible = true
end sub

sub updateZoomPanel()
    m.zoomTitle.text = "Picture size for " + UCase(m.zoomKey) + " video"
    m.zoomValue.text = zoomText()
end sub

function zoomText() as string
    p = m.zoomPresets[m.zoom.preset]
    if m.zoom.preset = 0 then return "Normal (no adjustment)"
    t = "Source " + p.label + "     Zoom " + m.zoom.scale.ToStr() + "%"
    if m.zoom.scale = zoomFit(p) then t = t + "  (fit)"
    return t
end function

function onAdjustKey(key as string) as boolean
    n = m.zoomPresets.Count()
    if key = "fastforward" or key = "rewind" then
        if key = "fastforward" then m.zoom.preset = (m.zoom.preset + 1) mod n else m.zoom.preset = (m.zoom.preset - 1 + n) mod n
        if m.zoom.preset = 0 then m.zoom.scale = 100 else m.zoom.scale = zoomFit(m.zoomPresets[m.zoom.preset])
    else if m.zoom.preset > 0 and (key = "up" or key = "down") then
        if key = "up" then m.zoom.scale = m.zoom.scale + 1 else m.zoom.scale = m.zoom.scale - 1
        if m.zoom.scale < 50 then m.zoom.scale = 50
        if m.zoom.scale > 600 then m.zoom.scale = 600
    else if key = "play" then
        m.zoom = defaultZoom()
    else if key = "OK" then
        regWrite("tvh_zoom2", m.zoomKey, m.zoom.preset.ToStr() + "," + m.zoom.scale.ToStr())
        endAdjust()
        return true
    else if key = "back" then
        m.zoom = m.zoomBefore
        applyZoom()
        endAdjust()
        return true
    end if
    applyZoom()
    updateZoomPanel()
    return true
end function

sub endAdjust()
    m.adjusting = false
    m.zoomPanel.visible = false
    showOsd()
end sub
