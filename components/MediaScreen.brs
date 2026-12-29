' Video and Music from a DLNA media server (see DlnaTask). Folders are shown
' as the server serves them; OK opens a folder, plays a video (in the
' player) or opens a track's menu (Play plays it, followed by the rest of
' the folder). Music keeps playing after leaving (until other playback
' starts or it is stopped from the menu: OK held, or *). The menu, and a
' track's OK menu, search the folder's titles. Rewind/Fast Fwd page the list; in the full-screen controls they
' scan. On the playing track, OK opens the full-screen controls and
' Left/Right go to the previous/next track. The playlist view edits the queue.
' Instant Replay goes to the playing track from anywhere in Music.

sub init()
    m.list = m.top.findNode("list")
    m.list.observeField("itemFocused", "onItemFocused")
    m.list.observeField("itemSelected", "onItemSelected")
    m.heading = m.top.findNode("heading")
    m.count = m.top.findNode("count")
    m.message = m.top.findNode("message")
    m.hint = m.top.findNode("hint")
    m.art = m.top.findNode("art")
    m.thumb = m.top.findNode("thumb")
    m.thumb.observeField("loadStatus", "onThumbStatus")
    m.thumbTimer = m.top.findNode("thumbTimer")
    m.thumbTimer.observeField("fire", "onThumbTimer")
    m.thumbWant = ""
    m.artPlace = m.top.findNode("artPlace")
    m.artIcon = m.top.findNode("artIcon")
    m.detTitle = m.top.findNode("detTitle")
    m.detMeta = m.top.findNode("detMeta")
    m.nowPlaying = m.top.findNode("nowPlaying")
    m.npState = m.top.findNode("npState")
    m.npTitle = m.top.findNode("npTitle")
    m.npArtist = m.top.findNode("npArtist")
    m.npFill = m.top.findNode("npFill")
    m.npTime = m.top.findNode("npTime")
    m.audio = m.top.findNode("audio")
    m.audio.notificationInterval = 1
    m.audio.observeField("state", "onAudioState")
    m.audio.observeField("position", "onAudioPosition")
    m.audio.observeField("contentIndex", "onAudioIndex")
    m.global.observeField("musicCommand", "onMusicCommand")
    m.mode = "music"
    m.server = invalid
    m.stack = []        ' folders opened: { id, title, focus }
    m.items = []        ' the current folder's items
    m.total = 0
    m.task = invalid
    m.details = m.top.findNode("details")
    m.searchPanel = m.top.findNode("searchPanel")
    m.searchKb = m.top.findNode("searchKb")
    m.searchKb.observeField("text", "onSearchTyped")
    m.searchTimer = m.top.findNode("searchTimer")
    m.searchTimer.observeField("fire", "onSearchTimer")
    m.holdTimer = m.top.findNode("holdTimer")   ' OK held down: the menu (see onItemSelected)
    m.holdTimer.observeField("fire", "onHoldTimer")
    m.okPending = -1    ' the row OK went down on, until it comes up or is held
    m.rowTimer = m.top.findNode("rowTimer")   ' builds the rows of a large folder a batch at a time
    m.rowTimer.observeField("fire", "onRowTimer")
    m.scanTimer = m.top.findNode("scanTimer")   ' rewind / fast forward in the music controls
    m.scanTimer.observeField("fire", "onScanTick")
    m.scanSpeed = 0     ' seconds of music per second while scanning; 0 = not scanning
    m.selectPlay = false   ' a track chosen with Play (plays it) rather than OK (its menu)
    m.posUrl = ""       ' the track whose place is being kept (see noteMusicPos)
    m.posSecs = 0
    m.posDur = 0
    m.posSaved = -100
    m.searchOpen = false   ' the keyboard has the keys
    m.searchText = ""      ' the filter in force
    m.searchGen = 0
    m.fullContent = invalid
    m.allItems = []
    m.sortedHere = false
    m.savedStacks = {}     ' mode -> the folders it was in, when left for the other mode
    m.idleReturn = false   ' the player was opened when idle: Back goes back (see idleBack)
    m.idleStack = invalid
    initSortTables()
    m.detailTask = invalid
    m.liteFolder = false
    m.rowsBuilt = 0
    m.selectWant = -1
    m.detailFailed = {}
    m.playlist = []     ' tracks playing: items
    m.playOrder = []    ' the same tracks in the folder's order (m.playlist may be shuffled)
    m.playFolder = []   ' the folder stack they were played from
    m.pendingUrl = ""   ' after opening a folder: focus this track
    m.seekOnPlay = 0
    m.gatherTask = invalid
    m.playingUrl = ""
    m.pendingFocus = -1
    m.gapless = false        ' playing one joined stream from the proxy (see startStream)
    m.gaplessBroken = false  ' the proxy failed at it: use the Roku's playlist
    m.ownJump = false        ' the next focus change is this screen's own doing
    m.prevFocus = -1
    m.followSkip = false
    m.step = 30
    m.overlay = m.top.findNode("overlay")
    m.ovArt = m.top.findNode("ovArt")
    m.ovState = m.top.findNode("ovState")
    m.ovTitle = m.top.findNode("ovTitle")
    m.ovArtist = m.top.findNode("ovArtist")
    m.ovAlbum = m.top.findNode("ovAlbum")
    m.ovNext = m.top.findNode("ovNext")
    m.ovFill = m.top.findNode("ovFill")
    m.ovPos = m.top.findNode("ovPos")
    m.ovDur = m.top.findNode("ovDur")
    m.ovButtons = m.top.findNode("ovButtons")
    m.ovLabel = m.top.findNode("ovLabel")
    m.ovOpen = false
    m.ovPending = false   ' open the full-screen player once a track is playing
    m.nextQid = 1         ' queue entries' ids (see queueEntry)
    m.qidCache = -1
    m.srcQ = []
    m.srcJ = -1
    m.srcStarting = false
    m.srcStale = false
    m.lastPlIdx = 0
    m.scanQ = invalid     ' while rewind / fast forward plays through the proxy: the entry's qid
    m.pauseOnPlay = false
    m.plView = m.top.findNode("plView")
    m.plList = m.top.findNode("plList")
    m.plList.observeField("itemSelected", "onPlaylistSelected")
    m.plCount = m.top.findNode("plCount")
    m.plRowTimer = m.top.findNode("plRowTimer")
    m.plRowTimer.observeField("fire", "onPlRowTimer")
    m.plOpen = false
    m.plMoving = -1
    m.plRows = 0
    m.plBadged = []
    m.liteTasks = []
    m.focusTarget = m.list
    m.az = m.top.findNode("az")
    m.inAz = false
    m.azIdx = -1
    m.rowW = 1000
end sub

' ---------- Public ----------

function activate(params as dynamic) as dynamic
    newMode = params.mode
    server = params.server
    same = m.server <> invalid and m.server.control = server.control and m.mode = newMode
    if not same and m.server <> invalid and m.stack.Count() > 0 then
        ' kept, for going back to it (see restore)
        m.stack.Peek().focus = focusIndex()
        m.savedStacks[m.mode] = { control: m.server.control, stack: copyStack(m.stack) }
    end if
    m.idleReturn = false
    m.idleStack = invalid
    m.server = server
    m.mode = newMode
    m.step = getConfig().skipFwd.ToInt()
    if m.step <= 0 then m.step = 30
    closeOverlay()
    if m.mode = "video" then
        m.artIcon.uri = "pkg:/images/home_video.png"
    else
        m.artIcon.uri = "pkg:/images/home_music.png"
    end if
    saved = m.savedStacks[m.mode]
    if params.restore = true and not same and saved <> invalid and saved.control = server.control then
        m.stack = copyStack(saved.stack)   ' back to the folder it was on
        openFolder()
    else if not same or m.stack.Count() = 0 then
        rootId = server.music
        title = "Music"
        if m.mode = "video" then
            rootId = server.video
            title = "Video"
        end if
        m.stack = [{ id: rootId, title: title, focus: 0 }]
        openFolder()
    else if params.fromPlayer = true then
        refreshRows()   ' back from the player
    else
        ' back from the home menu: the same folder, reloaded
        m.stack.Peek().focus = focusIndex()
        openFolder()
    end if
    showNowPlaying()
    showHints()
    m.list.setFocus(true)
    return true
end function

' ---------- Loading a folder (in pages, so long ones show at once) ----------
' The first page (100) comes with full details and shows at once. A large
' folder (over 600, e.g. All Music) then comes as titles only, in big pages,
' which is much quicker; the details of the rows around the focus are
' fetched as they are looked at (see requestDetail). The rest of the rows
' are added in one go when the folder has loaded (or after a few seconds,
' for a slow server), so the list stays quick to move around meanwhile.

sub openFolder()
    top = m.stack.Peek()
    m.pendingFocus = top.focus   ' applied once that far has loaded
    resetSearch()
    m.items = []
    m.allItems = m.items   ' the same array, except while searching
    m.total = 0
    m.complete = false
    m.liteFolder = false
    m.sortedHere = false
    m.holdRows = false   ' (rows not shown until the folder is complete and sorted)
    m.bySi = {}        ' server index (as a string) -> item
    m.rowsBuilt = 0    ' items with a row in the list (m.items[0 .. rowsBuilt-1])
    m.rowTimer.control = "stop"
    m.loadClock = CreateObject("roTimespan")
    cancelDetail()
    cancelLitePages()
    m.prevFocus = -1
    m.followSkip = false
    if m.inAz then leaveAz()
    m.list.content = CreateObject("roSGNode", "ContentNode")
    m.message.text = "Loading..."
    m.message.visible = true
    showHeading()
    showHints()
    clearDetails()
    loadPage(0)
end sub

sub loadPage(start as integer)
    if m.task <> invalid then m.task.unobserveField("response")
    m.task = CreateObject("roSGNode", "DlnaTask")
    m.task.observeField("response", "onPage")
    count = 100
    lite = false
    if start > 0 then
        count = 500
        if m.liteFolder then
            count = 2000
            lite = true
        end if
    end if
    m.task.request = { action: "browse", control: m.server.control, id: m.stack.Peek().id, start: start, count: count, lite: lite }
    m.task.control = "RUN"
end sub

sub onPage(evt as object)
    if m.task = invalid or not m.task.isSameNode(evt.getRoSGNode()) then return
    res = m.task.response
    m.task = invalid
    if res = invalid then return
    if res.id <> m.stack.Peek().id then return   ' left that folder meanwhile
    if not res.ok then
        m.message.text = "Could not open this folder." + Chr(10) + res.error
        m.message.visible = true
        return
    end if
    ' A folder holding just one folder (e.g. MiniDLNA's Folders > video when it
    ' has several media folders): open that one in its place, so Back skips
    ' the whole chain. The heading still shows the path.
    if res.start = 0 and res.total = 1 and res.items.Count() = 1 and res.items[0].kind = "folder" then
        child = res.items[0]
        top = m.stack.Peek()
        top.id = child.id
        top.title = top.title + "  " + Chr(8250) + "  " + child.title
        top.focus = 0
        openFolder()
        return
    end if
    m.total = res.total
    if res.start = 0 and m.total > 600 then m.liteFolder = true
    addItems(res)
    got = res.start + res.items.Count()
    first = res.start = 0
    if first and m.liteFolder and got < m.total then
        ' a large folder: the rest of the titles at once, in parallel, with
        ' "Loading" meanwhile (the list would be sorted again at the end)
        startLitePages(got)
        return
    end if
    m.complete = res.items.Count() = 0 or got >= m.total
    pageDone(first)
    if not m.complete then loadPage(got)
end sub

sub addItems(res as object)
    for k = 0 to res.items.Count() - 1
        it = res.items[k]
        if it.kind <> "image" and it.kind <> "other" then
            it.si = res.start + k
            it.lite = res.lite
            it.row = -1
            m.items.Push(it)
            m.bySi[it.si.ToStr()] = it
        end if
    end for
end sub

' ---------- A large folder's titles: four requests at once ----------

sub startLitePages(from as integer)
    cancelLitePages()
    m.litePages = {}
    m.liteGot = from
    n = m.total - from
    size = Int((n + 3) / 4)
    if size < 500 then size = 500
    st = from
    while st < m.total
        cnt = size
        if st + cnt > m.total then cnt = m.total - st
        t = CreateObject("roSGNode", "DlnaTask")
        t.observeField("response", "onLitePage")
        t.request = { action: "browse", control: m.server.control, id: m.stack.Peek().id, start: st, count: cnt, lite: true }
        t.control = "RUN"
        m.liteTasks.Push(t)
        st = st + cnt
    end while
    m.liteLeft = m.liteTasks.Count()
    showLiteProgress()
end sub

sub cancelLitePages()
    for each t in m.liteTasks
        t.unobserveField("response")
    end for
    m.liteTasks = []
end sub

sub showLiteProgress()
    m.message.text = "Loading " + m.stack.Peek().title + "...   " + m.liteGot.ToStr() + " of " + m.total.ToStr()
    m.message.visible = true
end sub

sub onLitePage(evt as object)
    t = evt.getRoSGNode()
    k = -1
    for i = 0 to m.liteTasks.Count() - 1
        if m.liteTasks[i].isSameNode(t) then k = i
    end for
    if k < 0 then return
    t.unobserveField("response")
    res = t.response
    if res = invalid or res.id <> m.stack.Peek().id then return
    if not res.ok then
        cancelLitePages()
        m.message.text = "Could not open this folder." + Chr(10) + res.error
        m.message.visible = true
        return
    end if
    m.litePages[res.start.ToStr()] = res
    m.liteGot = m.liteGot + res.items.Count()
    m.liteLeft = m.liteLeft - 1
    if m.liteLeft > 0 then
        showLiteProgress()
        return
    end if
    ' all here: in the server's order
    starts = []
    for each key in m.litePages
        starts.Push(key.ToInt())
    end for
    starts.Sort()
    for each st in starts
        addItems(m.litePages[st.ToStr()])
    end for
    m.litePages = {}
    cancelLitePages()
    m.complete = true
    pageDone(true)
end sub

' After a page (first: the first) has been added to m.items.
sub pageDone(first as boolean)
    if first and not m.complete and inTitleOrder() then
        ' a folder listed by title, to be sorted again here once complete:
        ' "Loading" until then, so the list is only ever seen sorted
        m.holdRows = true
        showHeading()
        return
    end if
    if m.holdRows and m.complete then
        m.holdRows = false
        first = true   ' (its first rows)
    end if
    if m.complete and inTitleOrder() then
        ' sorted here: the rows already shown are made again in the new order,
        ' on the same item
        keep = invalid
        if m.rowsBuilt > 0 and focusIndex() > 0 then keep = focusedItem()
        sortItems()
        if m.rowsBuilt > 0 then
            m.list.content = CreateObject("roSGNode", "ContentNode")
            m.rowsBuilt = 0
            addRows()
            if keep <> invalid and m.pendingFocus <= 0 then
                for i = 0 to m.items.Count() - 1
                    if m.items[i].si = keep.si then
                        m.pendingFocus = i
                        exit for
                    end if
                end for
            end if
        end if
    end if
    if first or m.complete or m.loadClock.TotalMilliseconds() > 3000 then addRows()
    if first then
        m.message.visible = m.items.Count() = 0 and m.complete
        if m.message.visible then m.message.text = "Nothing here."
        onItemFocused()
    end if
    if m.complete then
        if m.items.Count() = 0 then
            m.message.text = "Nothing here."
            m.message.visible = true
        end if
        updateAz()
        requestDetail()
    else if first then
        updateAz()
    end if
    if m.pendingUrl <> "" and m.complete then
        i = listIndexOfUrl(m.pendingUrl)
        if i >= 0 then
            m.pendingUrl = ""
            m.pendingFocus = i
        end if
    end if
    applyPendingFocus()
    showHeading()
end sub

' Once the folder has loaded: move to the row it is to open on (the one
' it was left on, or the playing track) when that row has been built.
sub applyPendingFocus()
    if m.complete and m.pendingFocus > 0 and m.pendingFocus < m.rowsBuilt then
        m.ownJump = true
        m.list.jumpToItem = m.pendingFocus
        m.pendingFocus = -1
    end if
end sub

' A folder the server lists by title, sorted again here: leading
' punctuation (quotes, brackets...) is ignored, so "Godfather..." sorts
' under G, and titles that do not then start with a letter (digits,
' symbols such as x or /) come first, under # in the A-Z column. The server
' sorts on the raw text, putting punctuation first and some symbols last.
sub sortItems()
    for each it in m.items
        it.sk = sortKey(it.title)
    end for
    m.items.SortBy("sk")
    for i = 0 to m.items.Count() - 1
        m.items[i].row = -1
    end for
    m.sortedHere = true
end sub

' "1" + the title from its first letter or digit, lower case, for one that
' then starts with a letter (an accented one counts as its plain letter);
' "0" + it for any other.
function sortKey(title as string) as string
    s = LCase(title.Trim())
    n = Len(s)
    i = 1
    while i <= n
        c = Mid(s, i, 1)
        a = Asc(c)
        if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") then exit while
        if a >= 192 and a <= 255 and a <> 215 and a <> 247 then exit while   ' accented letters
        if a >= 128 and not m.sortPunct.DoesExist(a.ToStr()) then exit while   ' other letters and symbols
        i = i + 1   ' punctuation, space, quotes, brackets
    end while
    if i > n then return "0" + s
    rest = Mid(s, i)
    c = Left(rest, 1)
    base = m.sortFold[Asc(c).ToStr()]
    if base <> invalid then return "1" + base + Mid(rest, 2)
    if c >= "a" and c <= "z" then return "1" + rest
    return "0" + rest
end function

sub initSortTables()
    ' punctuation beyond ASCII skipped at the start of a title
    m.sortPunct = {}
    for each a in [160, 161, 168, 171, 180, 187, 191, 8211, 8212, 8216, 8217, 8218, 8219, 8220, 8221, 8222, 8223, 8230, 8249, 8250]
        m.sortPunct[a.ToStr()] = true
    end for
    ' accented (lower case) Latin letters and their plain letter
    m.sortFold = {}
    groups = { a: [224, 225, 226, 227, 228, 229, 230], c: [231], e: [232, 233, 234, 235], i: [236, 237, 238, 239], n: [241], o: [242, 243, 244, 245, 246, 248], u: [249, 250, 251, 252], y: [253, 255], s: [223] }
    for each letter in groups
        for each a in groups[letter]
            m.sortFold[a.ToStr()] = letter
        end for
    end for
end sub

' Rows for the items that have none yet, 250 at a time: the rest follow
' from rowTimer. Thousands at once (a large folder) can run past the time
' the Roku allows one call on this thread, more so while the list is being
' scrolled, and the channel is stopped.
sub addRows()
    last = m.items.Count() - 1
    if last > m.rowsBuilt + 249 then last = m.rowsBuilt + 249
    nodes = []
    for i = m.rowsBuilt to last
        it = m.items[i]
        it.row = i
        c = CreateObject("roSGNode", "ContentNode")
        fillRow(c, it)
        nodes.Push(c)
    end for
    if nodes.Count() > 0 then m.list.content.appendChildren(nodes)
    m.rowsBuilt = last + 1
    if m.rowsBuilt < m.items.Count() then m.rowTimer.control = "start"
end sub

sub onRowTimer()
    if m.searchText <> "" then return   ' (cannot happen: search waits for all the rows)
    addRows()
    applyPendingFocus()
    showHeading()
end sub

' ---------- Details of a large folder, fetched as they are looked at ----------

sub cancelDetail()
    if m.detailTask <> invalid then m.detailTask.unobserveField("response")
    m.detailTask = invalid
    m.detailFailed = {}
    m.selectWant = -1   ' a row chosen before its details had arrived
    m.selectPlay = false
end sub

' Fetch the details (100 at a time, by server position) for: a chosen row
' (with, for a track, the 200 that would play after it), else the rows
' on and around the focus.
sub requestDetail()
    if not m.liteFolder or m.detailTask <> invalid then return
    n = m.rowsBuilt
    if m.selectWant >= 0 and m.selectWant < m.items.Count() then
        last = m.selectWant
        if m.items[m.selectWant].kind = "audio" then last = m.selectWant + 199
        if fetchDetailFor(m.selectWant, last, m.items.Count()) then return
        i = m.selectWant
        m.selectWant = -1
        showHeading()
        selectIndex(i)
        return
    end if
    i = focusIndex()
    if i < 0 then i = 0
    fetchDetailFor(i - 7, i + 14, n)
end sub

' Starts fetching the block holding the first row in first..last (of the
' first n) without details. False when they all have them.
function fetchDetailFor(first as integer, last as integer, n as integer) as boolean
    if first < 0 then first = 0
    if last > n - 1 then last = n - 1
    for j = first to last
        it = m.items[j]
        if it.lite then
            block = Int(it.si / 100) * 100
            if not m.detailFailed.DoesExist(block.ToStr()) then
                m.detailTask = CreateObject("roSGNode", "DlnaTask")
                m.detailTask.observeField("response", "onDetail")
                m.detailTask.request = { action: "browse", control: m.server.control, id: m.stack.Peek().id, start: block, count: 100, lite: false }
                m.detailTask.control = "RUN"
                return true
            end if
        end if
    end for
    return false
end function

sub onDetail(evt as object)
    if m.detailTask = invalid or not m.detailTask.isSameNode(evt.getRoSGNode()) then return
    res = m.detailTask.response
    m.detailTask = invalid
    if res = invalid or res.id <> m.stack.Peek().id then return
    if not res.ok then
        m.detailFailed[res.start.ToStr()] = true
    else
        content = m.list.content
        focused = focusedItem()
        refresh = false
        for k = 0 to res.items.Count() - 1
            full = res.items[k]
            it = m.bySi[(res.start + k).ToStr()]
            ' the same item at that position (the folder may have changed)
            if it <> invalid and it.lite and it.id = full.id then
                for each f in ["url", "mime", "duration", "secs", "size", "artist", "album", "art", "date", "track", "resolution", "count", "parent"]
                    it[f] = full[f]
                end for
                it.lite = false
                if m.searchText <> "" then
                    ' the full list (put back when the search ends) and the results
                    if m.fullContent <> invalid and it.row >= 0 and it.row < m.fullContent.getChildCount() then fillRow(m.fullContent.getChild(it.row), it)
                    if it.sgen = m.searchGen and it.srow < content.getChildCount() then fillRow(content.getChild(it.srow), it)
                else if it.row >= 0 and it.row < content.getChildCount() then
                    fillRow(content.getChild(it.row), it)
                end if
                if focused <> invalid and it.si = focused.si then refresh = true
            end if
        end for
        if refresh then showDetails()
    end if
    requestDetail()
end sub

sub fillRow(c as object, it as object)
    c.title = it.title
    parts = []
    badge = ""
    if it.kind = "folder" then
        if it.count = 1 then parts.Push("1 item") else if it.count > 0 then parts.Push(it.count.ToStr() + " items")
    else if it.kind = "audio" then
        if it.artist <> "" then parts.Push(it.artist)
        if it.album <> "" then parts.Push(it.album)
        if it.duration > 0 then parts.Push(formatDuration(it.duration))
        badge = playingBadge(it)
    else if it.kind = "video" then
        if it.duration > 0 then parts.Push(formatLength(it.duration))
        if it.size > 0 then parts.Push(formatSize(it.size))
        if it.date <> "" then parts.Push(Left(it.date, 10))
        p = resumePosition({ uuid: dlnaKey(it.url) })
        if p > 0 then badge = formatDuration(p)
    end if
    fields = { line2: parts.Join("  -  "), badge: badge, badgeColor: "0x2E9BFFFF", w: m.rowW }
    if c.hasField("line2") then c.setFields(fields) else c.addFields(fields)
end sub

function playingBadge(it as object) as string
    cur = currentTrack()
    if cur = invalid or cur.url <> it.url then return ""
    if m.audio.state = "paused" then return "Paused"
    return "Playing"
end function

sub refreshRows()
    content = m.list.content
    if content = invalid then return
    n = content.getChildCount()
    if n > m.items.Count() then n = m.items.Count()
    for i = 0 to n - 1
        fillRow(content.getChild(i), m.items[i])
    end for
    onItemFocused()
end sub

sub showHeading()
    names = []
    for each f in m.stack
        names.Push(f.title)
    end for
    ' the last few levels fit
    while names.Count() > 3
        names.Shift()
        names[0] = "..."
    end while
    m.heading.text = names.Join("  " + Chr(8250) + "  ")
    n = m.items.Count()
    if n = 0 and m.searchText <> "" then
        m.count.text = "No titles match " + Chr(34) + m.searchText + Chr(34)
    else if n = 0 then
        m.count.text = m.server.name
    else
        idx = focusIndex()
        if idx < 0 then idx = 0
        if m.searchText <> "" then
            m.count.text = (idx + 1).ToStr() + " of " + n.ToStr() + " matching " + Chr(34) + m.searchText + Chr(34)
        else
            m.count.text = (idx + 1).ToStr() + " of " + m.total.ToStr() + "   " + Chr(183) + "   " + m.server.name
        end if
    end if
end sub

' ---------- Details ----------

' The focused row: the list's, or while choosing a letter the one jumped to
' (an unfocused list only reports its new row once it has focus again).
function focusIndex() as integer
    if m.inAz and m.azIdx >= 0 then return m.azIdx
    i = m.list.itemFocused
    ' just after the content changed (search results, or the whole folder
    ' again) the list can still report a row from the old content
    if i >= m.items.Count() then i = 0
    return i
end function

function focusedItem() as dynamic
    i = focusIndex()
    if i < 0 or i >= m.items.Count() then return invalid
    return m.items[i]
end function

sub clearDetails()
    m.art.uri = ""
    hideThumb()
    m.detTitle.text = ""
    m.detMeta.text = ""
end sub

sub onItemFocused()
    m.prevFocus = m.list.itemFocused
    m.ownJump = false
    m.az.index = focusIndex()
    showHeading()
    showHints()
    showDetails()
    requestDetail()
end sub

sub showDetails()
    it = focusedItem()
    if it = invalid then
        clearDetails()
        return
    end if
    m.detTitle.text = it.title
    lines = []
    if it.kind = "folder" then
        if it.count = 1 then lines.Push("1 item") else if it.count > 0 then lines.Push(it.count.ToStr() + " items")
    else
        if it.artist <> "" then lines.Push(it.artist)
        if it.album <> "" then lines.Push(it.album)
        meta = []
        if it.track > 0 then meta.Push("Track " + it.track.ToStr())
        if it.duration > 0 then meta.Push(formatDuration(it.duration))
        if it.size > 0 then meta.Push(formatSize(it.size))
        if meta.Count() > 0 then lines.Push(meta.Join("  -  "))
        meta = []
        if it.resolution <> "" then meta.Push(it.resolution.Replace("x", " x "))
        if it.date <> "" then
            if it.kind = "audio" then meta.Push(Left(it.date, 4)) else meta.Push(Left(it.date, 10))
        end if
        if it.mime <> "" then meta.Push(Mid(it.mime, Instr(1, it.mime, "/") + 1).Replace("x-", ""))
        if meta.Count() > 0 then lines.Push(meta.Join("  -  "))
        if it.kind = "video" then
            p = resumePosition({ uuid: dlnaKey(it.url) })
            if p > 0 then lines.Push("Stopped at " + formatDuration(p))
        end if
    end if
    ' leave room for what is playing
    if m.nowPlaying.visible then m.detMeta.maxLines = 4 else m.detMeta.maxLines = 9
    m.detMeta.text = lines.Join(Chr(10))
    m.art.uri = it.art   ' the frame and icon show while it loads, or without one
    if it.kind = "video" and it.art = "" and it.url <> "" then
        wantThumb(it)
    else
        hideThumb()
    end if
end sub

' ---------- Video stills (from the converter proxy) ----------
' A video without a picture from the media server gets a still from about
' a tenth of the way in (5 s to 5 min), made and kept by the proxy. It is
' asked for once focus rests on the video, so scrolling does not set the
' proxy to work on every row.

sub wantThumb(it as object)
    cfg = getConfig()
    base = proxyBaseUrl(cfg)
    if base = "" then
        hideThumb()
        return
    end if
    t = 30
    if it.duration > 0 then
        t = Int(it.duration / 10)
        if t < 5 then t = 5
        if t > 300 then t = 300
    end if
    url = base + "/thumb?t=" + t.ToStr() + "&u=" + urlEscape(it.url)
    if url = m.thumbWant then return
    hideThumb()
    m.thumbWant = url
    m.thumbTimer.control = "start"
end sub

sub onThumbTimer()
    if m.thumbWant = "" then return
    cfg = getConfig()
    ' its own Poster, so the login goes only to the proxy (not to the media
    ' server the other pictures come from)
    agent = CreateObject("roHttpAgent")
    if cfg.user <> "" then agent.AddHeader("Authorization", basicAuthHeader(cfg))
    m.thumb.setHttpAgent(agent)
    m.thumb.uri = m.thumbWant
end sub

sub onThumbStatus()
    if m.thumb.loadStatus = "ready" and m.thumb.uri = m.thumbWant and m.thumbWant <> "" then
        m.thumb.visible = true
        m.artPlace.visible = false
        m.artIcon.visible = false
    end if
end sub

sub hideThumb()
    m.thumbTimer.control = "stop"
    m.thumbWant = ""
    m.thumb.visible = false
    m.thumb.uri = ""
    m.artPlace.visible = true
    m.artIcon.visible = true
end sub

' ---------- Opening and playing ----------

' The list reports OK as it goes down. Released within holdTimer's 0.6 s it
' opens / plays the row; held longer it opens the menu (* cannot: the Roku
' takes * for its own options while music is loaded).
sub onItemSelected()
    m.okPending = focusIndex()
    m.holdTimer.control = "stop"
    m.holdTimer.control = "start"
end sub

' OK released (from onKeyEvent).
sub onOkUp()
    if m.okPending < 0 then return
    m.holdTimer.control = "stop"
    idx = m.okPending
    m.okPending = -1
    m.selectPlay = false
    selectIndex(idx)
end sub

sub onHoldTimer()
    if m.okPending < 0 then return
    idx = m.okPending
    m.okPending = -1
    if not showMenu() then
        m.selectPlay = false
        selectIndex(idx)   ' no menu yet: as a short press
    end if
end sub

' OK on row idx. In a large folder, a video or track waits for its details
' (and a track for those of the tracks that would follow it).
sub selectIndex(idx as integer)
    if idx < 0 or idx >= m.items.Count() then return
    it = m.items[idx]
    if m.liteFolder and it.kind <> "folder" and not (it.kind = "audio" and isPlaying(it)) then
        last = idx
        if it.kind = "audio" then last = idx + 199
        if last > m.items.Count() - 1 then last = m.items.Count() - 1
        for j = idx to last
            if m.items[j].lite then
                m.selectWant = idx
                m.count.text = "Loading " + it.title + "..."
                requestDetail()
                return
            end if
        end for
    end if
    if it.kind = "folder" then
        if m.searchText <> "" then m.stack.Peek().focus = it.row else m.stack.Peek().focus = idx
        m.stack.Push({ id: it.id, title: it.title, focus: 0 })
        openFolder()
    else if it.kind = "video" then
        playVideo(it)
    else if it.kind = "audio" then
        if m.selectPlay then
            m.selectPlay = false
            playTracks(idx)
        else if isPlaying(it) then
            openOverlay()   ' the playing track: now playing
        else
            showTrackMenu(idx)
        end if
    end if
end sub

' ---------- A track's menu (OK) ----------

sub showTrackMenu(idx as integer)
    it = m.items[idx]
    m.menuTrack = it
    m.trackActions = []
    labels = []
    lines = []
    who = []
    if it.artist <> "" then who.Push(it.artist)
    if it.album <> "" then who.Push(it.album)
    if who.Count() > 0 then lines.Push(who.Join("  -  "))
    if it.duration > 0 then lines.Push("Length " + formatDuration(it.duration))
    if isPlaying(it) then
        if m.audio.state = "paused" then
            lines.Push("Paused at " + formatDuration(Int(trackPos())))
            labels.Push("Resume from " + formatDuration(Int(trackPos())))
        else
            lines.Push("Playing now")
            labels.Push("Show now playing")
        end if
        m.trackActions.Push("continue")
    else
        p = resumePosition({ uuid: dlnaKey(it.url) })
        if p > 0 then
            lines.Push("Stopped at " + formatDuration(p))
            labels.Push("Resume from " + formatDuration(p))
            m.trackActions.Push("resume")
        end if
    end if
    labels.Push("Play from start")
    m.trackActions.Push("start")
    if m.playlist.Count() > 0 and not isPlaying(it) then
        labels.Push("Add to playlist")
        m.trackActions.Push("add")
    end if
    if m.playlist.Count() > 0 then
        labels.Push("Show playlist")
        m.trackActions.Push("playlist")
    end if
    labels.Push("Info")
    m.trackActions.Push("info")
    if m.complete then
        labels.Push("Search titles...")
        m.trackActions.Push("search")
    end if
    showDialog(it.title, lines, labels, onTrackMenu, 0)
end sub

sub onTrackMenu(idx as integer)
    if idx < 0 or idx >= m.trackActions.Count() then return
    a = m.trackActions[idx]
    it = m.menuTrack
    if a = "continue" then
        if m.audio.state = "paused" then m.audio.control = "resume"
        openOverlay()
    else if a = "resume" then
        playTrackAt(it, resumePosition({ uuid: dlnaKey(it.url) }))
    else if a = "start" then
        clearPosition(dlnaKey(it.url))
        if isPlaying(it) then
            seekTrack(0)
            openOverlay()
        else
            playTrackAt(it, 0)
        end if
    else if a = "add" then
        addToPlaylist(it)
    else if a = "info" then
        showTrackInfo(it)
    else if a = "playlist" then
        openPlaylistView(false)
    else if a = "search" then
        startSearch()
    end if
end sub

' Play the folder from this track (as OK used to), offset seconds into it.
sub playTrackAt(it as object, offset as integer)
    i = listIndexOfUrl(it.url)
    if i < 0 then return
    playTracks(i, offset)
end sub

' After the tracks playing (in shuffle too: the order is kept as it is).
sub addToPlaylist(it as object)
    if m.playlist.Count() = 0 or it.url = "" then return
    e = queueEntry(it)
    m.playlist.Push(e)
    m.playOrder.Push(e)
    m.count.text = "Added to the playlist: " + it.title + "   (" + m.playlist.Count().ToStr() + " tracks)"
    showNowPlaying()
end sub

sub showTrackInfo(it as object)
    lines = []
    if it.artist <> "" then lines.Push("Artist:  " + it.artist)
    if it.album <> "" then lines.Push("Album:  " + it.album)
    if it.track > 0 then lines.Push("Track:  " + it.track.ToStr())
    if it.duration > 0 then lines.Push("Length:  " + formatDuration(it.duration))
    if it.date <> "" then lines.Push("Date:  " + Left(it.date, 10))
    f = mediaFormat(it.mime, it.url)
    if it.mime <> "" then f = f + "  (" + it.mime + ")"
    lines.Push("Format:  " + f)
    if it.size > 0 then lines.Push("Size:  " + formatSize(it.size))
    p = resumePosition({ uuid: dlnaKey(it.url) })
    if p > 0 and not isPlaying(it) then lines.Push("Stopped at:  " + formatDuration(p))
    lines.Push("Address:  " + it.url)
    showDialog(it.title, lines, [], invalid)
end sub

sub playVideo(it as object)
    if it.url = "" then return
    m.videoItem = it
    p = resumePosition({ uuid: dlnaKey(it.url) })
    if p > 0 then
        showDialog(it.title, ["Stopped at " + formatDuration(p) + " of " + formatDuration(it.duration)], ["Resume from " + formatDuration(p), "Play from beginning"], onResumeChoice, 0)
    else
        startVideo(0)
    end if
end sub

sub onResumeChoice(idx as integer)
    if idx < 0 then return
    p = 0
    if idx = 0 then p = resumePosition({ uuid: dlnaKey(m.videoItem.url) })
    startVideo(p)
end sub

sub startVideo(startPos as integer)
    stopMusic()
    it = m.videoItem
    rec = {
        uuid: dlnaKey(it.url)   ' resume points are kept on this Roku
        title: it.title
        subtitle: m.stack.Peek().title
        description: ""
        channel: ""
        start: 0
        duration: it.duration
        sizeText: formatSize(it.size)
        streamFormat: mediaFormat(it.mime, it.url)
        directUrl: it.url
        media: []
        image: ""
    }
    m.top.playRequest = { rec: rec, start: startPos }
end sub

' streamFormat for the Roku from the DLNA mime type (or the file name).
function mediaFormat(mime as string, url as string) as string
    t = LCase(mime)
    u = LCase(url)
    if Instr(1, t, "matroska") > 0 or Right(u, 4) = ".mkv" then return "mkv"
    if Instr(1, t, "mp2t") > 0 or t = "video/mpeg" or Right(u, 3) = ".ts" then return "ts"
    if Instr(1, t, "mpegurl") > 0 then return "hls"
    if t = "audio/mpeg" or Right(u, 4) = ".mp3" then return "mp3"
    if Instr(1, t, "flac") > 0 or Right(u, 5) = ".flac" then return "flac"
    if Instr(1, t, "wav") > 0 then return "wav"
    if Instr(1, t, "wma") > 0 then return "wma"
    return "mp4"
end function

' ---------- Music ----------
' The play queue (m.playlist) holds copies of the tracks, each with its own
' qid, so the same track can be queued twice and edits can tell entries
' apart. What the Audio node has loaded (m.srcQ: the qids of a gapless
' stream's tracks, or of the Roku's own playlist; m.srcJ: the one playing)
' is made from the queue when playing starts. Editing the queue (or turning
' shuffle on or off) does not restart it: when the loaded source moves on
' to its next track, that is checked against the queue, and if the queue
' now says another comes next, playing restarts there.

' Play the folder's tracks from the one at list index idx. (In a large
' folder: that one and the 199 after it.)
sub playTracks(idx as integer, offset = 0 as integer)
    items = []
    startAt = 0
    first = 0
    last = m.items.Count() - 1
    if m.liteFolder then
        first = idx
        if idx + 199 < last then last = idx + 199
    end if
    for i = first to last
        it = m.items[i]
        if it.kind = "audio" and it.url <> "" then
            if i = idx then startAt = items.Count()
            items.Push(it)
        end if
    end for
    startTracks(items, startAt, copyStack(m.stack), false, offset)
end sub

' Play: a folder's tracks, and those of the folders in it (e.g. an album,
' or all of an artist's albums), without opening it.
sub playFolder(it as object)
    if m.gatherTask <> invalid then m.gatherTask.unobserveField("response")
    m.gatherTask = CreateObject("roSGNode", "DlnaTask")
    m.gatherTask.observeField("response", "onGathered")
    m.gatherTask.request = { action: "gather", control: m.server.control, id: it.id, title: it.title }
    m.gatherTask.control = "RUN"
    m.count.text = "Loading " + it.title + "..."
end sub

sub onGathered(evt as object)
    if m.gatherTask = invalid or not m.gatherTask.isSameNode(evt.getRoSGNode()) then return
    res = m.gatherTask.response
    m.gatherTask = invalid
    showHeading()
    if res = invalid then return
    if not res.ok then
        showDialog(res.title, ["Could not read this folder.", res.error], ["OK"], invalid)
        return
    end if
    if res.items.Count() = 0 then
        showDialog(res.title, ["There is no music in this folder."], ["OK"], invalid)
        return
    end if
    folder = copyStack(m.stack)
    folder.Push({ id: res.id, title: res.title, focus: 0 })
    startTracks(res.items, 0, folder, true)
end sub

function queueEntry(it as object) as object
    e = {}
    e.Append(it)
    e.qid = m.nextQid
    m.nextQid = m.nextQid + 1
    return e
end function

function copyArray(a as object) as object
    out = []
    out.Append(a)
    return out
end function

' Index in the queue of the entry with this qid, or -1.
function indexOfQid(q as integer) as integer
    c = m.qidCache
    if c >= 0 and c < m.playlist.Count() then
        if m.playlist[c].qid = q then return c
    end if
    for i = 0 to m.playlist.Count() - 1
        if m.playlist[i].qid = q then
            m.qidCache = i
            return i
        end if
    end for
    return -1
end function

' Start a list of tracks at items[startAt] (in shuffle: that track first and
' the rest in random order; anyStart: a random track first).
sub startTracks(items as object, startAt as integer, folder as object, anyStart as boolean, offset = 0 as integer)
    if items.Count() = 0 then return
    endScan()
    order = []
    for each it in items
        order.Push(queueEntry(it))
    end for
    m.playOrder = order   ' the order without shuffle
    m.playFolder = folder
    first = startAt
    if shuffleOn() then
        if anyStart then first = Rnd(order.Count()) - 1
        m.playlist = shuffledFrom(order, first)
        first = 0
    else
        m.playlist = copyArray(order)
    end if
    m.qidCache = -1
    refreshPlaylistView(true)   ' (a new queue)
    m.playingUrl = m.playlist[first].url
    restartAt(first, offset)
    m.nowPlaying.visible = true
    showNowPlaying()
    refreshRows()
    showHints()
    refreshPlaylistView()
    openOverlay()   ' the now playing screen (once the track has started)
end sub

' Play the queue from entry idx, offset seconds in.
sub restartAt(idx as integer, offset as float)
    if idx < 0 or idx >= m.playlist.Count() then return
    m.seekOnPlay = 0
    m.lastPlIdx = idx
    if gaplessPossible() then
        startStream(idx, offset)
    else
        startPlaylist(idx)
        if offset > 1 then m.seekOnPlay = offset   ' once it plays
    end if
end sub

' ---------- Shuffle ----------

function shuffleOn() as boolean
    return regRead("tvh_config", "shuffle", "off") = "on"
end function

' items[first], then the others in random order.
function shuffledFrom(items as object, first as integer) as object
    rest = []
    for i = 0 to items.Count() - 1
        if i <> first then rest.Push(items[i])
    end for
    for i = rest.Count() - 1 to 1 step -1
        j = Rnd(i + 1) - 1
        t = rest[i]
        rest[i] = rest[j]
        rest[j] = t
    end for
    out = [items[first]]
    out.Append(rest)
    return out
end function

' Shuffle on or off while playing: the track playing carries on, and the
' queue after it is in the new order (playing follows it from the next
' track, see followSource).
sub toggleShuffle()
    on = not shuffleOn()
    if on then regWrite("tvh_config", "shuffle", "on") else regWrite("tvh_config", "shuffle", "off")
    cur = currentTrack()
    if cur = invalid or m.playOrder.Count() < 2 then return
    if on then
        first = 0
        for i = 0 to m.playOrder.Count() - 1
            if m.playOrder[i].qid = cur.qid then first = i
        end for
        m.playlist = shuffledFrom(m.playOrder, first)
    else
        m.playlist = copyArray(m.playOrder)
    end if
    m.qidCache = -1
    showNowPlaying()
    refreshPlaylistView(true)
end sub

' Index in the list shown of the track with this url, or -1.
function listIndexOfUrl(url as string) as integer
    for i = 0 to m.items.Count() - 1
        if m.items[i].url = url then return i
    end for
    return -1
end function

' The Roku's own playlist (a short gap between tracks): up to 300 entries
' of the queue from idx (the rest follow when it ends).
sub startPlaylist(startAt as integer)
    m.gapless = false
    root = CreateObject("roSGNode", "ContentNode")
    m.srcQ = []
    last = startAt + 299
    if last > m.playlist.Count() - 1 then last = m.playlist.Count() - 1
    for i = startAt to last
        it = m.playlist[i]
        c = root.createChild("ContentNode")
        c.url = it.url
        c.title = it.title
        c.streamFormat = mediaFormat(it.mime, it.url)
        if it.art <> "" then c.HDPosterUrl = it.art
        m.srcQ.Push(it.qid)
    end for
    m.srcJ = 0
    m.srcStarting = true   ' (until it plays, index and position may still be the last source's)
    m.srcStale = true      ' (and until it buffers, its end or error)
    m.audio.control = "stop"
    m.audio.setHttpAgent(CreateObject("roHttpAgent"))   ' no login from the proxy stream goes to the media server
    m.audio.contentIsPlaylist = true
    m.audio.content = root
    m.audio.nextContentIndex = 0
    m.audio.control = "play"
end sub

' ---------- Gapless: the tracks as one stream from the converter proxy ----------
' The Roku's audio player leaves a gap between playlist items, which breaks
' albums that run on. Through the proxy the tracks are joined into one
' FLAC stream; which track is playing follows from the position and the
' tracks' lengths (exact, from the media server). Jumps restart the stream.

function gaplessPossible() as boolean
    if m.gaplessBroken = true or proxyBaseUrl(getConfig()) = "" then return false
    if m.playlist.Count() < 2 then return false
    fmt = mediaFormat(m.playlist[0].mime, m.playlist[0].url)
    for each it in m.playlist
        if it.secs = invalid or it.secs <= 0 then return false
        if mediaFormat(it.mime, it.url) <> fmt then return false   ' one album, one format
    end for
    return true
end function

' Play from entry idx, offset seconds in, to as many following entries as
' fit in the address (the next stream carries on from there).
sub startStream(idx as integer, offset as float)
    cfg = getConfig()
    m.gapless = true
    m.segOffset = offset
    m.cum = [0.0]
    m.srcQ = []
    url = proxyBaseUrl(cfg) + "/music?start=" + Str(offset).Trim()
    total = 0.0
    for i = idx to m.playlist.Count() - 1
        part = "&u=" + urlEscape(m.playlist[i].url)
        if m.srcQ.Count() > 0 and Len(url) + Len(part) > 7000 then exit for
        url = url + part
        total = total + m.playlist[i].secs
        m.cum.Push(total)
        m.srcQ.Push(m.playlist[i].qid)
    end for
    m.srcJ = 0
    m.srcStarting = true
    m.srcStale = true
    c = CreateObject("roSGNode", "ContentNode")
    c.url = url
    c.title = m.playlist[idx].title
    c.streamFormat = "flac"
    if cfg.user <> "" then c.HttpHeaders = ["Authorization:" + basicAuthHeader(cfg)]
    m.audio.control = "stop"
    m.audio.setHttpAgent(CreateObject("roHttpAgent"))   ' see PlayerScreen's setVideoContent
    m.audio.contentIsPlaylist = false
    m.audio.content = c
    m.audio.control = "play"
end sub

function urlEscape(s as string) as string
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(s)   ' UTF-8 bytes
    safe = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"
    hex = "0123456789ABCDEF"
    out = ""
    for i = 0 to ba.Count() - 1
        b = ba[i]
        ch = Chr(b)
        if b < 128 and Instr(1, safe, ch) > 0 then
            out = out + ch
        else
            out = out + "%" + Mid(hex, (b >> 4) + 1, 1) + Mid(hex, (b and 15) + 1, 1)
        end if
    end for
    return out
end function

' Which of the loaded source's tracks the Audio node is on (-1: none).
function srcIndex() as integer
    if m.srcQ = invalid or m.srcQ.Count() = 0 then return -1
    if not m.gapless then return m.audio.contentIndex
    p = streamPos()
    j = 0
    while j + 1 < m.srcQ.Count() and p >= m.cum[j + 1]
        j = j + 1
    end while
    return j
end function

' Index (in the queue) of the entry playing, or -1.
function playIndex() as integer
    if m.scanQ <> invalid then return indexOfQid(m.scanQ)
    if m.srcQ = invalid or m.srcJ < 0 or m.srcJ >= m.srcQ.Count() then return -1
    return indexOfQid(m.srcQ[m.srcJ])
end function

' Seconds since the start of the stream's first track.
function streamPos() as float
    p = m.audio.position
    if p = invalid then p = 0
    return p + m.segOffset
end function

' Seconds into the track playing.
function trackPos() as float
    if m.scanQ <> invalid then return m.scanPos
    if not m.gapless then
        p = m.audio.position
        if p = invalid then return 0
        return p
    end if
    if m.srcJ < 0 or m.srcJ >= m.cum.Count() then return 0
    return streamPos() - m.cum[m.srcJ]
end function

' The loaded source has gone on to its next track: follow it, unless the
' queue was changed meanwhile and says another comes next. True when it
' did something.
function followSource() as boolean
    if m.scanQ <> invalid or m.srcStarting or m.playlist.Count() = 0 then return false
    j = srcIndex()
    if j < 0 or j <= m.srcJ then return false
    prevQ = m.srcQ[m.srcJ]
    m.srcJ = j
    pi = indexOfQid(prevQ)
    want = m.lastPlIdx   ' (the one before was removed: whatever took its place)
    if pi >= 0 then want = pi + 1
    if want >= m.playlist.Count() then
        stopMusic()   ' the queue ends here
        return true
    end if
    if want >= 0 and m.playlist[want].qid <> m.srcQ[j] then
        restartAt(want, 0)
        trackChanged()
        return true
    end if
    trackChanged()
    return true
end function

function copyStack(st as object) as object
    out = []
    for each f in st
        out.Push({ id: f.id, title: f.title, focus: f.focus })
    end for
    return out
end function

function currentTrack() as dynamic
    if m.playlist.Count() = 0 then return invalid
    st = m.audio.state
    if m.scanQ = invalid and (st = "stopped" or st = "none" or st = "finished") then return invalid
    i = playIndex()
    if i < 0 or i >= m.playlist.Count() then return invalid
    return m.playlist[i]
end function

' Whether this list item is the track playing (or paused).
function isPlaying(it as dynamic) as boolean
    if it = invalid or it.kind <> "audio" then return false
    cur = currentTrack()
    return cur <> invalid and cur.url = it.url
end function

function focusOnPlaying() as boolean
    return m.mode = "music" and isPlaying(focusedItem())
end function

' After a while without a key press (see MainScene): the playing track in
' the list, and the full-screen player over it (listOnly: just the list).
function showPlaying(params as dynamic) as dynamic
    if m.playlist.Count() = 0 then return false
    if m.ovOpen or m.plOpen then return true
    if params.idle = true then
        ' Back from the player goes back to where it was: this list (stay)
        ' or the screen before (see MainScene)
        m.idleReturn = true
        m.idleStack = invalid
        if params.stay = true and m.stack.Count() > 0 then
            m.stack.Peek().focus = focusIndex()
            m.idleStack = copyStack(m.stack)
        end if
    end if
    goToPlaying()
    if params.listOnly <> true then openOverlay()
    return true
end function

' Back from the player opened when idle.
sub idleBack()
    st = m.idleStack
    m.idleStack = invalid
    if st = invalid then
        m.top.idleBack = true
        return
    end if
    if st.Count() = m.stack.Count() and st.Peek().id = m.stack.Peek().id then
        ' the same folder: the row it was on
        i = st.Peek().focus
        if i >= 0 and i < m.rowsBuilt then
            m.ownJump = true
            m.list.jumpToItem = i
        end if
        return
    end if
    m.stack = st
    openFolder()
end sub

function stopAudio(params as dynamic) as dynamic
    stopMusic()
    return true
end function

sub stopMusic()
    if m.scanSpeed <> 0 and m.scanEntry <> invalid and m.scanEntry.url = m.posUrl then
        m.posSecs = Int(m.scanPos)   ' stopped while scanning: the place reached
    else if m.playlist.Count() > 0 then
        noteMusicPos()
    end if
    endScan()
    closeOverlay()
    closePlaylistView()
    if m.playlist.Count() = 0 then return
    saveMusicPos()
    m.posUrl = ""
    m.audio.control = "stop"
    m.playlist = []
    m.playOrder = []
    m.srcQ = []
    shareMusicState()
    m.playingUrl = ""
    m.nowPlaying.visible = false
    refreshRows()
    showHints()
end sub

' Play/Pause on another screen (see musicPlayKey).
sub onMusicCommand()
    if m.playlist.Count() = 0 then return
    c = m.global.musicCommand
    st = m.audio.state
    if c = "pause" and (st = "playing" or st = "buffering") then
        m.audio.control = "pause"
    else if c = "resume" and st = "paused" then
        m.audio.control = "resume"
    else if c = "toggle" then
        toggleMusic()
    end if
end sub

sub toggleMusic()
    st = m.audio.state
    if st = "playing" or st = "buffering" then
        m.audio.control = "pause"
    else if st = "paused" then
        m.audio.control = "resume"
    end if
end sub

sub skipTrack(dir as integer)
    follow = m.followSkip or focusOnPlaying()   ' the list goes with the music
    m.followSkip = false
    cur = playIndex()
    if cur < 0 then return
    i = cur + dir
    if dir < 0 and trackPos() > 5 then i = cur   ' restart this one first
    if i < 0 then i = 0
    if i >= m.playlist.Count() then return
    endScan()
    restartAt(i, 0)
    li = listIndexOfUrl(m.playlist[i].url)
    if follow and li >= 0 then
        m.ownJump = true
        m.list.jumpToItem = li
    end if
    m.playingUrl = m.playlist[i].url
    showNowPlaying()
    refreshRows()
    refreshPlaylistView()
end sub

' Step back (dir -1) or forward (dir 1) within the playing track.
sub stepTrack(dir as integer)
    if currentTrack() = invalid then return
    seekTrack(Int(trackPos()) + dir * m.step)
end sub

' Play the playing track from target seconds (past its end: the next one).
sub seekTrack(target as integer)
    cur = currentTrack()
    if cur = invalid then return
    dur = trackLength(cur)
    if target < 0 then target = 0
    if dur > 0 and target > dur - 2 then
        skipTrack(1)   ' past the end: on to the next track
        return
    end if
    if m.gapless then
        restartAt(playIndex(), target)
        return
    end if
    m.audio.seek = target
    if m.audio.state = "paused" then m.audio.control = "resume"
end sub

function trackLength(cur as object) as integer
    dur = cur.duration
    if dur <= 0 and not m.gapless and m.audio.duration <> invalid then dur = Int(m.audio.duration)
    return dur
end function

' ---------- Rewind / fast forward (in the music controls) ----------
' Through the converter proxy the track plays faster, 2x then 4x ... 64x
' with each press (backwards for rewind; the other key slows down, then
' turns round). Without it, the music pauses and the position runs on
' screen. OK or Play plays on from the place reached, Back goes back to
' where it was.

function scanAudible() as boolean
    return proxyBaseUrl(getConfig()) <> ""
end function

sub scanMusic(dir as integer)
    cur = currentTrack()
    if cur = invalid then return
    first = m.scanSpeed = 0
    if first then
        m.scanWasPlaying = m.audio.state = "playing" or m.audio.state = "buffering"
        m.scanFrom = trackPos()
        m.scanPos = m.scanFrom
        m.scanEntry = cur
        m.scanSpeed = 2 * dir
    else if (dir > 0) = (m.scanSpeed > 0) then
        if Abs(m.scanSpeed) < 64 then m.scanSpeed = m.scanSpeed * 2   ' faster
    else if Abs(m.scanSpeed) > 2 then
        m.scanSpeed = m.scanSpeed / 2   ' slower
    else
        m.scanSpeed = 2 * dir   ' the other way
    end if
    if scanAudible() then
        startScanStream()
    else if first then
        m.scanQ = invalid
        if m.scanWasPlaying then m.audio.control = "pause"
        m.scanTimer.control = "start"
    end if
    showNowPlaying()
    showHints()
end sub

' The track from m.scanPos at m.scanSpeed, from the proxy. Rewind plays a
' window of the track backwards (about 20 s of listening, at most 5 min of
' the track); the next window follows when it ends.
sub startScanStream()
    e = m.scanEntry
    cfg = getConfig()
    m.scanQ = e.qid
    m.scanStart = m.scanPos
    s = m.scanSpeed
    url = proxyBaseUrl(cfg) + "/music?start=" + Str(m.scanStart).Trim() + "&speed=" + s.ToStr()
    if s < 0 then
        w = 20 * Abs(s)
        if w > 300 then w = 300
        if w > m.scanStart then w = m.scanStart
        m.scanWindow = w
        url = url + "&len=" + Str(w).Trim()
    end if
    url = url + "&u=" + urlEscape(e.url)
    c = CreateObject("roSGNode", "ContentNode")
    c.url = url
    c.title = e.title
    c.streamFormat = "flac"
    if cfg.user <> "" then c.HttpHeaders = ["Authorization:" + basicAuthHeader(cfg)]
    m.scanStarting = true   ' (positions from the stream before are not this one's)
    m.audio.control = "stop"
    m.audio.setHttpAgent(CreateObject("roHttpAgent"))
    m.audio.contentIsPlaylist = false
    m.audio.content = c
    m.audio.control = "play"
