' A DVD in the proxy's drive. The DVD's own program runs on the proxy
' (dvd.py); this screen shows what it is doing:
'   menu     the menu picture with the selected button outlined:
'            arrows move, OK presses the button
'   play     a title: handed to the player (Back there returns to the menu)
'   stopped / no disc / errors: a message
' Options (*) offers the menus, a list of titles, restarting and ejecting.
' Back leaves (the disc stays where it was for next time).

sub init()
    m.picture = m.top.findNode("picture")
    m.hl = m.top.findNode("hl")
    m.hlFill = m.top.findNode("hlFill")
    m.hlT = m.top.findNode("hlT")
    m.hlB = m.top.findNode("hlB")
    m.hlL = m.top.findNode("hlL")
    m.hlR = m.top.findNode("hlR")
    m.panel = m.top.findNode("panel")
    m.panelTitle = m.top.findNode("panelTitle")
    m.panelText = m.top.findNode("panelText")
    m.loading = m.top.findNode("loading")
    m.loadingText = m.top.findNode("loadingText")
    m.hintBar = m.top.findNode("hintBar")
    m.hint = m.top.findNode("hint")
    m.pollTimer = m.top.findNode("pollTimer")
    m.pollTimer.observeField("fire", "onPoll")
    m.hintTimer = m.top.findNode("hintTimer")
    m.hintTimer.observeField("fire", "onHintTimer")
    m.loadingTimer = m.top.findNode("loadingTimer")
    m.loadingTimer.observeField("fire", "onLoadingTimer")
    m.task = invalid
    m.status = invalid
    m.image = ""
    m.retryPath = "/dvd/status"
    m.expectMenu = false   ' Back in the player asked for the menu
    m.active = false
    m.focusTarget = m.top
end sub

' ---------- Public ----------

' params.fromPlayer: back from playing a title; params.userStopped: the
' user stopped it (go to the menu) rather than the title ending (the disc
' carries on by itself).
function activate(params as dynamic) as dynamic
    m.active = true
    m.cfg = getConfig()
    m.base = proxyBaseUrl(m.cfg)
    m.top.setFocus(true)
    m.expectMenu = false
    if params <> invalid and isTrue(params.fromPlayer) and isTrue(params.userStopped) then
        m.expectMenu = true
        send("/dvd/key?k=menu", "Going to the menu...")
    else
        send("/dvd/status", "Reading the disc...")
    end if
    return true
end function

' ---------- Talking to the proxy ----------

sub send(path as string, busyText = "" as string)
    if m.task <> invalid then m.task.unobserveField("response")
    m.retryPath = path
    m.task = CreateObject("roSGNode", "ApiTask")
    m.task.observeField("response", "onResponse")
    m.task.request = { action: "dvd", cfg: m.cfg, base: m.base, path: path }
    m.task.control = "RUN"
    if busyText <> "" then
        m.loadingText.text = busyText
        ' quick answers (moving between buttons) show no spinner
        m.loadingTimer.control = "start"
    end if
end sub

sub onLoadingTimer()
    if m.task <> invalid then m.loading.visible = true
end sub

sub onResponse(evt as object)
    if m.task = invalid or not m.task.isSameNode(evt.getRoSGNode()) then return
    res = m.task.response
    m.task = invalid
    m.loadingTimer.control = "stop"
    m.loading.visible = false
    if not m.active then return
    if res = invalid or not res.ok then
        err = "No answer."
        if res <> invalid then err = res.error
        showPanel("Cannot reach the DVD drive", err + Chr(10) + Chr(10) + "The drive is on the computer running the converter proxy (Settings: MPEG-2 converter). OK to try again.")
        return
    end if
    apply(res.data)
end sub

' ---------- What the disc is doing ----------

