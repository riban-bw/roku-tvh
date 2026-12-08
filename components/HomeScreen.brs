' Home menu. Each tile: { id, label, icon }. The tile focused when the menu
' is shown is the view the user last came back from (Recordings at startup).

sub init()
    m.items = [
        { id: "epg", label: "Live TV", icon: "pkg:/images/home_live.png" },
        { id: "recordings", label: "Recordings", icon: "pkg:/images/home_recordings.png" },
        { id: "timers", label: "Timers", icon: "pkg:/images/home_timers.png" },
        { id: "settings", label: "Settings", icon: "pkg:/images/home_settings.png" }
    ]
    tileW = 360
    gap = 60
    m.tiles = []
    group = m.top.findNode("tiles")
    for i = 0 to m.items.Count() - 1
        item = m.items[i]
        t = CreateObject("roSGNode", "Group")
        t.translation = [i * (tileW + gap), 0]
        bg = t.createChild("Rectangle")
        bg.width = tileW
        bg.height = 400
        icon = t.createChild("Poster")
        icon.uri = item.icon
        icon.width = 200
        icon.height = 200
        icon.translation = [(tileW - 200) / 2, 60]
        lbl = t.createChild("Label")
        lbl.text = item.label
        lbl.width = tileW
        lbl.horizAlign = "center"
        lbl.translation = [0, 300]
        lbl.font = "font:LargeBoldSystemFont"
        group.appendChild(t)
        m.tiles.Push({ bg: bg, label: lbl })
    end for
    m.index = 1
    m.focusTarget = m.top
    updateTiles()
    showHint(m.top.findNode("hint"), "{left}{right}  choose      OK  open      {back}  exit")
end sub

' params.selected: id of the tile to highlight
function activate(params as dynamic) as dynamic
    if params <> invalid and params.selected <> invalid then
        for i = 0 to m.items.Count() - 1
            if m.items[i].id = params.selected then m.index = i
        end for
    end if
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
        showDialog("Exit VDR?", [], ["Exit", "Cancel"], onExitChoice, 0)
        return true
    end if
    return false
end function
