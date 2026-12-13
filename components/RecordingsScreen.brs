sub init()
    m.list = m.top.findNode("list")
    m.count = m.top.findNode("count")
    m.totals = m.top.findNode("totals")
    initDiskInfo()
    m.busy = m.top.findNode("busy")
    m.busy.poster.uri = "pkg:/images/spinner.png"
    m.busy.poster.width = 48
    m.busy.poster.height = 48
    m.details = m.top.findNode("details")
    m.searchPanel = m.top.findNode("searchPanel")
    m.searchKb = m.top.findNode("searchKb")
    m.searchKb.observeField("text", "onSearchTyped")
    m.searchTimer = m.top.findNode("searchTimer")
    m.searchTimer.observeField("fire", "onSearchTimer")
    m.searchOpen = false
    m.hint = m.top.findNode("hint")
    m.normalHint = "OK  Info and options      {play}  Resume / play      {rew}{fwd}  Page      {left}{right}  Scroll info      {back}  Home"
    m.detClip = m.top.findNode("detClip")
    m.detPlace = m.top.findNode("detPlace")
    m.detPlaceIcon = m.top.findNode("detPlaceIcon")
    m.detTrack = m.top.findNode("detTrack")
    m.detThumb = m.top.findNode("detThumb")
    m.detScroll = 0
    m.recUuids = {}
    ' recently deleted: uuid -> when (nowSeconds). The server can list a
    ' recording for a few seconds after it has been deleted.
    m.deleted = {}
    watchInit("disp_title,filesize,playposition")
    m.lenTask = invalid
    m.lengths = invalid
    m.lenTries = 0
    m.lenTimer = CreateObject("roSGNode", "Timer")
    m.lenTimer.duration = 30
    m.lenTimer.observeField("fire", "onLenTimer")
    m.message = m.top.findNode("message")
    m.details = m.top.findNode("details")
    m.detTitle = m.top.findNode("detTitle")
    m.detSub = m.top.findNode("detSub")
    m.detMeta = m.top.findNode("detMeta")
    m.detDesc = m.top.findNode("detDesc")

    m.list.observeField("itemFocused", "onItemFocused")
    m.detImage = m.top.findNode("detImage")
    m.detText = m.top.findNode("detText")
    m.imageTimer = m.top.findNode("imageTimer")
    m.imageTimer.observeField("fire", "onImageTimer")
    m.imgWant = ""      ' image wanted for the focused recording
    m.imgShown = ""
    m.imgFailed = {}
    m.tmdbOn = false
    m.tmdbKey = ""
    m.imgTask = invalid
    ' while a held key scrolls the list, itemFocused only changes when it
    ' stops; currFocusRow follows the scroll, so the scroll bar can too
    if m.list.hasField("currFocusRow") then m.list.observeField("currFocusRow", "onFocusRowMoving")
    m.list.observeField("itemSelected", "onItemSelected")

    m.header = m.top.findNode("header")
    m.scrollBar = m.top.findNode("scrollBar")
    m.scrollThumb = m.top.findNode("scrollThumb")
    m.scrollTrackHeight = 830
    m.visibleRows = m.list.numRows
    m.topIndex = 0
    m.focusTarget = m.list
    m.menuSel = 0
    m.task = invalid
    m.allRecs = []
    m.searchText = ""
    m.sortMode = regRead("tvh_config", "sort", "newest")
    m.details.visible = false
    m.az = m.top.findNode("az")
    m.inLetters = false
    m.letterIdx = -1
end sub

' ---------- Public ----------