sub apply(st as object)
    m.status = st
    m.pollTimer.control = "stop"
    drive = toStr(st.drive)
    if drive = "nodrive" then
        showPanel("No DVD drive", "No DVD drive was found on the proxy's computer. Plug one in, then press OK.")
        return
    else if drive = "noaccess" then
        showPanel("DVD drive not allowed", "The proxy may not read the DVD drive: add its user to the cdrom group (see the proxy's install.sh) and restart it.")
        return
    else if drive <> "ok" then
        msg = "Put a DVD in the drive."
        if drive = "open" then msg = "The drive is open: put a DVD in and close it."
        if drive = "notready" then msg = "Waiting for the drive..."
        showPanel("No disc", msg)
        m.pollTimer.control = "start"   ' look again until a disc is in
        return
    end if
    state = toStr(st.state)
    if state = "error" then
        showPanel("The disc could not be read", toStr(st.error) + Chr(10) + Chr(10) + "OK to start the disc again.")
        m.retryPath = "/dvd/key?k=restart"
    else if state = "stopped" then
        showPanel(discName(), "The disc has finished. OK to start it again, * for options.")
        m.retryPath = "/dvd/key?k=restart"
    else if state = "menu" then
        m.expectMenu = false
        showMenu(st.menu)
    else if state = "play" then
        if m.expectMenu then
            ' the disc would not go to its menu here
            m.expectMenu = false
            showPanel(discName(), "This disc has no menu to go back to.")
            showOptions()
            return
        end if
        playTitle(st.play)
    else
        showPanel(discName(), "Nothing to show. OK to start the disc again.")
        m.retryPath = "/dvd/key?k=restart"
    end if
end sub

function isTrue(v as dynamic) as boolean
    t = type(v)
    if t = "Boolean" or t = "roBoolean" then return v
    return false
end function

sub onPoll()
    if m.active and m.task = invalid and not dialogOpen() then send("/dvd/status")
end sub

' The volume name, e.g. "MY_FILM_WS" -> "My Film Ws".
function discName() as string
    name = ""
    if m.status <> invalid then name = toStr(m.status.disc)
    name = name.Replace("_", " ").Trim()
    if name = "" then return "DVD"
    words = []
    for each w in name.Split(" ")
        if w <> "" then words.Push(UCase(Left(w, 1)) + LCase(Mid(w, 2)))
    end for
    return words.Join(" ")
end function

sub showPanel(title as string, text as string)
    m.panel.visible = true
    m.hl.visible = false
    m.panelTitle.text = title
    m.panelText.text = text
    m.retryPath = "/dvd/status"
    setHint("OK  try again      *  options      {back}  leave")
end sub

sub showMenu(menu as object)
    m.panel.visible = false
    m.menu = menu
    if toStr(menu.image) <> "" and menu.image <> m.image then
        m.image = menu.image
        m.picture.uri = m.base + menu.image
    end if
    ' the picture keeps the disc's shape, centred
    if isTrue(menu.wide) then
        m.picRect = [0, 0, 1920, 1080]
    else
        m.picRect = [240, 0, 1440, 1080]
    end if
    m.picture.translation = [m.picRect[0], m.picRect[1]]
    m.picture.width = m.picRect[2]
    m.picture.height = m.picRect[3]
    drawHighlight()
    text = "{arrows}  choose      OK  select      *  options      {back}  leave"
    if menu.buttons.Count() = 0 then text = "OK  continue      *  options      {back}  leave"
    if hasValue(m.status.decrypt) and not isTrue(m.status.decrypt) then text = text + "      (libdvdcss is not installed: encrypted discs show garbled video)"
    setHint(text)
end sub

sub drawHighlight()
    menu = m.menu
    sel = toInt(menu.selected)
    if sel < 1 or sel > menu.buttons.Count() then
        m.hl.visible = false
        return
    end if
    b = menu.buttons[sel - 1]
    fw = toInt(menu.width)
    fh = toInt(menu.height)
    if fw <= 0 or fh <= 0 then return
    sx = m.picRect[2] / fw
    sy = m.picRect[3] / fh
    x = Int(m.picRect[0] + b[0] * sx)
    y = Int(m.picRect[1] + b[1] * sy)
    w = Int((b[2] - b[0]) * sx)
    h = Int((b[3] - b[1]) * sy)
    t = 6
    m.hlFill.translation = [x, y]
    m.hlFill.width = w
    m.hlFill.height = h
    m.hlT.translation = [x - t, y - t]
    m.hlT.width = w + 2 * t
    m.hlT.height = t
    m.hlB.translation = [x - t, y + h]
    m.hlB.width = w + 2 * t
    m.hlB.height = t
    m.hlL.translation = [x - t, y]
    m.hlL.width = t
    m.hlL.height = h
    m.hlR.translation = [x + w, y]
    m.hlR.width = t
    m.hlR.height = h
    m.hl.visible = true
end sub

sub setHint(text as string)
    showHint(m.hint, text)
    m.hintBar.visible = true
    m.hintTimer.control = "stop"
    if not m.panel.visible then m.hintTimer.control = "start"   ' out of the menu's way
end sub

sub onHintTimer()
    if not m.panel.visible then m.hintBar.visible = false
end sub