end sub

sub onScanPosition()
    if m.scanStarting then return
    p = m.audio.position
    if p = invalid then return
    t = m.scanStart + p * m.scanSpeed
    if t < 0 then t = 0
    dur = trackLength(m.scanEntry)
    if dur > 0 and t > dur then t = dur
    m.scanPos = t
    showNowPlaying()
end sub

sub onScanState(st as string)
    if st = "playing" then m.scanStarting = false
    if st = "finished" then
        if m.scanSpeed > 0 then
            ' fast forward reached the end: on to the next track
            i = indexOfQid(m.scanQ)
            endScan()
            if i >= 0 and i + 1 < m.playlist.Count() then
                restartAt(i + 1, 0)
                trackChanged()
            else
                stopMusic()
            end if
        else
            m.scanPos = m.scanStart - m.scanWindow
            if m.scanPos <= 0.5 then
                m.scanPos = 0
                commitScan()   ' at the start: play from there
            else
                startScanStream()   ' the next window back
            end if
        end if
        return
    end if
    if st = "error" then
        commitScan()   ' the proxy could not: play on from where it got to
        return
    end if
    shareMusicState()
    showNowPlaying()
end sub

' Without the proxy: the position runs on screen.
sub onScanTick()
    if m.scanSpeed = 0 or m.scanQ <> invalid then return
    cur = currentTrack()
    if cur = invalid then
        cancelScan()
        return
    end if
    p = m.scanPos + m.scanSpeed * 0.25
    dur = trackLength(cur)
    if p <= 0 then
        m.scanPos = 0
        commitScan()
        return
    end if
    if dur > 0 and p >= dur then
        endScan()
        skipTrack(1)
        return
    end if
    m.scanPos = p
    showNowPlaying()
