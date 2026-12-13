' EPG grid view, part of EpgScreen: channels in a column on the left and
' each channel's programmes as blocks along a timeline to the right.
' Instant Replay switches between this and the list view; the choice is
' remembered. Programmes are fetched for the visible channels only.

'' Keys: the grid Group takes focus (taking it from whichever list or
' keyboard had it - focusing the screen itself would leave it there) and
' its keys reach EpgScreen's onKeyEvent.
sub gridInit()
    m.gridMode = false
    m.grid = m.top.findNode("grid")
    m.gridRuler = m.top.findNode("gridRuler")
    m.gridRowsNode = m.top.findNode("gridRows")
    m.nowLine = m.top.findNode("nowLine")
    m.gridTitle = m.top.findNode("gridTitle")
    m.gridMeta = m.top.findNode("gridMeta")
    m.gridDesc = m.top.findNode("gridDesc")
    m.gridMsg = m.top.findNode("gridMsg")
    m.gridTick = m.top.findNode("gridTick")
    m.gridTick.observeField("fire", "onGridTick")

    m.gChanX = 90
    m.gChanW = 280
    m.gx = 390           ' timeline left edge
    m.gw = 1440          ' timeline width
    m.gSpan = 9000       ' 2.5 hours across
    m.gRowY = 190
    m.gRowH = 70
    m.gRowGap = 6
    m.gRows = 9

    m.gridCache = {}
    m.gridSearch = invalid
    m.gridTask = invalid
    m.gridError = ""
    m.gridTop = 0
    m.gridChan = 0
    m.gridEv = -1
    m.gridFocusTime = 0
    m.gridStart = 0

    m.gridRowNodes = []
    for i = 0 to m.gRows - 1
        y = m.gRowY + i * (m.gRowH + m.gRowGap)
        bg = m.gridRowsNode.createChild("Rectangle")
        bg.translation = [m.gChanX, y]
        bg.width = m.gChanW
        bg.height = m.gRowH
        lbl = m.gridRowsNode.createChild("Label")
        lbl.translation = [m.gChanX + 14, y]
        lbl.width = m.gChanW - 24
        lbl.height = m.gRowH
        lbl.vertAlign = "center"
        lbl.font = "font:SmallSystemFont"
        blocks = m.gridRowsNode.createChild("Group")
        dot = m.gridRowsNode.createChild("Poster")
        dot.uri = "pkg:/images/rec_dot.png"
        dot.translation = [m.gChanX + 14, y + (m.gRowH - 16) / 2]
        dot.width = 16
        dot.height = 16
        dot.visible = false
        m.gridRowNodes.Push({ bg: bg, label: lbl, blocks: blocks, y: y, dot: dot })
    end for
end sub

function halfHour(t as integer) as integer
    return t - (t mod 1800)
end function

' Earliest window start: the current half hour.
function gridMinStart() as integer
    return halfHour(nowSeconds())
end function

sub setGridMode(on as boolean)
    ' a search in either view ends when switching
    if m.searchText <> "" or m.searchOpen or m.gridSearch <> invalid then
        m.searchText = ""
        m.searchOpen = false
        m.searchBusy = false
        m.searchTimer.control = "stop"
        if m.searchTask <> invalid then m.searchTask.unobserveField("response")
        m.searchTask = invalid
        m.gridSearch = invalid
        setSearchLayout(false)
    end if
    m.gridMode = on
    m.grid.visible = on
    m.chanBg.visible = not on
    m.channels.visible = not on
    m.programs.visible = not on
    if on then
        m.message.visible = false
        idx = m.channels.itemFocused
        if idx < 0 then idx = 0
        m.gridChan = idx
        m.gridStart = gridMinStart()
        m.gridFocusTime = nowSeconds()
        m.gridEv = -1
        gridScrollTo(m.gridChan)
        gridResolveFocus()
        m.focusTarget = m.grid
        m.grid.setFocus(true)
        m.gridTick.control = "start"
        gridHint()
        gridRender()
        gridEnsureData()
    else
        m.gridTick.control = "stop"
        setBusy(false)
        if m.gridChan < m.chanList.Count() and m.gridChan <> m.channels.itemFocused then m.channels.jumpToItem = m.gridChan
        m.shownChannel = ""
        focusChannels()
        loadPrograms()
    end if
end sub

function gridEvents(idx as integer) as dynamic
    if idx < 0 or idx >= m.chanList.Count() then return invalid
    if m.gridSearch <> invalid then
        r = m.gridSearch[m.chanList[idx].uuid]
        if r = invalid then return []
        return r
    end if
    c = m.gridCache[m.chanList[idx].uuid]
    if c = invalid then return invalid
    return c.events
end function

function gridCurrent() as dynamic
    evs = gridEvents(m.gridChan)
    if evs = invalid or m.gridEv < 0 or m.gridEv >= evs.Count() then return invalid
    return evs[m.gridEv]
end function

' ---------- Data ----------

sub gridEnsureData()
    if m.gridTask <> invalid or not m.gridMode then return
    need = []
    now = nowSeconds()
    n = m.chanList.Count()
    last = m.gridTop + m.gRows - 1
    if last > n - 1 then last = n - 1
    if m.gridSearch <> invalid then return   ' showing search results
    ' each channel holds the programmes from 6 hours before the window
    ' to 18 hours after its start; reload when the window leaves that
    wFrom = m.gridStart
    wTo = m.gridStart + m.gSpan
    for i = m.gridTop to last
        uuid = m.chanList[i].uuid
        c = m.gridCache[uuid]
        if c = invalid then
            need.Push(uuid)
        else if now - c.time > 600 or wFrom < c.from or wTo > c.upto then
            need.Push(uuid)
        end if
    end for
    if need.Count() = 0 then
        setBusy(false)
        return
    end if
    setBusy(true)
    m.gridReqFrom = m.gridStart - 6 * 3600
    m.gridReqTo = m.gridStart + 18 * 3600
    m.gridTask = CreateObject("roSGNode", "ApiTask")
    m.gridTask.observeField("response", "onGridData")
    m.gridTask.request = { action: "epgmulti", cfg: getConfig(), channels: need, from: m.gridReqFrom, to: m.gridReqTo }
    m.gridTask.control = "RUN"
end sub

sub onGridData()
    res = m.gridTask.response
    m.gridTask = invalid
    now = nowSeconds()
    if res.events <> invalid then
        for each uuid in res.events
            m.gridCache[uuid] = { time: now, from: m.gridReqFrom, upto: m.gridReqTo, events: res.events[uuid] }
        end for
    end if
    if not m.gridMode then return
    if not res.ok then
        setBusy(false)
        m.gridError = res.error
        gridRender()
        return
    end if
    m.gridError = ""
    if m.gridEv < 0 then
        gridResolveFocus()
        gridEnsureVisible()
    end if
    gridRender()
    gridEnsureData()   ' the user may have scrolled meanwhile
end sub

' Forget programmes (all channels, or just the focused one) and reload.
sub gridReload(allChannels as boolean)
    if allChannels then
        m.gridCache = {}
    else if m.gridChan < m.chanList.Count() then
        m.gridCache.Delete(m.chanList[m.gridChan].uuid)
    end if
    m.gridEv = -1
    gridRender()
    gridEnsureData()
end sub

' ---------- Focus ----------

sub gridScrollTo(idx as integer)
    n = m.chanList.Count()
    if idx < m.gridTop then m.gridTop = idx
    if idx > m.gridTop + m.gRows - 1 then m.gridTop = idx - m.gRows + 1
    if m.gridTop > n - m.gRows then m.gridTop = n - m.gRows
    if m.gridTop < 0 then m.gridTop = 0
end sub

' Focus the programme on the focused channel that is on at the focus time
' (or the next one after it).
sub gridResolveFocus()
    m.gridEv = -1
    evs = gridEvents(m.gridChan)
    if evs = invalid then return
    t = m.gridFocusTime
    for i = 0 to evs.Count() - 1
        if evs[i].finish > t then
            m.gridEv = i
            return
        end if
    end for
end sub

' Scroll the timeline so the focused programme can be seen.
sub gridEnsureVisible()
    ev = gridCurrent()
    if ev = invalid then return
    minStart = gridMinStart()
    gEnd = m.gridStart + m.gSpan
    if ev.finish <= m.gridStart or ev.start >= gEnd - 900 then
        s = halfHour(ev.start)
        if ev.start >= gEnd - 900 and s - 1800 >= minStart then s = s - 1800
        if s < minStart then s = minStart
        m.gridStart = s
    end if
end sub

sub gridVert(dir as integer)
    n = m.chanList.Count()
    if n = 0 then return
    c = (m.gridChan + dir + n) mod n
    if m.gridSearch <> invalid then
        ' searching: skip channels without matches
        for k = 1 to n
            evs = gridEvents(c)
            if evs.Count() > 0 then exit for
            c = (c + dir + n) mod n
        end for
    end if
    m.gridChan = c
    gridAfterChannelMove()
end sub

' Rewind / Fast Fwd: the same time a day earlier / later.
sub gridDay(dir as integer)
    minStart = gridMinStart()
    s = m.gridStart + dir * 86400
    if s < minStart then s = minStart
    if s = m.gridStart then return
    m.gridFocusTime = m.gridFocusTime + (s - m.gridStart)
    if m.gridFocusTime < s then m.gridFocusTime = s
    m.gridStart = s
    gridResolveFocus()
    gridRender()
    gridEnsureData()
end sub

sub gridAfterChannelMove()
    gridScrollTo(m.gridChan)
    gridResolveFocus()
    gridEnsureVisible()
    gridRender()
    gridEnsureData()
end sub

' Left / Right: previous / next programme on the channel. With no
' programmes, move the timeline by half an hour instead.
sub gridMove(dir as integer)
    evs = gridEvents(m.gridChan)
    minStart = gridMinStart()
    if evs = invalid or evs.Count() = 0 then
        s = m.gridStart + dir * 1800
        if s < minStart then s = minStart
        m.gridStart = s
        m.gridFocusTime = s
        gridRender()
        return
    end if
    if m.gridEv < 0 then gridResolveFocus()
    i = m.gridEv + dir
    c = invalid
    if m.gridSearch = invalid then c = m.gridCache[m.chanList[m.gridChan].uuid]
    if (i < 0 or i >= evs.Count()) and c <> invalid then
        ' past the programmes loaded for this channel: move the window
        ' on and load the next stretch
        if dir > 0 and evs[evs.Count() - 1].finish >= c.upto - 1800 then
            t = evs[evs.Count() - 1].finish
            m.gridFocusTime = t
            s = halfHour(t) - 1800
        else if dir < 0 and c.from > minStart and evs[0].start <= c.from + 1800 then
            t = evs[0].start - 60
            m.gridFocusTime = t
            s = halfHour(t) - 3600
        else
            return
        end if
        if s < minStart then s = minStart
        m.gridStart = s
        m.gridEv = -1
        gridRender()
        gridEnsureData()
        return
    end if
    if i < 0 or i >= evs.Count() then return
    if evs[i].finish <= minStart then return   ' already over
    m.gridEv = i
    gridEnsureVisible()
    ev = evs[i]
    if dir < 0 and ev.start < m.gridStart then
        ' moving back onto a programme that began off screen: show its
        ' start (or now, if it is on now)
        st = halfHour(ev.start)
        if st < minStart then st = minStart
        m.gridStart = st
    end if
    m.gridFocusTime = ev.start
    if m.gridFocusTime < m.gridStart then m.gridFocusTime = m.gridStart
    gridRender()
end sub

' ---------- Drawing ----------

sub gridRender()
    n = m.chanList.Count()
    gEnd = m.gridStart + m.gSpan
    pps = m.gw / (m.gSpan * 1.0)
    halfW = m.gw / 5

    m.gridRuler.removeChildrenIndex(m.gridRuler.getChildCount(), 0)
    for k = 0 to 4
        x = m.gx + Int(k * halfW)
        tick = m.gridRuler.createChild("Rectangle")
        tick.translation = [x, 150]
        tick.width = 2
        tick.height = 32
        tick.color = "0x3A4A5AFF"
        lbl = m.gridRuler.createChild("Label")
        lbl.translation = [x + 10, 146]
        lbl.width = halfW - 20
        lbl.text = formatTime(m.gridStart + k * 1800)
        lbl.font = "font:SmallestSystemFont"
        lbl.color = "0xA8B3BFFF"
    end for

    for r = 0 to m.gRows - 1
        row = m.gridRowNodes[r]
        blocks = row.blocks
        blocks.removeChildrenIndex(blocks.getChildCount(), 0)
        idx = m.gridTop + r
        if idx >= n then
            row.bg.visible = false
            row.label.text = ""
            row.dot.visible = false
        else
            gridDrawRow(row, idx, pps, gEnd)
        end if
    end for

    if n = 0 then
        m.gridMsg.text = "Loading channels..."
    else if m.gridError <> "" then
        m.gridMsg.text = "Could not load programmes." + Chr(10) + m.gridError
    else
        m.gridMsg.text = ""
    end if
    gridUpdateNowLine()
    gridShowDetails()
    updateHeader()
end sub

' The red recording dot beside a channel name, as in the list view.
sub gridRowRecording(row as object, ch as object)
    rec = m.nowInfo <> invalid and m.nowInfo.recording.DoesExist(ch.uuid)
    row.dot.visible = rec
    if rec then
        row.label.translation = [m.gChanX + 38, row.y]
        row.label.width = m.gChanW - 48
    else
        row.label.translation = [m.gChanX + 14, row.y]
        row.label.width = m.gChanW - 24
    end if
end sub

' New "now" information arrived: update the dots on the rows on screen
' without redrawing the programmes.
sub gridShowRecording()
    if not m.gridMode then return
    n = m.chanList.Count()
    for r = 0 to m.gRows - 1
        idx = m.gridTop + r
        row = m.gridRowNodes[r]
        if idx < n then
            gridRowRecording(row, m.chanList[idx])
        else
            row.dot.visible = false
        end if
    end for
end sub

sub gridDrawRow(row as object, idx as integer, pps as float, gEnd as integer)
    ch = m.chanList[idx]
    y = row.y
    focusedRow = (idx = m.gridChan)
    row.bg.visible = true
    if focusedRow then row.bg.color = "0x2A4560FF" else row.bg.color = "0x18242FFF"
    if ch.number > 0 then row.label.text = ch.number.ToStr() + "  " + ch.name else row.label.text = ch.name
    gridRowRecording(row, ch)
    if focusedRow then row.label.color = "0xFFFFFFFF" else row.label.color = "0xD8DEE4FF"
    blocks = row.blocks
    evs = gridEvents(idx)
    if evs = invalid or evs.Count() = 0 then
        note = blocks.createChild("Label")
        note.translation = [m.gx + 14, y]
        note.width = m.gw - 28
        note.height = m.gRowH
        note.vertAlign = "center"
        note.font = "font:SmallestSystemFont"
        note.color = "0x7F8C99FF"
        if evs = invalid then
            note.text = "Loading..."
        else if m.gridSearch = invalid then
            note.text = "No programme information"
        end if
        return
    end if
    for i = 0 to evs.Count() - 1
        ev = evs[i]
        if ev.start >= gEnd then exit for
        if ev.finish > m.gridStart then gridDrawBlock(blocks, ev, i, focusedRow and i = m.gridEv, y, pps, gEnd)
    end for
end sub

sub gridDrawBlock(blocks as object, ev as object, i as integer, focused as boolean, y as integer, pps as float, gEnd as integer)
    t0 = ev.start
    if t0 < m.gridStart then t0 = m.gridStart
    t1 = ev.finish
    if t1 > gEnd then t1 = gEnd
    px0 = m.gx + Int((t0 - m.gridStart) * pps)
    px1 = m.gx + Int((t1 - m.gridStart) * pps)
    w = px1 - px0 - 4   ' gap between blocks
    if w < 2 then w = 2
    rect = blocks.createChild("Rectangle")
    rect.translation = [px0, y]
    rect.width = w
    rect.height = m.gRowH
    now = nowSeconds()
    onNow = ev.start <= now and ev.finish > now
    if focused then
        rect.color = "0x2E9BFFFF"
    else if onNow then
        rect.color = "0x234532FF"   ' on now: dark green
    else if i mod 2 = 0 then
        rect.color = "0x1E2E3CFF"
    else
        rect.color = "0x2B3F52FF"
    end if
    textX = px0 + 12
    kind = timerKind(ev)
    if kind <> "" and w > 34 then
        dot = blocks.createChild("Poster")
        dot.uri = "pkg:/images/rec_dot.png"
        if kind = "disabled" then dot.blendColor = "0x707070FF"   ' dim red
        dot.width = 20
        dot.height = 20
        dot.translation = [px0 + 10, y + 13]
        textX = px0 + 38
    end if
    tw = px0 + w - textX - 8
    if tw > 24 then
        title = blocks.createChild("Label")
        title.translation = [textX, y + 4]
        title.width = tw
        title.height = 34
        title.text = ev.title
        title.font = "font:SmallBoldSystemFont"
        if focused then title.color = "0xFFFFFFFF" else title.color = "0xD8DEE4FF"
        if tw > 70 then
            tm = blocks.createChild("Label")
            tm.translation = [px0 + 12, y + 38]
            tm.width = px0 + w - (px0 + 12) - 8
            tm.text = formatTime(ev.start) + " - " + formatTime(ev.finish)
            tm.font = "font:SmallestSystemFont"
            if focused then tm.color = "0xE8F2FFFF" else tm.color = "0xA8B3BFFF"
        end if
    end if
end sub

sub gridUpdateNowLine()
    now = nowSeconds()
    gEnd = m.gridStart + m.gSpan
    if now < m.gridStart or now >= gEnd or not m.gridMode then
        m.nowLine.visible = false
        return
    end if
    x = m.gx + Int((now - m.gridStart) * m.gw / (m.gSpan * 1.0))
    m.nowLine.translation = [x - 2, 150]
    m.nowLine.height = m.gRowY - 150 + m.gRows * (m.gRowH + m.gRowGap) - m.gRowGap
    m.nowLine.visible = true
end sub

sub onGridTick()
    if not m.gridMode then return
    ' keep the timeline from falling behind the current half hour
    if m.gridStart < gridMinStart() then
        m.gridStart = gridMinStart()
        gridRender()
        return
    end if
    gridUpdateNowLine()
end sub

sub gridShowDetails()
    ev = gridCurrent()
    if ev = invalid then
        ch = invalid
        if m.gridChan < m.chanList.Count() then ch = m.chanList[m.gridChan]
        if ch <> invalid then m.gridTitle.text = ch.name else m.gridTitle.text = ""
        m.gridMeta.text = ""
        m.gridDesc.text = ""
        return
    end if
    t = ev.title
    if ev.subtitle <> "" then t = t + "  -  " + ev.subtitle
    m.gridTitle.text = t
    meta = []
    if m.gridChan < m.chanList.Count() then meta.Push(m.chanList[m.gridChan].name)
    meta.Push(formatDate(ev.start) + " - " + formatTime(ev.finish))
    if ev.finish > ev.start then meta.Push(formatLength(ev.finish - ev.start))
    st = ev.dvrState
    if timerKind(ev) = "disabled" then
        meta.Push("Timer disabled")
    else if st = "scheduled" then
        meta.Push("Timer recording set")
    else if st = "recording" then
        meta.Push("Recording now")
    else if Left(st, 9) = "completed" then
        meta.Push("Recorded")
    end if
    m.gridMeta.text = meta.Join("   " + Chr(183) + "   ")
    m.gridDesc.text = descLines(ev.title, ev.description).Join("   " + Chr(183) + "   ")   ' one line here: little room
end sub

sub gridHint()
    if m.searchText <> "" then
        showHint(m.hint, "{arrows}  Move between matches      OK  Menu      {play}  Watch live      {rew}{fwd}  Day      {back}  End search")
    else
        showHint(m.hint, "{arrows}  Move      OK  Menu      {play}  Watch live      {rew}{fwd}  Day      {replay}  List view      " + backHint())
    end if
end sub

function gridHeader() as string
    if m.searchText <> "" then
        if m.searchBusy = true then return "TV guide  " + Chr(183) + "  Searching for " + Chr(34) + m.searchText + Chr(34) + "..."
        n = 0
        if m.gridSearch <> invalid then
            for each k in m.gridSearch
                n = n + m.gridSearch[k].Count()
            end for
        end if
        found = n.ToStr()
        if n >= 500 then found = "500+"   ' the server returns at most 500
        return "TV guide  " + Chr(183) + "  " + Chr(34) + m.searchText + Chr(34) + "  " + Chr(183) + "  " + found + " found"
    end if
    dt = localTime(m.gridStart)
    return "TV guide  " + Chr(183) + "  " + dt.AsDateString("long-date")
end function

' ---------- Keys ----------

function gridKey(key as string) as boolean
    if key = "up" then
        gridVert(-1)
    else if key = "down" then
        gridVert(1)
    else if key = "left" then
        gridMove(-1)
    else if key = "right" then
        gridMove(1)
    else if key = "rewind" then
        gridDay(-1)
    else if key = "fastforward" then
        gridDay(1)
    else if key = "OK" then
        showFocusedMenu()   ' the programme's, or the channel's on an empty row
    else if key = "play" then
        watchLive()
    else if key = "options" then
        showFocusedMenu()
    else if key = "replay" then
        setGridMode(false)
    else if key = "back" then
        if m.gridSearch <> invalid or m.searchText <> "" then
            gridEndSearch()
        else
            leaveScreen()
        end if
    else
        return false
    end if
    return true
end function

' ---------- Search ----------

' Search from the grid's menu: the keyboard covers the left of the grid,
' and the grid then shows only the matching programmes (searched on the
' server, all channels and days).
sub gridStartSearch()
    m.searchOpen = true
    m.searchPanel.visible = true
    m.searchKb.text = m.searchText
    m.searchKb.setFocus(true)
    m.focusTarget = m.searchKb
    showHint(m.hint, "Finds programmes by title or description (2+ letters)      {right}/{back}  Results      {replay}  Delete      {play}  Space      *  Clear text")
end sub

' The search text changed (after the pause in typing).
sub gridSearchChanged()
    if m.searchText = "" then
        m.gridSearch = invalid
        setBusy(false)
        gridResolveFocus()
        gridRender()
        gridEnsureData()
        return
    end if
    runSearch()   ' EpgScreen: answers in gridOnSearch
end sub

sub gridOnSearch(res as object)
    if not res.ok then
        m.gridError = res.error
        gridRender()
        return
    end if
    m.gridError = ""
    found = {}
    for each ev in res.events
        if ev.chUuid <> "" then
            if found[ev.chUuid] = invalid then found[ev.chUuid] = []
            found[ev.chUuid].Push(ev)
        end if
    end for
    m.gridSearch = found
    ' focus the first match: on this channel if it has one, else the next
    ' channel that does
    if gridEvents(m.gridChan).Count() = 0 then gridVert(1)
    m.gridFocusTime = gridMinStart()
    gridResolveFocus()
    m.gridStart = gridMinStart()
    gridEnsureVisible()
    gridRender()
end sub

' Keyboard closed (Right or Back): look at the results.
sub gridCloseSearchEntry()
    m.searchTimer.control = "stop"
    onSearchTimer()
    m.searchOpen = false
    m.searchPanel.visible = false
    if m.searchText = "" then
        gridEndSearch()
        return
    end if
    m.focusTarget = m.grid
    m.grid.setFocus(true)
    gridHint()
    gridRender()
end sub

sub gridEndSearch()
    m.searchText = ""
    m.searchOpen = false
    m.searchBusy = false
    m.searchTimer.control = "stop"
    if m.searchTask <> invalid then m.searchTask.unobserveField("response")
    m.searchTask = invalid
    m.searchPanel.visible = false
    m.gridSearch = invalid
    setBusy(false)
    m.focusTarget = m.grid
    m.grid.setFocus(true)
    gridHint()
    gridResolveFocus()
    gridRender()
    gridEnsureData()
end sub
