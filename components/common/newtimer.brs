' New timer entered by hand: channel, start, end and title, shown as a
' menu (common/dialog.brs); times are picked with spin wheels
' (common/timepick.brs). Shared by the Timers screen and the TV guide; on
' success it calls the screen's timerEditFinished(true).
'
' openNewTimer(channels, defaults): channels as from the "channels" API
' action; defaults may hold channel (uuid), start, finish (epoch), title.

sub openNewTimer(channels as object, defaults as object)
    m.ntChannels = channels
    now = nowSeconds()
    start = now - (now mod 1800) + 1800   ' next half hour
    finish = start + 3600
    if isNum(defaults.start) and isNum(defaults.finish) and defaults.finish > now and defaults.finish > defaults.start then
        start = defaults.start
        finish = defaults.finish
    end if
    chIdx = 0
    for i = 0 to channels.Count() - 1
        if channels[i].uuid = defaults.channel then chIdx = i
    end for
    title = ""
    if isStr(defaults.title) then title = defaults.title
    m.nt = { chIdx: chIdx, start: start, finish: finish, title: title }
    showNewTimerForm(0)
end sub

function isNum(v as dynamic) as boolean
    t = type(v)
    return t = "Integer" or t = "roInt" or t = "roInteger" or t = "Float" or t = "roFloat" or t = "Double" or t = "roDouble" or t = "LongInteger"
end function

function ntChannelLabel(ch as object) as string
    if ch.number > 0 then return ch.number.ToStr() + "  " + ch.name
    return ch.name
end function

sub showNewTimerForm(sel as integer)
    ch = m.ntChannels[m.nt.chIdx]
    endText = formatTime(m.nt.finish)
    if localDayStart(m.nt.finish) <> localDayStart(m.nt.start) then endText = endText + " (next day)"
    title = m.nt.title
    if title = "" then title = "(channel name)"
    labels = [
        "Channel: " + ntChannelLabel(ch)
        "Start: " + shortDayTime(m.nt.start)
        "End: " + endText
        "Title: " + title
        "Create timer"
        "Cancel"
    ]
    lines = ["Records " + formatLength(m.nt.finish - m.nt.start) + " from " + ch.name + ".", "Padding and priority can be changed afterwards with Edit timer."]
    showDialog("New timer", lines, labels, onNewTimerForm, sel)
end sub

sub onNewTimerForm(idx as integer)
    m.ntSel = idx
    if idx = 0 then
        labels = []
        for each ch in m.ntChannels
            labels.Push(ntChannelLabel(ch))
        end for
        pickFromList("Channel", labels, m.nt.chIdx, onNtChannel)
    else if idx = 1 then
        pickDayTime("Start", m.nt.start, onNtStart)
    else if idx = 2 then
        pickEndTime("End", m.nt.start, m.nt.finish, onNtEnd)
    else if idx = 3 then
        showTextDialog("Title", ["Leave empty to use the channel name."], m.nt.title, ["OK", "Cancel"], onNtTitleTyped)
    else if idx = 4 then
        createNewTimer()
    end if
    ' Cancel (5) or Back (-1): nothing to do
end sub

sub onNtChannel(idx as integer)
    if idx >= 0 then m.nt.chIdx = idx
    showNewTimerForm(m.ntSel)
end sub

sub onNtStart(t as integer)
    if t >= 0 then
        ' keep the length when the start moves
        m.nt.finish = t + (m.nt.finish - m.nt.start)
        m.nt.start = t
    end if
    showNewTimerForm(m.ntSel)
end sub

sub onNtEnd(t as integer)
    if t >= 0 then m.nt.finish = t
    showNewTimerForm(m.ntSel)
end sub

sub onNtTitleTyped(idx as integer)
    if idx = 0 then m.nt.title = m.dialogText.Trim()
    showNewTimerForm(m.ntSel)
end sub

sub onNtBack(idx as integer)
    showNewTimerForm(m.ntSel)
end sub

sub createNewTimer()
    ch = m.ntChannels[m.nt.chIdx]
    if m.nt.finish <= nowSeconds() then
        showDialog("That time has passed", ["The recording would end at " + formatDate(m.nt.finish) + "."], ["OK"], onNtBack)
        return
    end if
    title = m.nt.title
    if title = "" then title = ch.name
    conf = { channel: ch.uuid, start: m.nt.start, stop: m.nt.finish, disp_title: title, comment: "Added on Roku" }
    m.ntTask = CreateObject("roSGNode", "ApiTask")
    m.ntTask.observeField("response", "onNewTimerResponse")
    m.ntTask.request = { action: "timerCreate", cfg: getConfig(), conf: conf }
    m.ntTask.control = "RUN"
end sub

sub onNewTimerResponse()
    res = m.ntTask.response
    m.ntTask = invalid
    if not res.ok then
        showDialog("Could not create the timer", [res.error], ["Back to timer", "Close"], onNtErrorChoice)
        return
    end if
    timerEditFinished(true)
end sub

sub onNtErrorChoice(idx as integer)
    if idx = 0 then showNewTimerForm(4)
end sub

' ---------- Picking from a long list, a page at a time ----------

sub pickFromList(title as string, labels as object, sel as integer, cb as dynamic)
    m.pick = { title: title, labels: labels, cb: cb, page: Int(sel / 8), sel: sel }
    showPickPage()
end sub

sub showPickPage()
    p = m.pick
    n = p.labels.Count()
    first = p.page * 8
    last = first + 7
    if last > n - 1 then last = n - 1
    labels = []
    m.pickMap = []
    sel = 0
    if p.page > 0 then
        labels.Push("Previous...")
        m.pickMap.Push(-2)
    end if
    for i = first to last
        if i = p.sel then sel = labels.Count()
        labels.Push(p.labels[i])
        m.pickMap.Push(i)
    end for
    if last < n - 1 then
        labels.Push("More...")
        m.pickMap.Push(-3)
    end if
    title = p.title
    if n > 8 then title = title + "  (" + (first + 1).ToStr() + "-" + (last + 1).ToStr() + " of " + n.ToStr() + ")"
    showDialog(title, [], labels, onPickPage, sel)
end sub

sub onPickPage(idx as integer)
    cb = m.pick.cb
    if idx < 0 then
        cb(-1)
        return
    end if
    v = m.pickMap[idx]
    if v = -2 then
        m.pick.page = m.pick.page - 1
        m.pick.sel = m.pick.page * 8 + 7
        showPickPage()
    else if v = -3 then
        m.pick.page = m.pick.page + 1
        m.pick.sel = m.pick.page * 8
        showPickPage()
    else
        cb(v)
    end if
end sub