end sub

sub endScan()
    if m.scanSpeed = 0 and m.scanQ = invalid then return
    m.scanSpeed = 0
    m.scanQ = invalid
    m.scanTimer.control = "stop"
    showHints()
end sub

' Play from the place reached.
sub commitScan()
    if m.scanSpeed = 0 then return
    e = m.scanEntry
    t = Int(m.scanPos)
    audible = m.scanQ <> invalid
    endScan()
    if not audible then
        seekTrack(t)
        showNowPlaying()
        return
    end if
    i = indexOfQid(e.qid)
    if i < 0 then return
    dur = trackLength(e)
    if dur > 0 and t > dur - 2 then
        if i + 1 < m.playlist.Count() then restartAt(i + 1, 0) else stopMusic()
    else
        restartAt(i, t)
    end if
    showNowPlaying()
end sub

' Back to where it was (playing again if it was).
sub cancelScan()
    if m.scanSpeed = 0 then return
    e = m.scanEntry
    audible = m.scanQ <> invalid
    endScan()
    if not audible then
        if m.scanWasPlaying and m.audio.state = "paused" then m.audio.control = "resume"
        showNowPlaying()
        return
    end if
    i = indexOfQid(e.qid)
    if i < 0 then return
    restartAt(i, Int(m.scanFrom))
    if not m.scanWasPlaying then m.pauseOnPlay = true
    showNowPlaying()
