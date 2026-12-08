sub init()
    m.list = m.top.findNode("list")
    m.list.observeField("itemSelected", "onItemSelected")
    m.fields = [
        { id: "host", label: "Server address", hint: "Host name or IP, e.g. 192.168.1.10 - or a full URL such as https://tvh.example.com/tvheadend", secret: false }
        { id: "port", label: "Port", hint: "HTTP port of the tvheadend web interface (default 9981). Ignored if the address is a full URL.", secret: false }
        { id: "user", label: "Username", hint: "Leave empty for no login.", secret: false }
        { id: "pass", label: "Password", hint: "", secret: true }
        { id: "skipBack", label: "Replay step back (seconds)", hint: "Used by Instant Replay during playback.", secret: false }
        { id: "skipFwd", label: "Step (seconds)", hint: "Used by Right (forward) and Left (back) during playback.", secret: false }
        { id: "liveProfile", label: "Live TV stream profile", hint: "Name of a tvheadend stream profile, e.g. one that transcodes to H.264 + AAC. Leave empty for the server default.", secret: false }
        { id: "sortIgnore", label: "Ignore when sorting by title", hint: "Leading words skipped by the Title A-Z / Z-A sort, separated by commas, e.g. The, A, An. Leave empty to sort on the full title.", secret: false }
        { id: "mpeg2Proxy", label: "MPEG-2 converter", hint: "The proxy service that converts MPEG-2 to H.264. auto = the tvheadend server on port 9983; off = never use it; or an address such as 192.168.1.245:9983.", secret: false }
    ]
    m.kbd = invalid
    m.focusTarget = m.list
    m.profileTask = invalid
end sub

function activate(params as dynamic) as dynamic
    m.cfg = getConfig()
    buildList()
    m.list.setFocus(true)
    return true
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
            if v = "" then v = "(not set)"
            c.title = f.label + ":   " + v
        end if
    end for
    focused = m.list.itemFocused
    m.list.content = root
    if focused > 0 then m.list.jumpToItem = focused
end sub

sub onItemSelected()
    f = m.fields[m.list.itemSelected]
    m.editing = f
    if f.id = "liveProfile" then
        chooseProfile()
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
        end if
        m.cfg[f.id] = v
        setConfigValue(f.id, v)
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
