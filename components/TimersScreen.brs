sub init()
    m.list = m.top.findNode("list")
    m.header = m.top.findNode("header")
    m.message = m.top.findNode("message")
    m.list.observeField("itemSelected", "onListSelected")
    m.holdTimer = m.top.findNode("holdTimer")   ' OK held down: the menu (see onListSelected)
    m.holdTimer.observeField("fire", "onHoldTimer")
    m.okPending = false   ' OK went down on a timer, and has not come up or been held
    m.list.observeField("itemFocused", "onItemFocused")
    ' while a held key scrolls the list, itemFocused only changes when it
    ' stops; currFocusRow follows the scroll, so the scroll bar can too
    if m.list.hasField("currFocusRow") then m.list.observeField("currFocusRow", "onFocusRowMoving")
    m.details = m.top.findNode("details")
    m.detTitle = m.top.findNode("detTitle")
    m.detSub = m.top.findNode("detSub")
    m.detMeta = m.top.findNode("detMeta")
    m.detDesc = m.top.findNode("detDesc")
    m.detText = m.top.findNode("detText")
    m.detTrack = m.top.findNode("detTrack")
    m.detThumb = m.top.findNode("detThumb")
    m.detScroll = 0
    m.totals = m.top.findNode("totals")
    m.scrollBar = m.top.findNode("scrollBar")
    m.scrollThumb = m.top.findNode("scrollThumb")
    m.topIndex = 0
    initDiskInfo()
    m.focusTarget = m.list
    m.busy = m.top.findNode("busy")
    m.busy.poster.uri = "pkg:/images/spinner.png"
    m.busy.poster.width = 48
    m.busy.poster.height = 48
    m.hint = m.top.findNode("hint")
    m.normalHint = "OK  Edit / cancel timer      {rew}{fwd}  Page      {left}{right}  Scroll info      Hold OK  Menu, search      {back}  Home"
    showHint(m.hint, m.normalHint)
    m.searchPanel = m.top.findNode("searchPanel")
    m.searchKb = m.top.findNode("searchKb")
    m.searchKb.observeField("text", "onSearchTyped")
    m.searchTimer = m.top.findNode("searchTimer")
    m.searchTimer.observeField("fire", "onSearchTimer")
    m.searchOpen = false
    m.searchText = ""
    m.allTimers = []
    m.rowW = 1000
    m.task = invalid
    m.actionTask = invalid
    watchInit("disp_title,start,stop,start_extra,stop_extra,enabled,pri,comment")
end sub

function activate(params as dynamic) as dynamic
    if m.searchText <> "" or m.searchOpen then endSearch()
    loadTimers()
    startWatching()
    m.list.setFocus(true)
    return true
end function

' ---------- Loading ----------

sub loadTimers()
    if m.task <> invalid then return
    if m.list.content = invalid or m.list.content.getChildCount() = 0 then
        m.message.text = "Loading timers..."
        m.message.visible = true
    end if
    setBusy(true)
    m.task = CreateObject("roSGNode", "ApiTask")
    m.task.observeField("response", "onTimersResponse")
    m.task.request = { action: "timers", cfg: getConfig() }
    m.task.control = "RUN"
    loadDiskSpace()
end sub

sub onTimersResponse()
    res = m.task.response
    m.task = invalid
    setBusy(false)
    if not res.ok then
        m.message.text = "Could not load timers." + Chr(10) + res.error
        m.message.visible = true
        return
    end if

    m.allTimers = res.timers
    applyView()
end sub

' ---------- Keeping the list current (see common/watch.brs) ----------

sub reloadList()
    loadTimers()
end sub

' A timer changed (res: its fields, from checkEntry). A timer that is
' recording also sends a change every few seconds, so only reload when
' something shown here is different.
sub entryChecked(res as object)
    v = res.v
    st = toStr(v.sched_status)
    upcoming = st = "scheduled" or st = "recording"
    t = invalid
    for each x in m.allTimers
        if x.uuid = res.uuid then
            t = x
            exit for
        end if
    end for
    if t = invalid then
        if upcoming then queueReload()   ' new
        return
    end if
    if not upcoming then
        queueReload()   ' finished or removed
        return
    end if
    en = true
    bt = type(v.enabled)
    if bt = "Boolean" or bt = "roBoolean" then en = v.enabled
    pri = -1
    if hasValue(v.pri) then pri = toInt(v.pri)
    if st <> t.status or toStr(v.disp_title) <> t.title or toInt(v.start) <> t.start or toInt(v.Lookup("stop")) <> t.finish or toInt(v.start_extra) <> t.startExtra or toInt(v.stop_extra) <> t.stopExtra or en <> t.enabled or pri <> t.pri or toStr(v.comment) <> t.comment then queueReload()