end sub

' ---------- The place in a track, kept for Resume (on this Roku) ----------

' On each position report: the playing track's place, saved every 10 s, and
' that of the one before when another starts.
sub noteMusicPos()
    if m.scanSpeed <> 0 or m.scanQ <> invalid or m.audio.state <> "playing" then return
    ' (a stream starting, or yet to seek: its position is not the track's yet)
    if m.srcStarting or m.seekOnPlay > 0 then return
    cur = currentTrack()
    if cur = invalid then return
    if cur.url <> m.posUrl then
        saveMusicPos()
        m.posUrl = cur.url
        m.posDur = trackLength(cur)
        m.posSaved = -100
        m.posSecs = 0
    end if
    m.posSecs = Int(trackPos())
    if Abs(m.posSecs - m.posSaved) >= 10 then saveMusicPos()
end sub

' Near the end counts as played (forgotten); the first seconds are not
' saved (a place kept from before stays).
sub saveMusicPos()
    if m.posUrl = "" then return
    s = m.posSecs
    m.posSaved = s
    if s < 5 then return
    if m.posDur > 0 and s >= m.posDur - 15 then
        clearPosition(dlnaKey(m.posUrl))
    else
        savePosition(dlnaKey(m.posUrl), s)
    end if
end sub

' Instant Replay: show the playing track in the list (opening its folder).
sub goToPlaying()
    if m.mode <> "music" then return
    cur = currentTrack()
    if cur = invalid then return
    if m.inAz then leaveAz()
    idx = listIndexOfUrl(cur.url)
    if idx >= 0 then
        m.ownJump = true
        m.list.jumpToItem = idx
        return
    end if
    ' the folder it was played from, or the one inside it that holds it
    m.stack = copyStack(m.playFolder)
    if cur.parent <> invalid and cur.parent <> "" and cur.parent <> m.stack.Peek().id then
        t = cur.album
        if t = "" then t = "..."
        m.stack.Push({ id: cur.parent, title: t, focus: 0 })
    end if
    m.pendingUrl = cur.url
    openFolder()
