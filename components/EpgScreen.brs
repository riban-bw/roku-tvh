' Two columns: channels (left) and that channel's programmes (right).
' Programmes for the focused channel load after a short pause so scrolling
' through channels stays quick; results are cached for a few minutes.

sub init()
    m.channels = m.top.findNode("channels")
    m.programs = m.top.findNode("programs")
    m.header = m.top.findNode("header")
    m.message = m.top.findNode("message")
    m.hint = m.top.findNode("hint")
    m.loadTimer = m.top.findNode("loadTimer")

    m.channels.observeField("itemFocused", "onChannelFocused")
    m.channels.observeField("itemSelected", "onChannelSelected")
    m.programs.observeField("itemSelected", "onProgramSelected")
    m.programs.observeField("itemFocused", "updateHeader")
    m.loadTimer.observeField("fire", "onLoadTimer")
    m.nowTask = invalid
    m.nowInfo = invalid
    m.nowAgain = false
    m.global.observeField("memoryLow", "onMemoryLow")
    m.nowTimer = m.top.findNode("nowTimer")
    m.nowTimer.observeField("fire", "onNowTimer")
    m.nowTimer.control = "start"

    m.chanList = []
    m.cache = {}
    m.chanTask = invalid
    m.epgTask = invalid
    m.actionTask = invalid
    m.shownChannel = ""
    m.searchText = ""
    m.searchTask = invalid
    m.searchOpen = false
    m.searchBusy = false
    m.busy = m.top.findNode("busy")
    m.busy.poster.uri = "pkg:/images/spinner.png"
    m.busy.poster.width = 48
    m.busy.poster.height = 48
    m.progW = 1270
    m.chanBg = m.top.findNode("chanBg")
    m.searchPanel = m.top.findNode("searchPanel")
    m.searchKb = m.top.findNode("searchKb")
    m.searchKb.observeField("text", "onSearchTyped")
    m.searchTimer = m.top.findNode("searchTimer")
    m.searchTimer.observeField("fire", "onSearchTimer")
    m.focusTarget = m.channels
    m.pip = false
    m.timerEnabled = {}   ' timer uuid -> enabled, for dim red disabled timers
    m.timerStateTask = invalid
    gridInit()
end sub

'' The Roku is short of memory: forget the cached programmes of channels
' not on screen (they are fetched again as needed).
sub onMemoryLow()
    keep = {}
    ch = currentChannel()
    if ch <> invalid then keep[ch.uuid] = true
    if m.gridMode then
        for i = m.gridTop to m.gridTop + m.gRows - 1
            if i < m.chanList.Count() then keep[m.chanList[i].uuid] = true
        end for
    end if
    for each c in [m.cache, m.gridCache]
        for each u in c.Keys()
            if not keep.DoesExist(u) then c.Delete(u)
        end for
    end for
end sub

' ---------- Picture in picture ----------

' Live TV asked for the guide with its picture in the bottom-right corner
' (MainScene places the video). params.mode: "grid" or "list".
function pip(params as object) as dynamic
    m.pip = true
    m.cache = {}
    m.gridCache = {}
    loadTimerStates()
    idx = -1
    for i = 0 to m.chanList.Count() - 1
        if m.chanList[i].uuid = params.channel then idx = i
    end for
    if m.chanList.Count() = 0 then loadChannels()
    applyPipLayout()
    if params.mode = "grid" then
        setGridMode(true)
        if idx >= 0 then
            m.gridChan = idx
            m.gridFocusTime = nowSeconds()
            m.gridStart = gridMinStart()
            gridAfterChannelMove()
        end if
    else
        setGridMode(false)
        if idx >= 0 then m.channels.jumpToItem = idx
        focusChannels()
    end if
    return true
end function

function endPip(params as dynamic) as dynamic
    if not m.pip then return true
    m.pip = false
    applyPipLayout()
    return true
end function

