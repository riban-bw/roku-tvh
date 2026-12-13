sub init()
    m.top.backgroundColor = "0x101820FF"
    m.top.backgroundUri = ""
    m.recordings = m.top.findNode("recordings")
    m.settings = m.top.findNode("settings")
    m.player = m.top.findNode("player")
    m.timers = m.top.findNode("timers")
    m.epg = m.top.findNode("epg")
    m.home = m.top.findNode("home")
    m.media = m.top.findNode("media")
    m.media.observeField("playRequest", "onMediaPlay")
    m.media.observeField("exitRequest", "onViewBack")
    m.media.observeField("idleBack", "onIdleBack")
    m.dvd = m.top.findNode("dvd")
    m.dvd.observeField("playRequest", "onDvdPlay")
    m.dvd.observeField("exitRequest", "onViewBack")
    m.hasDvd = false
    m.dvdTask = invalid
    m.dlna = invalid       ' the DLNA server when it answered: { name, control, video, music }
    m.dlnaTask = invalid
    m.mediaMode = "video"
    m.home.observeField("choose", "onHomeChoose")
    m.home.observeField("exitRequest", "onExitRequest")

    m.recordings.observeField("playRequest", "onPlayRequest")
    m.recordings.observeField("settingsRequest", "onSettingsRequest")   ' connection-error dialog
    m.settings.observeField("done", "onSettingsDone")
    m.player.observeField("finished", "onPlayerFinished")
    m.player.observeField("pipRequest", "onPipRequest")
    m.epg.observeField("pipDone", "endPip")
    m.pipMode = false
    m.recordings.observeField("navigate", "onRecordingsNavigate")
    ' Back from a view: return to the home menu with that view highlighted
    m.recordings.observeField("exitRequest", "onViewBack")
    m.timers.observeField("exitRequest", "onViewBack")
    m.epg.observeField("exitRequest", "onViewBack")
    m.timers.observeField("navigate", "onTimersNavigate")
    m.epg.observeField("navigate", "onEpgNavigate")
    m.epg.observeField("playRequest", "onEpgPlay")
    m.clock = m.top.findNode("clock")
    m.clockTimer = m.top.findNode("clockTimer")
    m.clockTimer.observeField("fire", "updateClock")
    m.clockTimer.control = "start"
    m.musicBar = m.top.findNode("musicBar")
    m.musicIcon = m.top.findNode("musicIcon")
    m.musicText = m.top.findNode("musicText")
    m.measure = m.top.findNode("measure")
    m.global.observeField("musicState", "updateMusicBar")
    m.global.observeField("musicTitle", "updateMusicBar")
    updateClock()
    m.playerReturn = "recordings"
    m.lastView = "recordings"
    m.deviceInfo = CreateObject("roDeviceInfo")
    m.idleShown = false
    m.idleTimer = m.top.findNode("idleTimer")
    m.idleTimer.observeField("fire", "onIdleTimer")
    m.idleTimer.control = "start"

    if getConfig().host.Trim() = "" then
        showSettings()
    else
        showHome()
    end if
end sub

sub showOnly(screen as object)
    m.recordings.visible = false
    m.settings.visible = false
    m.player.visible = false
    m.timers.visible = false
    m.epg.visible = false
    m.home.visible = false
    m.media.visible = false
    m.dvd.visible = false
    screen.visible = true
    m.clock.visible = not screen.isSameNode(m.player) and not screen.isSameNode(m.dvd)
    updateMusicBar()
end sub

sub updateClock()
    m.clock.text = formatClock()
    updateMusicBar()
end sub

' The track playing, in the top bar under the clock, on every screen with
' the clock except Music (which shows it in its own now playing panel).
sub updateMusicBar()
    st = m.global.musicState
    show = (st = "playing" or st = "paused" or st = "buffering") and m.clock.visible
    if m.media.visible and m.mediaMode = "music" then show = false
    m.musicBar.visible = show
    if not show then return
    if st = "paused" then m.musicIcon.uri = "pkg:/images/ctl_pause.png" else m.musicIcon.uri = "pkg:/images/ctl_play.png"
    t = m.global.musicTitle
    if t = invalid then t = ""
    right = 1830   ' where the text ends
    left = 1170    ' (clear of the headings and the lists' details)
    m.measure.text = t
    w = m.measure.boundingRect().width
    if w > right - left - 40 then w = right - left - 40
    if w < 0 then w = 0
    m.musicText.width = w
    m.musicText.text = t
    m.musicBar.translation = [right - w - 40, 95]
end sub

sub showHome()
    showOnly(m.home)
    m.home.callFunc("activate", { selected: m.lastView })
    checkDlna()
    checkDvd()
end sub

' ---------- DVD drive on the converter proxy's computer ----------

