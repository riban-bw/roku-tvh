sub init()
    m.panel = m.top.findNode("panel")
    m.panelBg = m.top.findNode("panelBg")
    m.panelAccent = m.top.findNode("panelAccent")
    m.title = m.top.findNode("title")
    m.message = m.top.findNode("message")
    m.wheels = m.top.findNode("wheels")
    m.hint = m.top.findNode("hint")
    m.rows = 5        ' values shown per column; the middle one is selected
    m.rowH = 64
    m.gap = 16
    m.sel = []
    m.cols = []
    m.focus = 0
end sub

sub layout()
    cols = m.top.columns
    if cols = invalid or cols.Count() = 0 then return
    m.cols = cols
    m.sel = []
    m.colNodes = []
    m.wheels.removeChildrenIndex(m.wheels.getChildCount(), 0)
    x = 0
    for i = 0 to cols.Count() - 1
        c = cols[i]
        w = c.width
        if w = invalid then w = 140
        s = c.sel
        if s = invalid then s = 0
        m.sel.Push(s)
        g = m.wheels.createChild("Group")
        g.translation = [x, 0]
        bg = g.createChild("Rectangle")
        bg.width = w
        bg.height = m.rows * m.rowH
        bg.color = "0x15212BFF"
        hl = g.createChild("Rectangle")
        hl.width = w
        hl.height = m.rowH
        hl.translation = [0, Int(m.rows / 2) * m.rowH]
        labels = []
        for r = 0 to m.rows - 1
            l = g.createChild("Label")
            l.width = w
            l.height = m.rowH
            l.horizAlign = "center"
            l.vertAlign = "center"
            l.translation = [0, r * m.rowH]
            labels.Push(l)
        end for
        m.colNodes.Push({ hl: hl, labels: labels, w: w })
        x = x + w + m.gap
    end for
    wheelsW = x - m.gap

    panelW = wheelsW + 80
    if panelW < 820 then panelW = 820
    wheelX = Int((panelW - wheelsW) / 2)
    wheelY = 120
    msg = m.top.message
    if msg <> invalid and msg.Count() > 0 then wheelY = 190
    panelH = wheelY + m.rows * m.rowH + 90
    m.wheels.translation = [wheelX, wheelY]
    m.title.text = m.top.title
    m.title.width = panelW - 80
    m.message.width = panelW - 80
    m.hint.translation = [40, panelH - 56]
    m.hint.width = panelW - 80
    showHint(m.hint, "{up}{down}  Change    {left}{right}  Move    OK  Set    {back}  Cancel")
    m.panelBg.width = panelW
    m.panelBg.height = panelH
    m.panelAccent.width = panelW
    m.panel.translation = [Int((1920 - panelW) / 2), Int((1080 - panelH) / 2)]

    m.focus = m.top.focusColumn
    if m.focus < 0 or m.focus >= cols.Count() then m.focus = 0
    showMessage()
    render()
    m.top.values = m.sel
end sub

sub showMessage()
    msg = m.top.message
    if msg = invalid then m.message.text = "" else m.message.text = msg.Join(Chr(10))
end sub

' Value shown at offset d from the selection (positive: above), or "".
function valueAt(c as integer, d as integer) as string
    vals = m.cols[c].values
    n = vals.Count()
    i = m.sel[c] + d
    if m.cols[c].wrap = false then
        if i < 0 or i >= n then return ""
    else
        i = ((i mod n) + n) mod n
    end if
    return vals[i]
end function

sub render()
    mid = Int(m.rows / 2)
    for c = 0 to m.colNodes.Count() - 1
        cn = m.colNodes[c]
        focused = (c = m.focus)
        if focused then cn.hl.color = "0x2E9BFFFF" else cn.hl.color = "0x2A3642FF"
        for r = 0 to m.rows - 1
            ' later values above, so Up brings the one above into the middle
            d = mid - r
            l = cn.labels[r]
            l.text = valueAt(c, d)
            if d = 0 then
                l.font = "font:MediumBoldSystemFont"
                l.color = "0xFFFFFFFF"
            else
                l.font = "font:MediumSystemFont"
                if Abs(d) = 1 then l.color = "0x9AA6B2FF" else l.color = "0x56636FFF"
            end if
        end for
    end for
end sub

sub spin(d as integer)
    c = m.focus
    n = m.cols[c].values.Count()
    if n = 0 then return
    s = m.sel[c] + d
    if m.cols[c].wrap = false then
        if s < 0 then s = 0
        if s > n - 1 then s = n - 1
    else
        s = ((s mod n) + n) mod n
    end if
    if s = m.sel[c] then return
    m.sel[c] = s
    render()
    m.top.values = m.sel
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return true
    n = m.cols.Count()
    if key = "up" then
        spin(1)
    else if key = "down" then
        spin(-1)
    else if key = "fastforward" then
        spin(10)
    else if key = "rewind" then
        spin(-10)
    else if key = "left" and n > 0 then
        m.focus = (m.focus - 1 + n) mod n
        render()
    else if key = "right" and n > 0 then
        m.focus = (m.focus + 1) mod n
        render()
    else if key = "OK" then
        m.top.values = m.sel
        m.top.buttonSelected = 0
    else if key = "back" or key = "options" then
        m.top.wasClosed = true
    end if
    return true   ' modal: swallow everything
end function