sub playTitle(p as object)
    t = toInt(p.title)
    count = 0
    if type(p.chapters) = "roArray" then count = p.chapters.Count()
    sub2 = "Title " + t.ToStr()
    if count > 1 then sub2 = sub2 + "  -  " + count.ToStr() + " chapters"
    rec = {
        uuid: "dvd"
        title: discName()
        subtitle: sub2
        channel: ""
        start: 0
        duration: toInt(p.duration)
        sizeText: ""
        description: ""
        streamFormat: "ts"
        proxyPath: "/dvd/play?title=" + t.ToStr()
        chapters: p.chapters
        audioTracks: p.audio
        audioActive: p.audio_active
    }
    m.top.playRequest = { rec: rec, start: toInt(p.pos) }
end sub

' ---------- Options ----------

sub showOptions()
    m.optIds = []
    labels = []
    if m.status <> invalid and toStr(m.status.state) = "play" then
        m.optIds.Push("resume")
        labels.Push("Resume playing")
    end if
    if m.status <> invalid and toStr(m.status.drive) = "ok" then
        m.optIds.Append(["menu", "title", "titles", "restart"])
        labels.Append(["Main menu", "Title menu", "Play a title...", "Start the disc again"])
    end if
    if m.status <> invalid and (toStr(m.status.drive) = "ok" or toStr(m.status.drive) = "open") then
        m.optIds.Push("eject")
        labels.Push("Eject")
    end if
    m.optIds.Push("leave")
    labels.Push("Leave")
    showDialog(discName(), [], labels, onOption, 0)
end sub

sub onOption(idx as integer)
    if idx < 0 then return
    id = m.optIds[idx]
    if id = "resume" then
        playTitle(m.status.play)
    else if id = "menu" or id = "title" then
        send("/dvd/key?k=" + id, "Going to the menu...")
    else if id = "titles" then
        showTitles()
    else if id = "restart" then
        m.image = ""
        send("/dvd/key?k=restart", "Starting the disc...")
    else if id = "eject" then
        m.image = ""
        m.picture.uri = ""
        send("/dvd/eject", "Ejecting...")
        m.pollTimer.control = "start"
    else if id = "leave" then
        leave()
    end if
end sub

' Titles of a few minutes or more (a disc can have dozens of short ones),
' the longest nine if there are more.
sub showTitles()
    titles = []
    if m.status <> invalid and type(m.status.titles) = "roArray" then
        for each t in m.status.titles
            if toInt(t.duration) >= 120 then titles.Push(t)
        end for
        if titles.Count() = 0 then titles = m.status.titles
    end if
    if titles.Count() > 9 then
        titles.SortBy("duration", "r")
        keep = []
        for i = 0 to 8
            keep.Push(titles[i])
        end for
        keep.SortBy("title")
        titles = keep
    end if
    if titles.Count() = 0 then
        showDialog(discName(), ["The disc lists no titles."], ["OK"], invalid)
        return
    end if
    m.titleList = titles
    labels = []
    for each t in titles
        l = "Title " + toInt(t.title).ToStr() + "   " + formatDuration(t.duration)
        if toInt(t.chapters) > 1 then l = l + "   (" + toInt(t.chapters).ToStr() + " chapters)"
        labels.Push(l)
    end for
    showDialog("Play a title", [], labels, onTitleChosen, 0)
end sub

sub onTitleChosen(idx as integer)
    if idx < 0 then return
    send("/dvd/key?k=title:" + toInt(m.titleList[idx].title).ToStr(), "Starting the title...")
end sub

sub leave()
    m.active = false
    m.pollTimer.control = "stop"
    if m.task <> invalid then m.task.unobserveField("response")
    m.task = invalid
    m.loading.visible = false
    m.top.exitRequest = true
end sub

' ---------- Keys ----------

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or not m.active then return false
    if dialogOpen() then return false
    if musicPlayKey(key) then return true
    if key = "back" then
        leave()
        return true
    end if
    if key = "options" then
        showOptions()
        return true
    end if
    if m.task <> invalid then return true   ' busy: wait for the answer
    if m.panel.visible then
        if key = "OK" or key = "play" then send(m.retryPath, "Reading the disc...")
        return true
    end if
    if m.status = invalid or toStr(m.status.state) <> "menu" then return true
    m.hintBar.visible = true
    m.hintTimer.control = "start"
    if key = "up" or key = "down" or key = "left" or key = "right" then
        send("/dvd/key?k=" + key, "Reading the disc...")
    else if key = "OK" or key = "play" then
        send("/dvd/key?k=ok", "Reading the disc...")
    end if
    return true
end function