' Fewer rows while the video takes the bottom-right corner.
sub applyPipLayout()
    if m.pip then
        m.gRows = 6
        m.programs.numRows = 4
        detY = 662
        detW = 1110
    else
        m.gRows = 9
        m.programs.numRows = 7
        detY = 886
        detW = 1740
    end if
    m.top.findNode("gridSep").translation = [90, detY - 8]
    m.top.findNode("gridSep").width = detW
    m.gridTitle.translation = [90, detY]
    m.gridTitle.width = detW
    m.gridMeta.translation = [90, detY + 46]
    m.gridMeta.width = detW
    m.gridDesc.translation = [90, detY + 80]
    m.gridDesc.width = detW
    if m.pip then
        m.gridDesc.wrap = true
        m.gridDesc.maxLines = 6
    else
        m.gridDesc.wrap = false
        m.gridDesc.maxLines = 1
    end if
    for r = 0 to m.gridRowNodes.Count() - 1
        if r >= m.gRows then
            row = m.gridRowNodes[r]
            row.bg.visible = false
            row.label.text = ""
            row.blocks.removeChildrenIndex(row.blocks.getChildCount(), 0)
        end if
    end for
    if m.gridMode then
        gridScrollTo(m.gridChan)
        gridRender()
    end if
end sub

' Back from the top level of the guide: home, or full-screen live TV.
sub leaveScreen()
    if m.pip then
        m.top.pipDone = true
    else
        m.top.exitRequest = true   ' back to the home menu
    end if
end sub

function backHint() as string
    if m.pip then return "{back}  Full screen"
    return "{back}  Home"
end function

' ---------- Timer states ----------

' tvheadend's guide does not say whether a programme's timer is enabled:
' look it up in the timer list.
sub loadTimerStates()
    if m.timerStateTask <> invalid then return
    m.timerStateTask = CreateObject("roSGNode", "ApiTask")
    m.timerStateTask.observeField("response", "onTimerStates")
    m.timerStateTask.request = { action: "timers", cfg: getConfig() }
    m.timerStateTask.control = "RUN"
end sub

sub onTimerStates()
    res = m.timerStateTask.response
    m.timerStateTask = invalid
    if not res.ok then return
    states = {}
    for each t in res.timers
        states[t.uuid] = t.enabled
    end for
    m.timerEnabled = states
    if m.gridMode then
        gridRender()
    else if m.searchText = "" then
        m.shownChannel = ""
        loadPrograms()
    end if
end sub

' "", "set", "disabled" or "recording": the programme's timer, if any.
function timerKind(ev as object) as string
    if ev.dvrUuid <> "" and m.timerEnabled.DoesExist(ev.dvrUuid) then
        if m.timerEnabled[ev.dvrUuid] = false then return "disabled"
    end if
    if ev.dvrState = "recording" then return "recording"
    if ev.dvrState = "scheduled" then return "set"
    return ""
end function

function activate(params as dynamic) as dynamic
    m.cache = {}   ' timers may have changed elsewhere
    m.gridCache = {}
    loadNowInfo()
    loadTimerStates()
    ' a new visit always starts at the channel list (Instant Replay: grid)
    if m.gridMode then setGridMode(false)
    if m.searchText <> "" or m.searchOpen then
        endSearch()   ' a new visit starts at the channel list
        return true
    end if
    if m.chanList.Count() = 0 then
        loadChannels()
    else
        loadPrograms()
    end if
    focusChannels()
    return true
end function

' Back from live TV: same column and item as before.
function refocus(params as dynamic) as dynamic
    if m.gridMode then
        if type(params) = "roAssociativeArray" and isStr(params.channel) then
            for i = 0 to m.chanList.Count() - 1
                if m.chanList[i].uuid = params.channel then m.gridChan = i
            end for
        end if
        if m.gridFocusTime < nowSeconds() then m.gridFocusTime = nowSeconds()
        gridAfterChannelMove()
        m.grid.setFocus(true)
        return true
    end if
    ' after live TV: select the channel last watched (Up/Down may have changed it)
    if type(params) = "roAssociativeArray" and isStr(params.channel) and m.searchText = "" then
        for i = 0 to m.chanList.Count() - 1
            if m.chanList[i].uuid = params.channel and i <> m.channels.itemFocused then
                m.channels.jumpToItem = i
                m.focusTarget = m.channels
                exit for
            end if
        end for
    end if
    if m.searchOpen then
        m.searchKb.setFocus(true)
        return true
    end if
    if m.focusTarget.isSameNode(m.programs) then focusPrograms()
    if not m.programs.hasFocus() then focusChannels()
    return true