end sub

sub onAudioState()
    st = m.audio.state
    if m.scanQ <> invalid then
        onScanState(st)
        return
    end if
    if m.srcStarting and (st = "finished" or st = "error" or st = "stopped") and m.srcStale then
        return   ' (the end of the source just replaced)
    end if
    if st = "buffering" or st = "playing" then m.srcStale = false
    shareMusicState()
    if st = "playing" then m.srcStarting = false
    if st = "paused" and m.scanSpeed = 0 then saveMusicPos()
    if st = "playing" and m.pauseOnPlay = true then
        m.pauseOnPlay = false
        m.audio.control = "pause"
    end if
    if st = "error" and m.gapless and m.playlist.Count() > 0 then
        ' the proxy could not do it: the Roku's own playlist instead
        m.gaplessBroken = true
        i = playIndex()
        if i < 0 then i = 0
        restartAt(i, 0)
        return
    end if
    if st = "playing" and m.seekOnPlay > 0 then
        m.audio.seek = m.seekOnPlay
        m.seekOnPlay = 0
    end if
    if st = "finished" then
        saveMusicPos()   ' (played to the end: forgotten)
        m.posUrl = ""
        ' the loaded tracks have all played: the queue's next, if any
        nxt = -1
        if m.srcQ <> invalid and m.srcQ.Count() > 0 then
            pi = indexOfQid(m.srcQ.Peek())
            if pi >= 0 then nxt = pi + 1
        end if
        if nxt > 0 and nxt < m.playlist.Count() then
            restartAt(nxt, 0)
            trackChanged()
            return
        end if
        m.playlist = []
        m.playOrder = []
        m.srcQ = []
        m.playingUrl = ""
        m.nowPlaying.visible = false
        closeOverlay()
        closePlaylistView()
    else if st = "error" then
        m.npState.text = "Could not play: " + m.audio.errorMsg
    end if
    shareMusicState()
    if m.ovPending and m.top.visible then openOverlay()
    showNowPlaying()
    refreshRows()
    showHints()
    refreshPlaylistView()
