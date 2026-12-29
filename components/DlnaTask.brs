' DLNA (UPnP AV) media server client: finding servers (SSDP), reading a
' server's description, and browsing its ContentDirectory.

sub init()
    m.top.functionName = "runTask"
end sub

sub runTask()
    req = m.top.request
    a = req.action
    if a = "discover" then
        res = discoverServers()
    else if a = "probe" then
        res = probeServer(req.location)
    else if a = "browse" then
        lite = (req.lite <> invalid and req.lite = true)
        res = browse(req.control, req.id, req.start, req.count, lite)
        res.id = req.id
        res.start = req.start
        res.lite = lite
    else if a = "gather" then
        res = gatherTracks(req.control, req.id)
        res.id = req.id
        res.title = req.title
    else
        res = { ok: false, error: "Unknown action " + a }
    end if
    m.top.response = res
end sub

' ---------- Finding servers ----------

' { ok, servers: [{ name, location }] }: media servers that answer an SSDP
' search within about three seconds.
function discoverServers() as object
    port = CreateObject("roMessagePort")
    sock = CreateObject("roDatagramSocket")
    sock.SetMessagePort(port)
    addr = CreateObject("roSocketAddress")
    addr.SetAddress("239.255.255.250:1900")
    sock.SetSendToAddress(addr)
    sock.NotifyReadable(true)
    msg = "M-SEARCH * HTTP/1.1" + Chr(13) + Chr(10)
    msg = msg + "HOST: 239.255.255.250:1900" + Chr(13) + Chr(10)
    msg = msg + "MAN: " + Chr(34) + "ssdp:discover" + Chr(34) + Chr(13) + Chr(10)
    msg = msg + "MX: 2" + Chr(13) + Chr(10)
    msg = msg + "ST: urn:schemas-upnp-org:device:MediaServer:1" + Chr(13) + Chr(10) + Chr(13) + Chr(10)
    sock.SendStr(msg)
    locations = {}
    order = []
    timer = CreateObject("roTimespan")
    resent = false
    while timer.TotalMilliseconds() < 3000
        if not resent and timer.TotalMilliseconds() > 1000 then
            sock.SendStr(msg)   ' UDP: once more in case the first was lost
            resent = true
        end if
        ev = wait(250, port)
        if type(ev) = "roSocketEvent" and sock.IsReadable() then
            data = sock.ReceiveStr(4096)
            for each line in data.Split(Chr(10))
                if LCase(Left(line, 9)) = "location:" then
                    loc = Mid(line, 10).Trim()
                    if loc <> "" and not locations.DoesExist(loc) then
                        locations[loc] = true
                        order.Push(loc)
                    end if
                end if
            end for
        end if
    end while
    sock.Close()
    servers = []
    for each loc in order
        d = readDescription(loc)
        if d.ok then servers.Push({ name: d.name, location: loc })
    end for
    return { ok: true, servers: servers }
end function

' ---------- A server's description ----------

' "192.168.1.245:8200" or "http://host:port" without a path: MiniDLNA's
' description path is assumed.
function descriptionUrl(location as string) as string
    s = location.Trim()
    if s = "" then return ""
    if Instr(1, s, "://") = 0 then s = "http://" + s
    rest = Mid(s, Instr(1, s, "://") + 3)
    if Instr(1, rest, "/") = 0 then s = s + "/rootDesc.xml"
    return s
end function

' "http://host:port" of a URL.
function urlOrigin(url as string) as string
    p = Instr(1, url, "://")
    if p = 0 then return ""
    slash = Instr(p + 3, url, "/")
    if slash = 0 then return url
    return Left(url, slash - 1)
end function

function absUrl(base as string, ref as string) as string
    if ref = "" then return ""
    if Instr(1, ref, "://") > 0 then return ref
    if Left(ref, 1) = "/" then return urlOrigin(base) + ref
    b = base
    q = Instr(1, b, "?")
    if q > 0 then b = Left(b, q - 1)
    k = 0
    i = Instr(1, b, "/")
    while i > 0
        k = i
        i = Instr(k + 1, b, "/")
    end while
    if k > Instr(1, b, "://") + 2 then return Left(b, k) + ref
    return b + "/" + ref
end function