end sub

' Rebuilds the list from m.allTimers, filtered by the search text.
sub applyView()
    prevUuid = ""
    node = currentNode()
    if node <> invalid then prevUuid = node.timer.uuid

    q = LCase(m.searchText)
    root = CreateObject("roSGNode", "ContentNode")
    focusIdx = 0
    i = 0
    for each t in m.allTimers
        if q = "" or timerMatches(t, q) then
            c = root.createChild("ContentNode")
            fillRow(c, t)
            if t.uuid = prevUuid then focusIdx = i
            i = i + 1
        end if
    end for
    m.list.content = root
    if root.getChildCount() > 0 then
        m.list.jumpToItem = focusIdx
        m.message.visible = false
    else if q <> "" then
        m.message.text = "No timers match " + Chr(34) + m.searchText + Chr(34) + "."
        m.message.visible = true
    else
        m.message.text = "No timer recordings." + Chr(10) + "Set one from Live TV on the home menu."
        m.message.visible = true
    end if
    updateTotals()
    onItemFocused()
end sub

' Count and total recording time of the timers (and of the matches).
sub updateTotals()
    total = 0
    for each t in m.allTimers
        total = total + timerLength(t)
    end for
    n = m.allTimers.Count()
    txt = n.ToStr() + " timers: " + formatLength(total) + " to record"
    if n = 1 then txt = "1 timer: " + formatLength(total) + " to record"
    if m.searchText <> "" and m.list.content <> invalid then
        found = 0
        k = m.list.content.getChildCount()
        for i = 0 to k - 1
            found = found + timerLength(m.list.content.getChild(i).timer)
        end for
        txt = "Matches " + k.ToStr() + ": " + formatLength(found) + "  " + Chr(183) + "  All " + n.ToStr() + ": " + formatLength(total)
    end if
    m.totals.text = txt
end sub

function timerLength(t as object) as integer
    if t.finish > t.start then return t.finish - t.start
    return 0
end function

sub onItemFocused()
    updateHeader()
    node = currentNode()
    if node = invalid then
        m.detTitle.text = ""
        m.detSub.text = ""
        m.detMeta.text = ""
        m.detDesc.text = ""
        scrollDetails(0)
        return
    end if
    t = node.timer
    m.detTitle.text = t.title
    m.detSub.text = t.subtitle
    meta = []
    if t.channel <> "" then meta.Push(t.channel)
    when = formatDate(t.start)
    if t.finish > 0 then when = when + " - " + formatTime(t.finish)
    meta.Push(when)
    l = formatLength(timerLength(t))
    if l <> "" then meta.Push("Length " + l)
    pad = []
    if t.startExtra > 0 then pad.Push(t.startExtra.ToStr() + " min early")
    if t.stopExtra > 0 then pad.Push(t.stopExtra.ToStr() + " min late")
    if pad.Count() > 0 then meta.Push("Padding: " + pad.Join(", "))
    if t.pri >= 0 then meta.Push("Priority: " + priorityLabel(t.pri))
    if t.status = "recording" then
        meta.Push("Recording now")
    else if not t.enabled then
        meta.Push("Disabled")
    end if
    if t.comment <> "" then meta.Push(t.comment)
    m.detMeta.text = meta.Join(Chr(10))
    m.detDesc.text = descLines(t.title, t.description).Join(Chr(10))
    scrollDetails(0)
end sub

' ---------- Scrolling the details ----------

' The height of detClip's clippingRect.
function detailsView() as integer
    return 630
end function

function detailsOverflow() as integer
    h = m.detText.boundingRect().height
    if h <= detailsView() then return 0
    return Int(h - detailsView())
end function

