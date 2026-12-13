' Home menu. Each tile: { id, label, icon, needs }. The tile focused when the menu
' is shown is the view the user last came back from (Recordings at startup).

sub init()
    m.media = { video: false, music: false, dvd: false }
    m.index = 0
    m.focusTarget = m.top
    buildTiles()
    selectId("recordings")
    updateTiles()
    showHint(m.top.findNode("hint"), "{arrows}  choose      OK  open      {back}  exit")
end sub

' The layout and tiles come from pkg:/config/home.xml (see the notes
' there); the tiles below are used if it cannot be read.
sub loadLayout()
    m.layout = { columns: 4, tileW: 360, tileH: 340, gap: 40, iconSize: 180 }
    m.allTiles = []
    xml = CreateObject("roXMLElement")
    text = ReadAsciiFile("pkg:/config/home.xml")
    if text <> "" and xml.Parse(text) and xml.GetName() = "home" then
        a = xml.GetAttributes()
        for each k in [["columns", "columns"], ["tileWidth", "tileW"], ["tileHeight", "tileH"], ["gap", "gap"], ["iconSize", "iconSize"]]
            v = a[k[0]]
            if v <> invalid and v.ToInt() > 0 then m.layout[k[1]] = v.ToInt()
        end for
        for each t in xml.GetNamedElements("tile")
            ta = t.GetAttributes()
            if ta.id <> invalid then
                m.allTiles.Push({ id: ta.id, label: toStr(ta.label), icon: toStr(ta.icon), needs: toStr(ta.needs) })
            end if
        end for
    end if
    if m.allTiles.Count() = 0 then
        for each t in [["epg", "Live TV", "live", ""], ["recordings", "Recordings", "recordings", ""], ["timers", "Timers", "timers", ""], ["video", "Video", "video", "video"], ["music", "Music", "music", "music"], ["dvd", "DVD", "dvd", "dvd"], ["settings", "Settings", "settings", ""]]
            m.allTiles.Push({ id: t[0], label: t[1], icon: "pkg:/images/home_" + t[2] + ".png", needs: t[3] })
        end for
    end if
end sub

' Video and Music appear when a DLNA media server is set up and answering,
' DVD when a disc is in.
sub buildTiles()
    if m.allTiles = invalid then loadLayout()
    selected = ""
    if m.items <> invalid and m.index < m.items.Count() then selected = m.items[m.index].id
    m.items = []
    for each t in m.allTiles
        if t.needs = "" or m.media[t.needs] = true then m.items.Push(t)
    end for
    n = m.items.Count()
    lo = m.layout
    cols = lo.columns
    if cols > n then cols = n
    if cols < 1 then cols = 1
    rows = Int((n + cols - 1) / cols)
    tileW = lo.tileW
    tileH = lo.tileH
    gap = lo.gap
    iconW = lo.iconSize
    if iconW > tileW - 40 then iconW = tileW - 40
    if iconW > tileH - 120 then iconW = tileH - 120
    ' centred in the space below the title
    gridH = rows * tileH + (rows - 1) * gap
    top = 140 + Int((860 - gridH) / 2)
    if top < 140 then top = 140
    group = m.top.findNode("tiles")
    group.removeChildrenIndex(group.getChildCount(), 0)
    group.translation = [0, top]
    m.tiles = []
    for i = 0 to n - 1
        item = m.items[i]
        r = Int(i / cols)
        inRow = cols
        if r = rows - 1 then inRow = n - r * cols   ' a short last row is centred
        rowW = inRow * tileW + (inRow - 1) * gap
        x = Int((1920 - rowW) / 2) + (i - r * cols) * (tileW + gap)
        y = r * (tileH + gap)
        t = CreateObject("roSGNode", "Group")
        t.translation = [x, y]
        bg = t.createChild("Rectangle")
        bg.width = tileW
        bg.height = tileH
        icon = t.createChild("Poster")
        icon.uri = item.icon
        icon.width = iconW
        icon.height = iconW
        iconY = Int((tileH - 80 - iconW) / 2)
        icon.translation = [Int((tileW - iconW) / 2), iconY]
        lbl = t.createChild("Label")
        lbl.text = item.label
        lbl.width = tileW
        lbl.horizAlign = "center"
        lbl.translation = [0, iconY + iconW + 24]
        if tileW < 300 then lbl.font = "font:MediumBoldSystemFont" else lbl.font = "font:LargeBoldSystemFont"
        group.appendChild(t)
        m.tiles.Push({ bg: bg, label: lbl, row: r, cx: x + tileW / 2 })
    end for
    m.rows = rows
    if selected <> "" then selectId(selected)
    if m.index >= n then m.index = n - 1
    updateTiles()
end sub

' Up/Down: the tile in the next row (dr = +1) or the one above (-1) nearest
' in line with this one; wraps between the top and bottom rows.
sub moveRow(dr as integer)
    if m.rows < 2 then return
    cur = m.tiles[m.index]
    want = (cur.row + dr + m.rows) mod m.rows
    best = -1
    for i = 0 to m.tiles.Count() - 1
        t = m.tiles[i]
        if t.row = want then
            if best < 0 or Abs(t.cx - cur.cx) < Abs(m.tiles[best].cx - cur.cx) then best = i
        end if
    end for
    if best >= 0 then
        m.index = best
        updateTiles()
    end if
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
    if idx < 0 or idx >= m.exitActions.Count() then return
    a = m.exitActions[idx]
    if a = "exit" then
        m.top.exitRequest = true
    else if a = "music" then
        m.top.choose = "playing"   ' Music, on the track playing
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if musicPlayKey(key) then return true
    n = m.items.Count()
    if key = "left" then
        m.index = (m.index + n - 1) mod n
        updateTiles()
        return true
    else if key = "right" then
        m.index = (m.index + 1) mod n
        updateTiles()
        return true
    else if key = "up" or key = "down" then
        if key = "up" then moveRow(-1) else moveRow(1)
        return true
    else if key = "OK" then
        m.top.choose = m.items[m.index].id
        return true
    else if key = "back" then
        labels = ["Exit"]
        m.exitActions = ["exit"]
        st = m.global.musicState
        if st = "playing" or st = "paused" or st = "buffering" then
            labels.Push("Go to the playing track")
            m.exitActions.Push("music")
        end if
        labels.Push("Cancel")
        m.exitActions.Push("cancel")
        showDialog("Exit Tvheadend client?", [], labels, onExitChoice, 0)
        return true
    end if
    return false
end function