' { ok, name, control } from the device description.
function readDescription(location as string) as object
    url = descriptionUrl(location)
    if url = "" then return { ok: false, error: "No server address." }
    r = httpGet(url)
    if r.code <> 200 then return { ok: false, error: "No answer from " + url + " (" + r.code.ToStr() + ")" }
    xml = CreateObject("roXMLElement")
    if not xml.Parse(r.body) then return { ok: false, error: "Not a UPnP device description: " + url }
    base = url
    urlBase = childText(xml, "URLBase")
    if urlBase <> "" then base = urlBase
    dev = firstChild(xml, "device")
    if dev = invalid then return { ok: false, error: "No device in " + url }
    name = childText(dev, "friendlyName")
    control = findContentDirectory(dev, base)
    if control = "" then return { ok: false, error: name + " is not a media server." }
    return { ok: true, name: name, control: control, location: url }
end function

' The ContentDirectory control URL, searching embedded devices too.
function findContentDirectory(dev as object, base as string) as string
    services = firstChild(dev, "serviceList")
    if services <> invalid then
        for each s in services.GetChildElements()
            if Instr(1, childText(s, "serviceType"), "ContentDirectory") > 0 then
                return absUrl(base, childText(s, "controlURL"))
            end if
        end for
    end if
    devices = firstChild(dev, "deviceList")
    if devices <> invalid then
        for each d in devices.GetChildElements()
            c = findContentDirectory(d, base)
            if c <> "" then return c
        end for
    end if
    return ""
end function

' { ok, name, control, video, music }: video and music are the object ids
' of the folders to show under Video and Music ("" when there is nothing).
function probeServer(location as string) as object
    d = readDescription(location)
    if not d.ok then return d
    video = ""
    music = ""
    top = browse(d.control, "0", 0, 50)
    if top.ok then
        for each it in top.items
            if it.kind = "folder" then
                t = LCase(it.title)
                if video = "" and (t = "video" or t = "videos" or t = "movies" or t = "films") then video = it.id
                if music = "" and (t = "music" or t = "audio") then music = it.id
            end if
        end for
    end if
    ' MiniDLNA keeps Music in "1" and Video in "2", whatever its root shows
    if music = "" and folderTitle(d.control, "1") = "music" then music = "1"
    if video = "" and folderTitle(d.control, "2") = "video" then video = "2"
    if video <> "" and not hasMedia(d.control, video) then video = ""
    if music <> "" and not hasMedia(d.control, music) then music = ""
    return { ok: true, name: d.name, control: d.control, location: d.location, video: video, music: music }
end function

function folderTitle(control as string, id as string) as string
    r = soapBrowse(control, id, "BrowseMetadata", 0, 1)
    if not r.ok or r.items.Count() = 0 then return ""
    return LCase(r.items[0].title)
end function

' Whether a folder has anything in it, one level down (MiniDLNA lists its
' views, e.g. "All Video", even when they are empty).
function hasMedia(control as string, id as string) as boolean
    r = browse(control, id, 0, 50)
    if not r.ok then return false
    for each it in r.items
        if it.kind <> "folder" then return true
        if it.count > 0 then return true
    end for
    return false
end function

' ---------- Browsing ----------

' { ok, items }: the audio tracks in a folder and the folders inside it
' (three levels down, e.g. an artist's albums), in the server's order, at
' most 3000.
function gatherTracks(control as string, id as string) as object
    out = []
    m.seen = {}   ' urls already taken: MiniDLNA lists a track under "- All Albums -" and its album
    err = gatherInto(control, id, 3, out, 3000)
    if err <> "" and out.Count() = 0 then return { ok: false, error: err }
    return { ok: true, items: out }
end function

function gatherInto(control as string, id as string, depth as integer, out as object, limit as integer) as string
    folders = []
    start = 0
    while out.Count() < limit
        r = browse(control, id, start, 500)
        if not r.ok then return r.error
        for each it in r.items
            if it.kind = "audio" and it.url <> "" then
                if out.Count() < limit and not m.seen.DoesExist(it.url) then
                    m.seen[it.url] = true
                    out.Push(it)
                end if
            else if it.kind = "folder" then
                folders.Push(it)
            end if
        end for
        start = start + r.items.Count()
        if r.items.Count() = 0 or start >= r.total then exit while
    end while
    if depth > 0 then
        ordered = []
        combined = []
        for each f in folders
            if Left(f.title, 5) = "- All" then combined.Push(f) else ordered.Push(f)
        end for
        ordered.Append(combined)
        folders = ordered
        for each f in folders
            if out.Count() >= limit then exit for
            gatherInto(control, f.id, depth - 1, out, limit)
        end for
    end if
    return ""
