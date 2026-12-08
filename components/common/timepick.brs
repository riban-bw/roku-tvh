' Picking a timer's start (day and time) or end (time) with spin wheels
' (SpinDialog via common/dialog.brs). Used by the new-timer form and the
' timer editor. cb is called with the chosen epoch, or -1 for Back.

' Epoch of local midnight at the start of the day containing t.
function localDayStart(t as integer) as integer
    dt = localTime(t)
    return t - (dt.GetHours() * 3600 + dt.GetMinutes() * 60 + dt.GetSeconds())
end function

' "Today, Tues Dec 8", "Tomorrow, Wed Dec 9", "Thurs Dec 10"
function dayLabel(dayStart as integer) as string
    today = localDayStart(nowSeconds())
    d = Int((dayStart - today + 43200) / 86400)
    s = localTime(dayStart).AsDateString("short-month-short-weekday")
    p = Instr(1, s, ",")   ' drop the year
    if p > 0 then s = Left(s, p - 1)
    if d = 0 then return "Today, " + s
    if d = 1 then return "Tomorrow, " + s
    return s
end function

' "Today, Tues Dec 8, 9:00 PM"
function dayTimeLabel(t as integer) as string
    return dayLabel(localDayStart(t)) + ", " + formatTime(t)
end function

' "Tues Dec 8, 9:00 PM", for menu lines
function shortDayTime(t as integer) as string
    s = localTime(localDayStart(t)).AsDateString("short-month-short-weekday")
    p = Instr(1, s, ",")
    if p > 0 then s = Left(s, p - 1)
    return s + ", " + formatTime(t)
end function

' "12 AM" ... "11 PM": the hour wheel carries AM/PM, so spinning past
' 11 AM gives 12 PM
function tpHourValues() as object
    v = []
    for h = 0 to 23
        h12 = h mod 12
        if h12 = 0 then h12 = 12
        if h < 12 then v.Push(h12.ToStr() + " AM") else v.Push(h12.ToStr() + " PM")
    end for
    return v
end function

function tpMinuteValues() as object
    v = []
    for mi = 0 to 59
        v.Push(pad2(mi))
    end for
    return v
end function

' hour and minute columns set to the time of day of t
function tpTimeColumns(t as integer) as object
    dt = localTime(t)
    return [
        { values: tpHourValues(), sel: dt.GetHours(), width: 180 }
        { values: tpMinuteValues(), sel: dt.GetMinutes(), width: 120 }
    ]
end function

' seconds after midnight from the hour and minute wheel indexes
function tpSeconds(hIdx as integer, mIdx as integer) as integer
    return hIdx * 3600 + mIdx * 60
end function

' Day (today and the next 13 days) and time.
sub pickDayTime(title as string, t as integer, cb as dynamic)
    today = localDayStart(nowSeconds())
    m.tpDays = []
    labels = []
    sel = 0
    tDay = localDayStart(t)
    if tDay < today then   ' already started: keep its day selectable
        m.tpDays.Push(tDay)
        labels.Push(dayLabel(tDay))
    end if
    for d = 0 to 13
        ds = localDayStart(today + d * 86400 + 43200)   ' noon: safe across clock changes
        m.tpDays.Push(ds)
        labels.Push(dayLabel(ds))
    end for
    if tDay > m.tpDays[m.tpDays.Count() - 1] then
        m.tpDays.Push(tDay)
        labels.Push(dayLabel(tDay))
    end if
    for i = 0 to m.tpDays.Count() - 1
        if m.tpDays[i] = tDay then sel = i
    end for
    cols = [{ values: labels, sel: sel, width: 400, wrap: false }]
    cols.Append(tpTimeColumns(t))
    m.tpMode = "daytime"
    m.tpCb = cb
    showSpinDialog(title, [], cols, onTpDone, invalid, 1)
end sub

' End time: the next such time after start (so possibly the next day).
sub pickEndTime(title as string, start as integer, finish as integer, cb as dynamic)
    m.tpMode = "end"
    m.tpStartAt = start
    m.tpCb = cb
    showSpinDialog(title, tpEndMessage(finish), tpTimeColumns(finish), onTpDone, onTpEndLive)
end sub

function tpEndMessage(finish as integer) as object
    s = "Starts " + dayTimeLabel(m.tpStartAt) + ".  Length " + formatLength(finish - m.tpStartAt)
    if localDayStart(finish) <> localDayStart(m.tpStartAt) then s = s + ", ending the next day"
    return [s + "."]
end function

sub onTpEndLive(vals as object)
    if m.dialog <> invalid then m.dialog.message = tpEndMessage(tpEpoch(vals))
end sub

function tpEpoch(vals as object) as integer
    if m.tpMode = "daytime" then
        return m.tpDays[vals[0]] + tpSeconds(vals[1], vals[2])
    end if
    t = localDayStart(m.tpStartAt) + tpSeconds(vals[0], vals[1])
    if t <= m.tpStartAt then t = t + 86400
    return t
end function

sub onTpDone(idx as integer)
    cb = m.tpCb
    m.tpCb = invalid
    if idx < 0 then
        cb(-1)
    else
        cb(tpEpoch(m.dialogValues))
    end if
end sub