sub checkDvd()
    base = proxyBaseUrl(getConfig())
    if base = "" then
        setDvd(false)
        return
    end if
    if m.dvdTask <> invalid then return
    m.dvdTask = CreateObject("roSGNode", "ApiTask")
    m.dvdTask.observeField("response", "onDvdProbe")
    m.dvdTask.request = { action: "dvd", cfg: getConfig(), base: base, path: "/dvd/drive" }
    m.dvdTask.control = "RUN"
end sub

sub onDvdProbe()
    res = m.dvdTask.response
    m.dvdTask = invalid
    has = false
    if res <> invalid and res.ok and res.data <> invalid then has = (toStr(res.data.drive) <> "nodrive")
    setDvd(has)
end sub

sub setDvd(has as boolean)
    m.hasDvd = has
    video = false
    music = false
    if m.dlna <> invalid then
        video = (m.dlna.video <> "")
        music = (m.dlna.music <> "")
    end if
    m.home.callFunc("setMedia", { video: video, music: music, dvd: has })
end sub

sub showDvd(fromPlayer = false as boolean, userStopped = false as boolean)
    m.lastView = "dvd"
    showOnly(m.dvd)
    m.dvd.callFunc("activate", { fromPlayer: fromPlayer, userStopped: userStopped })
end sub

sub onDvdPlay()
    m.media.callFunc("stopAudio", {})
    m.playerReturn = "dvd"
    showOnly(m.player)
    m.player.callFunc("start", m.dvd.playRequest)
end sub

' ---------- DLNA media server (Video and Music on the home menu) ----------

' Ask the configured server what it has; the tiles follow the answer.
sub checkDlna()
    loc = getConfig().dlnaServer.Trim()
    if loc = "" then
        m.dlna = invalid
        m.home.callFunc("setMedia", { video: false, music: false, dvd: m.hasDvd })
        return
    end if
    if m.dlnaTask <> invalid then return
    m.dlnaTask = CreateObject("roSGNode", "DlnaTask")
    m.dlnaTask.observeField("response", "onDlnaProbe")
    m.dlnaTask.request = { action: "probe", location: loc }
    m.dlnaTask.control = "RUN"
end sub

sub onDlnaProbe()
    res = m.dlnaTask.response
    m.dlnaTask = invalid
    if res <> invalid and res.ok and (res.video <> "" or res.music <> "") then
        m.dlna = res
        m.home.callFunc("setMedia", { video: res.video <> "", music: res.music <> "", dvd: m.hasDvd })
    else
        m.dlna = invalid
        m.home.callFunc("setMedia", { video: false, music: false, dvd: m.hasDvd })
    end if
end sub

sub showMedia(mode as string, fromPlayer = false as boolean, restore = false as boolean)
    if m.dlna = invalid then
        showHome()
        return
    end if
    m.mediaMode = mode
    m.lastView = mode
    showOnly(m.media)
    m.media.callFunc("activate", { mode: mode, server: m.dlna, fromPlayer: fromPlayer, restore: restore })
end sub

sub onMediaPlay()
    m.playerReturn = "media"
    showOnly(m.player)
    m.player.callFunc("start", m.media.playRequest)
end sub

sub onHomeChoose()
    target = m.home.choose
    if target = "epg" then
        showEpg()
    else if target = "timers" then
        showTimers()
    else if target = "playing" then
        if m.dlna <> invalid then
            showMedia("music")
            m.media.callFunc("showPlaying", { listOnly: true })
        end if
    else if target = "video" or target = "music" then
        showMedia(target)
    else if target = "dvd" then
        showDvd()
    else if target = "settings" then
        m.lastView = "settings"
        showSettings()
    else
        showRecordings(true)
    end if
end sub

sub onViewBack()
    showHome()
end sub

sub showRecordings(refresh as boolean)
    m.lastView = "recordings"
    showOnly(m.recordings)
    m.recordings.callFunc("activate", { refresh: refresh })
end sub

sub showSettings()
    showOnly(m.settings)
    m.settings.callFunc("activate", {})
end sub

sub onPlayRequest()
    req = m.recordings.playRequest
    m.media.callFunc("stopAudio", {})   ' music plays on until other playback starts
    m.playerReturn = "recordings"
    showOnly(m.player)
    m.player.callFunc("start", req)
end sub

' ---------- Picture in picture: live TV in a corner of the guide ----------

' The player is drawn after the guide, so its shrunk video sits on top.
sub onPipRequest()
    m.pipMode = true
    m.epg.visible = true
    m.clock.visible = true
    updateMusicBar()
    m.player.callFunc("setPip", { on: true, rect: [1230, 654, 600, 338] })
    m.epg.callFunc("pip", { mode: m.player.pipRequest, channel: m.player.lastChannel })
end sub

sub endPip()
    if not m.pipMode then return
    m.pipMode = false
    m.epg.callFunc("endPip", {})
    m.epg.visible = false
    m.clock.visible = false
    updateMusicBar()
    m.player.callFunc("setPip", { on: false })