end function

sub focusChannels()
    if m.searchText <> "" then
        endSearch()
        return
    end if
    m.focusTarget = m.channels
    m.channels.setFocus(true)
    showHint(m.hint, "OK  Menu      {right}  Programmes      {play}  Watch live      {rew}{fwd}  Page      {replay}  Grid view      " + backHint())
    updateHeader()
end sub

sub focusPrograms()
    if m.programs.content = invalid or m.programs.content.getChildCount() = 0 then return
    m.focusTarget = m.programs
    m.programs.setFocus(true)
    showHint(m.hint, "OK  Menu      {play}  Watch live      {left}/{back}  Channels      {rew}{fwd}  Page")
    if m.searchText <> "" then showHint(m.hint, "OK  Menu      {play}  Watch live      {left}  Edit search      {back}  End search")
    updateHeader()
end sub

function programsFocused() as boolean
    return m.programs.hasFocus()
end function

' ---------- Channels ----------

sub loadChannels()
    m.message.text = "Loading channels..."
    m.message.visible = true
    m.chanTask = CreateObject("roSGNode", "ApiTask")
    m.chanTask.observeField("response", "onChannelsResponse")
    m.chanTask.request = { action: "channels", cfg: getConfig() }
    m.chanTask.control = "RUN"
end sub

sub onChannelsResponse()
    res = m.chanTask.response
    m.chanTask = invalid
    if not res.ok then
        m.message.text = "Could not load channels." + Chr(10) + res.error
        if m.gridMode then
            m.gridError = res.error
            gridRender()
        end if
        return
    end if
    m.chanList = res.channels
    root = CreateObject("roSGNode", "ContentNode")
    for each ch in m.chanList
        c = root.createChild("ContentNode")
        if ch.number > 0 then c.title = ch.number.ToStr() + "  " + ch.name else c.title = ch.name
        c.addFields({ progress: -1.0, recording: false })
    end for
    m.channels.content = root
    loadNowInfo()
    if m.chanList.Count() = 0 then
        m.message.text = "No channels found."
        return
    end if
    loadPrograms()
end sub

' ---------- Channel list: now and recording ----------

sub loadNowInfo()
    if m.chanList.Count() = 0 then return
    if m.nowTask <> invalid then
        ' a fetch is under way but may predate a change just made:
        ' fetch again when it returns
        m.nowAgain = true
        return
    end if
    m.nowAgain = false
    m.nowTask = CreateObject("roSGNode", "ApiTask")
    m.nowTask.observeField("response", "onNowInfo")
    m.nowTask.request = { action: "nowinfo", cfg: getConfig() }
    m.nowTask.control = "RUN"
end sub

sub onNowInfo()
    res = m.nowTask.response
    m.nowTask = invalid
    if m.nowAgain then loadNowInfo()
    if res = invalid or not res.ok then return
    m.nowInfo = res
    showNowInfo()
    gridShowRecording()
end sub

' Progress bars move on between fetches (and a programme that ended
' loses its bar until the next fetch).
sub showNowInfo()
    if m.nowInfo = invalid or m.channels.content = invalid then return
    now = nowSeconds()
    root = m.channels.content
    n = root.getChildCount()
    if n > m.chanList.Count() then n = m.chanList.Count()
    for i = 0 to n - 1
        u = m.chanList[i].uuid
        c = root.getChild(i)
        p = -1.0
        ev = m.nowInfo.now[u]
        if ev <> invalid and ev.finish > ev.start and ev.start <= now and ev.finish > now then
            p = (now - ev.start) / (ev.finish - ev.start)
        end if
        if c.progress <> p then c.progress = p
        rec = m.nowInfo.recording.DoesExist(u)
        if c.recording <> rec then c.recording = rec
    end for
end sub

