sub init()
    m.panel = m.top.findNode("panel")
    m.panelBg = m.top.findNode("panelBg")
    m.panelAccent = m.top.findNode("panelAccent")
    m.title = m.top.findNode("title")
    m.textClip = m.top.findNode("textClip")
    m.text = m.top.findNode("text")
    m.textTrack = m.top.findNode("textTrack")
    m.textThumb = m.top.findNode("textThumb")
    m.scrollHint = m.top.findNode("scrollHint")
    m.buttonGroup = m.top.findNode("buttonGroup")
    m.highlight = m.top.findNode("highlight")
    m.buttonLabels = m.top.findNode("buttonLabels")

    m.btnH = 72
    m.btnGap = 10
    m.sel = 0
    m.scroll = 0
    m.maxScroll = 0
    m.areaH = 0
end sub

sub layout()
    msg = m.top.message
    btns = m.top.buttons
    text = ""
    if msg <> invalid then text = msg.Join(Chr(10)).Trim()
    hasText = text <> ""
    n = btns.Count()

    if hasText and n = 0 then
        ' an information view: no menu, Back (or OK) closes it
        panelW = 1200
        btnX = 40
        btnW = 0
        textX = 40
        textW = panelW - 50
    else if hasText then
        panelW = 1500
        btnX = 40
        btnW = 510
        textX = 600
        textW = 860
    else
        panelW = 760
        textX = 0
        textW = 0
        btnX = 40
        btnW = 680
    end if

    m.panelAccent.width = panelW
    m.title.width = panelW - 80
    m.title.translation = [40, 36]
    m.title.text = m.top.title
    titleH = m.title.boundingRect().height
    if titleH < 40 then titleH = 40
    contentY = 36 + titleH + 30

    ' buttons
    m.buttonLabels.removeChildrenIndex(m.buttonLabels.getChildCount(), 0)
    for i = 0 to n - 1
        l = CreateObject("roSGNode", "Label")
        l.text = btns[i]
        l.width = btnW - 40
        l.height = m.btnH
        l.translation = [20, i * (m.btnH + m.btnGap)]
        l.vertAlign = "center"
        l.font = "font:MediumSystemFont"
        l.color = "0xFFFFFFFF"
        m.buttonLabels.appendChild(l)
    end for
    buttonsH = n * (m.btnH + m.btnGap) - m.btnGap
    if buttonsH < 0 then buttonsH = 0
    m.highlight.visible = n > 0
    m.highlight.width = btnW
    m.highlight.height = m.btnH
    m.buttonGroup.translation = [btnX, contentY]

    ' text
    m.scroll = 0
    m.maxScroll = 0
    m.areaH = 0
    overflow = false
    if hasText then
        m.text.width = textW - 30
        m.text.text = text
        fullH = m.text.boundingRect().height
        m.areaH = 600
        if fullH < m.areaH then m.areaH = fullH
        if buttonsH > m.areaH and fullH > m.areaH then m.areaH = buttonsH
        if fullH > m.areaH then
            overflow = true
            m.maxScroll = fullH - m.areaH
        end if
        m.textClip.translation = [textX, contentY]
        m.textClip.clippingRect = [0, 0, textW - 30, m.areaH]
        m.textTrack.translation = [textX + textW - 12, contentY]
        m.textTrack.height = m.areaH
        if overflow then
            m.textThumb.height = m.areaH * m.areaH / fullH
        end if
    else
        m.text.text = ""
    end if
    m.textClip.visible = hasText
    m.textTrack.visible = overflow
    m.textThumb.visible = overflow
    m.scrollHint.visible = overflow or n = 0

    contentH = buttonsH
    if m.areaH > contentH then contentH = m.areaH
    panelH = contentY + contentH + 40
    hint = ""
    if overflow then hint = "{left}{right}  scroll"
    if n = 0 then
        if hint <> "" then hint = hint + "      "
        hint = hint + "{back}  close"
    end if
    if hint <> "" then
        m.scrollHint.translation = [textX, contentY + contentH + 12]
        showHint(m.scrollHint, hint)
        panelH = panelH + 30
    else
        showHint(m.scrollHint, "")   ' also hides the icons
    end if

    m.panelBg.width = panelW
    m.panelBg.height = panelH
    m.panel.translation = [Int((1920 - panelW) / 2), Int((1080 - panelH) / 2)]

    m.sel = m.top.selected
    if m.sel < 0 or m.sel >= n then m.sel = 0
    updateSelection()
    updateScroll()
end sub

sub updateSelection()
    m.highlight.translation = [0, m.sel * (m.btnH + m.btnGap)]
end sub

sub updateScroll()
    m.text.translation = [0, -m.scroll]
    if m.maxScroll > 0 then
        free = m.areaH - m.textThumb.height
        m.textThumb.translation = [m.textTrack.translation[0], m.textTrack.translation[1] + free * m.scroll / m.maxScroll]
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return true
    n = m.top.buttons.Count()
    if key = "up" and n > 0 then
        m.sel = (m.sel - 1 + n) mod n
        updateSelection()
    else if key = "down" and n > 0 then
        m.sel = (m.sel + 1) mod n
        updateSelection()
    else if key = "right" then
        m.scroll = m.scroll + Int(m.areaH * 0.8)
        if m.scroll > m.maxScroll then m.scroll = m.maxScroll
        updateScroll()
    else if key = "left" then
        m.scroll = m.scroll - Int(m.areaH * 0.8)
        if m.scroll < 0 then m.scroll = 0
        updateScroll()
    else if key = "OK" and n > 0 then
        m.top.buttonSelected = m.sel
    else if key = "back" or key = "options" or key = "OK" then
        m.top.wasClosed = true
    end if
    return true   ' modal: swallow everything
end function
