' Shared dialog helpers. The including component must set m.focusTarget to
' the node that should receive focus once the dialog goes away.
'
' cb is a function reference called with the selected button index, or -1
' when the dialog was dismissed with Back.

' Menu with optional scrollable text (see MenuDialog). Shown as a child of
' this component so it sits on top of the screen (and over video).
sub showDialog(title as string, message as object, buttons as object, cb as dynamic, selected = 0 as integer)
    closeDialog(false)
    d = CreateObject("roSGNode", "MenuDialog")
    d.title = title
    d.message = message
    d.buttons = buttons
    d.selected = selected
    d.observeField("buttonSelected", "onDialogButton")
    d.observeField("wasClosed", "onDialogClosed")
    m.dialog = d
    m.dialogIsKeyboard = false
    m.dialogCb = cb
    m.top.appendChild(d)
    d.setFocus(true)
end sub

' On-screen keyboard (system dialog). The entered text is in m.dialogText
' when cb runs.
sub showTextDialog(title as string, message as object, text as string, buttons as object, cb as dynamic)
    closeDialog(false)
    d = CreateObject("roSGNode", "StandardKeyboardDialog")
    d.title = title
    d.message = message
    d.text = text
    d.buttons = buttons
    d.observeField("buttonSelected", "onDialogButton")
    d.observeField("wasClosed", "onDialogClosed")
    m.dialog = d
    m.dialogIsKeyboard = true
    m.dialogCb = cb
    m.top.getScene().dialog = d
end sub

sub onDialogButton()
    if m.dialog = invalid then return
    idx = m.dialog.buttonSelected
    m.dialogText = ""
    if m.dialogIsKeyboard = true then m.dialogText = m.dialog.text
    cb = m.dialogCb
    closeDialog(true)
    if isFunc(cb) then cb(idx)
end sub

sub onDialogClosed()
    if m.dialog = invalid then return
    cb = m.dialogCb
    closeDialog(true)
    if isFunc(cb) then cb(-1)
end sub

sub closeDialog(refocus as boolean)
    if m.dialog <> invalid then
        m.dialog.unobserveField("buttonSelected")
        m.dialog.unobserveField("wasClosed")
        if m.dialogIsKeyboard = true then
            m.dialog.close = true
        else
            m.top.removeChild(m.dialog)
        end if
        m.dialog = invalid
    end if
    m.dialogCb = invalid
    m.dialogIsKeyboard = false
    if refocus and m.focusTarget <> invalid then m.focusTarget.setFocus(true)
end sub

function dialogOpen() as boolean
    return m.dialog <> invalid
end function

function isFunc(v as dynamic) as boolean
    t = type(v)
    return t = "Function" or t = "roFunction"
end function
