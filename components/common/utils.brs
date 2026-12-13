' Shared helpers: registry, config, formatting. Included by every component.

' ---------- Registry ----------

function regRead(section as string, key as string, def as dynamic) as dynamic
    sec = CreateObject("roRegistrySection", section)
    if sec.Exists(key) then return sec.Read(key)
    return def
end function

sub regWrite(section as string, key as string, value as string)
    sec = CreateObject("roRegistrySection", section)
    sec.Write(key, value)
    sec.Flush()
end sub

sub regDelete(section as string, key as string)
    sec = CreateObject("roRegistrySection", section)
    if sec.Exists(key) then
        sec.Delete(key)
        sec.Flush()
    end if
end sub

' ---------- Configuration ----------

function configDefaults() as object
    return {
        host: ""
        port: "9981"
        user: ""
        pass: ""
        skipBack: "10"
        skipFwd: "30"
        liveProfile: ""
        sortIgnore: "The, A, An"
        mpeg2Proxy: "auto"
        resumeShared: "on"   ' resume points kept on the tvheadend server, shared by all Rokus
        tmdbKey: ""          ' themoviedb.org API key, for recording pictures
        diskWarn: "50GB"     ' disk bar turns red below this much free space
        dlnaServer: ""       ' DLNA media server (description URL or host:port) for Video and Music
        audioMode: "original" ' sound through the converter: "original" (as broadcast / on the disc) or "stereo"
        musicIdle: "20"      ' seconds without a key press before the music player is shown, or "off"
    }
end function

' The setting names, spelled as they are saved. (Looping over the defaults
' instead gives the names in lower case, and registry keys are case-sensitive,
' so settings such as skipBack were saved but never read back.)
function configKeys() as object
    return ["host", "port", "user", "pass", "skipBack", "skipFwd", "liveProfile", "sortIgnore", "mpeg2Proxy", "resumeShared", "tmdbKey", "diskWarn", "dlnaServer", "audioMode", "musicIdle"]
end function

function getConfig() as object
    cfg = configDefaults()
    for each k in configKeys()
        cfg[k] = regRead("tvh_config", k, cfg[k])
    end for
    return cfg
end function

sub setConfigValue(key as string, value as string)
    regWrite("tvh_config", key, value)
end sub

' Builds e.g. "http://192.168.1.10:9981" from the host/port settings.
' A host that already includes a scheme is used as-is (port ignored), which
' also allows a webroot such as "https://tvh.example.com/tvheadend".
function tvhBaseUrl(cfg as object) as string
    h = cfg.host.Trim()
    if h = "" then return ""
    if Instr(1, h, "://") > 0 then
        base = h
    else
        base = "http://" + h
        if Instr(1, h, ":") = 0 and cfg.port.Trim() <> "" then base = base + ":" + cfg.port.Trim()
    end if
    while Right(base, 1) = "/"
        base = Left(base, Len(base) - 1)
    end while
    return base
end function

' Address of the MPEG-2 converter (proxy) service, or "" when turned off.
' "auto" means the tvheadend server's host on port 9983.
function proxyBaseUrl(cfg as object) as string
    p = cfg.mpeg2Proxy.Trim()
    if p = "" or LCase(p) = "off" then return ""
    if LCase(p) = "auto" then
        h = cfg.host.Trim()
        i = Instr(1, h, "://")
        if i > 0 then h = Mid(h, i + 3)
        i = Instr(1, h, "/")
        if i > 0 then h = Left(h, i - 1)
        i = Instr(1, h, ":")
        if i > 0 then h = Left(h, i - 1)
        if h = "" then return ""
        return "http://" + h + ":9983"
    end if
    base = p
    if Instr(1, base, "://") = 0 then base = "http://" + base
    while Right(base, 1) = "/"
        base = Left(base, Len(base) - 1)
    end while
    if Instr(Instr(1, base, "://") + 3, base, ":") = 0 then base = base + ":9983"
    return base
end function