end function

' { ok, items, total }: items are { kind ("folder", "video", "audio",
' "image", "other"), id, title, count, url, mime, duration, size, artist,
' album, art, date, track, resolution }.
' lite: ask only for the titles (and kinds), which is several times quicker
' for a large folder (7000 tracks: about 2 s instead of 17 s on MiniDLNA);
' the rest is fetched later for the rows being looked at.
function browse(control as string, id as string, start as integer, count as integer, lite = false as boolean) as object
    filter = "*"
    if lite then filter = "dc:title,@childCount"
    r = soapBrowse(control, id, "BrowseDirectChildren", start, count, filter)
    if lite or not r.ok then return r
    if not isAlbumFolder(control, id, start, r) then return r
    t = soapBrowse(control, id, "BrowseDirectChildren", start, count, filter, "+upnp:originalTrackNumber,+dc:title")
    if not t.ok or t.items.Count() <> r.items.Count() then return r
    for each it in t.items
        it.byTrack = true
    end for
    return t
end function

function isAlbumFolder(control as string, id as string, start as integer, page as object) as boolean
    if page.total > 600 or not isOneAlbum(page.items) then return false
    if start = 0 and page.items.Count() >= page.total then return true
    all = soapBrowse(control, id, "BrowseDirectChildren", 0, 600)
    return all.ok and isOneAlbum(all.items)
end function

function isOneAlbum(items as object) as boolean
    album = ""
    numbered = false
    for each it in items
        if it.kind = "folder" or it.kind = "video" then return false
        if it.kind = "audio" then
            if it.album = "" then return false
            if album <> "" and it.album <> album then return false
            album = it.album
            if it.track > 0 then numbered = true
        end if
    end for
    return numbered
end function

function soapBrowse(control as string, id as string, flag as string, start as integer, count as integer, filter = "*" as string, sort = "+dc:title" as string) as object
    body = "<?xml version=" + q("1.0") + " encoding=" + q("utf-8") + "?>"
    body = body + "<s:Envelope xmlns:s=" + q("http://schemas.xmlsoap.org/soap/envelope/") + " s:encodingStyle=" + q("http://schemas.xmlsoap.org/soap/encoding/") + ">"
    body = body + "<s:Body><u:Browse xmlns:u=" + q("urn:schemas-upnp-org:service:ContentDirectory:1") + ">"
    body = body + "<ObjectID>" + xmlEscape(id) + "</ObjectID><BrowseFlag>" + flag + "</BrowseFlag><Filter>" + xmlEscape(filter) + "</Filter>"
    body = body + "<StartingIndex>" + start.ToStr() + "</StartingIndex><RequestedCount>" + count.ToStr() + "</RequestedCount>"
    body = body + "<SortCriteria>" + xmlEscape(sort) + "</SortCriteria></u:Browse></s:Body></s:Envelope>"
    r = httpPost(control, body, ["SOAPAction:" + q("urn:schemas-upnp-org:service:ContentDirectory:1#Browse"), "Content-Type:text/xml; charset=" + q("utf-8")])
    if r.code <> 200 then return { ok: false, error: "The media server did not answer (" + r.code.ToStr() + ")." }
    env = CreateObject("roXMLElement")
    if not env.Parse(r.body) then return { ok: false, error: "Bad answer from the media server." }
    resp = findDeep(env, "BrowseResponse")
    if resp = invalid then return { ok: false, error: "Bad answer from the media server." }
    total = childText(resp, "TotalMatches").ToInt()
    didlText = childText(resp, "Result")
    items = []
    didl = CreateObject("roXMLElement")
    if didlText <> "" and didl.Parse(didlText) then
        for each e in didl.GetChildElements()
            it = mapObject(e, control)
            if it <> invalid then items.Push(it)
        end for
    end if
    return { ok: true, items: items, total: total }
end function

