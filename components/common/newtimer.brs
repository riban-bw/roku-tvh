' New timer entered by hand: channel, date, start, end and title, shown
' as a menu (common/dialog.brs). Shared by the Timers screen and the TV
' guide; on success it calls the screen's timerEditFinished(true).
'
' openNewTimer(channels, defaults): channels as from the "channels" API
' action; defaults may hold channel (uuid), start, finish (epoch), title.

sub openNewTimer(channels as object, defaults as object)
    m.ntChannels = channels
    now = nowSeconds()
    start = now - (now mod 1800) + 1800   ' next half hour
    finish = start + 3600
    if isNum(defaults.start) and defaults.start > now then start = defaults.start
    if isNum(defaults.finish) and defaults.finish > start then finish = defaults.finish
    chIdx = 0
    for i = 0 to channels.Count() - 1
        if channels[i].uuid = defaults.channel then chIdx = i
    end for
    title = ""
    if isStr(defaults.title) then title = defaults.title
    m.nt = {
        chIdx: chIdx
        dayStart: localDayStart(start)
        startMin: Int((start - localDayStart(start)) / 60)
        endMin: Int((finish - localDayStart(start)) / 60)
        title: title
    }
    if m.nt.endMin >= 1440 then m.nt.endMin = m.nt.endMin - 1440   ' shown as next day
    showNewTimerForm(0)
end sub

function isNum(v as dynamic) as boolean
    t = type(v)
    return t = "Integer" or t = "roInt" or t = "roInteger" or t = "Float" or t = "roFloat" or t = "Double" or t = "roDouble" or t = "LongInteger"
end function

' Epoch of local midnight at the start of the day containing t.
function localDayStart(t as integer) as integer
    dt = localTime(t)
    return t - (dt.GetHours() * 3600 + dt.GetMinutes() * 60 + dt.GetSeconds())
end function

function ntStart() as integer
    return m.nt.dayStart + m.nt.startMin * 60
end function

function ntStop() as integer
    fin = m.nt.dayStart + m.nt.endMin * 60
    if fin <= ntStart() then fin = fin + 86400   ' ends after midnight
    return fin
end function

function ntDayLabel(dayStart as integer) as string
    today = localDayStart(nowSeconds())
    d = Int((dayStart - today + 43200) / 86400)
    s = localTime(dayStart).AsDateString("short-month-short-weekday")
    p = Instr(1, s, ",")   ' drop the year
    if p > 0 then s = Left(s, p - 1)
    if d = 0 then return "Today, " + s
    if d = 1 then return "Tomorrow, " + s
    return s
end function

function ntChannelLabel(ch as object) as string
    if ch.number > 0 then return ch.number.ToStr() + "  " + ch.name
    return ch.name
end function

sub showNewTimerForm(sel as integer)
    ch = m.ntChannels[m.nt.chIdx]
    endText = formatTime(ntStop())
    if localDayStart(ntStop()) <> m.nt.dayStart then endText = endText + " (next day)"
    title = m.nt.title
    if title = "" then title = "(channel name)"
    labels = [
        "Channel: " + ntChannelLabel(ch)
        "Date: " + ntDayLabel(m.nt.dayStart)
        "Start: " + formatTime(ntStart())
        "End: " + endText
        "Title: " + title
        "Create timer"
        "Cancel"
    ]
    lines = ["Records " + formatLength(ntStop() - ntStart()) + " from " + ch.name + ".", "Padding and priority can be changed afterwards with Edit timer."]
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
        today = localDayStart(nowSeconds())
        labels = []
        m.ntDays = []
        sel = 0
        for d = 0 to 13
            ds = localDayStart(today + d * 86400 + 43200)   ' noon: safe across clock changes
            m.ntDays.Push(ds)
            labels.Push(ntDayLabel(ds))
            if ds = m.nt.dayStart then sel = d
        end for
        pickFromList("Date", labels, sel, onNtDay)
    else if idx = 2 then
        showTextDialog("Start time", ["For example 21:00, 2100 or 9pm"], hhmm(m.nt.startMin), ["OK", "Cancel"], onNtStartTyped)
    else if idx = 3 then
        showTextDialog("End time", ["For example 22:30, 2230 or 10.30pm. An end before the start means the next day."], hhmm(m.nt.endMin), ["OK", "Cancel"], onNtEndTyped)
    else if idx = 4 then
        showTextDialog("Title", ["Leave empty to use the channel name."], m.nt.title, ["OK", "Cancel"], onNtTitleTyped)
    else if idx = 5 then
        createNewTimer()
    end if
    ' Cancel (6) or Back (-1): nothing to do