function activate(params as dynamic) as dynamic
    k = getConfig().tmdbKey.Trim()
    if k <> m.tmdbKey then m.imgFailed = {}   ' a new key may find more
    m.tmdbKey = k
    m.tmdbOn = k <> ""
    ' always up to date on entry; after that tvheadend's push messages (or,
    ' without them, a reload each minute) keep it so
    refreshPositions()
    m.lenTries = 0
    loadRecordings()
    startWatching()
    m.inLetters = false
    m.list.setFocus(true)
    setListHint()
    return true
end function

' ---------- Keeping the list current (see common/watch.brs) ----------

sub reloadList()
    loadRecordings()
end sub

' A recording entry changed (res: its fields, from checkEntry). It also
' changes every few seconds while it is played or recorded, so only reload
' when something shown here is different.
sub entryChecked(res as object)
    v = res.v
    st = toStr(v.sched_status)
    if st = "recording" or st = "scheduled" or st = "" then return   ' not in this list (yet)
    r = invalid
    if m.recUuids.DoesExist(res.uuid) then
        for each x in m.allRecs
            if x.uuid = res.uuid then
                r = x
                exit for
            end if
        end for
    end if
    newPos = toInt(v.playposition)
    if r = invalid or r.title <> toStr(v.disp_title) or r.fileSize <> toNum(v.filesize) then
        queueReload()   ' new here (just finished), or changed
    else if r.playPos <> newPos then
        ' only the resume point (it is being watched somewhere): update in place
        r.playPos = newPos
        content = m.list.content
        if content <> invalid then
            for i = 0 to content.getChildCount() - 1
                c = content.getChild(i)
                if c.rec.uuid = res.uuid then
                    rec = c.rec
                    rec.playPos = newPos
                    c.rec = rec
                    c.resumePos = resumePosition(rec)
                    if i = m.list.itemFocused then onItemFocused()
                    exit for
                end if
            end for
        end if
    end if
end sub

' ---------- Loading ----------

sub loadRecordings()
    if m.task <> invalid then return
    if m.list.content = invalid or m.list.content.getChildCount() = 0 then
        m.message.text = "Loading recordings..."
        m.message.visible = true
    end if
    setBusy(true)   ' spinner beside the heading; the list stays readable
    m.task = CreateObject("roSGNode", "ApiTask")
    m.task.observeField("response", "onListResponse")
    m.task.request = { action: "list", cfg: getConfig() }
    m.task.control = "RUN"
    loadDiskSpace()
end sub

' ---------- Recorded lengths (from the proxy) ----------
' The proxy measures new recordings in the background, so ask again a few
' times while some are still missing.

sub loadLengths()
    base = proxyBaseUrl(getConfig())
    if base = "" or m.lenTask <> invalid then return
    m.lenTask = CreateObject("roSGNode", "ApiTask")
    m.lenTask.observeField("response", "onLengths")
    m.lenTask.request = { action: "durations", cfg: getConfig(), base: base }
    m.lenTask.control = "RUN"
end sub

sub onLengths()
    res = m.lenTask.response
    m.lenTask = invalid
    if res = invalid or not res.ok then return
    m.lengths = res.lengths
    if applyLengths(m.allRecs) then applyView()
    if m.lengths.Count() < m.allRecs.Count() and m.lenTries < 60 then   ' about half an hour: the first full measure takes a while
        m.lenTries = m.lenTries + 1
        m.lenTimer.control = "start"
    end if
end sub

sub onLenTimer()
    if m.top.visible then loadLengths()
end sub

' Returns true if any length changed.
function applyLengths(recs as object) as boolean
    changed = false
    if m.lengths = invalid then return false
    for each r in recs
        v = m.lengths[r.uuid]
        if v <> invalid and v > 0 and r.duration <> v then
            r.duration = v
            changed = true
        end if
    end for
    return changed
end function

' ---------- Totals and storage ----------

' Total time and count of all recordings (and of the matches when searching).
sub updateTotals()
    total = 0
    for each r in m.allRecs
        total = total + r.duration
    end for
    t = "All " + m.allRecs.Count().ToStr() + " recordings: " + totalTime(total)
    if m.searchText <> "" then
        t = "All " + m.allRecs.Count().ToStr() + ": " + formatLength(total)
        found = 0
        content = m.list.content
        if content <> invalid then
            for i = 0 to content.getChildCount() - 1
                found = found + content.getChild(i).rec.duration
            end for
        end if
        n = 0
        if content <> invalid then n = content.getChildCount()
        t = "Matches " + n.ToStr() + ": " + formatLength(found) + "  " + Chr(183) + "  " + t
    end if
    m.totals.text = t
end sub

function totalTime(secs as integer) as string
    if secs <= 0 then return "0m"
    t = formatLength(secs)
    if secs >= 48 * 3600 then t = t + " (" + fmt1(secs / 86400.0) + " days)"
    return t
end function

sub onListResponse()
    res = m.task.response
    m.task = invalid
    setBusy(false)
    if not res.ok then
        m.message.text = "Could not load recordings." + Chr(10) + res.error
        m.message.visible = true
        showDialog("Connection problem", [res.error, "", "Server: " + tvhBaseUrl(getConfig())], ["Retry", "Settings", "Cancel"], onLoadErrorChoice)
        return
    end if
    m.allRecs = withoutDeleted(res.recordings)
    m.recUuids = {}
    for each r in m.allRecs
        m.recUuids[r.uuid] = true
    end for
    applyLengths(m.allRecs)   ' known ones straight away
    loadLengths()
    forgetSharedPositionCache(m.allRecs)   ' the server has caught up with these
    applyView()
end sub

' Drops recordings deleted here that the server still lists. One is
' forgotten once the server no longer lists it (or after a minute).
function withoutDeleted(recs as object) as object
    if m.deleted.Count() = 0 then return recs
    now = nowSeconds()
    seen = {}
    kept = []
    for each r in recs
        if m.deleted.DoesExist(r.uuid) and now - m.deleted[r.uuid] < 60 then
            seen[r.uuid] = true
        else
            kept.Push(r)
        end if
    end for
    for each u in m.deleted.Keys()
        if not seen.DoesExist(u) then m.deleted.Delete(u)
    end for
    return kept
end function

' ---------- Sort / search view ----------

function sortModes() as object
    return [
        { id: "newest", label: "Newest first" }
        { id: "oldest", label: "Oldest first" }
        { id: "title", label: "Title A-Z" }
        { id: "titledesc", label: "Title Z-A" }
        { id: "channel", label: "Channel" }
        { id: "longest", label: "Longest first" }
        { id: "shortest", label: "Shortest first" }
    ]
end function

function sortLabel(id as string) as string
    for each s in sortModes()
        if s.id = id then return s.label
    end for
    return "Newest first"
end function

function matchesSearch(r as object, q as string) as boolean
    for each f in [r.title, r.subtitle, r.description]   ' not the channel: "bbc" should not match everything on BBC One
        if Instr(1, LCase(f), q) > 0 then return true
    end for
    return false
end function

' Rebuilds the list from m.allRecs using the current search text and sort
' order, keeping the focused recording focused where possible.
sub applyView()
    prevUuid = ""
    node = currentNode()
    if node <> invalid then prevUuid = node.rec.uuid

    q = LCase(m.searchText.Trim())
    recs = []
    for each r in m.allRecs
        if q = "" or matchesSearch(r, q) then recs.Push(r)
    end for

    ' SortBy is stable, so sort by the tie-breaker first
    mode = m.sortMode
    if mode = "oldest" then
        recs.SortBy("start")
    else if mode = "title" or mode = "titledesc" then
        ' episodes of the same title in broadcast order (oldest first)
        words = sortIgnoreWords()
        for each r in recs
            r.sortTitle = titleSortKey(r.title, words)
        end for
        recs.SortBy("start")
        if mode = "title" then recs.SortBy("sortTitle", "i") else recs.SortBy("sortTitle", "ir")
    else if mode = "channel" then
        recs.SortBy("start", "r")
        recs.SortBy("channel", "i")
    else if mode = "longest" then
        recs.SortBy("duration", "r")
    else if mode = "shortest" then
        recs.SortBy("duration")
    else
        recs.SortBy("start", "r")
    end if

    root = CreateObject("roSGNode", "ContentNode")
    focusIdx = 0
    i = 0
    for each r in recs
        c = root.createChild("ContentNode")
        c.title = r.title
        c.addFields({ rec: r, resumePos: resumePosition(r) })
        if r.uuid = prevUuid then focusIdx = i
        i = i + 1
    end for
    m.list.content = root
    m.topIndex = 0
    updateLetterColumn(recs)
    if root.getChildCount() > 0 then m.list.jumpToItem = focusIdx
    if m.inLetters then m.letterIdx = focusIdx
    updateAfterChange()
end sub

' ---------- A-Z column (title sorts) ----------
' Left from the list moves to it (see AzColumn).

function titleSorted() as boolean
    return m.sortMode = "title" or m.sortMode = "titledesc"
end function

sub updateLetterColumn(recs as object)
    az = titleSorted()
    m.az.visible = az
    if az then
        m.list.translation = [164, 140]
        m.list.itemSize = [926, 110]
    else
        m.list.translation = [90, 140]
        m.list.itemSize = [1000, 110]
        if m.inLetters then leaveAz()
        return
    end if
    keys = []
    for each r in recs
        keys.Push(azLetter(r.sortTitle))
    end for
    m.az.callFunc("setItems", { keys: keys, desc: m.sortMode = "titledesc" })
end sub

sub enterLetters()
    if m.list.content = invalid or m.list.content.getChildCount() = 0 then return
    m.inLetters = true
    m.letterIdx = -1
    m.az.active = true
    m.az.setFocus(true)   ' keys come to this screen, not the list
    showHint(m.hint, "{up}{down}  Letter      {right}  OK  To the list      {play}  Resume / play      {back}  To the list")
end sub

sub leaveAz()
    m.inLetters = false
    m.letterIdx = -1
    m.az.active = false
    m.list.setFocus(true)
    setListHint()
end sub

' Up: the last recording under the letter above; Down: the first under the
' letter below (see AzColumn).
sub moveAz(dir as integer)
    idx = m.az.callFunc("move", { dir: dir })
    if idx < 0 then return
    m.letterIdx = idx
    m.list.jumpToItem = idx
    onItemFocused()   ' the details follow
end sub

function onAzKey(key as string) as boolean
    if key = "up" then
        moveAz(-1)
    else if key = "down" then
        moveAz(1)
    else if key = "right" or key = "OK" then
        leaveAz()
    else if key = "back" then
        return false
    else if key = "play" then
        node = currentNode()
        if node <> invalid then requestPlay(node, node.resumePos)
    else if key = "options" then
        leaveAz()
        showOptions()
    else if key = "rewind" then
        moveAz(-1)
    else if key = "fastforward" then
        moveAz(1)
    end if
    return true
end function

sub chooseSort()
    m.sortChoices = sortModes()
    labels = []
    for each s in m.sortChoices
        if s.id = m.sortMode then labels.Push(s.label + "   (current)") else labels.Push(s.label)
    end for
    sel = 0
    for i = 0 to m.sortChoices.Count() - 1
        if m.sortChoices[i].id = m.sortMode then sel = i
    end for
    showDialog("Sort recordings", [], labels, onSortChoice, sel)
end sub

sub onSortChoice(idx as integer)
    if idx < 0 or idx >= m.sortChoices.Count() then
        backToOptions()
        return
    end if
    setSortMode(m.sortChoices[idx].id)
end sub

sub setSortMode(mode as string)
    m.sortMode = mode
    regWrite("tvh_config", "sort", m.sortMode)
    applyView()
    setListHint()
end sub

' Live search: a keyboard in place of the details panel; the list filters
' as each letter is typed.
sub startSearch()
    m.searchOpen = true
    m.details.visible = false
    m.searchPanel.visible = true
    m.searchKb.text = m.searchText
    m.searchKb.setFocus(true)
    showHint(m.hint, "Matches title, episode and description      {left}  Results      {back}  Cancel search      {replay}  Delete      {play}  Space      *  Clear text")
end sub

sub onSearchTyped()
    if not m.searchOpen then return
    m.searchTimer.control = "stop"
    m.searchTimer.control = "start"   ' wait for a short pause in typing
end sub

sub onSearchTimer()
    text = m.searchKb.text.Trim()
    if text = m.searchText then return
    m.searchText = text
    m.list.jumpToItem = 0
    applyView()
end sub

' Left from the keyboard: look at the results. The keyboard stays on
' screen (in place of the details) until the search ends.
sub endSearchEntry()
    m.searchTimer.control = "stop"
    onSearchTimer()
    m.searchOpen = false
    if m.searchText = "" then
        cancelSearch()
        return
    end if
    setListHint()
    m.list.setFocus(true)
    onItemFocused()
end sub

' Back (from the keyboard or the results): end the search.
sub cancelSearch()
    m.searchTimer.control = "stop"
    m.searchOpen = false
    m.searchKb.text = ""
    m.searchPanel.visible = false
    m.details.visible = true
    m.list.setFocus(true)
    if m.searchText <> "" then
        clearSearch()
    else
        setListHint()
    end if
    onItemFocused()
end sub

sub setListHint()
    if m.searchText <> "" then
        showHint(m.hint, "OK  Info and options      {play}  Resume / play      {right}  Edit search      {rew}{fwd}  Page      {back}  End search")
    else if titleSorted() then
        showHint(m.hint, "OK  Info and options      {play}  Resume / play      {left}  A-Z      {right}  Scroll info      {rew}{fwd}  Page      {back}  Home")
    else
        showHint(m.hint, m.normalHint)
    end if
end sub

sub clearSearch()
    m.searchText = ""
    applyView()
    setListHint()
end sub

sub onLoadErrorChoice(idx as integer)
    if idx = 0 then
        loadRecordings()
    else if idx = 1 then
        m.top.settingsRequest = true
    end if
end sub

sub refreshPositions()
    content = m.list.content
    if content = invalid then return
    for i = 0 to content.getChildCount() - 1
        c = content.getChild(i)
        c.resumePos = resumePosition(c.rec)
    end for
    onItemFocused()
end sub

sub updateAfterChange()
    n = 0
    if m.list.content <> invalid then n = m.list.content.getChildCount()
    total = m.allRecs.Count()
    searching = m.searchText <> ""

    if n = 0 then
        if searching then
            m.message.text = "No recordings match " + Chr(34) + m.searchText + Chr(34) + "." + Chr(10) + "Press Back to clear the search."
        else
            m.message.text = "No recordings found."
        end if
        m.message.visible = true
    else
        m.message.visible = false
    end if

    countText = "Sorted: " + sortLabel(m.sortMode)
    if searching then countText = countText + "   |   " + total.ToStr() + " in total"
    m.count.text = countText
    updateTotals()
    onItemFocused()
end sub

' ---------- Selection / details ----------

' The focused row: the list's, or while choosing a letter the one jumped to
' (an unfocused MarkupList only reports its new row once it has focus again).
function focusedIndex() as integer
    if m.inLetters and m.letterIdx >= 0 then return m.letterIdx
    return m.list.itemFocused
end function

function currentNode() as dynamic
    content = m.list.content
    if content = invalid then return invalid
    idx = focusedIndex()
    if idx < 0 or idx >= content.getChildCount() then return invalid
    return content.getChild(idx)
end function

' Heading with "x of y" and the scroll bar. MarkupList does not report which
' rows are on screen, so the visible window is tracked from focus movement:
' with floatingFocus the list only scrolls once focus reaches an edge.
sub onFocusRowMoving()
    r = m.list.currFocusRow
    if r = invalid or r < 0 then return
    updatePositionDisplay(Int(r + 0.5))
end sub

sub updatePositionDisplay(at = -1 as integer)
    n = 0
    if m.list.content <> invalid then n = m.list.content.getChildCount()
    idx = focusedIndex()
    if at >= 0 then idx = at
    if idx < 0 then idx = 0
    if idx > n - 1 then idx = n - 1

    if m.searchText <> "" then
        heading = "Search: " + Chr(34) + m.searchText + Chr(34)
    else
        heading = "Recordings"
    end if
    if n > 0 then heading = heading + "  " + Chr(183) + "  " + (idx + 1).ToStr() + " of " + n.ToStr()
    m.header.text = heading

    rows = m.visibleRows
    if n <= rows then
        m.topIndex = 0
        m.scrollBar.visible = false
        return
    end if
    if idx < m.topIndex then m.topIndex = idx
    if idx > m.topIndex + rows - 1 then m.topIndex = idx - rows + 1
    if m.topIndex > n - rows then m.topIndex = n - rows
    if m.topIndex < 0 then m.topIndex = 0

    trackH = m.scrollTrackHeight
    thumbH = trackH * rows / n
    if thumbH < 40 then thumbH = 40
    m.scrollThumb.height = thumbH
    m.scrollThumb.translation = [0, (trackH - thumbH) * m.topIndex / (n - rows)]
    m.scrollBar.visible = true
end sub

sub onItemFocused()
    updatePositionDisplay()
    m.az.index = focusedIndex()
    node = currentNode()
    if node = invalid then
        m.details.visible = false
        return
    end if
    r = node.rec
    m.details.visible = not m.searchPanel.visible   ' the keyboard has the space while searching
    m.detTitle.text = fullTitle(r.title, r.description)
    m.detSub.text = r.subtitle
    ' no gap when there is no episode name (the layout spaces hidden items too)
    hasSub = m.detSub.getParent() <> invalid
    if r.subtitle = "" and hasSub then
        m.detText.removeChild(m.detSub)
    else if r.subtitle <> "" and not hasSub then
        m.detText.insertChild(m.detSub, 1)
    end if
    meta = []
    if r.channel <> "" then meta.Push(r.channel)
    d = formatDate(r.start)
    if d <> "" then meta.Push(d)
    line = formatLength(r.duration)
    if r.schedDuration <> invalid and r.schedDuration - r.duration > 120 then line = line + " (of " + formatLength(r.schedDuration) + " scheduled)"
    if r.sizeText <> "" then
        if line <> "" then line = line + "  -  "
        line = line + r.sizeText
    end if
    if line <> "" then meta.Push(line)
    if node.resumePos > 0 then meta.Push("Stopped at " + formatDuration(node.resumePos))
    m.detMeta.text = meta.Join(Chr(10))
    m.detDesc.text = descLines(r.title, r.description).Join(Chr(10))
    scrollDetails(0)
    showRecordingImage(r)
end sub

' ---------- Recording picture ----------

' Room is made for the picture as soon as a recording with one is focused
' (so the text does not jump); it is fetched once focus rests on it.
' The picture: tvheadend's own, else (with a key in Settings) one from TMDB.
' The text only moves down once a picture has arrived.
sub showRecordingImage(r as object)
    src = r.image
    if src = invalid then src = ""
    if src = "" and m.tmdbOn then src = tmdbSource(r)
    if m.imgFailed.DoesExist(src) then src = ""
    m.imgWant = src
    if src <> "" and src = m.imgShown then
        imageLayout(true)
        return
    end if
    imageLayout(false)
    if src <> "" then
        m.imageTimer.control = "stop"
        m.imageTimer.control = "start"
    end if
end sub

' The picture, or an empty frame in its place.
sub imageLayout(withImage as boolean)
    m.detImage.visible = withImage
    m.detPlace.visible = not withImage
    m.detPlaceIcon.visible = not withImage
end sub

' ---------- Scrolling the details ----------

function detailsOverflow() as integer
    h = m.detText.boundingRect().height
    view = 410   ' the height of detClip's clippingRect
    if h <= view then return 0
    return Int(h - view)
end function

' delta: pixels (+ down), or 0 to go back to the top.
sub scrollDetails(delta as integer)
    over = detailsOverflow()
    if delta = 0 then m.detScroll = 0 else m.detScroll = m.detScroll + delta
    if m.detScroll > over then m.detScroll = over
    if m.detScroll < 0 then m.detScroll = 0
    m.detText.translation = [0, -m.detScroll]
    view = 410   ' the height of detClip's clippingRect
    m.detTrack.visible = over > 0
    m.detThumb.visible = over > 0
    if over > 0 then
        total = view + over
        th = Int(view * view / total)
        if th < 30 then th = 30
        m.detThumb.height = th
        m.detThumb.translation = [642, 250 + Int((view - th) * m.detScroll / over)]
    end if
end sub

' "tmdb:<year>|<title>": Freeview films start their description "(2022) ...".
' Drops "New: " and a "..." where the guide cut the title short.
function tmdbSource(r as object) as string
    t = r.title.Trim()
    if LCase(Left(t, 5)) = "new: " then t = Mid(t, 6).Trim()
    if Right(t, 3) = "..." then t = Left(t, Len(t) - 3).Trim()
    if Right(t, 1) = Chr(8230) then t = Left(t, Len(t) - 1).Trim()
    if t = "" then return ""
    year = ""
    d = r.description
    if d <> invalid and Len(d) >= 6 and Left(d, 1) = "(" and Mid(d, 6, 1) = ")" then
        y = Mid(d, 2, 4)
        if y.ToInt() > 1900 and y.ToInt() < 2100 then year = y
    end if
    if year = "" and d <> invalid then   ' the BBC's "... [2002]"
        mt = CreateObject("roRegex", "\[(\d{4})\]", "").Match(d)
        if mt.Count() > 1 and mt[1].ToInt() > 1900 then year = mt[1]
    end if
    return "tmdb:" + year + "|" + t
end function

sub onImageTimer()
    if m.imgWant = "" or m.imgTask <> invalid then return   ' one at a time
    m.imgTask = CreateObject("roSGNode", "ApiTask")
    m.imgTask.observeField("response", "onImageResponse")
    m.imgTask.request = { action: "image", cfg: getConfig(), src: m.imgWant }
    m.imgTask.control = "RUN"
end sub

sub onImageResponse()
    res = m.imgTask.response
    m.imgTask = invalid
    if res = invalid then return
    if res.ok then
        if res.src = m.imgWant then
            m.detImage.uri = res.path
            m.imgShown = res.src
            imageLayout(true)
        end if
    else
        m.imgFailed[res.src] = true
        node = currentNode()
        if res.src = m.imgWant and node <> invalid then showRecordingImage(node.rec)
    end if
    ' focus moved on while this one loaded
    if m.imgWant <> "" and m.imgWant <> m.imgShown and not m.imgFailed.DoesExist(m.imgWant) then onImageTimer()
end sub

' OK on a recording opens the options menu (Play/Resume is its first item)
sub onItemSelected()
    showOptions()
end sub

' ---------- Playback ----------

sub requestPlay(node as object, start as integer)
    m.top.playRequest = { rec: node.rec, start: start }
end sub

' ---------- Options menu ----------

sub showOptions(sel = 0 as integer)
    node = currentNode()
    m.actionNode = node
    labels = []
    m.menuActions = []
    title = "Options"
    msg = []
    if node <> invalid then
        title = node.rec.title
        msg = buildInfoLines(node.rec, node.resumePos)
        if node.resumePos > 0 then
            labels.Push("Resume from " + formatDuration(node.resumePos))
            m.menuActions.Push("resume")
            labels.Push("Play from beginning")
            m.menuActions.Push("start")
        else
            labels.Push("Play")
            m.menuActions.Push("start")
        end if
        if node.resumePos > 0 then
            labels.Push("Mark as not played")
            m.menuActions.Push("unplayed")
        end if
    end if
    labels.Push("Sort: " + sortLabel(m.sortMode))
    m.menuActions.Push("sort")
    if node <> invalid then
        labels.Push("Media info")
        m.menuActions.Push("mediainfo")
    end if
    labels.Push("Search...")
    m.menuActions.Push("search")
    if m.searchText <> "" then
        labels.Push("Clear search")
        m.menuActions.Push("clearsearch")
    end if
    if node <> invalid then
        labels.Push("Delete recording")
        m.menuActions.Push("delete")
    end if
    showDialog(title, msg, labels, onMenuChoice, sel)
end sub

sub onMenuChoice(idx as integer)
    if idx < 0 or idx >= m.menuActions.Count() then return
    m.menuSel = idx
    runAction(m.menuActions[idx], m.actionNode)
end sub

' Cancelled a sub-menu: back to the options menu, on the item that opened it.
sub onMediaInfoClosed(idx as integer)
    backToOptions()
end sub

sub backToOptions()
    showOptions(m.menuSel)
end sub

sub runAction(action as string, node as dynamic)
    if action = "search" then
        startSearch()
    else if action = "clearsearch" then
        clearSearch()
    else if action = "sort" then
        chooseSort()
    else if action = "timers" or action = "epg" then
        m.top.navigate = action
    else if node = invalid then
        return
    else if action = "resume" then
        requestPlay(node, node.resumePos)
    else if action = "start" then
        requestPlay(node, 0)
    else if action = "delete" then
        confirmDelete(node)
    else if action = "unplayed" then
        clearPosition(node.rec.uuid)   ' forget the resume point
        node.resumePos = 0
        onItemFocused()
    else if action = "mediainfo" then
        showDialog("Media info  -  " + node.rec.title, mediaInfoLines(node.rec), [], onMediaInfoClosed)
    end if
end sub

' ---------- Delete ----------

sub confirmDelete(node as object)
    m.actionNode = node
    showDialog("Delete recording?", [node.rec.title, "", "The recording and its file will be removed from the server. This cannot be undone."], ["Delete", "Cancel"], onDeleteConfirm, 1)
end sub

sub onDeleteConfirm(idx as integer)
    if idx <> 0 or m.actionNode = invalid then
        backToOptions()
        return
    end if
    m.deleteTask = CreateObject("roSGNode", "ApiTask")
    m.deleteTask.observeField("response", "onDeleteResponse")
    m.deleteTask.request = { action: "delete", cfg: getConfig(), uuid: m.actionNode.rec.uuid }
    m.deleteTask.control = "RUN"
end sub

sub onDeleteResponse()
    res = m.deleteTask.response
    m.deleteTask = invalid
    if not res.ok then
        showDialog("Delete failed", [res.error], ["OK"], invalid)
        return
    end if
    m.deleted[res.uuid] = nowSeconds()
    loadDiskSpace()   ' space was freed
    clearPosition(res.uuid)
    for i = 0 to m.allRecs.Count() - 1
        if m.allRecs[i].uuid = res.uuid then
            m.allRecs.Delete(i)
            exit for
        end if
    end for
    content = m.list.content
    if content <> invalid then
        for i = 0 to content.getChildCount() - 1
            if content.getChild(i).rec.uuid = res.uuid then
                content.removeChildIndex(i)
                exit for
            end if
        end for
    end if
    updateAfterChange()
end sub

' ---------- Keys ----------

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if musicPlayKey(key) then return true
    if m.inLetters and onAzKey(key) return true
    if m.searchOpen then
        ' keys the keyboard did not use (Left arrives from its left edge)
        if key = "back" then
            cancelSearch()
        else if key = "left" then
            endSearchEntry()
        else if key = "options" then
            m.searchKb.text = ""
        end if
        return true
    end if
    if key = "options" then
        showOptions()
        return true
    else if key = "OK" and currentNode() = invalid then
        showOptions()   ' nothing listed (the list reports nothing): sort, search
        return true
    else if key = "play" then
        node = currentNode()
        if node <> invalid then requestPlay(node, node.resumePos)
        return true
    else if key = "right" then
        if m.searchPanel.visible then
            startSearch()   ' back to the keyboard
        else
            scrollDetails(300)
        end if
        return true
    else if key = "left" then
        if m.searchPanel.visible then return true
        if m.detScroll > 0 or not titleSorted() then
            scrollDetails(-300)   ' back up the info first
        else
            enterLetters()
        end if
        return true
    else if key = "rewind" then
        listPage(m.list, -1, m.visibleRows)
        return true
    else if key = "fastforward" then
        listPage(m.list, 1, m.visibleRows)
        return true
    else if key = "up" or key = "down" then
        return listWrapKey(m.list, key)
    else if key = "back" then
        if m.searchText <> "" or m.searchPanel.visible then
            cancelSearch()
        else
            m.top.exitRequest = true   ' back to the home menu
        end if
        return true
    end if
    return false
end function

' The leading words the title sort skips (Settings), lower case.
function sortIgnoreWords() as object
    words = []
    for each w in getConfig().sortIgnore.Split(",")
        w = LCase(w.Trim())
        if w <> "" then words.Push(w)
    end for
    return words
end function

' Title used for A-Z sorting, lower case, without one leading ignored word
' (e.g. "The Finish Line" sorts as "finish line").
function titleSortKey(title as string, words as object) as string
    t = LCase(title.Trim())
    for each w in words
        n = Len(w)
        if Len(t) > n + 1 and Left(t, n + 1) = w + " " then
            return Mid(t, n + 2).Trim()
        end if
    end for
    return t
end function