end sub

' The Roku's own playlist went on to its next track.
sub onAudioIndex()
    if m.scanQ <> invalid or m.gapless then return
    if not followSource() then trackChanged()
end sub

' A new track is playing: the list follows it if it was on the one before.
sub trackChanged()
    cur = currentTrack()
    if cur <> invalid then
        m.lastPlIdx = playIndex()
        fi = focusedItem()
        if fi <> invalid and fi.url = m.playingUrl and m.playingUrl <> cur.url then
            idx = listIndexOfUrl(cur.url)
            if idx >= 0 then
                m.ownJump = true
                m.list.jumpToItem = idx
            end if
        end if
        m.playingUrl = cur.url
        if m.ovPending and m.top.visible then openOverlay()
    end if
    showNowPlaying()
    refreshRows()
    refreshPlaylistView()
end sub

sub onAudioPosition()
    if m.scanQ <> invalid then
        onScanPosition()
        return
    end if
    noteMusicPos()
    if m.gapless and followSource() then return
    showNowPlaying()
end sub

' ---------- Playlist (the play queue), full screen ----------
' Up/Down choose, OK opens an entry's menu (play, move, play next, remove,
' info, shuffle, clear), Play/Pause pauses, Instant Replay goes to the
' playing entry, Back closes it. Moving: Up/Down carry the entry, OK or
' Back puts it down.

sub openPlaylistView(fromOverlay as boolean)
    if m.playlist.Count() = 0 then return
    m.plFromOverlay = fromOverlay
    if m.ovOpen then closeOverlay()
    m.plOpen = true
    m.plMoving = -1
    m.plView.visible = true
    m.plList.content = CreateObject("roSGNode", "ContentNode")
    m.plRows = 0
    m.plBadged = [playIndex()]   ' (the row built with the badge, cleared when another plays)
    addPlaylistRows()
    i = playIndex()
    if i > 0 and i < m.plRows then m.plList.jumpToItem = i
    m.focusTarget = m.plList   ' (where a dialog returns the keys)
    m.plList.setFocus(true)
    showPlaylistHeading()
    showHints()
end sub

sub closePlaylistView()
    if not m.plOpen then return
    m.plOpen = false
    m.plMoving = -1
    m.plRowTimer.control = "stop"
    m.plView.visible = false
    m.plList.content = CreateObject("roSGNode", "ContentNode")
    m.focusTarget = m.list
    if m.top.visible then m.list.setFocus(true)
    showHints()
end sub

' 250 rows at a time (see addRows).
sub addPlaylistRows()
    last = m.playlist.Count() - 1
    if last > m.plRows + 249 then last = m.plRows + 249
    nodes = []
    for i = m.plRows to last
        c = CreateObject("roSGNode", "ContentNode")
        fillPlaylistRow(c, i)
        nodes.Push(c)
    end for
    if nodes.Count() > 0 then m.plList.content.appendChildren(nodes)
    m.plRows = last + 1
    if m.plRows < m.playlist.Count() then m.plRowTimer.control = "start"
end sub

sub onPlRowTimer()
    if m.plOpen then addPlaylistRows()
end sub

sub fillPlaylistRow(c as object, i as integer)
    it = m.playlist[i]
    c.title = it.title
    parts = []
    if it.artist <> "" then parts.Push(it.artist)
    if it.album <> "" then parts.Push(it.album)
    if it.duration > 0 then parts.Push(formatDuration(it.duration))
    badge = ""
    color = "0x2E9BFFFF"
    if i = m.plMoving then
        badge = "Moving"
        color = "0xFFB020FF"
    else if i = playIndex() then
        badge = "Playing"
        if m.audio.state = "paused" then badge = "Paused"
    end if
    fields = { line2: parts.Join("  -  "), badge: badge, badgeColor: color, w: 1740 }
    if c.hasField("line2") then c.setFields(fields) else c.addFields(fields)
end sub

' The rows whose badge may have changed (playing, paused, moving), or
' (full) all of them again, after the order changed.
sub refreshPlaylistView(full = false as boolean)
    if not m.plOpen then return
    if full then
        keep = m.plList.itemFocused
        m.plList.content = CreateObject("roSGNode", "ContentNode")
        m.plRows = 0
        addPlaylistRows()
        if keep > 0 and keep < m.plRows then m.plList.jumpToItem = keep
    else
        content = m.plList.content
        rows = m.plBadged
        rows.Push(playIndex())
        rows.Push(m.plMoving)
        for each i in rows
            if i >= 0 and i < content.getChildCount() and i < m.playlist.Count() then fillPlaylistRow(content.getChild(i), i)
        end for
    end if
    m.plBadged = [playIndex(), m.plMoving]
    showPlaylistHeading()
end sub

sub showPlaylistHeading()
    n = m.playlist.Count()
    t = n.ToStr() + " tracks"
    if n = 1 then t = "1 track"
    i = playIndex()
    if i >= 0 then t = t + "   " + Chr(183) + "   playing " + (i + 1).ToStr()
    if shuffleOn() then t = t + "   " + Chr(183) + "   shuffle on"
    m.plCount.text = t
end sub

sub onPlaylistSelected()
    if not m.plOpen or m.plMoving >= 0 then return
    showEntryMenu(m.plList.itemFocused)
end sub

sub showEntryMenu(i as integer)
    if i < 0 or i >= m.playlist.Count() then return
    it = m.playlist[i]
    m.plMenuQ = it.qid
    m.plActions = []
    labels = []
    playing = i = playIndex()
    if playing then
        if m.audio.state = "paused" then labels.Push("Resume") else labels.Push("Show now playing")
        m.plActions.Push("now")
    else
        labels.Push("Play now")
        m.plActions.Push("play")
    end if
    if m.playlist.Count() > 1 then
        labels.Push("Move")
        m.plActions.Push("move")
    end if
    cur = playIndex()
    if not playing and cur >= 0 and i <> cur + 1 then
        labels.Push("Play next")
        m.plActions.Push("next")
    end if
    labels.Push("Remove from playlist")
    m.plActions.Push("remove")
    labels.Push("Info")
    m.plActions.Push("info")
    if shuffleOn() then labels.Push("Shuffle: on (turn off)") else labels.Push("Shuffle: off (turn on)")
    m.plActions.Push("shuffle")
    labels.Push("Clear playlist (stop)")
    m.plActions.Push("clear")
    lines = []
    who = []
    if it.artist <> "" then who.Push(it.artist)
    if it.album <> "" then who.Push(it.album)
    if who.Count() > 0 then lines.Push(who.Join("  -  "))
    lines.Push((i + 1).ToStr() + " of " + m.playlist.Count().ToStr() + " in the playlist")
    showDialog(it.title, lines, labels, onEntryMenu, 0)
end sub

sub onEntryMenu(idx as integer)
    if idx < 0 or idx >= m.plActions.Count() then return
    a = m.plActions[idx]
    i = indexOfQid(m.plMenuQ)
    if i < 0 then return
    if a = "now" then
        if m.audio.state = "paused" then m.audio.control = "resume"
        closePlaylistView()
        openOverlay()
    else if a = "play" then
        restartAt(i, 0)
        trackChanged()
    else if a = "move" then
        m.plMoving = i
        m.plView.setFocus(true)   ' Up/Down come here, not to the list
        refreshPlaylistView()
        showHints()
    else if a = "next" then
        e = m.playlist[i]
        m.playlist.Delete(i)
        cur = playIndex()
        insertEntry(e, cur + 1)
        orderFollowsQueue()
        refreshPlaylistView(true)
        m.plList.jumpToItem = cur + 1
    else if a = "remove" then
        removeEntry(i)
    else if a = "info" then
        showTrackInfo(m.playlist[i])
    else if a = "shuffle" then
        toggleShuffle()
    else if a = "clear" then
        stopMusic()
    end if
end sub

sub insertEntry(e as object, at as integer)
    out = []
    for k = 0 to m.playlist.Count() - 1
        if k = at then out.Push(e)
        out.Push(m.playlist[k])
    end for
    if at >= m.playlist.Count() then out.Push(e)
    m.playlist = out
    m.qidCache = -1
end sub

' With shuffle off, the queue's order (as edited) is the order to come
' back to after shuffle.
sub orderFollowsQueue()
    if not shuffleOn() then m.playOrder = copyArray(m.playlist)
end sub

sub removeEntry(i as integer)
    e = m.playlist[i]
    playing = i = playIndex()
    if playing and i + 1 >= m.playlist.Count() then
        stopMusic()   ' the last one, playing
        return
    end if
    m.playlist.Delete(i)
    m.qidCache = -1
    for k = 0 to m.playOrder.Count() - 1
        if m.playOrder[k].qid = e.qid then
            m.playOrder.Delete(k)
            exit for
        end if
    end for
    if playing then
        restartAt(i, 0)   ' the one that took its place
        trackChanged()
    end if
    if m.plOpen then
        m.plList.content.removeChildIndex(i)
        m.plRows = m.plList.content.getChildCount()
        refreshPlaylistView()
    end if
end sub

function onPlaylistKey(key as string) as boolean
    if m.plMoving >= 0 then
        i = m.plMoving
        if key = "up" or key = "down" then
            j = i + 1
            if key = "up" then j = i - 1
            if j >= 0 and j < m.playlist.Count() then
                t = m.playlist[i]
                m.playlist[i] = m.playlist[j]
                m.playlist[j] = t
                m.qidCache = -1
                m.plMoving = j
                orderFollowsQueue()
                content = m.plList.content
                if j < content.getChildCount() and i < content.getChildCount() then
                    fillPlaylistRow(content.getChild(i), i)
                    fillPlaylistRow(content.getChild(j), j)
                end if
                m.plList.jumpToItem = j
                m.plBadged = [playIndex(), j]
                showPlaylistHeading()
            end if
        else if key = "OK" or key = "back" or key = "play" then
            m.plMoving = -1
            m.plList.setFocus(true)
            refreshPlaylistView()
            showHints()
        end if
        return true
    end if
    if key = "back" then
        closePlaylistView()
        if m.plFromOverlay then openOverlay()
    else if key = "play" then
        toggleMusic()
    else if key = "replay" then
        i = playIndex()
        if i >= 0 and i < m.plRows then m.plList.jumpToItem = i
    else if key = "up" or key = "down" then
        return listWrapKey(m.plList, key)
    else if key = "rewind" or key = "fastforward" then
        dir = 1
        if key = "rewind" then dir = -1
        listPage(m.plList, dir, 7)
    end if
    return true
end function

sub showNowPlaying()
    shareMusicTitle()
    cur = currentTrack()
    if cur = invalid then
        if m.playlist.Count() = 0 then m.nowPlaying.visible = false
        return
    end if
    m.nowPlaying.visible = m.mode = "music"   ' (in Video: the top bar shows it, see MainScene)
    st = m.audio.state
    label = "Now playing"
    if st = "paused" then label = "Paused"
    if st = "buffering" then label = "Loading"
    if m.scanSpeed > 0 then label = "Fast forward  " + m.scanSpeed.ToStr() + "x"
    if m.scanSpeed < 0 then label = "Rewind  " + (-m.scanSpeed).ToStr() + "x"
    n = m.playlist.Count()
    idx = playIndex()
    if n > 1 then label = label + "   " + Chr(183) + "   " + (idx + 1).ToStr() + " of " + n.ToStr()
    m.npState.text = label
    m.npTitle.text = cur.title
    who = []
    if cur.artist <> "" then who.Push(cur.artist)
    if cur.album <> "" then who.Push(cur.album)
    m.npArtist.text = who.Join("  " + Chr(183) + "  ")
    secs = Int(trackPos())
    if m.scanSpeed <> 0 then secs = Int(m.scanPos)
    dur = trackLength(cur)
    f = 0
    if dur > 0 then
        f = secs / dur
        if f > 1 then f = 1
        m.npTime.text = formatDuration(secs) + " / " + formatDuration(dur)
    else
        m.npTime.text = formatDuration(secs)
    end if
    m.npFill.width = Int(600 * f)
    if not m.ovOpen then return
    m.ovState.text = label
    m.ovTitle.text = cur.title
    m.ovArtist.text = cur.artist
    a = cur.album
    if cur.track > 0 then
        if a <> "" then a = a + "   " + Chr(183) + "   "
        a = a + "Track " + cur.track.ToStr()
    end if
    m.ovAlbum.text = a
    if idx + 1 < n then m.ovNext.text = "Next:  " + m.playlist[idx + 1].title else m.ovNext.text = ""
    if m.ovArt.uri <> cur.art then m.ovArt.uri = cur.art
    m.ovFill.width = Int(1030 * f)
    m.ovPos.text = formatDuration(secs)
    if dur > 0 then m.ovDur.text = formatDuration(dur) + "   (-" + formatDuration(dur - secs) + ")" else m.ovDur.text = ""
    updateOverlayButtons()
end sub

' ---------- Full-screen controls (like the video player's) ----------

