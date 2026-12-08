'' Timer editor menu, shared by the Timers screen and the TV guide.
' openTimerEditor(timer) shows it; the including screen defines
' timerEditFinished(changed as boolean), called when the editor closes
' (changed = the timer was saved, cancelled or stopped). Needs dialog.brs.

sub openTimerEditor(t as object)
    m.priorities = timerPriorities()
    m.paddings = [0, 1, 2, 5, 10, 15, 30, 45, 60]
    ' a copy: changes are only sent (and shown in the list) on "Save changes"
    m.edit = {}
    m.edit.Append(t)
    m.editDirty = false
    m.lastTimerSel = 0
    showTimerMenu(0)
end sub

function timerPriorities() as object
    return [
        { v: 0, label: "Important" }
        { v: 1, label: "High" }
        { v: 2, label: "Normal" }
        { v: 3, label: "Low" }
        { v: 4, label: "Unimportant" }
    ]
end function

function priorityLabel(v as integer) as string
    for each p in timerPriorities()
        if p.v = v then return p.label
    end for
    return "Default"
end function

function paddingLabel(v as integer) as string
    if v <= 0 then return "Default"
    return v.ToStr() + " min"
end function

sub showTimerMenu(sel as integer)
    t = m.edit
    lines = []
    if t.subtitle <> "" then lines.Push(t.subtitle)
    when = formatDate(t.start)
    if t.finish > 0 then when = when + " - " + formatTime(t.finish)
    lines.Push(when)
    if t.channel <> "" then lines.Push(t.channel)
    if t.status = "recording" then lines.Push("Recording now")
    if t.comment <> "" then lines.Push(t.comment)
    if t.description <> "" then
        lines.Push("")
        lines.Append(descLines(t.title, t.description))
    end if

    m.timerActions = []
    labels = []
    enabledText = "Yes"
    if not t.enabled then enabledText = "No"
    labels.Push("Enabled: " + enabledText)
    m.timerActions.Push("enabled")
    if t.manual = true then
        if t.status <> "recording" then
            labels.Push("Start: " + shortDayTime(t.start))
            m.timerActions.Push("start")
        end if
        endText = formatTime(t.finish)
        if localDayStart(t.finish) <> localDayStart(t.start) then endText = endText + " (next day)"
        labels.Push("End: " + endText)
        m.timerActions.Push("end")
    end if
    labels.Push("Start early: " + paddingLabel(t.startExtra))
    m.timerActions.Push("startExtra")
    labels.Push("End late: " + paddingLabel(t.stopExtra))
    m.timerActions.Push("stopExtra")
    labels.Push("Priority: " + priorityLabel(t.pri))
    m.timerActions.Push("pri")
    if m.editDirty then
        labels.Push("Save changes")
        m.timerActions.Push("save")
    end if
    if t.status = "recording" then
        labels.Push("Cancel timer & stop recording")
        m.timerActions.Push("stop")
    else
        labels.Push("Cancel timer")
        m.timerActions.Push("delete")
    end if
    labels.Push("Close")
    m.timerActions.Push("close")
    title = t.title
    if m.editDirty then title = title + "  (unsaved)"
    showDialog(title, lines, labels, onTimerMenu, sel)
end sub