end sub

sub onEpgPlay()
    m.media.callFunc("stopAudio", {})
    if m.pipMode then
        ' a channel picked in the picture-in-picture guide: tune it full screen
        req = m.epg.playRequest
        if req.live = true then m.player.callFunc("tune", { channel: req.channel })
        endPip()
        return
    end if
    m.playerReturn = "epg"
    showOnly(m.player)
    m.player.callFunc("start", m.epg.playRequest)
end sub

sub onPlayerFinished()
    if m.pipMode then
        m.pipMode = false
        m.epg.callFunc("endPip", {})
    end if
    if m.playerReturn = "epg" then
        showOnly(m.epg)
        m.epg.callFunc("refocus", { channel: m.player.lastChannel })
    else if m.playerReturn = "media" then
        showMedia(m.mediaMode, true)
    else if m.playerReturn = "dvd" then
        showDvd(true, m.player.userStopped)
    else
        showRecordings(false)
    end if
end sub

sub onSettingsRequest()
    showSettings()
end sub

sub onSettingsDone()
    showHome()
end sub

sub showTimers()
    m.lastView = "timers"
    showOnly(m.timers)
    m.timers.callFunc("activate", {})
end sub

sub showEpg()
    m.lastView = "epg"
    showOnly(m.epg)
    m.epg.callFunc("activate", {})
end sub

sub onRecordingsNavigate()
    target = m.recordings.navigate
    if target = "timers" then
        showTimers()
    else if target = "epg" then
        showEpg()
    end if
end sub

' Leaving timers / guide: back to the recordings list, reloading it since
' recordings may have finished or been stopped meanwhile.
sub onTimersNavigate()
    if m.timers.navigate = "epg" then showEpg() else showRecordings(true)
end sub

sub onEpgNavigate()
    if m.epg.navigate = "timers" then showTimers() else showRecordings(true)
end sub

sub onExitRequest()
    m.global.exitApp = true   ' observed by Main() in source/main.brs
end sub

' Keys no screen used. Play/Pause with music paused resumes it (screens
' that use Play for something else see it first).
function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "play" and m.global.musicState = "paused" then
        m.global.musicCommand = "resume"
        return true
    end if
    return false
end function

' ---------- Music: back to the playing track when idle ----------

' While music plays, after Settings > Show music player after (seconds)
' without a key press, go to Music, on the playing track, with the
' full-screen player showing. Once per spell of inactivity, and not while
' a menu, keyboard or video is up.
sub onIdleTimer()
    if m.global.musicState <> "playing" then return
    idle = m.deviceInfo.TimeSinceLastKeypress()
    limit = getConfig().musicIdle.ToInt()
    if limit <= 0 or idle < limit then
        m.idleShown = false
        return
    end if
    if m.idleShown then return
    m.idleShown = true
    if m.dlna = invalid or m.player.visible or m.settings.visible or busyWithDialog() then return
    ' where it was, for Back from the music player (see onIdleBack)
    inMusic = m.media.visible and m.mediaMode = "music"
    m.idleFrom = invalid
    if not inMusic then
        screen = invalid
        for each s in [m.home, m.recordings, m.timers, m.epg, m.media, m.dvd]
            if s.visible then screen = s
        end for
        if screen <> invalid then m.idleFrom = { screen: screen, mode: m.mediaMode, lastView: m.lastView, focus: focusedLeaf() }
        showMedia("music")
    end if
    m.media.callFunc("showPlaying", { idle: true, stay: inMusic })
end sub

' Back from the music player that idle opened: the screen it was on, as it
' was (Music itself puts its list back).
sub onIdleBack()
    f = m.idleFrom
    m.idleFrom = invalid
    if f = invalid then return
    m.lastView = f.lastView
    if f.screen.isSameNode(m.media) then
        showMedia(f.mode, false, true)
        return
    end if
    showOnly(f.screen)
    if f.focus <> invalid then f.focus.setFocus(true)
end sub

' The node that has the keys.
function focusedLeaf() as dynamic
    n = m.top.focusedChild
    depth = 0
    while n <> invalid and depth < 30
        c = n.focusedChild
        if c = invalid or c.isSameNode(n) then return n
        n = c
        depth = depth + 1
    end while
    return n
end function

' A menu, picker or keyboard has the keys (leaving it could lose changes).
function busyWithDialog() as boolean
    if m.top.dialog <> invalid and m.top.dialog.isInFocusChain() then return true
    n = m.top.focusedChild
    depth = 0
    while n <> invalid and depth < 20
        t = n.subtype()
        if t = "MenuDialog" or t = "SpinDialog" or t = "SearchKeyboard" or t = "StandardKeyboardDialog" then return true
        if n.focusedChild = invalid or n.focusedChild.isSameNode(n) then exit while
        n = n.focusedChild
        depth = depth + 1
    end while
    return false
end function
