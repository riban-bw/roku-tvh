' Recording storage line and bar, shared by the Recordings and Timers
' screens. Needs nodes storage, diskTrack and diskUsed (600 wide).

sub initDiskInfo()
    m.storage = m.top.findNode("storage")
    m.diskTrack = m.top.findNode("diskTrack")
    m.diskUsed = m.top.findNode("diskUsed")
    m.diskTask = invalid
end sub

sub loadDiskSpace()
    if m.diskTask <> invalid then return
    m.diskTask = CreateObject("roSGNode", "ApiTask")
    m.diskTask.observeField("response", "onDiskResponse")
    m.diskTask.request = { action: "diskspace", cfg: getConfig() }
    m.diskTask.control = "RUN"
end sub

' The free space below which the bar turns red, from Settings -> Low disk
' warning: "50GB", "50 GB", "500MB", "1.5TB" or "10%" (of the disk).
function lowDiskBytes(total as double) as double
    s = UCase(getConfig().diskWarn).Replace(" ", "")
    if s = "" or s = "OFF" then return 0
    unit = 1024.0 * 1024 * 1024   ' plain numbers are GB
    if Right(s, 1) = "%" then return total * Val(Left(s, Len(s) - 1)) / 100
    if Right(s, 1) = "B" then s = Left(s, Len(s) - 1)
    last = Right(s, 1)
    if last = "T" then
        unit = unit * 1024
    else if last = "M" then
        unit = unit / 1024
    end if
    if last = "T" or last = "G" or last = "M" then s = Left(s, Len(s) - 1)
    return Val(s) * unit
end function

sub onDiskResponse()
    res = m.diskTask.response
    m.diskTask = invalid
    showDiskSpace(res)
end sub

' res: { ok, free, used, total } (bytes); also from push messages.
sub showDiskSpace(res as object)
    if res.ok = false or res.total = invalid or res.total <= 0 then
        m.storage.text = ""
        m.diskTrack.visible = false
        m.diskUsed.visible = false
        return
    end if
    m.storage.text = "Disk: recordings " + formatSize(res.used) + "  " + Chr(183) + "  " + formatSize(res.free) + " free of " + formatSize(res.total)
    frac = 1 - res.free / res.total   ' everything on the disk, not just recordings
    if frac < 0 then frac = 0
    if frac > 1 then frac = 1
    m.diskUsed.width = 600 * frac
    m.diskUsed.color = "0x2E9BFFFF"
    if res.free < lowDiskBytes(res.total) then m.diskUsed.color = "0xFF5A5AFF"
    m.diskTrack.visible = true
    m.diskUsed.visible = true
end sub