' Remembered video type of a recording or channel: "mpeg2", "other" or ""
' (not known yet). MPEG-2 plays through the converter proxy.
function knownCodec(key as string) as string
    return regRead("tvh_codec", key, "")
end function

sub rememberCodec(key as string, kind as string)
    regWrite("tvh_codec", key, kind)
end sub

function basicAuthHeader(cfg as object) as string
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(cfg.user + ":" + cfg.pass)
    return "Basic " + ba.ToBase64String()
end function

' ---------- Resume positions ----------

' Either on this Roku (registry), or shared: the recording's playposition
' on the tvheadend server, which every Roku (and Kodi) uses. Positions
' saved while shared are also kept in "tvh_shared_pos" until the list next
' reloads from the server, so the list shows them straight away.

' Resume points of DLNA videos are kept on this Roku under a short key
' made from the video's URL (the registry is small).
function dlnaKey(url as string) as string
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(url)
    d = CreateObject("roEVPDigest")
    d.Setup("md5")
    return "dlna:" + Left(d.Process(ba), 16)
end function

function isDlnaKey(uuid as string) as boolean
    return Left(uuid, 5) = "dlna:"
end function

function sharedPositions() as boolean
    return getConfig().resumeShared <> "off"
end function

' rec: a recording (its playPos is the server's value).
function resumePosition(rec as object) as integer
    if sharedPositions() and not isDlnaKey(rec.uuid) then
        v = regRead("tvh_shared_pos", rec.uuid, "")
        if v <> "" then return v.ToInt()
        if rec.playPos <> invalid and rec.playPos > 0 then return rec.playPos
        ' fall through: a point saved on this Roku before sharing was on
    end if
    v = regRead("tvh_positions", rec.uuid, "")
    if v = "" then return 0
    return v.ToInt()
end function

sub savePosition(uuid as string, secs as integer)
    if sharedPositions() and not isDlnaKey(uuid) then
        regWrite("tvh_shared_pos", uuid, secs.ToStr())
        regDelete("tvh_positions", uuid)
        sendSharedPosition(uuid, secs)
    else
        regWrite("tvh_positions", uuid, secs.ToStr())
    end if
end sub

sub clearPosition(uuid as string)
    regDelete("tvh_positions", uuid)
    if sharedPositions() and not isDlnaKey(uuid) then
        regWrite("tvh_shared_pos", uuid, "0")
        sendSharedPosition(uuid, 0)
    end if
end sub

' The list has just been loaded from the server: forget the positions it
' already has (a save still on its way is kept until the next load).
sub forgetSharedPositionCache(recs as object)
    sec = CreateObject("roRegistrySection", "tvh_shared_pos")
    keys = sec.GetKeyList()
    if keys.Count() = 0 then return
    byUuid = {}
    for each r in recs
        byUuid[r.uuid] = r.playPos
    end for
    for each k in keys
        p = byUuid[k]
        if p = invalid or p.ToStr() = sec.Read(k) then sec.Delete(k)
    end for
    sec.Flush()
end sub

sub sendSharedPosition(uuid as string, secs as integer)
    if m.posTasks = invalid then m.posTasks = []
    keep = []
    for each t in m.posTasks
        if t.state = "run" or t.state = "init" then keep.Push(t)
    end for
    t = CreateObject("roSGNode", "ApiTask")
    t.request = { action: "setplaypos", cfg: getConfig(), uuid: uuid, pos: secs }
    t.control = "RUN"
    keep.Push(t)
    m.posTasks = keep
end sub

' ---------- Type helpers ----------

function isStr(v as dynamic) as boolean
    t = type(v)
    return t = "String" or t = "roString"
end function

function toStr(v as dynamic) as string
    if isStr(v) then return v
    return ""
end function