sub onNowTimer()
    if not m.top.visible then return
    loadNowInfo()
end sub

function currentChannel() as dynamic
    idx = m.channels.itemFocused
    if m.gridMode then idx = m.gridChan
    if idx < 0 or idx >= m.chanList.Count() then return invalid
    return m.chanList[idx]
end function

sub onChannelFocused()
    if m.searchText <> "" then return
    updateHeader()
    m.loadTimer.control = "stop"
    m.loadTimer.control = "start"
end sub

' OK on a channel: what can be done with it. (Right moves to its
' programmes.)
sub onChannelSelected()
    ch = liveChannel()
    if ch = invalid then return
    m.chanActions = ["live"]
    labels = ["Watch live"]
    addGuideActions(labels, m.chanActions, invalid)
    title = ch.name
    if ch.number <> invalid and ch.number > 0 then title = ch.number.ToStr() + "  " + ch.name
    showDialog(title, [], labels, onChannelMenu)
end sub

sub onChannelMenu(idx as integer)
    if idx < 0 then return
    a = m.chanActions[idx]
    if a = "live" then
        watchLive()
    else if a = "programs" then
        focusPrograms()
    else
        runGuideAction(a)
    end if
end sub

' ---------- Programmes ----------

sub onLoadTimer()
    loadPrograms(false)
end sub

sub loadPrograms(force = false as boolean)
    if m.gridMode then
        if force then gridReload(true) else gridAfterChannelMove()
        return
    end if
    if m.searchText <> "" then
        runSearch()
        return
    end if
    ch = currentChannel()
    if ch = invalid then return
    cached = m.cache[ch.uuid]
    if not force and cached <> invalid and nowSeconds() - cached.time < 300 then
        showPrograms(ch.uuid, cached.events)
        return
    end if
    if m.epgTask <> invalid then m.epgTask.unobserveField("response")
    if m.shownChannel <> ch.uuid then
        m.programs.content = CreateObject("roSGNode", "ContentNode")
        m.message.text = "Loading programmes..."
        m.message.visible = true
    end if
    m.epgTask = CreateObject("roSGNode", "ApiTask")
    m.epgTask.observeField("response", "onEpgResponse")
    m.epgTask.request = { action: "epg", cfg: getConfig(), channel: ch.uuid }
    m.epgTask.control = "RUN"
end sub

sub onEpgResponse()
    res = m.epgTask.response
    m.epgTask = invalid
    ch = currentChannel()
    if m.searchText <> "" then return
    if ch = invalid or res.channel <> ch.uuid then return   ' user moved on
    if not res.ok then
        m.programs.content = CreateObject("roSGNode", "ContentNode")
        m.message.text = "Could not load programmes." + Chr(10) + res.error
        m.message.visible = true
        return
    end if
    m.cache[ch.uuid] = { time: nowSeconds(), events: res.events }
    showPrograms(ch.uuid, res.events)
end sub

' ---------- Search ----------

' Live search: a keyboard replaces the channel list and the programmes
' narrow to the right; results load after a short pause in typing.
sub startSearch()
    if m.gridMode then
        gridStartSearch()
        return
    end if
    m.searchOpen = true
    setSearchLayout(true)
    m.searchKb.text = m.searchText
    m.searchKb.setFocus(true)
    m.focusTarget = m.searchKb
    showHint(m.hint, "Finds programmes on all channels by title or description      {replay}  Delete      {play}  Space      {back}  Done      *  Clear text")
    if m.searchText = "" then
        ' keep showing the channel's programmes (rebuilt for the narrower list)
        m.shownChannel = ""
        loadPrograms()
    end if
    updateHeader()
end sub

sub setSearchLayout(on as boolean)
    m.searchPanel.visible = on
    m.channels.visible = not on
    m.chanBg.visible = not on
    if on then
        m.progW = 1130
        m.programs.translation = [700, 140]
        m.message.translation = [700, 400]
    else
        m.progW = 1270
        m.programs.translation = [560, 140]
        m.message.translation = [560, 400]
    end if
    m.programs.itemSize = [m.progW, 110]
    m.message.width = m.progW
end sub