sub openOverlay()
    if m.plOpen then return   ' (the playlist is in front)
    if currentTrack() = invalid then
        ' between tracks, or a stream restarting: open once it plays
        m.ovPending = m.playlist.Count() > 0
        return
    end if
    m.ovPending = false
    m.ovDefs = [
        { id: "prev", icon: "stepback", label: "Previous track" }
        { id: "back", icon: "rewind", label: "Rewind" }
        { id: "playpause", icon: "pause", label: "Pause" }
        { id: "stop", icon: "stop", label: "Stop" }
        { id: "fwd", icon: "ffwd", label: "Fast forward" }
        { id: "next", icon: "stepfwd", label: "Next track" }
        { id: "shuffle", icon: "shuffle", label: "Shuffle" }
        { id: "search", icon: "search", label: "Search titles" }
        { id: "info", icon: "info", label: "Track info" }
        { id: "playlist", icon: "playlist", label: "Playlist" }
    ]
    m.ovButtons.removeChildrenIndex(m.ovButtons.getChildCount(), 0)
    n = m.ovDefs.Count()
    x0 = (1920 - (n * 100 - 20)) / 2
    m.ovBg = []
    m.ovIcon = []
    for i = 0 to n - 1
        g = m.ovButtons.createChild("Group")
        g.translation = [x0 + i * 100, 0]
        bg = g.createChild("Rectangle")
        bg.width = 80
        bg.height = 80
        icon = g.createChild("Poster")
        icon.translation = [12, 12]
        icon.width = 56
        icon.height = 56
        icon.uri = "pkg:/images/ctl_" + m.ovDefs[i].icon + ".png"
        m.ovBg.Push(bg)
        m.ovIcon.Push(icon)
    end for
    m.ovIdx = 2
    m.ovOpen = true
    m.overlay.visible = true
    m.overlay.setFocus(true)   ' its keys, not the list's
    m.ovOpened = CreateObject("roTimespan")   ' the OK that opened it may arrive here too
    showNowPlaying()
    showHints()
end sub

sub closeOverlay()
    m.ovPending = false
    m.idleReturn = false
    cancelScan()
    if not m.ovOpen then return
    m.ovOpen = false
    m.overlay.visible = false
    if m.top.visible then m.list.setFocus(true)
    showHints()
end sub

sub updateOverlayButtons()
    if not m.ovOpen then return
    paused = m.audio.state = "paused"
    for i = 0 to m.ovDefs.Count() - 1
        d = m.ovDefs[i]
        if d.id = "playpause" then
            if m.scanSpeed <> 0 then
                m.ovIcon[i].uri = "pkg:/images/ctl_play.png"
                d.label = "Play from here"
            else if paused then
                m.ovIcon[i].uri = "pkg:/images/ctl_play.png"
                d.label = "Play"
            else
                m.ovIcon[i].uri = "pkg:/images/ctl_pause.png"
                d.label = "Pause"
            end if
        end if
        if d.id = "shuffle" then
            if shuffleOn() then
                d.label = "Shuffle: on (random order)"
                m.ovIcon[i].opacity = 1
            else
                d.label = "Shuffle: off (in order)"
                m.ovIcon[i].opacity = 0.4
            end if
        end if
        if d.id = "search" then
            ' (* cannot open the menu with Search while music is loaded: the
            ' Roku shows its own options instead)
            if canSearch() then
                d.label = "Search titles in " + m.stack.Peek().title
                m.ovIcon[i].opacity = 1
            else
                d.label = "Search: wait for the folder to finish loading"
                m.ovIcon[i].opacity = 0.4
            end if
        end if
        if i = m.ovIdx then m.ovBg[i].color = "0x2E9BFFFF" else m.ovBg[i].color = "0xFFFFFF26"
    end for
    m.ovLabel.text = m.ovDefs[m.ovIdx].label
end sub

function onOverlayKey(key as string) as boolean
    n = m.ovDefs.Count()
    scanning = m.scanSpeed <> 0
    if key = "back" and scanning then
        cancelScan()
    else if key = "back" then
        fromIdle = m.idleReturn
        closeOverlay()
        if fromIdle then idleBack()
    else if key = "left" then
        m.ovIdx = (m.ovIdx + n - 1) mod n
    else if key = "right" then
        m.ovIdx = (m.ovIdx + 1) mod n
    else if key = "OK" then
        if m.ovOpened.TotalMilliseconds() < 400 then return true
        id = m.ovDefs[m.ovIdx].id
        if scanning and id <> "back" and id <> "fwd" and id <> "playpause" then cancelScan()
        if id = "prev" then
            skipTrack(-1)
        else if id = "back" then
            scanMusic(-1)
        else if id = "playpause" then
            if scanning then commitScan() else toggleMusic()
        else if id = "fwd" then
            scanMusic(1)
        else if id = "next" then
            skipTrack(1)
        else if id = "shuffle" then
            toggleShuffle()
        else if id = "info" then
            cur = currentTrack()
            if cur <> invalid then showTrackInfo(cur)
        else if id = "playlist" then
            openPlaylistView(true)
            return true
        else if id = "search" then
            if canSearch() then
                closeOverlay()
                startSearch()
                return true
            end if
        else if id = "stop" then
            stopMusic()
            return true
        end if
    else if key = "play" then
        if scanning then commitScan() else toggleMusic()
    else if key = "rewind" then
        scanMusic(-1)
    else if key = "fastforward" then
        scanMusic(1)
    else if key = "replay" then
        if scanning then cancelScan() else stepTrack(-1)
    else if key = "options" then
        stopMusic()
        return true
    end if
    updateOverlayButtons()
    return true   ' nothing reaches the list underneath
end function

' ---------- A-Z column ----------
' Shown beside folders the server lists in A-Z order that are longer than
' a screen (artists, albums...), not an album's tracks. See AzColumn.

sub updateAz()
    n = m.items.Count()
    keys = []
    if m.sortedHere then
        for each it in m.items
            if Left(it.sk, 1) = "1" then keys.Push(UCase(Mid(it.sk, 2, 1))) else keys.Push("#")
        end for
        showAz(n > 14, keys)
        return
    end if
    outI = 0   ' rows out of A-Z order, ignoring case
    outC = 0   ' the same, comparing case (MiniDLNA puts "ABC" before "Abc")
    prevI = ""
    prevC = ""
    maxOrd = 0
    for i = 0 to n - 1
        raw = m.items[i].title.Trim()
        t = LCase(raw)
        if i > 0 and t < prevI then outI = outI + 1
        if i > 0 and raw < prevC then outC = outC + 1
        prevI = t
        prevC = raw
        ' a row outside the A-Z run (e.g. lower-case titles the server lists
        ' after Z) is left out of the letters
        k = azLetter(t)
        o = 0
        if k <> "#" then o = Asc(k) - 64
        if o < maxOrd then
            k = ""
        else
            maxOrd = o
        end if
        keys.Push(k)
    end for
    out = outI
    if outC < out then out = outC
    showAz(n > 14 and out <= n / 50, keys)
end sub

