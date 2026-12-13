sub init()
    m.list = m.top.findNode("list")
    m.list.observeField("itemSelected", "onItemSelected")
    m.list.observeField("itemFocused", "showDescription")
    m.desc = m.top.findNode("desc")
    m.top.findNode("header").text = "Settings      v" + CreateObject("roAppInfo").GetVersion()
    showHint(m.top.findNode("hint"), "OK  Change      Changes are saved immediately      {back}  Home")
    m.fields = [
        { id: "host", label: "Server address", hint: "The address of your tvheadend server: host name or IP, e.g. 192.168.1.10 - or a full URL such as https://tvh.example.com/tvheadend", secret: false }
        { id: "port", label: "Port", hint: "HTTP port of the tvheadend web interface (default 9981). Ignored if the address is a full URL.", secret: false }
        { id: "user", label: "Username", hint: "Leave empty for no login.", secret: false }
        { id: "pass", label: "Password", hint: "The tvheadend password for the username above.", secret: true }
        { id: "skipBack", label: "Replay step back (seconds)", hint: "Used by Instant Replay during playback.", secret: false }
        { id: "skipFwd", label: "Step (seconds)", hint: "Used by Right (forward) and Left (back) during playback.", secret: false }
        { id: "liveProfile", label: "Live TV stream profile", hint: "Name of a tvheadend stream profile, e.g. one that transcodes to H.264 + AAC. Leave empty for the server default.", secret: false }
        { id: "sortIgnore", label: "Ignore when sorting by title", hint: "Leading words skipped by the Title A-Z / Z-A sort, separated by commas, e.g. The, A, An. Leave empty to sort on the full title.", secret: false }
        { id: "resumeShared", label: "Resume points", hint: "Where the point to resume a recording from is kept: on the tvheadend server, shared by every Roku (and Kodi), or on this Roku only.", secret: false }
        { id: "tmdbKey", label: "TMDB API key (recording pictures)", hint: "A free API key (v3) from themoviedb.org: Settings > API in your account there. Pictures are looked up by title for recordings that tvheadend has none for. Leave empty to turn this off." + tmdbRemoteHint() + " This product uses the TMDB API but is not endorsed or certified by TMDB.", secret: false }
        { id: "diskWarn", label: "Low disk warning", hint: "The disk bar under Recordings and Timers turns red when free space falls below this, e.g. 50GB, 500MB, 1TB or 10% (of the disk). off = never.", secret: false }
        { id: "dlnaServer", label: "DLNA media server (Video, Music)", hint: "The address of a DLNA / UPnP media server, e.g. 192.168.1.245:8200 or its description URL. Leave empty to turn Video and Music off.", secret: false }
        { id: "musicIdle", label: "Show music player after", hint: "While music plays, seconds without a key press before the app goes to the playing track and shows the full-screen music player. off = never.", secret: false }
        { id: "mpeg2Proxy", label: "MPEG-2 converter", hint: "The proxy service that converts MPEG-2 to H.264. auto = the tvheadend server on port 9983; off = never use it; or an address such as 192.168.1.245:9983.", secret: false }
    ]
    m.kbd = invalid
    m.focusTarget = m.list
    ' a setting sent from the network (see applyRemoteSettings in main.brs)
    m.global.observeField("configChanged", "onConfigChanged")
    m.profileTask = invalid
end sub

function activate(params as dynamic) as dynamic
    m.cfg = getConfig()
    buildList()
    m.list.setFocus(true)
    return true
end function

sub onConfigChanged()
    if m.cfg = invalid then return
    m.cfg = getConfig()
    buildList()
end sub

' Typing the key with the remote is slow: it can be sent from a phone or
' computer on the same network instead.
function tmdbRemoteHint() as string
    ip = ""
    addrs = CreateObject("roDeviceInfo").GetIPAddrs()
    for each k in addrs
        if ip = "" then ip = addrs[k]
    end for
    if ip = "" then ip = "<this Roku's address>"
    id = CreateObject("roAppInfo").GetID()
    return " Or send it from a computer on this network: curl -d '' " + Chr(34) + "http://" + ip + ":8060/launch/" + id + "?tmdbKey=YOUR_KEY" + Chr(34)
end function