sub onSearchTyped()
    if not m.searchOpen then return
    m.searchTimer.control = "stop"
    m.searchTimer.control = "start"
end sub

sub onSearchTimer()
    text = m.searchKb.text.Trim()
    if Len(text) < 2 and m.gridMode then
        if m.searchText <> "" then
            m.searchText = ""
            gridSearchChanged()
        end if
        updateHeader()
        return
    end if
    if Len(text) < 2 then
        ' too short to search: back to the channel's own programmes
        if m.searchText <> "" then
            m.searchText = ""
            m.shownChannel = ""
            loadPrograms()
        end if
        updateHeader()
        return
    end if
    if text = m.searchText then return
    m.searchText = text
    m.shownChannel = ""
    if m.gridMode then gridSearchChanged() else runSearch()
end sub

' Back on the keyboard: look at the results, or leave search if none.
sub closeSearchEntry()
    if m.gridMode then
        gridCloseSearchEntry()
        return
    end if
    m.searchTimer.control = "stop"
    onSearchTimer()
    m.searchOpen = false
    if m.searchText = "" then
        endSearch()
    else if m.programs.content <> invalid and m.programs.content.getChildCount() > 0 then
        focusPrograms()
    else
        m.searchKb.setFocus(false)
        m.programs.setFocus(true)   ' empty: Back/Left from here ends the search
        m.focusTarget = m.programs
        showHint(m.hint, "{back}  End search")
    end if
end sub

sub runSearch()
    if m.searchTask <> invalid then m.searchTask.unobserveField("response")
    m.loadTimer.control = "stop"
    m.message.visible = false   ' busy state is shown in the header, not over the list
    m.searchBusy = true
    updateHeader()
    setBusy(true)
    m.searchTask = CreateObject("roSGNode", "ApiTask")
    m.searchTask.observeField("response", "onSearchResponse")
    m.searchTask.request = { action: "epg", cfg: getConfig(), search: m.searchText }
    m.searchTask.control = "RUN"
end sub

sub onSearchResponse()
    res = m.searchTask.response
    m.searchTask = invalid
    m.searchBusy = false
    setBusy(false)
    updateHeader()
    if m.searchText = "" or res.search <> m.searchText then return
    if m.gridMode then
        gridOnSearch(res)
        return
    end if
    if not res.ok then
        m.programs.content = CreateObject("roSGNode", "ContentNode")
        m.message.text = "Search failed." + Chr(10) + res.error
        m.message.visible = true
        return
    end if
    showPrograms("search:" + m.searchText, res.events)
    if m.programs.content.getChildCount() = 0 then
        m.message.text = "No programmes match " + Chr(34) + m.searchText + Chr(34) + "."
    else if not m.searchOpen then
        focusPrograms()
    end if
end sub

sub endSearch()
    if m.gridMode then
        gridEndSearch()
        return
    end if
    m.searchText = ""
    m.searchBusy = false
    setBusy(false)
    m.searchOpen = false
    m.searchTimer.control = "stop"
    setSearchLayout(false)
    if m.searchTask <> invalid then m.searchTask.unobserveField("response")
    m.searchTask = invalid
    m.shownChannel = ""
    focusChannels()
    loadPrograms()
end sub

