' Keeps a list screen current from tvheadend's push messages (comet, as its
' web interface uses), shared by the Recordings and Timers screens.
' The screen provides:
'   reloadList()          load the list again
'   entryChecked(res)     an entry changed; res = { uuid, v: its fields }
'                         (call queueReload() if the change matters)
'   showDiskSpace(res)    from diskinfo.brs
' and calls watchInit(fields) in init() and startWatching() in activate().
' Without push messages the list reloads each minute while shown.

' fields: the entry fields entryChecked needs, comma separated.
sub watchInit(fields as string)
    m.watchFields = "sched_status," + fields
    m.watchTask = invalid
    m.watchKey = ""
    m.watchOk = false
    m.statusTasks = {}
    m.reloadTimer = CreateObject("roSGNode", "Timer")
    m.reloadTimer.duration = 3
    m.reloadTimer.observeField("fire", "onReloadTimer")
    m.pollTimer = CreateObject("roSGNode", "Timer")
    m.pollTimer.duration = 60
    m.pollTimer.repeat = true
    m.pollTimer.observeField("fire", "onPollTimer")
end sub

sub startWatching()
    cfg = getConfig()
    key = tvhBaseUrl(cfg) + "|" + cfg.user
    if m.watchTask <> invalid and m.watchKey = key then return
    if m.watchTask <> invalid then
        m.watchTask.unobserveField("event")
        m.watchTask.cancel = true   ' server changed in Settings
    end if
    m.watchKey = key
    m.watchOk = false
    m.pollTimer.control = "start"   ' until the push connection is up
    m.watchTask = CreateObject("roSGNode", "ApiTask")
    m.watchTask.observeField("event", "onWatchEvent")
    m.watchTask.request = { action: "watch", cfg: cfg }
    m.watchTask.control = "RUN"
end sub

sub onWatchEvent()
    ev = m.watchTask.event
    if ev = invalid then return
    if ev.kind = "up" then
        m.watchOk = true
        m.pollTimer.control = "stop"
    else if ev.kind = "down" then
        m.watchOk = false
        m.pollTimer.control = "start"
    else if ev.kind = "dvr" then
        if not m.top.visible then return   ' activate reloads anyway
        if ev.added then
            queueReload()
            return
        end if
        ' a change message also comes when a recording is being played or
        ' recorded (every few seconds), so look at what changed first
        for each u in ev.changed
            checkEntry(u)
        end for
    else if ev.kind = "disk" then
        showDiskSpace(ev)
    end if
end sub

' Several messages come together: reload once they settle.
sub queueReload()
    if m.reloadTimer.control <> "start" then m.reloadTimer.control = "start"
end sub

sub checkEntry(uuid as string)
    if m.statusTasks.DoesExist(uuid) then return
    t = CreateObject("roSGNode", "ApiTask")
    t.observeField("response", "onEntryStatus")
    t.request = { action: "entrystatus", cfg: getConfig(), uuid: uuid, fields: m.watchFields }
    t.control = "RUN"
    m.statusTasks[uuid] = t
end sub

sub onEntryStatus(evt as object)
    res = evt.getData()
    if res = invalid then return
    m.statusTasks.Delete(res.uuid)
    if res.ok then entryChecked(res)
end sub

sub onReloadTimer()
    m.reloadTimer.control = "stop"
    if m.top.visible then reloadList()
end sub

' Without push messages: reload each minute while the list is shown.
sub onPollTimer()
    if m.top.visible and not m.watchOk then reloadList()
end sub
