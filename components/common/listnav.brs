' Shared list navigation for MarkupList / LabelList screens.

' Lists pass Up/Down on to their parent only when they cannot move, i.e. at
' the first or last item: wrap around to the other end.
function listWrapKey(list as object, key as string) as boolean
    content = list.content
    if content = invalid then return false
    n = content.getChildCount()
    if n < 2 then return false
    if key = "down" and list.itemFocused = n - 1 then
        list.jumpToItem = 0
        return true
    else if key = "up" and list.itemFocused = 0 then
        list.jumpToItem = n - 1
        return true
    end if
    return false
end function

' Move focus a page (rows items) up (dir = -1) or down (dir = 1); no wrap.
sub listPage(list as object, dir as integer, rows as integer)
    content = list.content
    if content = invalid then return
    n = content.getChildCount()
    if n = 0 then return
    idx = list.itemFocused + dir * rows
    if idx < 0 then idx = 0
    if idx > n - 1 then idx = n - 1
    if idx <> list.itemFocused then list.jumpToItem = idx
end sub