sub showPrograms(chUuid as string, events as object)
    keepIdx = 0
    if chUuid = m.shownChannel then keepIdx = m.programs.itemFocused
    m.shownChannel = chUuid
    root = CreateObject("roSGNode", "ContentNode")
    for each ev in events
        c = root.createChild("ContentNode")
        p = splitDescription(ev.title, ev.description)
        c.title = p.title
        when = formatDate(ev.start)
        if ev.finish > 0 then when = when + " - " + formatTime(ev.finish)
        if m.searchText <> "" and ev.channel <> "" then when = ev.channel + "  -  " + when
        if ev.subtitle <> "" then
            when = when + "  -  " + ev.subtitle
        else if p.text <> "" then
            when = when + "  -  " + p.text   ' without the episode and flags
        end if
        badge = ""
        color = "0x2E9BFFFF"
        st = ev.dvrState
        kind = timerKind(ev)
        if kind = "disabled" then
            badge = "Disabled"
            color = "0xA04848FF"
        else if st = "scheduled" then
            badge = "Scheduled"
        else if st = "recording" then
            badge = "Recording"
            color = "0xFF5A5AFF"
        else if Left(st, 9) = "completed" then
            badge = "Recorded"
            color = "0x7F8C99FF"
        end if
        c.addFields({ ev: ev, line2: when, badge: badge, badgeColor: color, w: m.progW })
    end for
    m.programs.content = root
    n = root.getChildCount()
    if n = 0 then
        m.message.text = "No programme information for this channel."
        m.message.visible = true
        if programsFocused() and m.searchText = "" then focusChannels()
    else
        m.message.visible = false
        if keepIdx > 0 and keepIdx < n then m.programs.jumpToItem = keepIdx
    end if
    updateHeader()
end sub

function currentProgram() as dynamic
    if m.gridMode then return gridCurrent()
    content = m.programs.content
    if content = invalid then return invalid
    idx = m.programs.itemFocused
    if idx < 0 or idx >= content.getChildCount() then return invalid
    return content.getChild(idx).ev
end function

sub updateHeader()
    if m.gridMode then
        m.header.text = gridHeader()
        if m.busy.visible then placeBusy()
        return
    end if
    h = "TV guide"
    ch = currentChannel()
    if m.searchText <> "" then
        if m.searchBusy = true then
            h = h + "  " + Chr(183) + "  Searching for " + Chr(34) + m.searchText + Chr(34) + "..."
        else
            h = h + "  " + Chr(183) + "  Search " + Chr(34) + m.searchText + Chr(34)
        end if
    else if ch <> invalid then
        h = h + "  " + Chr(183) + "  " + ch.name
    end if
    if programsFocused() and m.programs.content <> invalid then
        n = m.programs.content.getChildCount()
        if n > 0 then h = h + "  " + Chr(183) + "  " + (m.programs.itemFocused + 1).ToStr() + " of " + n.ToStr()
    end if
    m.header.text = h
    if m.busy <> invalid and m.busy.visible then placeBusy()
end sub

' ---------- Programme menu ----------

sub onProgramSelected()
    ev = currentProgram()
    if ev = invalid then return
    m.menuEvent = ev
    lines = []
    if ev.subtitle <> "" then lines.Push(ev.subtitle)
    when = formatDate(ev.start)
    if ev.finish > 0 then when = when + " - " + formatTime(ev.finish)
    lines.Push(when)
    if ev.finish > ev.start then lines.Push("Length " + formatLength(ev.finish - ev.start))
    st = ev.dvrState
    if timerKind(ev) = "disabled" then
        lines.Push("Timer recording set (disabled)")
    else if st = "scheduled" then
        lines.Push("Timer recording set")
    else if st = "recording" then
        lines.Push("Recording now")
    else if Left(st, 9) = "completed" then
        lines.Push("Already recorded")
    end if
    if ev.description <> "" then
        lines.Push("")
        lines.Append(descLines(ev.title, ev.description))
    end if

    m.progActions = []
    labels = []
    now = nowSeconds()
    if ev.start <= now and ev.finish > now then
        labels.Push("Watch live")
        m.progActions.Push("live")
    end if
    if st = "scheduled" and ev.dvrUuid <> "" then
        labels.Push("Edit timer")
        m.progActions.Push("edittimer")
        labels.Push("Cancel timer")
        m.progActions.Push("cancel")
        labels.Push("Record series")
        m.progActions.Push("series")
    else if st = "recording" and ev.dvrUuid <> "" then
        labels.Push("Edit timer")
        m.progActions.Push("edittimer")
        labels.Push("Cancel timer & stop recording")
        m.progActions.Push("stop")
    else
        labels.Push("Record")
        m.progActions.Push("record")
        labels.Push("Record series")
        m.progActions.Push("series")
    end if
    addGuideActions(labels, m.progActions, ev)
    showDialog(fullTitle(ev.title, ev.description), lines, labels, onProgramMenu)
end sub

