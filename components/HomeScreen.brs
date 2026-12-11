' Home menu. Each tile: { id, label, icon }. The tile focused when the menu
' is shown is the view the user last came back from (Recordings at startup).

sub init()
    m.media = { video: false, music: false, dvd: false }
    m.index = 1
    m.focusTarget = m.top
    buildTiles()
    showHint(m.top.findNode("hint"), "{left}{right}  choose      OK  open      {back}  exit")
end sub

' Video and Music appear when a DLNA media server is set up and answering.
sub buildTiles()
    selected = ""
    if m.items <> invalid and m.index < m.items.Count() then selected = m.items[m.index].id
    m.items = [
        { id: "epg", label: "Live TV", icon: "pkg:/images/home_live.png" },
        { id: "recordings", label: "Recordings", icon: "pkg:/images/home_recordings.png" },
        { id: "timers", label: "Timers", icon: "pkg:/images/home_timers.png" }
    ]
    if m.media.video then m.items.Push({ id: "video", label: "Video", icon: "pkg:/images/home_video.png" })
    if m.media.music then m.items.Push({ id: "music", label: "Music", icon: "pkg:/images/home_music.png" })
    if m.media.dvd then m.items.Push({ id: "dvd", label: "DVD", icon: "pkg:/images/home_dvd.png" })
    m.items.Push({ id: "settings", label: "Settings", icon: "pkg:/images/home_settings.png" })
    n = m.items.Count()
    ' four tiles as before; more share the same width
    gap = 60
    tileW = 360
    if n > 4 then
        gap = 40
        tileW = Int((1620 - gap * (n - 1)) / n)
    end if
    iconW = 200
    if tileW < 280 then iconW = 160
    left = Int((1920 - n * tileW - (n - 1) * gap) / 2)
    group = m.top.findNode("tiles")
    group.removeChildrenIndex(group.getChildCount(), 0)
    group.translation = [left, 300]
    m.tiles = []
    for i = 0 to n - 1
        item = m.items[i]
        t = CreateObject("roSGNode", "Group")
        t.translation = [i * (tileW + gap), 0]
        bg = t.createChild("Rectangle")
        bg.width = tileW
        bg.height = 400
        icon = t.createChild("Poster")
        icon.uri = item.icon
        icon.width = iconW
        icon.height = iconW
        icon.translation = [(tileW - iconW) / 2, 60 + (200 - iconW) / 2]
        lbl = t.createChild("Label")
        lbl.text = item.label
        lbl.width = tileW
        lbl.horizAlign = "center"
        lbl.translation = [0, 300]
        if tileW < 300 then lbl.font = "font:MediumBoldSystemFont" else lbl.font = "font:LargeBoldSystemFont"
        group.appendChild(t)
        m.tiles.Push({ bg: bg, label: lbl })
    end for
    if selected <> "" then selectId(selected)
    if m.index >= n then m.index = n - 1
    updateTiles()
end sub

sub selectId(id as string)
    for i = 0 to m.items.Count() - 1
        if m.items[i].id = id then m.index = i
    end for
end sub

' { video: bool, music: bool, dvd: bool }
function setMedia(params as dynamic) as dynamic
    dvd = false
    if params.dvd <> invalid then dvd = params.dvd
    if params.video = m.media.video and params.music = m.media.music and dvd = m.media.dvd then return true
    m.media = { video: params.video, music: params.music, dvd: dvd }
    buildTiles()
    return true
end function

' params.selected: id of the tile to highlight
function activate(params as dynamic) as dynamic
    if params <> invalid and params.selected <> invalid then selectId(params.selected)
    updateTiles()
    m.top.setFocus(true)
    return true
end function

sub updateTiles()
    for i = 0 to m.tiles.Count() - 1
        t = m.tiles[i]
        if i = m.index then
            t.bg.color = "0x2E9BFFFF"
            t.label.color = "0xFFFFFFFF"
        else
            t.bg.color = "0x18242FFF"
            t.label.color = "0xA8B3BFFF"
        end if
    end for
end sub

sub onExitChoice(idx as integer)
    if idx = 0 then m.top.exitRequest = true
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    n = m.items.Count()
    if key = "left" then
        m.index = (m.index + n - 1) mod n
        updateTiles()
        return true
    else if key = "right" then
        m.index = (m.index + 1) mod n
        updateTiles()
        return true
    else if key = "OK" then
        m.top.choose = m.items[m.index].id
        return true
    else if key = "back" then
        showDialog("Exit Tvheadend client?", [], ["Exit", "Cancel"], onExitChoice, 0)
        return true
    end if
    return false
end function