'' Whole number from JSON / registry values. Int() works in single-precision
' float, which is out by up to two minutes at today's epoch times, so
' integers are passed through untouched.
function toInt(v as dynamic) as integer
    t = type(v)
    if t = "Integer" or t = "roInt" or t = "roInteger" then return v
    if isStr(v) then return v.Trim().ToInt()
    if t = "Double" or t = "roDouble" or t = "LongInteger" or t = "roLongInteger" then
        s = Str(v).Trim()
        p = Instr(1, s, ".")
        if p > 0 then s = Left(s, p - 1)
        if Instr(1, s, "e") = 0 and Instr(1, s, "E") = 0 then return s.ToInt()
    end if
    return Int(toNum(v))
end function

function toNum(v as dynamic) as dynamic
    t = type(v)
    if t = "Integer" or t = "roInt" or t = "roInteger" or t = "LongInteger" or t = "roLongInteger" then return v
    if t = "Float" or t = "roFloat" or t = "Double" or t = "roDouble" then return v
    if isStr(v) then return Val(v)
    return 0
end function

' ---------- Formatting ----------

function pad2(n as integer) as string
    if n < 10 then return "0" + n.ToStr()
    return n.ToStr()
end function

' 3723 -> "1:02:03", 125 -> "2:05"
function formatDuration(secs as dynamic) as string
    s = toInt(secs)
    if s < 0 then s = 0
    h = Int(s / 3600)
    mi = Int((s mod 3600) / 60)
    se = s mod 60
    if h > 0 then return h.ToStr() + ":" + pad2(mi) + ":" + pad2(se)
    return mi.ToStr() + ":" + pad2(se)
end function

' 5400 -> "1h 30m", 1500 -> "25m"
function formatLength(secs as dynamic) as string
    s = toInt(secs)
    if s <= 0 then return ""
    if s < 60 then return s.ToStr() + "s"   ' e.g. a recording that failed almost at once
    mins = Int((s + 30) / 60)
    h = Int(mins / 60)
    mi = mins mod 60
    if h > 0 then return h.ToStr() + "h " + pad2(mi) + "m"
    return mi.ToStr() + "m"
end function

'' roDateTime in local time for an epoch (or now, for -1).
function localTime(e = -1 as integer) as object
    dt = CreateObject("roDateTime")
    if e >= 0 then dt.FromSeconds(e)
    dt.ToLocalTime()
    return dt
end function

function formatDate(epoch as dynamic) as string
    e = toInt(epoch)
    if e <= 0 then return ""
    dt = localTime(e)
    return dt.AsDateString("short-month-short-weekday") + ", " + formatTime(e)
end function

' Local time of day, e.g. "8:05 PM"
function formatTime(epoch as dynamic) as string
    e = toInt(epoch)
    if e <= 0 then return ""
    dt = localTime(e)
    h = dt.GetHours()
    ampm = "AM"
    if h >= 12 then ampm = "PM"
    h12 = h mod 12
    if h12 = 0 then h12 = 12
    return h12.ToStr() + ":" + pad2(dt.GetMinutes()) + " " + ampm
end function

function nowSeconds() as integer
    dt = CreateObject("roDateTime")
    return dt.AsSeconds()
end function

function formatSize(bytes as dynamic) as string
    b = toNum(bytes)
    if b <= 0 then return ""
    mb = b / 1048576.0
    if mb >= 1024.0 * 1000 then return fmt1(mb / 1048576.0) + " TB"
    if mb >= 1024 then
        tenths = Int(mb / 1024.0 * 10 + 0.5)
        return Int(tenths / 10).ToStr() + "." + (tenths mod 10).ToStr() + " GB"
    end if
    return Int(mb + 0.5).ToStr() + " MB"
end function

'' ---------- Programme descriptions ----------
' UK guide data packs several things into one paragraph, e.g.
'   "...East. 8/15. The team hijack a scam call centre. Strong language. Also in HD. [S]"
' (the end of a title cut short, the episode, the text, a warning, flags).
' Returns them as separate lines:
'   "8/15. ..." -> "Episode 8 of 15";  "(2022) ..." -> "Year: 2022"
'   the text;  a trailing warning sentence;  "Subtitles  ·  Also in HD".
' title: the programme title (its "..." continuation is dropped from the text;
' see fullTitle).
function descLines(title as dynamic, desc as dynamic) as object
    p = splitDescription(title, desc)
    lines = []
    if p.info <> "" then lines.Push(p.info)
    if p.text <> "" then lines.Push(p.text)
    if p.warning <> "" then lines.Push(p.warning)
    if p.flags.Count() > 0 then lines.Push(p.flags.Join("  " + Chr(183) + "  "))
    return lines