end sub

sub onNtChannel(idx as integer)
    if idx >= 0 then m.nt.chIdx = idx
    showNewTimerForm(m.ntSel)
end sub

sub onNtDay(idx as integer)
    if idx >= 0 then m.nt.dayStart = m.ntDays[idx]
    showNewTimerForm(m.ntSel)
end sub

sub onNtStartTyped(idx as integer)
    if idx = 0 then
        t = parseClock(m.dialogText)
        if t < 0 then
            showDialog("Start time not understood", [Chr(34) + m.dialogText + Chr(34), "Use a time such as 21:00 or 9pm."], ["OK"], onNtBack)
            return
        end if
        length = ntStop() - ntStart()
        m.nt.startMin = t
        ' keep the length when the start moves
        m.nt.endMin = (t + Int(length / 60)) mod 1440
    end if
    showNewTimerForm(m.ntSel)
end sub

sub onNtEndTyped(idx as integer)
    if idx = 0 then
        t = parseClock(m.dialogText)
        if t < 0 then
            showDialog("End time not understood", [Chr(34) + m.dialogText + Chr(34), "Use a time such as 22:30 or 10.30pm."], ["OK"], onNtBack)
            return
        end if
        m.nt.endMin = t
    end if
    showNewTimerForm(m.ntSel)
end sub

sub onNtTitleTyped(idx as integer)
    if idx = 0 then m.nt.title = m.dialogText.Trim()
    showNewTimerForm(m.ntSel)
end sub

sub onNtBack(idx as integer)
    showNewTimerForm(m.ntSel)
end sub

function hhmm(mins as integer) as string
    return pad2(Int(mins / 60)) + ":" + pad2(mins mod 60)
end function

' "21:00", "2100", "21.00", "9pm", "9:30 pm", "12am" -> minutes after
' midnight, or -1.
function parseClock(text as string) as integer
    t = LCase(text.Trim())
    pm = Instr(1, t, "p") > 0
    am = Instr(1, t, "a") > 0
    digits = ""
    sepAt = 0
    for i = 1 to Len(t)
        c = Mid(t, i, 1)
        if c >= "0" and c <= "9" then
            digits = digits + c
        else if (c = ":" or c = "." or c = " ") and sepAt = 0 and digits <> "" then
            sepAt = Len(digits)
        end if
    end for
    if digits = "" or Len(digits) > 4 then return -1
    if sepAt > 0 then
        h = Left(digits, sepAt).ToInt()
        mi = Mid(digits, sepAt + 1).ToInt()
        if Len(digits) - sepAt <> 2 and Len(digits) > sepAt then return -1
    else if Len(digits) <= 2 then
        h = digits.ToInt()
        mi = 0
    else
        h = Left(digits, Len(digits) - 2).ToInt()
        mi = Right(digits, 2).ToInt()
    end if
    if pm or am then
        if h < 1 or h > 12 then return -1
        if pm and h < 12 then h = h + 12
        if am and h = 12 then h = 0
    end if
    if h > 23 or mi > 59 then return -1
    return h * 60 + mi
end function

sub createNewTimer()
    ch = m.ntChannels[m.nt.chIdx]
    if ntStop() <= nowSeconds() then
        showDialog("That time has passed", ["The recording would end at " + formatDate(ntStop()) + "."], ["OK"], onNtBack)
        return
    end if
    title = m.nt.title
    if title = "" then title = ch.name
    conf = { channel: ch.uuid, start: ntStart(), stop: ntStop(), disp_title: title, comment: "Added on Roku" }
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
    if idx = 0 then showNewTimerForm(5)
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
