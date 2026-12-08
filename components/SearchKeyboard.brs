sub init()
    m.grid = m.top.findNode("grid")
    m.textLabel = m.top.findNode("textLabel")
    m.cols = 6
    keys = []
    for each ch in "abcdefghijklmnopqrstuvwxyz1234567890".Split("")
        keys.Push(ch)
    end for
    for each k in ["space", "del", "clear", "'", "-", "&"]
        keys.Push(k)
    end for
    root = CreateObject("roSGNode", "ContentNode")
    for each k in keys
        c = root.createChild("ContentNode")
        c.title = k
    end for
    m.keys = keys
    m.grid.content = root
    m.grid.observeField("itemSelected", "onKeySelected")
    m.top.observeField("focusedChild", "onFocusChanged")
    m.typed = ""
    showText()
end sub

' Focus given to the keyboard goes to its grid.
sub onFocusChanged()
    if m.top.hasFocus() then m.grid.setFocus(true)
end sub

' text set from outside (e.g. reopening a search)
sub onTextSet()
    if m.top.text <> m.typed then
        m.typed = m.top.text
        showText()
    end if
end sub

sub setText(t as string)
    m.typed = t
    showText()
    m.top.text = t
end sub

sub showText()
    m.textLabel.text = m.typed + "_"
end sub

sub onKeySelected()
    k = m.keys[m.grid.itemSelected]
    t = m.typed
    if k = "space" then
        if t <> "" and Right(t, 1) <> " " then t = t + " "
    else if k = "del" then
        if Len(t) > 0 then t = Left(t, Len(t) - 1)
    else if k = "clear" then
        t = ""
    else
        t = t + k
    end if
    setText(t)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    n = m.keys.Count()
    lastRow = Int((n - 1) / m.cols)
    idx = m.grid.itemFocused
    col = idx mod m.cols
    row = Int(idx / m.cols)
    if key = "up" and row = 0 then
        target = lastRow * m.cols + col
        if target >= n then target = n - 1
        m.grid.jumpToItem = target
        return true
    else if key = "down" and row >= lastRow then
        m.grid.jumpToItem = col
        return true
    else if key = "rewind" then
        if Len(m.typed) > 0 then setText(Left(m.typed, Len(m.typed) - 1))
        return true
    else if key = "fastforward" then
        if m.typed <> "" and Right(m.typed, 1) <> " " then setText(m.typed + " ")
        return true
    end if
    return false
end function