end function

' The title with the guide's "Look..." + "...East." continuation joined up.
function fullTitle(title as dynamic, desc as dynamic) as string
    return splitDescription(title, desc).title
end function

function splitDescription(title as dynamic, desc as dynamic) as object
    t = ""
    if isStr(title) then t = title
    d = ""
    if isStr(desc) then d = desc.Trim()
    res = { title: t, info: "", text: "", warning: "", flags: [] }
    ' a title cut short: "including Look..." / "...East. The latest..."
    if Left(d, 3) = "..." then
        d = Mid(d, 4)
        cut = Instr(1, d, ". ")
        if cut = 0 and Right(d, 1) = "." then cut = Len(d)
        if cut > 0 and cut < 60 then
            cont = Left(d, cut - 1)
            d = Mid(d, cut + 1).Trim()
            if Right(t, 3) = "..." then t = Left(t, Len(t) - 3).Trim() + " " + cont
            res.title = t
        end if
    end if
    ' flags at the end: [S], [AD,S], [SL] ...
    names = { S: "Subtitles", AD: "Audio description", SL: "Signed", HD: "HD" }
    ' and a film's year, which the BBC puts at the end: "[2002]"
    reFlag = CreateObject("roRegex", "\s*\[([A-Za-z0-9,]+)\]\s*$", "")
    endYear = ""
    while true
        mt = reFlag.Match(d)
        if mt.Count() < 2 then exit while
        if Len(mt[1]) = 4 and mt[1].ToInt() > 1900 then
            endYear = mt[1]
        else
            found = []
            for each f in mt[1].Split(",")
                n = names[UCase(f.Trim())]
                if n = invalid then n = f.Trim()
                found.Push(n)
            end for
            found.Append(res.flags)
            res.flags = found
        end if
        d = Left(d, Len(d) - Len(mt[0])).Trim()
    end while
    reHd = CreateObject("roRegex", "\s*Also in HD\.?", "i")
    if reHd.IsMatch(d) then
        d = reHd.ReplaceAll(d, "").Trim()
        res.flags.Push("Also in HD")
    end if
    ' year (films) or episode at the start
    reYear = CreateObject("roRegex", "^\((\d{4})\)\s*", "")
    mt = reYear.Match(d)
    if mt.Count() > 1 then
        res.info = "Year: " + mt[1]
        d = Mid(d, Len(mt[0]) + 1)
    end if
    if res.info = "" and endYear <> "" then res.info = "Year: " + endYear
    reEp = CreateObject("roRegex", "^(\d+)/(\d+)(,\s*series\s*(\d+))?[.,:]?\s+", "i")
    mt = reEp.Match(d)
    if mt.Count() > 2 then
        ep = "Episode " + mt[1] + " of " + mt[2]
        if mt.Count() > 4 and mt[4] <> "" then ep = "Series " + mt[4] + ", " + LCase(Left(ep, 1)) + Mid(ep, 2)
        if res.info <> "" then res.info = res.info + "  " + Chr(183) + "  " + ep else res.info = ep
        d = Mid(d, Len(mt[0]) + 1)
    end if
    ' a content warning as the last sentence
    body = d
    if Right(body, 1) = "." then body = Left(body, Len(body) - 1)
    last = body
    k = 0
    while true
        n = Instr(k + 1, body, ". ")
        if n = 0 then exit while
        k = n
    end while
    if k > 0 then last = Mid(body, k + 2)
    reWarn = CreateObject("roRegex", "^(contains |strong |very strong |some (strong|violence|violent|sexual|bad|offensive|upsetting|disturbing|scenes|language|swearing)|graphic |mild |flashing images|violence|violent scenes|sexual|swearing|language|nudity|disturbing|upsetting)", "i")
    if k > 0 and Len(last) < 90 and reWarn.IsMatch(last) then
        res.warning = last
        d = Left(body, k)
    end if
    res.text = d.Trim()
    return res