function mapObject(e as object, control as string) as dynamic
    tag = localName(e.GetName())
    a = e.GetAttributes()
    it = { id: toStr(a.id), title: childText(e, "title"), parent: toStr(a.parentID), count: 0, url: "", mime: "", duration: 0, secs: 0.0, size: 0, artist: "", album: "", art: "", date: "", track: 0, resolution: "" }
    cls = LCase(childText(e, "class"))
    if tag = "container" then
        it.kind = "folder"
        it.count = toStr(a.childCount).ToInt()
    else if tag = "item" then
        if Instr(1, cls, "videoitem") > 0 then
            it.kind = "video"
        else if Instr(1, cls, "audioitem") > 0 then
            it.kind = "audio"
        else if Instr(1, cls, "imageitem") > 0 then
            it.kind = "image"
        else
            it.kind = "other"
        end if
    else
        return invalid
    end if
    it.artist = childText(e, "artist")
    if it.artist = "" then it.artist = childText(e, "creator")
    it.album = childText(e, "album")
    it.art = absUrl(control, childText(e, "albumArtURI"))
    it.date = childText(e, "date")
    it.track = childText(e, "originalTrackNumber").ToInt()
    ' the first http resource
    for each c in e.GetChildElements()
        if localName(c.GetName()) = "res" and it.url = "" then
            u = c.GetText().Trim()
            if LCase(Left(u, 4)) = "http" then
                it.url = u
                ra = c.GetAttributes()
                pi = toStr(ra.protocolInfo).Split(":")
                if pi.Count() >= 3 then it.mime = LCase(pi[2])
                it.duration = hmsSeconds(toStr(ra.duration))
                it.secs = hmsFloat(toStr(ra.duration))   ' exact, for gapless music
                it.size = toNum(ra.size)
                it.resolution = toStr(ra.resolution)
            end if
        end if
    end for
    return it
end function

' "1:02:03.500" -> 3723
function hmsFloat(s as string) as float
    if s = "" then return 0
    total = 0.0
    for each p in s.Split(":")
        total = total * 60 + Val(p)
    end for
    return total
end function

function hmsSeconds(s as string) as integer
    if s = "" then return 0
    parts = s.Split(":")
    total = 0.0
    for each p in parts
        total = total * 60 + Val(p)
    end for
    return Int(total)
end function

' ---------- XML helpers (names may carry a namespace prefix) ----------

function localName(n as string) as string
    c = Instr(1, n, ":")
    if c > 0 then return Mid(n, c + 1)
    return n
end function

function firstChild(e as object, name as string) as dynamic
    kids = e.GetChildElements()
    if kids = invalid then return invalid
    for each c in kids
        if localName(c.GetName()) = name then return c
    end for
    return invalid
end function

function childText(e as object, name as string) as string
    c = firstChild(e, name)
    if c = invalid then return ""
    return c.GetText().Trim()
end function

function findDeep(e as object, name as string) as dynamic
    if localName(e.GetName()) = name then return e
    kids = e.GetChildElements()
    if kids = invalid then return invalid
    for each c in kids
        f = findDeep(c, name)
        if f <> invalid then return f
    end for
    return invalid
end function

function q(s as string) as string
    return Chr(34) + s + Chr(34)
end function

function xmlEscape(s as string) as string
    return s.Replace("&", "&amp;").Replace("<", "&lt;").Replace(">", "&gt;")
end function

' ---------- HTTP ----------

function httpGet(url as string) as object
    return httpDo("GET", url, "", [])
end function

function httpPost(url as string, body as string, headers as object) as object
    return httpDo("POST", url, body, headers)
end function

function httpDo(method as string, url as string, body as string, headers as object) as object
    port = CreateObject("roMessagePort")
    x = CreateObject("roUrlTransfer")
    x.SetMessagePort(port)
    x.SetUrl(url)
    x.RetainBodyOnError(true)
    x.EnableEncodings(true)
    if LCase(Left(url, 6)) = "https:" then
        x.SetCertificatesFile("common:/certs/ca-bundle.crt")
    end if
    for each h in headers
        c = Instr(1, h, ":")
        x.AddHeader(Left(h, c - 1), Mid(h, c + 1))
    end for
    if method = "POST" then
        ok = x.AsyncPostFromString(body)
    else
        ok = x.AsyncGetToString()
    end if
    if not ok then return { code: -1, body: "" }
    msg = wait(15000, port)
    if type(msg) <> "roUrlEvent" then
        x.AsyncCancel()
        return { code: -1, body: "" }
    end if
    return { code: msg.GetResponseCode(), body: msg.GetString() }
end function