' Whether the server lists the folder in title order (allowing a few out
' of place, e.g. MiniDLNA puts punctuation first and some symbols last).
function inTitleOrder() as boolean
    n = m.items.Count()
    if n < 2 then return false
    for each it in m.items
        if it.byTrack = true then return false
    end for
    outI = 0
    outC = 0
    prevI = ""
    prevC = ""
    for each it in m.items
        raw = it.title.Trim()
        t = LCase(raw)
        if t < prevI then outI = outI + 1
        if raw < prevC then outC = outC + 1
        prevI = t
        prevC = raw
    end for
    out = outI
    if outC < out then out = outC
    return out <= n / 50
end function

sub showAz(show as boolean, keys as object)
    if show <> m.az.visible then
        m.az.visible = show
        if show then
            m.list.translation = [164, 140]
            m.list.itemSize = [926, 110]
            m.rowW = 926
        else
            if m.inAz then leaveAz()
            m.list.translation = [90, 140]
            m.list.itemSize = [1000, 110]
            m.rowW = 1000
        end if
        refreshRows()
        showHints()
    end if
    if show then
        m.az.callFunc("setItems", { keys: keys, desc: false })
        m.az.index = focusIndex()
    end if
end sub

sub enterAz()
    if m.items.Count() = 0 then return
    m.inAz = true
    m.azIdx = -1
    m.az.active = true
    m.az.setFocus(true)   ' keys come to this screen, not the list
    showHints()
end sub

sub leaveAz()
    if m.azIdx >= 0 and m.azIdx <> m.list.itemFocused then m.ownJump = true   ' the list catching up is not a page key
    m.inAz = false
    m.azIdx = -1
    m.az.active = false
    if m.top.visible and not m.ovOpen then m.list.setFocus(true)
    showHints()
end sub

sub moveAz(dir as integer)
    idx = m.az.callFunc("move", { dir: dir })
    if idx < 0 then return
    m.azIdx = idx
    m.list.jumpToItem = idx
    onItemFocused()   ' the details follow
end sub

function onAzKey(key as string) as boolean
    if key = "up" or key = "rewind" then
        moveAz(-1)
    else if key = "down" or key = "fastforward" then
        moveAz(1)
    else if key = "right" then
        leaveAz()
    else if key = "OK" then
        leaveAz()
    else if  key = "back" then
        return false
    else if key = "play" then
        leaveAz()
        playKey()
    else if key = "replay" then
        goToPlaying()
    end if
    return true
end function

' ---------- Search (titles in this folder) ----------
' A keyboard in place of the details panel, as in Recordings; the list
' shows the titles that contain the text. Left goes to the results, Right
' from them back to the keyboard, Back ends the search.

function canSearch() as boolean
    return m.complete and m.rowsBuilt >= m.items.Count() and m.allItems.Count() > 0
end function

sub startSearch()
    if not canSearch() then
        m.count.text = "Wait for the folder to finish loading..."
        return
    end if
    if m.inAz then leaveAz()
    m.searchOpen = true
    m.details.visible = false
    m.searchPanel.visible = true
    m.searchKb.text = m.searchText
    m.searchKb.setFocus(true)
    showHints()
end sub

sub onSearchTyped()
    if not m.searchOpen then return
    m.searchTimer.control = "stop"
    m.searchTimer.control = "start"   ' wait for a short pause in typing
end sub

sub onSearchTimer()
    text = m.searchKb.text.Trim()
    if text = m.searchText then return
    applySearch(text)
end sub

sub applySearch(text as string)
    if m.searchText = "" then
        if text = "" then return
        m.fullContent = m.list.content   ' kept, to put back when the search ends
        m.fullFocus = m.list.itemFocused
    end if
    if text = "" then
        restoreFull()
        return
    end if
    m.searchText = text
    m.searchGen = m.searchGen + 1
    q = LCase(text)
    matches = []
    for each it in m.allItems
        if Instr(1, LCase(it.title), q) > 0 then
            it.srow = matches.Count()
            it.sgen = m.searchGen
            matches.Push(it)
        end if
    end for
    m.items = matches
    m.rowsBuilt = matches.Count()
    content = CreateObject("roSGNode", "ContentNode")
    for each it in matches
        fillRow(content.createChild("ContentNode"), it)
    end for
    m.ownJump = true
    m.prevFocus = -1
    m.list.content = content
    ' the list keeps its old row number (e.g. 2031 of the full folder) until
    ' it is moved: start the results on the first
    if matches.Count() > 0 then m.list.jumpToItem = 0
    showAz(false, [])   ' no A-Z over the results
    m.message.text = "No titles match."
    m.message.visible = matches.Count() = 0
    onItemFocused()
    m.prevFocus = -1   ' the list catching up on row 0 is not a page key
end sub

' The whole folder again, on the item the results were on.
sub restoreFull()
    cur = focusedItem()
    m.searchText = ""
    m.items = m.allItems
    m.rowsBuilt = m.items.Count()
    if m.fullContent <> invalid then
        m.ownJump = true
        m.prevFocus = -1
        m.list.content = m.fullContent
        m.fullContent = invalid
        idx = m.fullFocus
        if cur <> invalid and cur.row >= 0 then idx = cur.row
        if idx > 0 and idx < m.rowsBuilt then
            m.ownJump = true
            m.list.jumpToItem = idx
        end if
    end if
    m.message.visible = m.items.Count() = 0
    azWas = m.az.visible
    updateAz()   ' (refreshes the rows if the A-Z column comes back)
    if m.az.visible = azWas then refreshRows()   ' playing badges may have moved on meanwhile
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
    m.list.setFocus(true)
    showHints()
    onItemFocused()
end sub

' Back (from the keyboard or the results): end the search.
sub cancelSearch()
    m.searchTimer.control = "stop"
    m.searchOpen = false
    m.searchKb.text = ""
    m.searchPanel.visible = false
    m.details.visible = true
    if m.top.visible then m.list.setFocus(true)
    if m.searchText <> "" then restoreFull()
    showHints()
    onItemFocused()
end sub

' Leaving the folder: forget the search without putting the list back.
sub resetSearch()
    if m.searchTimer = invalid then return
    m.searchTimer.control = "stop"
    m.searchOpen = false
    m.searchText = ""
    m.fullContent = invalid
    m.searchKb.text = ""
    m.searchPanel.visible = false
    m.details.visible = true
    if m.top.visible and m.searchKb.hasFocus() then m.list.setFocus(true)
end sub

' * or OK held on the list: a menu.
function showMenu() as boolean
    m.menuActions = []
    labels = []
    if m.complete then
        labels.Push("Search titles...")
        m.menuActions.Push("search")
    end if
    if m.searchText <> "" then
        labels.Push("End search")
        m.menuActions.Push("endsearch")
    end if
    if m.playlist.Count() > 0 then
        labels.Push("Stop music")
        m.menuActions.Push("stop")
    end if
    if labels.Count() = 0 then return false
    showDialog(m.stack.Peek().title, [], labels, onMenu)
    return true
end function

sub onMenu(idx as integer)
    if idx < 0 or idx >= m.menuActions.Count() then return
    a = m.menuActions[idx]
    if a = "search" then
        startSearch()
    else if a = "endsearch" then
        cancelSearch()
    else if a = "stop" then
        stopMusic()
    end if
end sub

' ---------- Hints and keys ----------

sub showHints()
    if m.plOpen then
        if m.plMoving >= 0 then
            showHint(m.hint, "{up}{down}  Move it      OK  {back}  Put it here")
        else
            showHint(m.hint, "OK  Play, move, remove...      {play}  Pause / resume      {replay}  Go to playing      {rew}{fwd}  Page      {back}  Close")
        end if
        return
    end if
    if m.ovOpen then
        if m.scanSpeed <> 0 then
            showHint(m.hint, "{rew}{fwd}  faster / slower      OK  {play}  play from here      {back}  cancel")
        else
            showHint(m.hint, "{left}{right}  choose      OK  select      {play}  pause / resume      {rew}{fwd}  rewind / fast forward      {replay}  back " + m.step.ToStr() + " s      {back}  close")
        end if
        return
    end if
    if m.inAz then
        showHint(m.hint, "{up}{down}  Letter      {right}  To the list      OK  Open / play      {back}  To the list")
        return
    end if
    if m.searchOpen then
        showHint(m.hint, "Matches titles      {left}  Results      {back}  Cancel search      {replay}  Delete      {play}  Space      *  Clear text")
        return
    end if
    back = "Hold OK  Menu      {back}  Up a folder"
    if m.stack.Count() <= 1 then back = "Hold OK  Menu      {back}  Home"
    if m.searchPanel.visible then back = "{right}  Edit search      Hold OK  Menu      {back}  End search"
    az = ""
    if m.az.visible then az = "{left}  A-Z      "
    it = focusedItem()
    playIt = "{play}  Pause / resume      "
    if m.mode = "music" and it <> invalid and it.kind = "folder" then
        playIt = "{play}  Play all      "
    else if m.mode = "music" and it <> invalid and it.kind = "audio" and m.playlist.Count() = 0 then
        playIt = "{play}  Play      "
    else if m.playlist.Count() = 0 then
        playIt = ""
    end if
    if m.mode <> "music" then
        showHint(m.hint, "OK  Open / play      " + az + "{rew}{fwd}  Page      " + back)
    else if focusOnPlaying() then
        showHint(m.hint, "OK  Now playing      {play}  Pause / resume      {left}{right}  Previous / next track      {rew}{fwd}  Page      " + back)
    else if m.playlist.Count() = 0 then
        showHint(m.hint, "OK  Open / menu      " + playIt + az + "{rew}{fwd}  Page      " + back)
    else
        showHint(m.hint, "OK  Open / menu      " + playIt + "{replay}  Go to playing track      " + az + "{rew}{fwd}  Page      " + back)
    end if
end sub

' What other screens see of the music (see musicPlayKey).
sub shareMusicState()
    st = ""
    if m.playlist.Count() > 0 then st = m.audio.state
    shareMusicTitle()
    if m.global.musicState <> st then m.global.musicState = st
end sub

' The track playing, for the top bar of the other screens (see MainScene).
sub shareMusicTitle()
    t = ""
    cur = currentTrack()
    if cur <> invalid then
        t = cur.title
        if cur.artist <> "" then t = t + "   " + Chr(183) + "   " + cur.artist
    end if
    if m.global.musicTitle <> t then m.global.musicTitle = t
end sub

' Play/Pause: pauses music that is playing; on a music folder, plays all of
' it; otherwise resumes paused music, or (with none) the same as OK.
sub playKey()
    it = focusedItem()
    if musicActive() then
        m.audio.control = "pause"
    else if m.mode = "music" and m.audio.state <> "playing" and m.audio.state <> "buffering" and it <> invalid and it.kind = "folder" then
        playFolder(it)
    else if m.mode = "music" and m.playlist.Count() > 0 then
        toggleMusic()
    else
        m.selectPlay = true   ' a track: play it (OK gives its menu)
        selectIndex(focusIndex())
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if key = "OK" and not press then onOkUp()
    if not press then return false
    if m.plOpen then return onPlaylistKey(key)
    if m.ovOpen then return onOverlayKey(key)
    if m.inAz and onAzKey(key) return true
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
    onTrack = focusOnPlaying()
    if key = "back" and m.searchPanel.visible then
        cancelSearch()
        return true
    else if key = "right" and m.searchPanel.visible and not onTrack then
        startSearch()   ' back to the keyboard
        return true
    else if key = "back" then
        if m.stack.Count() > 1 then
            m.stack.Pop()
            openFolder()
            showHints()
        else
            m.top.exitRequest = true   ' the music plays on
        end if
        return true
    else if key = "play" then
        playKey()
        return true
    else if key = "options" then
        showMenu()
        return true
    else if key = "replay" then
        goToPlaying()
        return true
    else if key = "left" or key = "right" then
        if onTrack then
            if key = "left" then skipTrack(-1) else skipTrack(1)
        else if key = "left" and m.az.visible then
            enterAz()
        end if
        return true
    else if key = "rewind" or key = "fastforward" then
        dir = 1
        if key = "rewind" then dir = -1
        listPage(m.list, dir, 7)   ' (in the music controls they rewind / fast forward)
        return true
    else if key = "up" or key = "down" then
        m.ownJump = listWrapKey(m.list, key)
        return m.ownJump
    end if
    return false
end function
