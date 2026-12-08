sub init()
    m.top.backgroundColor = "0x101820FF"
    m.top.backgroundUri = ""
    m.recordings = m.top.findNode("recordings")
    m.settings = m.top.findNode("settings")
    m.player = m.top.findNode("player")
    m.timers = m.top.findNode("timers")
    m.epg = m.top.findNode("epg")
    m.home = m.top.findNode("home")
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
    updateClock()
    m.playerReturn = "recordings"
    m.lastView = "recordings"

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
    screen.visible = true
    m.clock.visible = not screen.isSameNode(m.player)
end sub

sub updateClock()
    m.clock.text = formatClock()
end sub

sub showHome()
    showOnly(m.home)
    m.home.callFunc("activate", { selected: m.lastView })
end sub

sub onHomeChoose()
    target = m.home.choose
    if target = "epg" then
        showEpg()
    else if target = "timers" then
        showTimers()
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
    m.player.callFunc("setPip", { on: true, rect: [1230, 654, 600, 338] })
    m.epg.callFunc("pip", { mode: m.player.pipRequest, channel: m.player.lastChannel })
end sub

sub endPip()
    if not m.pipMode then return
    m.pipMode = false
    m.epg.callFunc("endPip", {})
    m.epg.visible = false
    m.clock.visible = false
    m.player.callFunc("setPip", { on: false })
end sub

sub onEpgPlay()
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