sub onTimerMenu(idx as integer)
    if idx < 0 then
        if m.editDirty then
            m.lastTimerSel = 0
            showDialog("Discard changes?", ["Your changes to this timer have not been saved."], ["Save changes", "Discard", "Keep editing"], onTimerDiscardChoice)
        else
            timerEditFinished(false)
        end if
        return
    end if
    action = m.timerActions[idx]
    m.lastTimerSel = idx
    if action = "enabled" then
        m.edit.enabled = not m.edit.enabled
        m.editDirty = true
        showTimerMenu(idx)
    else if action = "start" then
        pickDayTime("Start", m.edit.start, onTimerStartPicked)
    else if action = "end" then
        pickEndTime("End", m.edit.start, m.edit.finish, onTimerEndPicked)
    else if action = "startExtra" or action = "stopExtra" then
        m.padField = action
        labels = []
        sel = 0
        for i = 0 to m.paddings.Count() - 1
            labels.Push(paddingLabel(m.paddings[i]))
            if m.paddings[i] = m.edit[action] then sel = i
        end for
        title = "Start recording early by"
        if action = "stopExtra" then title = "Keep recording after the end for"
        showDialog(title, [], labels, onTimerPaddingChoice, sel)
    else if action = "pri" then
        labels = []
        sel = 2
        for i = 0 to m.priorities.Count() - 1
            labels.Push(m.priorities[i].label)
            if m.priorities[i].v = m.edit.pri then sel = i
        end for
        showDialog("Priority", [], labels, onTimerPriorityChoice, sel)
    else if action = "close" then
        timerEditFinished(false)
    else if action = "save" then
        saveTimerEdit()
    else if action = "delete" then
        showDialog("Cancel timer?", [m.edit.title, formatDate(m.edit.start)], ["Cancel timer", "Keep it"], onTimerDeleteConfirm, 1)
    else if action = "stop" then
        showDialog("Cancel timer & stop recording?", [m.edit.title, "", "The part recorded so far is kept with your recordings."], ["Cancel timer & stop recording", "Keep recording"], onTimerStopConfirm, 1)
    end if
end sub

sub onTimerDiscardChoice(idx as integer)
    if idx = 0 then
        saveTimerEdit()
    else if idx = 1 then
        timerEditFinished(false)
    else if idx = 2 or idx < 0 then
        showTimerMenu(m.lastTimerSel)
    end if
end sub

sub onTimerPaddingChoice(idx as integer)
    if idx >= 0 then
        v = m.paddings[idx]
        if v <> m.edit[m.padField] then
            m.edit[m.padField] = v
            m.editDirty = true
        end if
    end if
    showTimerMenu(m.lastTimerSel)
end sub

sub onTimerPriorityChoice(idx as integer)
    if idx >= 0 then
        v = m.priorities[idx].v
        if v <> m.edit.pri then
            m.edit.pri = v
            m.editDirty = true
        end if
    end if
    showTimerMenu(m.lastTimerSel)
end sub

sub onTimerDeleteConfirm(idx as integer)
    if idx <> 0 then
        showTimerMenu(m.lastTimerSel)
        return
    end if
    timerEditRun({ action: "timerDelete", uuid: m.edit.uuid })
end sub

sub onTimerStopConfirm(idx as integer)
    if idx <> 0 then
        showTimerMenu(m.lastTimerSel)
        return
    end if
    timerEditRun({ action: "timerStop", uuid: m.edit.uuid })
end sub

sub onTimerStartPicked(t as integer)
    if t >= 0 and t <> m.edit.start then
        ' keep the length when the start moves
        m.edit.finish = t + (m.edit.finish - m.edit.start)
        m.edit.start = t
        m.edit.timesChanged = true
        m.editDirty = true
    end if
    showTimerMenu(m.lastTimerSel)
end sub

sub onTimerEndPicked(t as integer)
    if t >= 0 and t <> m.edit.finish then
        m.edit.finish = t
        m.edit.timesChanged = true
        m.editDirty = true
    end if
    showTimerMenu(m.lastTimerSel)
end sub

sub saveTimerEdit()
    node = { uuid: m.edit.uuid, enabled: m.edit.enabled, start_extra: m.edit.startExtra, stop_extra: m.edit.stopExtra }
    if m.edit.timesChanged = true then
        node.start = m.edit.start
        node["stop"] = m.edit.finish
    end if
    if m.edit.pri >= 0 then node.pri = m.edit.pri
    timerEditRun({ action: "timerSave", node: node })
end sub

sub timerEditRun(req as object)
    req.cfg = getConfig()
    m.timerTask = CreateObject("roSGNode", "ApiTask")
    m.timerTask.observeField("response", "onTimerEditResponse")
    m.timerTask.request = req
    m.timerTask.control = "RUN"
end sub

sub onTimerEditResponse()
    res = m.timerTask.response
    m.timerTask = invalid
    if not res.ok then
        showDialog("Could not update the timer", [res.error], ["Back to timer", "Close"], onTimerErrorChoice)
        return
    end if
    m.editDirty = false
    timerEditFinished(true)
end sub

sub onTimerErrorChoice(idx as integer)
    if idx = 0 then
        showTimerMenu(m.lastTimerSel)
    else
        timerEditFinished(false)
    end if
end sub