sub buildList()
    root = CreateObject("roSGNode", "ContentNode")
    for each f in m.fields
        c = root.createChild("ContentNode")
        if true then
            v = m.cfg[f.id]
            if f.secret and v <> "" then v = String(Len(v), "*")
            if v = "" and f.id = "liveProfile" then v = "(server default)"
            if v = "" and f.id = "sortIgnore" then v = "(nothing)"
            if v = "" and f.id = "mpeg2Proxy" then v = "off"
            if f.id = "musicIdle" and v <> "off" then v = v + " seconds"
            if f.id = "dlnaServer" then
                if v = "" then
                    v = "(off)"
                else
                    n = regRead("tvh", "dlnaName", "")
                    if n <> "" then v = n + "  (" + hostOf(v) + ")"
                end if
            end if
            if f.id = "resumeShared" then
                if v = "off" then v = "this Roku only" else v = "shared (tvheadend server)"
            end if
            if f.id = "tmdbKey" and v <> "" then v = Left(v, 6) + "..."
            if v = "" and f.id = "tmdbKey" then v = "(off)"
            if v = "" then v = "(not set)"
            c.title = f.label
            c.addFields({ value: v })
        end if
    end for
    focused = m.list.itemFocused
    m.list.content = root
    if focused > 0 then m.list.jumpToItem = focused
    showDescription()
end sub

sub showDescription()
    i = m.list.itemFocused
    if i < 0 or i >= m.fields.Count() then i = 0
    m.desc.text = m.fields[i].hint
end sub

sub onItemSelected()
    f = m.fields[m.list.itemSelected]
    m.editing = f
    if f.id = "liveProfile" then
        chooseProfile()
        return
    end if
    if f.id = "dlnaServer" then
        findDlnaServers()
        return
    end if
    if f.id = "resumeShared" then
        sel = 0
        if m.cfg.resumeShared = "off" then sel = 1
        showDialog("Resume points", ["Shared: where you stopped is saved on the tvheadend server, so every Roku (and Kodi) resumes from the same point.", "", "This Roku only: saved on this Roku."], ["Shared (tvheadend server)", "This Roku only"], onResumeChoice, sel)
        return
    end if
    openKeyboard(f)
end sub

sub openKeyboard(f as object)
    m.editing = f
    d = CreateObject("roSGNode", "StandardKeyboardDialog")
    d.title = f.label
    if f.hint <> "" then d.message = [f.hint]
    d.text = m.cfg[f.id]
    d.buttons = ["OK", "Cancel"]
    if f.secret then
        d.keyboardDomain = "password"
        if d.textEditBox <> invalid then d.textEditBox.secureMode = true
    end if
    d.observeField("buttonSelected", "onKeyboardButton")
    d.observeField("wasClosed", "onKeyboardClosed")
    m.kbd = d
    m.top.getScene().dialog = d
end sub

sub onKeyboardButton()
    d = m.kbd
    if d = invalid then return
    if d.buttonSelected = 0 then
        f = m.editing
        v = d.text.Trim()
        if f.id = "port" or f.id = "skipBack" or f.id = "skipFwd" then
            n = v.ToInt()
            if n > 0 then v = n.ToStr() else v = configDefaults()[f.id]
        else if f.id = "musicIdle" then
            n = v.ToInt()
            if n > 0 then v = n.ToStr() else v = "off"
        end if
        m.cfg[f.id] = v
        setConfigValue(f.id, v)
        if f.id = "dlnaServer" then regWrite("tvh", "dlnaName", "")
        buildList()
    end if
    closeKeyboard()
end sub

sub onKeyboardClosed()
    closeKeyboard()
end sub

sub closeKeyboard()
    if m.kbd <> invalid then
        m.kbd.unobserveField("buttonSelected")
        m.kbd.unobserveField("wasClosed")
        m.kbd.close = true
        m.kbd = invalid
    end if
    m.list.setFocus(true)
end sub

sub onResumeChoice(idx as integer)
    if idx < 0 then return
    v = "on"
    if idx = 1 then v = "off"
    m.cfg.resumeShared = v
    setConfigValue("resumeShared", v)
    buildList()
end sub

' ---------- Live TV stream profile: pick from the server's list ----------

sub chooseProfile()
    m.profileTask = CreateObject("roSGNode", "ApiTask")
    m.profileTask.observeField("response", "onProfilesResponse")
    m.profileTask.request = { action: "profiles", cfg: m.cfg }
    m.profileTask.control = "RUN"
end sub