' The guide-wide actions, at the end of the channel and programme menus.
' ev: the programme the menu is for (a new timer starts from it), or invalid.
sub addGuideActions(labels as object, actions as object, ev as dynamic)
    m.menuEvent = ev
    labels.Push("New timer...")
    actions.Push("newtimer")
    labels.Push("Search...")
    actions.Push("search")
    if m.searchText <> "" then
        labels.Push("End search")
        actions.Push("endsearch")
    end if
    if m.gridMode then labels.Push("List view") else labels.Push("Grid view")
    actions.Push("toggleview")
    labels.Push("Refresh")
    actions.Push("refresh")
end sub

' Returns true if a was one of addGuideActions' actions (and ran it).
function runGuideAction(a as string) as boolean
    if a = "newtimer" then
        d = {}
        ch = liveChannel()
        if ch <> invalid then d.channel = ch.uuid
        ev = m.menuEvent
        if ev <> invalid then
            d.start = ev.start
            d.finish = ev.finish
            d.title = ev.title
        end if
        openNewTimer(m.chanList, d)
    else if a = "search" then
        startSearch()
    else if a = "endsearch" then
        endSearch()
    else if a = "toggleview" then
        setGridMode(not m.gridMode)
    else if a = "refresh" then
        m.cache = {}
        if m.chanList.Count() = 0 then loadChannels() else loadPrograms(true)
    else
        return false
    end if
    return true
end function

' OK and * open the menu for what is focused.
sub showFocusedMenu()
    if (programsFocused() or m.gridMode) and currentProgram() <> invalid then
        onProgramSelected()
    else
        onChannelSelected()
    end if
end sub

sub onProgramMenu(idx as integer)
    if idx < 0 then return
    a = m.progActions[idx]
    ev = m.menuEvent
    if a = "live" then
        watchLive()
    else if a = "record" then
        runAction({ action: "record", eventId: ev.eventId })
    else if a = "series" then
        runAction({ action: "recordseries", eventId: ev.eventId })
    else if a = "cancel" then
        showDialog("Cancel timer?", [ev.title, formatDate(ev.start)], ["Cancel timer", "Keep it"], onCancelConfirm, 1)
    else if a = "stop" then
        showDialog("Cancel timer & stop recording?", [ev.title, "", "The part recorded so far is kept with your recordings."], ["Cancel timer & stop recording", "Keep recording"], onStopConfirm, 1)
    else if a = "edittimer" then
        fetchTimer(ev.dvrUuid)
    else
        runGuideAction(a)
    end if
end sub

' ---------- Edit timer (common/timeredit.brs) ----------

' The guide only knows the timer's id: load the timers and open the editor
' on that one. Closing the editor comes back here.
sub fetchTimer(uuid as string)
    m.wantTimer = uuid
    setBusy(true)
    m.timerFetch = CreateObject("roSGNode", "ApiTask")
    m.timerFetch.observeField("response", "onTimerFetched")
    m.timerFetch.request = { action: "timers", cfg: getConfig() }
    m.timerFetch.control = "RUN"
end sub

sub onTimerFetched()
    res = m.timerFetch.response
    m.timerFetch = invalid
    setBusy(false)
    if not res.ok then
        showDialog("Could not load the timer", [res.error], ["OK"], invalid)
        return
    end if
    for each t in res.timers
        if t.uuid = m.wantTimer then
            openTimerEditor(t)
            return
        end if
    end for
    showDialog("Timer not found", ["It may have finished or been removed."], ["OK"], invalid)
end sub

sub timerEditFinished(changed as boolean)
    if not changed then return
    loadTimerStates()
    loadNowInfo()
    if m.gridMode then
        gridReload(false)   ' refresh the red dots on this channel
    else
        loadPrograms(true)   ' refresh badges
    end if
end sub

sub onCancelConfirm(idx as integer)
    if idx = 0 then
        runAction({ action: "timerDelete", uuid: m.menuEvent.dvrUuid })
    else
        onProgramSelected()   ' back to the programme menu
    end if
end sub