' delta: pixels (+ down), or 0 to go back to the top.
sub scrollDetails(delta as integer)
    over = detailsOverflow()
    if delta = 0 then m.detScroll = 0 else m.detScroll = m.detScroll + delta
    if m.detScroll > over then m.detScroll = over
    if m.detScroll < 0 then m.detScroll = 0
    m.detText.translation = [0, -m.detScroll]
    view = detailsView()
    m.detTrack.visible = over > 0
    m.detThumb.visible = over > 0
    if over > 0 then
        th = Int(view * view / (view + over))
        if th < 30 then th = 30
        m.detThumb.height = th
        m.detThumb.translation = [642, 30 + Int((view - th) * m.detScroll / over)]
    end if
end sub

function timerMatches(t as object, q as string) as boolean
    for each f in ["title", "subtitle", "description"]   ' not the channel
        v = t[f]
        if isStr(v) and Instr(1, LCase(v), q) > 0 then return true
    end for
    return false
end function

' ---------- Live search ----------

sub startSearch()
    m.searchOpen = true
    m.details.visible = false
    m.searchPanel.visible = true
    m.searchKb.text = m.searchText
    m.searchKb.setFocus(true)
    showHint(m.hint, "Matches title, episode and description      {left}  Results      {back}  Cancel search      {replay}  Delete      {play}  Space      *  Clear text")
end sub

sub showDetailsPanel()
    m.searchPanel.visible = false
    m.details.visible = true
end sub

sub onSearchTyped()
    if not m.searchOpen then return
    m.searchTimer.control = "stop"
    m.searchTimer.control = "start"
end sub

sub onSearchTimer()
    text = m.searchKb.text.Trim()
    if text = m.searchText then return
    m.searchText = text
    m.list.jumpToItem = 0
    applyView()
end sub

' Done typing: look at the results (the keyboard stays visible while the
' search is active; Left goes back to it).
sub closeSearchEntry()
    m.searchTimer.control = "stop"
    onSearchTimer()
    m.searchOpen = false
    if m.searchText = "" then
        endSearch()
        return
    end if
    m.list.setFocus(true)   ' the keyboard stays on screen until the search ends
    showHint(m.hint, "OK  Edit / cancel timer      {right}  Edit search      {rew}{fwd}  Page      Hold OK  Menu      {back}  End search")
end sub

sub endSearch()
    m.searchOpen = false
    m.searchText = ""
    m.searchTimer.control = "stop"
    showDetailsPanel()
    applyView()
    showHint(m.hint, m.normalHint)
    m.list.setFocus(true)
end sub

sub fillRow(c as object, t as object)
    c.title = t.title
    parts = []
    when = formatDate(t.start)
    if t.finish > 0 then when = when + " - " + formatTime(t.finish)
    parts.Push(when)
    if t.channel <> "" then parts.Push(t.channel)
    if t.subtitle <> "" then parts.Push(t.subtitle)
    badge = "Scheduled"
    color = "0x2E9BFFFF"
    if t.status = "recording" then
        badge = "Recording"
        color = "0xFF5A5AFF"
    else if not t.enabled then
        badge = "Disabled"
        color = "0xA04848FF"   ' dim red
    end if
    fields = { timer: t, line2: parts.Join("  -  "), badge: badge, badgeColor: color, w: m.rowW }
    if c.hasField("timer") then c.setFields(fields) else c.addFields(fields)
end sub

sub onFocusRowMoving()
    r = m.list.currFocusRow
    if r = invalid or r < 0 then return
    updateHeader(Int(r + 0.5))
end sub

sub updateHeader(at = -1 as integer)
    n = 0
    if m.list.content <> invalid then n = m.list.content.getChildCount()
    h = "Timers"
    if m.searchText <> "" then h = "Search: " + Chr(34) + m.searchText + Chr(34)
    idx = m.list.itemFocused
    if at >= 0 then idx = at
    if idx < 0 then idx = 0
    if n > 0 then h = h + "  " + Chr(183) + "  " + (idx + 1).ToStr() + " of " + n.ToStr()
    m.header.text = h
    if m.busy.visible then placeBusy()
    ' scroll bar, tracked from focus movement as on the Recordings screen
    rows = m.list.numRows
    if n <= rows then
        m.topIndex = 0
        m.scrollBar.visible = false
        return
    end if
    if idx < m.topIndex then m.topIndex = idx
    if idx > m.topIndex + rows - 1 then m.topIndex = idx - rows + 1
    if m.topIndex > n - rows then m.topIndex = n - rows
    thumbH = 830 * rows / n
    if thumbH < 40 then thumbH = 40
    m.scrollThumb.height = thumbH
    m.scrollThumb.translation = [0, (830 - thumbH) * m.topIndex / (n - rows)]
    m.scrollBar.visible = true