sub onProfilesResponse()
    res = m.profileTask.response
    m.profileTask = invalid
    if not res.ok then
        ' cannot list them (permissions/old server): type the name instead
        openKeyboard(m.editing)
        return
    end if
    m.profileChoices = [""]
    labels = ["(server default)"]
    sel = 0
    for each n in res.profiles
        m.profileChoices.Push(n)
        labels.Push(n)
        if n = m.cfg.liveProfile then sel = labels.Count() - 1
    end for
    m.profileChoices.Push("*type*")
    labels.Push("Type a name...")
    showDialog("Live TV stream profile", ["Choose the tvheadend stream profile used for live TV. Pick one that transcodes to H.264 + AAC if your channels are MPEG-2."], labels, onProfileChoice, sel)
end sub

sub onProfileChoice(idx as integer)
    if idx < 0 then return
    v = m.profileChoices[idx]
    if v = "*type*" then
        openKeyboard(m.editing)
        return
    end if
    m.cfg.liveProfile = v
    setConfigValue("liveProfile", v)
    buildList()
end sub

' ---------- DLNA media server: pick one found on the network ----------

sub findDlnaServers()
    showDialog("DLNA media server", ["Looking for media servers on your network..."], [], onDlnaSearchCancel, 0)
    m.dlnaTask = CreateObject("roSGNode", "DlnaTask")
    m.dlnaTask.observeField("response", "onDlnaServers")
    m.dlnaTask.request = { action: "discover" }
    m.dlnaTask.control = "RUN"
end sub

sub onDlnaSearchCancel(idx as integer)
    if m.dlnaTask <> invalid then m.dlnaTask.unobserveField("response")
    m.dlnaTask = invalid
end sub

sub onDlnaServers()
    if m.dlnaTask = invalid then return
    res = m.dlnaTask.response
    m.dlnaTask = invalid
    m.dlnaChoices = []
    labels = []
    sel = -1
    for each s in res.servers
        m.dlnaChoices.Push(s)
        labels.Push(s.name + "   (" + hostOf(s.location) + ")")
        if s.location = m.cfg.dlnaServer or hostOf(s.location) = m.cfg.dlnaServer then sel = labels.Count() - 1
    end for
    m.dlnaChoices.Push({ name: "*type*" })
    labels.Push("Type an address...")
    m.dlnaChoices.Push({ name: "*off*" })
    labels.Push("Off (no Video or Music)")
    if sel < 0 then
        sel = 0
        if m.cfg.dlnaServer = "" then sel = labels.Count() - 1
    end if
    msg = "Choose the media server whose videos and music appear under Video and Music on the home menu."
    if res.servers.Count() = 0 then msg = "No media servers answered. Type the address of one (e.g. 192.168.1.245:8200), or turn this off."
    closeDialog(false)
    showDialog("DLNA media server", [msg], labels, onDlnaChoice, sel)
end sub

' "http://192.168.1.245:8200/rootDesc.xml" -> "192.168.1.245:8200"
function hostOf(url as string) as string
    s = url
    p = Instr(1, s, "://")
    if p > 0 then s = Mid(s, p + 3)
    p = Instr(1, s, "/")
    if p > 0 then s = Left(s, p - 1)
    return s
end function

sub onDlnaChoice(idx as integer)
    if idx < 0 then return
    c = m.dlnaChoices[idx]
    if c.name = "*type*" then
        openKeyboard(m.editing)
        return
    end if
    v = ""
    name = ""
    if c.name <> "*off*" then
        v = c.location
        name = c.name
    end if
    m.cfg.dlnaServer = v
    setConfigValue("dlnaServer", v)
    regWrite("tvh", "dlnaName", name)
    buildList()
end sub

sub finish()
    if m.cfg.host.Trim() = "" then
        d = CreateObject("roSGNode", "StandardMessageDialog")
        d.title = "Server address needed"
        d.message = ["Please enter the address of your tvheadend server first."]
        d.buttons = ["OK"]
        d.observeField("buttonSelected", "onKeyboardClosed")
        d.observeField("wasClosed", "onKeyboardClosed")
        m.kbd = d
        m.top.getScene().dialog = d
        return
    end if
    m.top.done = true
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if musicPlayKey(key) then return true
    if key = "back" then
        ' with no server configured, Back falls through and exits the app
        if m.cfg.host.Trim() = "" then return false
        finish()
        return true
    end if
    ' the list passes Up/Down on only at its ends: wrap around
    n = m.fields.Count()
    if key = "down" and m.list.itemFocused = n - 1 then
        m.list.jumpToItem = 0
        return true
    else if key = "up" and m.list.itemFocused = 0 then
        m.list.jumpToItem = n - 1
        return true
    end if
    return false
end function
