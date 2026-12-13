sub Main(args as dynamic)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.SetMessagePort(port)

    ' The scene asks to exit by setting m.global.exitApp (see MainScene.brs).
    globalNode = screen.getGlobalNode()
    globalNode.addField("exitApp", "boolean", true)
    globalNode.observeField("exitApp", port)
    ' Set when the Roku runs short of memory: screens drop what they have
    ' cached (see watchMemory).
    globalNode.addField("memoryLow", "boolean", true)
    ' DLNA music playing in the background: MediaScreen keeps musicState
    ' and acts on musicCommand (see musicPlayKey in common/utils.brs)
    globalNode.addField("musicState", "string", false)
    globalNode.addField("musicCommand", "string", true)
    ' the track playing ("title  ·  artist"), for the top bar of other screens
    globalNode.addField("musicTitle", "string", false)
    ' Counted up when a setting is changed from outside the app (see
    ' applyRemoteSettings): Settings shows the new value.
    globalNode.addField("configChanged", "integer", false)

    screen.CreateScene("MainScene")
    screen.Show()
    memory = watchMemory(port)

    ' Settings sent from a phone or computer on the network, so a long value
    ' need not be typed with the remote:
    '   curl -d '' "http://<roku>:8060/launch/<app id>?tmdbKey=<key>"
    '   curl -d '' "http://<roku>:8060/input?tmdbKey=<key>"   (app running)
    applyRemoteSettings(args, globalNode)
    input = CreateObject("roInput")
    if input <> invalid then input.SetMessagePort(port)

    while true
        msg = wait(0, port)
        msgType = type(msg)
        if msgType = "roSGScreenEvent" and msg.IsScreenClosed() then return
        if msgType = "roSGNodeEvent" and msg.getField() = "exitApp" and msg.getData() = true then
            screen.Close()
            return
        end if
        if msgType = "roInputEvent" and msg.IsInput() then
            applyRemoteSettings(msg.GetInfo(), globalNode)
        end if
        if msgType = "roAppMemoryMonitorEvent" or msgType = "roDeviceInfoEvent" then
            onMemoryEvent(msg, memory, globalNode)
        end if
    end while
end sub

' Ask the Roku to say when this app nears its memory limit, or when the
' device as a whole is low. Older Roku OS versions lack some of these
' calls: memory is then simply not watched.
function watchMemory(port as object) as object
    w = { monitor: invalid, device: invalid }
    try
        mon = CreateObject("roAppMemoryMonitor")
        if mon <> invalid then
            mon.SetMessagePort(port)
            mon.EnableMemoryWarningEvent(true)
            w.monitor = mon
            limit = mon.GetChannelMemoryLimit()
            if limit <> invalid then print "Memory limit: "; FormatJson(limit)
            print "Memory available: "; mon.GetChannelAvailableMemory(); " KB ("; mon.GetMemoryLimitPercent(); "% of limit used)"
        end if
    catch e
        print "Memory monitor unavailable: "; e.message
    end try
    try
        di = CreateObject("roDeviceInfo")
        di.SetMessagePort(port)
        di.EnableLowGeneralMemoryEvent(true)
        w.device = di
    catch e
        print "Low memory events unavailable: "; e.message
    end try
    return w
end function

sub onMemoryEvent(msg as object, memory as object, globalNode as object)
    low = false
    if type(msg) = "roAppMemoryMonitorEvent" then
        low = true
        try
            print "Memory warning: "; FormatJson(msg.GetInfo())
            if memory.monitor <> invalid then print "Memory used: "; memory.monitor.GetMemoryLimitPercent(); "% of limit"
        catch e
        end try
    else
        info = msg.GetInfo()
        if info <> invalid and info.generalMemoryLevel <> invalid then
            level = info.generalMemoryLevel
            print "Device memory level: "; level
            low = level = "low" or level = "critical"
        end if
    end if
    if low then globalNode.memoryLow = true
end sub

' Takes tmdbKey from launch or input parameters. Only a v3 API key (32 hex
' digits) is accepted, or "off" to clear it: anyone on the network can send
' these, so nothing else is taken.
sub applyRemoteSettings(args as dynamic, globalNode as object)
    if type(args) <> "roAssociativeArray" or args.tmdbKey = invalid then return
    v = LCase(args.tmdbKey.ToStr().Trim())
    if v = "off" then
        v = ""
    else if not CreateObject("roRegex", "^[0-9a-f]{32}$", "").IsMatch(v) then
        print "Ignored tmdbKey: not a v3 API key"
        return
    end if
    sec = CreateObject("roRegistrySection", "tvh_config")
    sec.Write("tmdbKey", v)
    sec.Flush()
    print "TMDB API key set from the network"
    globalNode.configChanged = globalNode.configChanged + 1
end sub