end sub

function currentNode() as dynamic
    content = m.list.content
    if content = invalid then return invalid
    idx = m.list.itemFocused
    if idx < 0 or idx >= content.getChildCount() then return invalid
    return content.getChild(idx)
end function

' ---------- Timer menu ----------

' The list reports OK as it goes down. Released within holdTimer's 0.6 s it
' edits the timer; held longer it opens the screen menu (* cannot: the Roku
' takes * for its own options while music is loaded).
sub onListSelected()
    m.okPending = true
    m.holdTimer.control = "stop"
    m.holdTimer.control = "start"
end sub

' OK released (from onKeyEvent).
sub onOkUp()
    if not m.okPending then return
    m.holdTimer.control = "stop"
    m.okPending = false
    onItemSelected()
end sub

sub onHoldTimer()
    if not m.okPending then return
    m.okPending = false
    showScreenMenu()
end sub

sub onItemSelected()
    node = currentNode()
    if node = invalid then return
    ' work on a copy; changes are only sent on "Save changes"
    openTimerEditor(node.timer)
end sub

'' New timer (common/newtimer.brs): it needs the channel list.
sub newTimer()
    if m.chanCache <> invalid then
        openNewTimer(m.chanCache, {})
        return
    end if
    setBusy(true)
    m.chanTask = CreateObject("roSGNode", "ApiTask")
    m.chanTask.observeField("response", "onNewTimerChannels")
    m.chanTask.request = { action: "channels", cfg: getConfig() }
    m.chanTask.control = "RUN"
end sub

sub onNewTimerChannels()
    res = m.chanTask.response
    m.chanTask = invalid
    setBusy(false)
    if not res.ok or res.channels.Count() = 0 then
        showDialog("Could not load the channels", [res.error], ["OK"], invalid)
        return
    end if
    m.chanCache = res.channels
    openNewTimer(m.chanCache, {})
end sub

' Timer editor (common/timeredit.brs) finished: reload if something changed.
sub timerEditFinished(changed as boolean)
    if changed then loadTimers()
end sub

' ---------- Screen menu ----------

sub showScreenMenu()
    m.screenActions = []
    labels = []
    if currentNode() <> invalid then
        labels.Push("Edit timer")
        m.screenActions.Push("edit")
    end if
    labels.Push("New timer...")
    m.screenActions.Push("new")
    labels.Push("Search...")
    m.screenActions.Push("search")
    if m.searchText <> "" then
        labels.Push("End search")
        m.screenActions.Push("endsearch")
    end if
    showDialog("Timers", [], labels, onScreenMenu)
end sub

sub onScreenMenu(idx as integer)
    if idx < 0 then return
    a = m.screenActions[idx]
    if a = "edit" then
        onItemSelected()
    else if a = "new" then
        newTimer()
    else if a = "search" then
        startSearch()
    else if a = "endsearch" then
        endSearch()
    end if
end sub

' ---------- Keys ----------

function onKeyEvent(key as string, press as boolean) as boolean
    if key = "OK" and not press then onOkUp()
    if not press then return false
    if musicPlayKey(key) then return true
    if m.searchOpen then
        ' keys the keyboard did not use
        if key = "back" then
            endSearch()
        else if key = "left" then
            closeSearchEntry()
        else if key = "options" then
            m.searchKb.text = ""
        end if
        return true
    end if
    if key = "back" then
        if m.searchText <> "" or m.searchPanel.visible then
            endSearch()
        else
            m.top.exitRequest = true   ' back to the home menu
        end if
        return true
    else if key = "options" then
        showScreenMenu()
        return true
    else if key = "OK" and not m.okPending and currentNode() = invalid then
        showScreenMenu()   ' no timers (the list reports nothing): New timer, search
        return true
    else if key = "right" then
        if m.searchPanel.visible then
            startSearch()   ' back to the keyboard
        else
            scrollDetails(300)
        end if
        return true
    else if key = "left" then
        if not m.searchPanel.visible then scrollDetails(-300)
        return true
    else if key = "rewind" then
        listPage(m.list, -1, 7)
        return true
    else if key = "fastforward" then
        listPage(m.list, 1, 7)
        return true
    else if key = "up" or key = "down" then
        return listWrapKey(m.list, key)
    end if
    return false
end function