end function

' Lines of text describing a recording, used by the info dialogs.
function buildInfoLines(rec as object, secs as integer) as object
    lines = []
    if rec.subtitle <> "" then lines.Push(rec.subtitle)
    meta = []
    if rec.channel <> "" then meta.Push(rec.channel)
    d = formatDate(rec.start)
    if d <> "" then meta.Push(d)
    if meta.Count() > 0 then lines.Push(meta.Join("  -  "))
    meta = []
    l = formatLength(rec.duration)
    if l <> "" and rec.schedDuration <> invalid and rec.schedDuration - rec.duration > 120 then l = l + " (of " + formatLength(rec.schedDuration) + " scheduled)"
    if l <> "" then meta.Push("Length " + l)
    if rec.sizeText <> "" then meta.Push(rec.sizeText)
    if meta.Count() > 0 then lines.Push(meta.Join("  -  "))
    if secs > 0 then lines.Push("Stopped at " + formatDuration(secs) + " of " + formatDuration(rec.duration))
    if rec.description <> "" then
        lines.Push("")
        lines.Append(descLines(rec.title, rec.description))
    end if
    if lines.Count() = 0 then lines.Push("No further information.")
    return lines
end function

function hasValue(v as dynamic) as boolean
    t = type(v)
    return t <> "Invalid" and t <> "roInvalid" and t <> "<uninitialized>"
end function

' Lines for the Media info view: tvheadend's details of the recording.
function mediaInfoLines(rec as object) as object
    lines = []
    if rec.subtitle <> "" then lines.Push(rec.subtitle)
    if type(rec.media) = "roArray" then
        for each d in rec.media
            lines.Push(d.k + ":  " + d.v)
        end for
    end if
    if lines.Count() = 0 then lines.Push("No details available.")
    return lines
end function

' x with one decimal place, e.g. 4.2
function fmt1(x as dynamic) as string
    tenths = Int(toNum(x) * 10 + 0.5)
    return Int(tenths / 10).ToStr() + "." + (tenths mod 10).ToStr()
end function

' e.g. "Sunday 7 December 2026   11:42 PM"
function formatClock() as string
    months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    dt = localTime()
    h = dt.GetHours()
    ampm = "AM"
    if h >= 12 then ampm = "PM"
    h12 = h mod 12
    if h12 = 0 then h12 = 12
    return dt.GetWeekday() + " " + dt.GetDayOfMonth().ToStr() + " " + months[dt.GetMonth() - 1] + " " + dt.GetYear().ToStr() + "   " + h12.ToStr() + ":" + pad2(dt.GetMinutes()) + " " + ampm
end function

' Busy spinner beside a screen heading. Needs m.header (Label) and m.busy
' (BusySpinner) in the calling component.
sub setBusy(on as boolean)
    if m.busy = invalid then return
    if not on then
        m.busy.control = "stop"
        m.busy.visible = false
        return
    end if
    placeBusy()
    m.busy.visible = true
    m.busy.control = "start"
end sub