sub onStopConfirm(idx as integer)
    if idx = 0 then
        runAction({ action: "timerStop", uuid: m.menuEvent.dvrUuid })
    else
        onProgramSelected()
    end if
end sub

sub runAction(req as object)
    req.cfg = getConfig()
    m.actionTask = CreateObject("roSGNode", "ApiTask")
    m.actionTask.observeField("response", "onActionResponse")
    m.actionTask.request = req
    m.actionTask.control = "RUN"
end sub

sub onActionResponse()
    res = m.actionTask.response
    m.actionTask = invalid
    if not res.ok then
        showDialog("Could not update the recording", [res.error], ["OK"], invalid)
        return
    end if
    loadTimerStates()
    loadNowInfo()   ' recording dots in the channel list
    if m.gridMode then
        gridReload(false)   ' refresh the red dots on this channel
    else
        loadPrograms(true)   ' refresh badges
    end if
end sub

' ---------- Live TV ----------

' The programme on air now on a channel, from the cache (or invalid).
function nowEvent(chUuid as string) as dynamic
    cached = m.cache[chUuid]
    if cached = invalid then cached = m.gridCache[chUuid]
    if cached = invalid then return invalid
    now = nowSeconds()
    for each ev in cached.events
        if ev.start <= now and ev.finish > now then return ev
    end for
    return invalid
end function

' The channel to watch: the focused search result's channel, else the
' focused channel.
function liveChannel() as dynamic
    if m.searchText <> "" then
        ev = currentProgram()
        if ev = invalid then return invalid
        for each c in m.chanList
            if c.uuid = ev.chUuid then return c
        end for
        if ev.chUuid <> "" then return { uuid: ev.chUuid, name: ev.channel }
        return invalid
    end if
    return currentChannel()
end function

sub watchLive()
    ch = liveChannel()
    if ch = invalid then return

    rec = { uuid: "", title: ch.name, subtitle: "", description: "", channel: ch.name, start: 0, finish: 0, duration: 0, sizeText: "", streamFormat: "ts" }
    ev = nowEvent(ch.uuid)
    if m.searchText <> "" then
        ev = invalid
        sel = currentProgram()
        now = nowSeconds()
        if sel <> invalid and sel.start <= now and sel.finish > now then ev = sel
    end if
    if ev <> invalid then
        rec.title = ev.title
        rec.subtitle = ch.name + "  -  " + formatTime(ev.start) + " - " + formatTime(ev.finish)
        if ev.subtitle <> "" then rec.subtitle = rec.subtitle + "  -  " + ev.subtitle
        rec.description = ev.description
        rec.start = ev.start
        rec.finish = ev.finish
        rec.duration = ev.finish - ev.start
    end if
    m.top.playRequest = { live: true, channel: ch.uuid, rec: rec, channels: m.chanList }
end sub

' ---------- Screen menu ----------

' ---------- Keys ----------

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if musicPlayKey(key) then return true
    if m.searchOpen then
        ' keys the keyboard did not use
        if key = "back" then
            closeSearchEntry()
        else if key = "options" then
            m.searchKb.text = ""
        else if key = "right" then
            closeSearchEntry()   ' over to the results
        end if
        return true
    end if
    if m.gridMode then return gridKey(key)
    onPrograms = programsFocused()
    if key = "replay" then
        setGridMode(true)
        return true
    else if key = "rewind" or key = "fastforward" then
        ' the lists page themselves; this only runs at their ends
        return true
    else if key = "back" then
        if onPrograms or m.searchText <> "" then
            focusChannels()   ' also ends a search
        else
            leaveScreen()
        end if
        return true
    else if key = "options" then
        showFocusedMenu()
        return true
    else if key = "play" then
        watchLive()
        return true
    else if key = "right" then
        if not onPrograms then focusPrograms()
        return true
    else if key = "left" then
        if m.searchText <> "" then
            startSearch()   ' back to the keyboard to refine the search
        else if onPrograms then
            focusChannels()
        end if
        return true
    else if key = "up" or key = "down" then
        if onPrograms then return listWrapKey(m.programs, key)
        return listWrapKey(m.channels, key)
    end if
    return false
end function