' Puts the spinner just after the heading's text (the Label has a fixed
' width, so measure the text with an unconstrained copy).
sub placeBusy()
    if m.busy = invalid or m.header = invalid then return
    if m.measure = invalid then
        m.measure = CreateObject("roSGNode", "Label")
        m.measure.opacity = 0
        m.top.appendChild(m.measure)
    end if
    m.measure.font = m.header.font
    m.measure.text = m.header.text
    w = m.measure.boundingRect().width
    maxW = m.header.width
    if maxW > 0 and w > maxW then w = maxW
    t = m.header.translation
    m.busy.translation = [t[0] + w + 24, t[1] + 6]
end sub

'' Sets a hint line. Remote buttons written as {name} are drawn as icons
' (images/hint_<name>.png: replay, rew, fwd, play, back, left, right, up,
' down, arrows), each over a gap left in the text, as the label's font has
' no such symbols.
sub showHint(label as object, text as string)
    known = { replay: 1, rew: 1, fwd: 1, play: 1, back: 1, left: 1, right: 1, up: 1, down: 1, arrows: 1 }
    gap = "     "
    out = ""
    marks = []
    cur = 1
    while cur <= Len(text)
        p = Instr(cur, text, "{")
        q = 0
        if p > 0 then q = Instr(p, text, "}")
        if p = 0 or q = 0 then
            out = out + Mid(text, cur)
            exit while
        end if
        name = Mid(text, p + 1, q - p - 1)
        out = out + Mid(text, cur, p - cur)
        if known.DoesExist(name) then
            marks.Push({ name: name, before: out })
            out = out + gap
        else
            out = out + Mid(text, p, q - p + 1)
        end if
        cur = q + 1
    end while
    label.text = out

    if m.hintIcons = invalid then m.hintIcons = {}
    icons = m.hintIcons[label.id]
    if icons = invalid then icons = []
    if marks.Count() > 0 then
        parent = label.getParent()
        size = 30
        ' measure with an unseen label in the same font (a trailing "x"
        ' keeps trailing spaces counted)
        meas = CreateObject("roSGNode", "Label")
        meas.font = label.font
        meas.opacity = 0
        parent.appendChild(meas)
        meas.text = "x"
        xr = meas.boundingRect()
        meas.text = gap + "x"
        wGap = meas.boundingRect().width - xr.width
        meas.text = out
        wFull = meas.boundingRect().width
        x0 = label.translation[0]
        if label.horizAlign = "center" then x0 = x0 + (label.width - wFull) / 2
        y = Int(label.translation[1] + (xr.height - size) / 2)
        for k = 0 to marks.Count() - 1
            meas.text = marks[k].before + "x"
            wBefore = meas.boundingRect().width - xr.width
            if k >= icons.Count() then
                ' just above the label, so dialogs opened later still cover it
                icon = CreateObject("roSGNode", "Poster")
                icon.width = size
                icon.height = size
                idx = parent.getChildCount()
                for i = 0 to parent.getChildCount() - 1
                    if parent.getChild(i).isSameNode(label) then idx = i + 1
                end for
                parent.insertChild(icon, idx)
                icons.Push(icon)
            end if
            icon = icons[k]
            icon.uri = "pkg:/images/hint_" + marks[k].name + ".png"
            icon.translation = [Int(x0 + wBefore + (wGap - size) / 2), y]
            icon.blendColor = label.color
            icon.visible = true
        end for
        parent.removeChild(meas)
    end if
    for k = marks.Count() to icons.Count() - 1
        icons[k].visible = false
    end for
    m.hintIcons[label.id] = icons
end sub

' The A-Z column's letter for a title (or sort key): "A".."Z", or "#" for
' anything else (digits, symbols, accented letters).
function azLetter(t as dynamic) as string
    if t = invalid then return "#"
    c = LCase(Left(t.Trim(), 1))
    if c >= "a" and c <= "z" then return UCase(c)
    return "#"
end function

' ---------- Music playing in the background ----------
' MediaScreen keeps m.global.musicState ("" when nothing is loaded, else
' the Audio node's state) and acts on m.global.musicCommand ("pause",
' "resume", "toggle").

function musicActive() as boolean
    g = m.global
    if g = invalid or not g.hasField("musicState") then return false
    return g.musicState = "playing" or g.musicState = "buffering"
end function

' Play/Pause pauses music that is playing, whichever screen has the keys
' (a search keyboard, which types a space with it, sees the key first).
' Call first in a screen's onKeyEvent: true when the key was used.
function musicPlayKey(key as string) as boolean
    if key <> "play" or not musicActive() then return false
    m.global.musicCommand = "pause"
    return true
end function
