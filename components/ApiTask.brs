sub init()
    m.top.functionName = "runTask"
end sub

sub runTask()
    req = m.top.request
    cfg = req.cfg
    if tvhBaseUrl(cfg) = "" then
        m.top.response = { ok: false, error: "No server configured." }
        return
    end if

    action = req.action
    if action = "watch" then
        watchServer(cfg)   ' runs until cancel; no response
        return
    end if
    if action = "list" then
        res = listRecordings(cfg)
    else if action = "delete" then
        res = deleteRecording(cfg, req.uuid)
    else if action = "playurl" then
        res = playUrl(cfg, req.uuid)
    else if action = "liveurl" then
        res = liveUrl(cfg, req.channel, toStr(req.profile))
    else if action = "profiles" then
        res = listProfiles(cfg)
    else if action = "timers" then
        res = listTimers(cfg)
    else if action = "timerSave" then
        res = saveTimer(cfg, req.node)
    else if action = "timerDelete" then
        res = deleteTimer(cfg, req.uuid)
    else if action = "timerStop" then
        res = stopTimer(cfg, req.uuid)
    else if action = "channels" then
        res = listChannels(cfg)
    else if action = "epg" then
        res = listEpg(cfg, toStr(req.channel), toStr(req.search))
    else if action = "epgmulti" then
        res = epgMulti(cfg, req.channels, toInt(req.from), toInt(req.to))
    else if action = "durations" then
        res = recordedLengths(cfg, req.base)
    else if action = "proxyinfo" then
        res = proxyInfo(cfg, req.base, req.kind, req.id)
    else if action = "diskspace" then
        res = diskSpace(cfg)
    else if action = "timerCreate" then
        res = createTimer(cfg, req.conf)
    else if action = "setplaypos" then
        res = saveTimer(cfg, { uuid: req.uuid, playposition: req.pos })
    else if action = "entrystatus" then
        res = entryFields(cfg, req.uuid, req.fields)
    else if action = "nowinfo" then
        res = nowInfo(cfg)
    else if action = "image" then
        res = fetchImage(cfg, req.src)
    else if action = "record" then
        res = recordEvent(cfg, req.eventId)
    else if action = "recordseries" then
        res = recordSeries(cfg, req.eventId)
    else if action = "dvd" then
        res = dvdRequest(cfg, req.base, req.path)
    else
        res = { ok: false, error: "Unknown action " + toStr(action) }
    end if
    m.top.response = res
end sub

' ---------- Actions ----------

function listRecordings(cfg as object) as object
    res = httpRequest(cfg, "GET", "/api/dvr/entry/grid_finished?limit=10000", "")
    if res.code <> 200 then return { ok: false, error: describeError(res) }

    json = ParseJson(res.body)
    if json = invalid or type(json.entries) <> "roArray" then
        return { ok: false, error: "Unexpected response from server (is this tvheadend?)" }
    end if

    recs = []
    for each e in json.entries
        recs.Push(mapEntry(e))
    end for
    recs.SortBy("start", "r")   ' newest first
    return { ok: true, recordings: recs }
end function

function deleteRecording(cfg as object, uuid as string) as object
    ' tvheadend 4.2+: removes the entry and the recorded file
    res = httpRequest(cfg, "POST", "/api/dvr/entry/remove", "uuid=" + uuid)
    if res.code = 404 or res.code = 400 then
        ' older tvheadend (4.0)
        res = httpRequest(cfg, "POST", "/api/idnode/delete", "uuid=" + uuid)
    end if
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    return { ok: true, uuid: uuid }
end function

' Works out a URL the Roku video player can stream from.
'  - no credentials: plain /dvrfile/<uuid>
'  - credentials accepted as HTTP Basic: /dvrfile/<uuid> + Authorization header
'  - otherwise (digest-only server): a ticket URL from /play/ticket/...
'    Tickets expire (5 min by default), so the player re-fetches one if a
'    later seek fails.
function playUrl(cfg as object, uuid as string) as object
    base = tvhBaseUrl(cfg)
    direct = base + "/dvrfile/" + uuid
    if cfg.user = "" then return { ok: true, url: direct, headers: [], ticket: false }

    probe = doRequest(cfg, "HEAD", direct, "", true)
    if probe.code = 200 or probe.code = 206 then
        return { ok: true, url: direct, headers: ["Authorization:" + basicAuthHeader(cfg)], ticket: false }
    end if

    res = httpRequest(cfg, "GET", "/play/ticket/dvrfile/" + uuid, "")
    if res.code = 200 then
        for each line in res.body.Split(Chr(10))
            line = line.Trim()
            if LCase(Left(line, 4)) = "http" then
                return { ok: true, url: line, headers: [], ticket: true }
            end if
        end for
    end if
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    return { ok: false, error: "Server did not return a playable URL." }
end function

' Live channel stream. profile is a tvheadend stream profile name (e.g. one
' that transcodes to H.264/AAC); empty means the server's default.
' Same auth strategy as recordings, but the Basic-auth check uses a cheap API
' call, since probing a live stream would tune a tuner.
function liveUrl(cfg as object, channel as string, profile as string) as object
    base = tvhBaseUrl(cfg)
    query = ""
    if profile <> "" then query = "?profile=" + urlEscape(profile)
    direct = base + "/stream/channel/" + channel + query
    if cfg.user = "" then return { ok: true, url: direct, headers: [], ticket: false }

    probe = doRequest(cfg, "GET", base + "/api/serverinfo", "", true)
    if probe.code = 200 then
        return { ok: true, url: direct, headers: ["Authorization:" + basicAuthHeader(cfg)], ticket: false }
    end if

    res = httpRequest(cfg, "GET", "/play/ticket/stream/channel/" + channel + query, "")
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    for each line in res.body.Split(Chr(10))
        line = line.Trim()
        if LCase(Left(line, 4)) = "http" then
            if profile <> "" and Instr(1, line, "profile=") = 0 then
                sep = "?"
                if Instr(1, line, "?") > 0 then sep = "&"
                line = line + sep + "profile=" + urlEscape(profile)
            end if
            return { ok: true, url: line, headers: [], ticket: true }
        end if
    end for
    return { ok: false, error: "Server did not return a playable URL." }
end function

' Stream profile names the user may use.
function listProfiles(cfg as object) as object
    res = httpRequest(cfg, "GET", "/api/profile/list", "")
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    json = ParseJson(res.body)
    if json = invalid or type(json.entries) <> "roArray" then
        return { ok: false, error: "Unexpected response from server." }
    end if
    names = []
    for each e in json.entries
        n = toStr(e.val)
        if n <> "" then names.Push(n)
    end for
    return { ok: true, profiles: names }
end function

' ---------- Timers (upcoming / in-progress recordings) ----------

'' For the guide's channel list: each channel's programme on now
' ({ uuid: { start, finish } }) and the channels recording now ({ uuid: true }).
function nowInfo(cfg as object) as object
    res = httpRequest(cfg, "GET", "/api/epg/events/grid?mode=now&limit=2000", "")
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    json = ParseJson(res.body)
    nowMap = {}
    if json <> invalid and type(json.entries) = "roArray" then
        for each e in json.entries
            u = toStr(e.channelUuid)
            if u <> "" then nowMap[u] = { start: toInt(e.start), finish: toInt(e.Lookup("stop")) }
        end for
    end if
    recording = {}
    res = httpRequest(cfg, "GET", "/api/dvr/entry/grid_upcoming?limit=10000", "")
    if res.code = 200 then
        json = ParseJson(res.body)
        if json <> invalid and type(json.entries) = "roArray" then
            for each e in json.entries
                if toStr(e.sched_status) = "recording" and toStr(e.channel) <> "" then recording[toStr(e.channel)] = true
            end for
        end if
    end if
    return { ok: true, now: nowMap, recording: recording }
end function

function listTimers(cfg as object) as object
    res = httpRequest(cfg, "GET", "/api/dvr/entry/grid_upcoming?limit=10000", "")
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    json = ParseJson(res.body)
    if json = invalid or type(json.entries) <> "roArray" then
        return { ok: false, error: "Unexpected response from server." }
    end if
    timers = []
    for each e in json.entries
        timers.Push(mapTimer(e))
    end for
    timers.SortBy("start")
    return { ok: true, timers: timers }
end function

function mapTimer(e as object) as object
    t = mapEntry(e)
    ' for upcoming entries the scheduled times (without padding) are wanted
    st = toInt(e.start)
    en = toInt(e.Lookup("stop"))
    if st > 0 then t.start = st
    t.finish = en
    if en > st then t.duration = en - st
    t.startExtra = toInt(e.start_extra)
    t.stopExtra = toInt(e.stop_extra)
    t.pri = -1
    if hasValue(e.pri) then t.pri = toInt(e.pri)
    t.enabled = true
    bt = type(e.enabled)
    if bt = "Boolean" or bt = "roBoolean" then t.enabled = e.enabled
    t.status = toStr(e.sched_status)
    t.comment = toStr(e.comment)
    ' made by hand (not from a guide entry): its times can be changed, as
    ' tvheadend keeps a guide-made timer's times in step with the guide
    t.manual = toInt(e.broadcast) <= 0
    return t
end function

' node: { uuid, enabled, start_extra, stop_extra, pri }
function saveTimer(cfg as object, node as object) as object
    body = "node=" + urlEscape(FormatJson(node))
    res = httpRequest(cfg, "POST", "/api/idnode/save", body)
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    return { ok: true, uuid: node.uuid }
end function

function deleteTimer(cfg as object, uuid as string) as object
    res = httpRequest(cfg, "POST", "/api/dvr/entry/cancel", "uuid=" + uuid)
    if res.code = 404 or res.code = 400 then
        res = httpRequest(cfg, "POST", "/api/idnode/delete", "uuid=" + uuid)
    end if
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    return { ok: true, uuid: uuid }
end function

function stopTimer(cfg as object, uuid as string) as object
    res = httpRequest(cfg, "POST", "/api/dvr/entry/stop", "uuid=" + uuid)
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    return { ok: true, uuid: uuid }
end function

' ---------- Channels / EPG ----------

function listChannels(cfg as object) as object
    chans = []
    res = httpRequest(cfg, "GET", "/api/channel/grid?limit=10000", "")
    if res.code = 200 then
        json = ParseJson(res.body)
        if json <> invalid and type(json.entries) = "roArray" then
            for each e in json.entries
                enabled = true
                bt = type(e.enabled)
                if bt = "Boolean" or bt = "roBoolean" then enabled = e.enabled
                if enabled then
                    num = toNum(e.number)
                    sortNum = num
                    if sortNum <= 0 then sortNum = 999999
                    chans.Push({ uuid: toStr(e.uuid), name: toStr(e.name), number: Int(num), sortNum: Int(sortNum) })
                end if
            end for
        end if
    else
        ' non-admin users may only be allowed the simple list
        res = httpRequest(cfg, "GET", "/api/channel/list", "")
        if res.code <> 200 then return { ok: false, error: describeError(res) }
        json = ParseJson(res.body)
        if json <> invalid and type(json.entries) = "roArray" then
            for each e in json.entries
                chans.Push({ uuid: toStr(e.key), name: toStr(e.val), number: 0, sortNum: 999999 })
            end for
        end if
    end if
    chans.SortBy("name", "i")
    chans.SortBy("sortNum")
    return { ok: true, channels: chans }
end function

' channel: one channel's programmes; search: programmes on any channel whose
' title (or description) matches the text.
' Programmes for several channels (the EPG grid) that overlap from..to:
' { ok, events: { uuid: [...] } }. Kept to a day or so per request so
' the screen has little to copy.
function epgMulti(cfg as object, channels as object, from as integer, upto as integer) as object
    out = {}
    for each uuid in channels
        r = listEpg(cfg, uuid, "", 300, from, upto)
        if not r.ok then return { ok: false, error: r.error, events: out }
        out[uuid] = r.events
    end for
    return { ok: true, events: out }
end function

function listEpg(cfg as object, channel as string, search as string, limit = 500 as integer, from = 0 as integer, upto = 0 as integer) as object
    query = "/api/epg/events/grid?limit=" + limit.ToStr()
    if limit < 500 then query = query + "&sort=start&dir=ASC"
    if upto > 0 then
        ' server-side time filter (also applied below, in case it is ignored)
        f = "[{" + Chr(34) + "field" + Chr(34) + ":" + Chr(34) + "stop" + Chr(34) + "," + Chr(34) + "type" + Chr(34) + ":" + Chr(34) + "numeric" + Chr(34) + "," + Chr(34) + "comparison" + Chr(34) + ":" + Chr(34) + "gt" + Chr(34) + "," + Chr(34) + "value" + Chr(34) + ":" + from.ToStr() + "},"
        f = f + "{" + Chr(34) + "field" + Chr(34) + ":" + Chr(34) + "start" + Chr(34) + "," + Chr(34) + "type" + Chr(34) + ":" + Chr(34) + "numeric" + Chr(34) + "," + Chr(34) + "comparison" + Chr(34) + ":" + Chr(34) + "lt" + Chr(34) + "," + Chr(34) + "value" + Chr(34) + ":" + upto.ToStr() + "}]"
        query = query + "&filter=" + urlEscape(f)
    end if
    if channel <> "" then query = query + "&channel=" + urlEscape(channel)
    if search <> "" then query = query + "&fulltext=1&title=" + urlEscape(search)
    res = httpRequest(cfg, "GET", query, "")
    if res.code <> 200 then return { ok: false, error: describeError(res), channel: channel }
    json = ParseJson(res.body)
    if json = invalid or type(json.entries) <> "roArray" then
        return { ok: false, error: "Unexpected response from server.", channel: channel }
    end if
    events = []
    for each e in json.entries
        keep = true
        if upto > 0 then keep = toInt(e.Lookup("stop")) > from and toInt(e.start) < upto
        if keep then addEpgEvent(events, e)
    end for
    events.SortBy("start")
    return { ok: true, channel: channel, search: search, events: events }
end function

'' A "subtitle" that is really a description (a sentence, not an episode name).
function isLongText(s as string) as boolean
    return Len(s) > 60 or (Len(s) > 25 and Right(s, 1) = "." and Instr(1, s, " ") > 0)
end function

sub addEpgEvent(events as object, e as object)
    desc = toStr(e.description)
    if desc = "" then desc = toStr(e.summary)
    title = toStr(e.title)
    if title = "" then title = "(no title)"
    sub1 = toStr(e.subtitle)
    if sub1 = desc then sub1 = ""
    if desc = "" and isLongText(sub1) then
        desc = sub1
        sub1 = ""
    end if
    events.Push({
        eventId: toInt(e.eventId)
        title: title
        subtitle: sub1
        description: desc
        channel: toStr(e.channelName)
        chUuid: toStr(e.channelUuid)
        start: toInt(e.start)
        finish: toInt(e.Lookup("stop"))
        dvrUuid: toStr(e.dvrUuid)
        dvrState: toStr(e.dvrState)
    })
end sub

' Recording storage, from the first message of a new comet (web UI push)
' mailbox: free and total space of the partition holding the recordings,
' and the space used by the recordings.
'' ---------- Push messages (comet, as tvheadend's web interface uses) ----------
' Sets m.top.event to:
'   { kind: "up" }     connected (again)
'   { kind: "down" }   no connection; retried every 30 s
'   { kind: "dvr" }    a recording entry was created, changed or deleted
'   { kind: "disk", free, used, total }   recording storage
sub watchServer(cfg as object)
    while not m.top.cancel
        res = httpRequest(cfg, "GET", "/comet/poll", "")
        json = invalid
        if res.code = 200 then json = ParseJson(res.body)
        if type(json) = "roAssociativeArray" and isStr(json.boxid) then
            boxid = json.boxid
            m.top.event = { kind: "up" }
            cometMessages(json)
            while not m.top.cancel
                res = httpRequest(cfg, "POST", "/comet/poll", "boxid=" + boxid + "&immediate=0")
                if res.code <> 200 then exit while
                json = ParseJson(res.body)
                if type(json) <> "roAssociativeArray" then exit while
                cometMessages(json)
            end while
        end if
        if m.top.cancel then return
        m.top.event = { kind: "down" }
        for i = 1 to 30
            if m.top.cancel then return
            sleep(1000)
        end for
    end while
end sub

sub cometMessages(json as object)
    if type(json.messages) <> "roArray" then return
    dvr = invalid
    for each msg in json.messages
        if type(msg) = "roAssociativeArray" then
            cls = toStr(msg.notificationClass)
            if cls = "dvrentry" then
                if dvr = invalid then dvr = { kind: "dvr", added: false, changed: [] }
                if type(msg.create) = "roArray" or type(msg.delete) = "roArray" then dvr.added = true
                if type(msg.change) = "roArray" then dvr.changed.Append(msg.change)
            end if
            if msg.DoesExist("totaldiskspace") then
                m.top.event = { kind: "disk", ok: true, free: toNum(msg.freediskspace), used: toNum(msg.useddiskspace), total: toNum(msg.totaldiskspace) }
            end if
        end if
    end for
    if dvr <> invalid then m.top.event = dvr
end sub

'' Some fields of a recording entry (fields: "a,b,c"), to tell whether a
' change message means anything to a list: { ok, uuid, v: { field: value } }.
function entryFields(cfg as object, uuid as string, fields as string) as object
    res = httpRequest(cfg, "GET", "/api/idnode/load?list=" + fields + "&uuid=" + uuid, "")
    if res.code <> 200 then return { ok: false, uuid: uuid, error: describeError(res) }
    v = {}
    json = ParseJson(res.body)
    if type(json) = "roAssociativeArray" and type(json.entries) = "roArray" and json.entries.Count() > 0 then
        e = json.entries[0]
        if type(e.params) = "roArray" then
            for each p in e.params
                v[toStr(p.id)] = p.value
            end for
        else
            v = e
        end if
    end if
    return { ok: true, uuid: uuid, v: v }
end function

function diskSpace(cfg as object) as object
    res = httpRequest(cfg, "GET", "/comet/poll", "")
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    json = ParseJson(res.body)
    if json = invalid or type(json.messages) <> "roArray" then return { ok: false, error: "No storage information." }
    for each msg in json.messages
        if type(msg) = "roAssociativeArray" and msg.DoesExist("totaldiskspace") then
            return { ok: true, free: toNum(msg.freediskspace), used: toNum(msg.useddiskspace), total: toNum(msg.totaldiskspace) }
        end if
    end for
    return { ok: false, error: "No storage information." }
end function

'' The real length of each finished recording ({ uuid: seconds }), measured
' by the proxy on the server; tvheadend itself only has the scheduled times.
function recordedLengths(cfg as object, base as string) as object
    res = doRequest(cfg, "GET", base + "/durations", "", true)
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    json = ParseJson(res.body)
    if type(json) <> "roAssociativeArray" then return { ok: false, error: "bad reply" }
    return { ok: true, lengths: json }
end function

' Asks the MPEG-2 converter proxy which video codec a recording or channel
' uses: { ok, codec } (codec e.g. "mpeg2video" or "h264").
' The DVD drive on the proxy: GET base + path ("/dvd/status", "/dvd/key?k=ok"...).
' Reading on to the next menu can take a while (the disc spins up, motion
' menus are read in full), hence the long wait.
function dvdRequest(cfg as object, base as string, path as string) as object
    if base = "" then return { ok: false, error: "The converter proxy is turned off in Settings." }
    res = doRequest(cfg, "GET", base + path, "", true, 60000)
    if res.code <> 200 then
        if res.code = 503 and res.body <> "" then return { ok: false, error: res.body.Trim() }
        return { ok: false, error: describeError(res) }
    end if
    json = ParseJson(res.body)
    if type(json) <> "roAssociativeArray" then return { ok: false, error: "bad reply from the proxy" }
    return { ok: true, data: json }
end function

function proxyInfo(cfg as object, base as string, kind as string, id as string) as object
    res = doRequest(cfg, "GET", base + "/info/" + kind + "/" + id, "", true)
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    json = ParseJson(res.body)
    if type(json) <> "roAssociativeArray" then return { ok: false, error: "bad reply" }
    return { ok: true, codec: toStr(json.codec) }
end function

'' A timer entered by hand. conf: { channel (uuid), start, stop (epoch),
' disp_title, start_extra, stop_extra, pri, comment } - the fields of
' tvheadend's own "Add" form.
function createTimer(cfg as object, conf as object) as object
    conf.config_name = ""
    res = httpRequest(cfg, "POST", "/api/dvr/entry/create", "conf=" + urlEscape(FormatJson(conf)))
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    json = ParseJson(res.body)
    if type(json) = "roAssociativeArray" and isStr(json.uuid) then return { ok: true, uuid: json.uuid }
    return { ok: true, uuid: "" }
end function

function recordEvent(cfg as object, eventId as integer) as object
    res = httpRequest(cfg, "POST", "/api/dvr/entry/create_by_event", "event_id=" + eventId.ToStr() + "&config_uuid=")
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    return { ok: true }
end function

'' A series rule (autorec) from this programme: tvheadend uses the guide's
' series link when there is one, otherwise the title on this channel.
function recordSeries(cfg as object, eventId as integer) as object
    res = httpRequest(cfg, "POST", "/api/dvr/autorec/create_by_series", "event_id=" + eventId.ToStr() + "&config_uuid=")
    if res.code <> 200 then return { ok: false, error: describeError(res) }
    return { ok: true }
end function

function urlEscape(s as string) as string
    return CreateObject("roUrlTransfer").Escape(s)
end function

' ---------- Mapping ----------

' Extra facts about a finished recording for the Media info view:
' an array of { k: label, v: text }, empty values left out.
function mediaDetails(e as object, start as dynamic, stopTime as dynamic, dur as dynamic) as object
    out = []
    addDetail(out, "Episode", toStr(e.episode_disp))
    yr = toInt(e.copyright_year)
    if yr > 0 then addDetail(out, "Year", yr.ToStr())
    addDetail(out, "Genre", genreText(e.genre))
    age = toInt(e.age_rating)
    if age > 0 then addDetail(out, "Age rating", age.ToStr() + "+")
    addDetail(out, "Channel", toStr(e.channelname))
    addDetail(out, "Recorded", formatDate(start) + " - " + formatTime(stopTime))
    sched = toInt(e.start)
    schedStop = toInt(e.Lookup("stop"))
    if sched > 0 and schedStop > 0 then addDetail(out, "Programme", formatDate(sched) + " - " + formatTime(schedStop))
    pad = []
    se = toInt(e.start_extra)
    sx = toInt(e.stop_extra)
    if se > 0 then pad.Push(se.ToStr() + " min early")
    if sx > 0 then pad.Push(sx.ToStr() + " min late")
    addDetail(out, "Padding", pad.Join(", "))
    addDetail(out, "Length", formatDuration(toInt(dur)))
    addDetail(out, "Status", toStr(e.status))
    errs = toInt(e.errors)
    dataErrs = toInt(e.data_errors)
    if errs > 0 or dataErrs > 0 then
        addDetail(out, "Errors", errs.ToStr() + " stream, " + dataErrs.ToStr() + " data")
    else
        addDetail(out, "Errors", "none")
    end if
    size = toNum(e.filesize)
    sizeText = formatSize(size)
    d = toNum(dur)
    if sizeText <> "" and d > 0 then
        kbps = Int(size * 8.0 / d / 1000.0)
        sizeText = sizeText + "  (average " + fmt1(kbps / 1000.0) + " Mbit/s)"
    end if
    addDetail(out, "File size", sizeText)
    addDetail(out, "File", toStr(e.filename))
    addDetail(out, "Recording profile", toStr(e.config_name))
    addDetail(out, "Created by", toStr(e.creator))
    addDetail(out, "Owner", toStr(e.owner))
    addDetail(out, "Series rule", toStr(e.autorec_caption))
    addDetail(out, "Time rule", toStr(e.timerec_caption))
    addDetail(out, "Comment", toStr(e.comment))
    pc = toInt(e.playcount)
    if pc > 0 then addDetail(out, "Times played", pc.ToStr())
    return out
end function

sub addDetail(out as object, k as string, v as string)
    v = v.Trim()
    if v = "" or v = "-" then return
    out.Push({ k: k, v: v })
end sub

' ETSI EN 300 468 content codes (major nibble) to text.
function genreText(g as dynamic) as string
    names = ["", "Movie / drama", "News / current affairs", "Show / game show", "Sports", "Children's / youth", "Music / ballet / dance", "Arts / culture", "Social / political", "Education / science", "Leisure / hobbies", "Special"]
    out = []
    if type(g) <> "roArray" then return ""
    for each code in g
        major = Int(toNum(code) / 16)
        if major > 0 and major < names.Count() then
            n = names[major]
            found = false
            for each x in out
                if x = n then found = true
            end for
            if not found then out.Push(n)
        end if
    end for
    return out.Join(", ")
end function

function mapEntry(e as object) as object
    start = toNum(e.start_real)
    if start <= 0 then start = toNum(e.start)
    stopTime = toNum(e.stop_real)
    if stopTime <= 0 then stopTime = toNum(e.Lookup("stop"))
    dur = toNum(e.duration)
    if dur <= 0 then dur = stopTime - start
    if dur < 0 then dur = 0

    title = toStr(e.disp_title)
    if title = "" and type(e.title) = "roAssociativeArray" then
        for each k in e.title
            title = toStr(e.title[k])
            exit for
        end for
    end if
    if title = "" then title = "Untitled recording"

    subtitle = toStr(e.disp_subtitle)
    if subtitle = "" then subtitle = toStr(e.disp_extratext)

    desc = toStr(e.disp_description)
    if desc = "" then desc = toStr(e.disp_summary)
    if subtitle = desc then subtitle = ""
    if desc = "" and isLongText(subtitle) then   ' films: the guide puts the description here
        desc = subtitle
        subtitle = ""
    end if

    fn = LCase(toStr(e.filename))
    fmt = "ts"
    if Right(fn, 4) = ".mkv" then
        fmt = "mkv"
    else if Right(fn, 4) = ".mp4" or Right(fn, 4) = ".m4v" or Right(fn, 4) = ".mov" then
        fmt = "mp4"
    end if

    return {
        uuid: toStr(e.uuid)
        title: title
        subtitle: subtitle
        description: desc
        channel: toStr(e.channelname)
        start: toInt(start)
        duration: toInt(dur)
        schedDuration: toInt(dur)   ' duration becomes the recorded length when the proxy knows it
        sizeText: formatSize(e.filesize)
        streamFormat: fmt
        media: mediaDetails(e, start, stopTime, dur)
        image: recordingImage(e)
        fileSize: toNum(e.filesize)
        playPos: toInt(e.playposition)   ' the server's shared resume point (seconds)
    }
end function

' The recording's picture from the guide, if any: tvheadend's image cache
' path ("imagecache/123") or a web address.
function recordingImage(e as object) as string
    for each f in ["image", "fanart_image"]
        v = toStr(e[f])
        if v <> "" then return v
    end for
    return ""
end function

' Downloads an image to tmp:/ (once) so a Poster can show it. The server's
' own images may need the login, which a Poster cannot send; the login is
' only ever sent to the tvheadend server, not to other sites.
function fetchImage(cfg as object, src as string) as object
    if Left(src, 5) = "tmdb:" then
        url = tmdbImageUrl(cfg, src)
        if url = "" then return { ok: false, src: src, error: "No TMDB match" }
        res = fetchImage(cfg, url)
        res.src = src
        return res
    end if
    base = tvhBaseUrl(cfg)
    if LCase(Left(src, 7)) = "http://" or LCase(Left(src, 8)) = "https://" then
        url = src
    else
        s = src
        if Left(s, 1) = "/" then s = Mid(s, 2)
        url = base + "/" + s
    end if
    own = LCase(Left(url, Len(base) + 1)) = LCase(base + "/")
    d = CreateObject("roEVPDigest")
    d.Setup("md5")
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(url)
    ext = ".jpg"
    if Instr(1, LCase(url), ".png") > 0 then ext = ".png"
    path = "tmp:/img_" + d.Process(ba) + ext
    fs = CreateObject("roFileSystem")
    if fs.Exists(path) then return { ok: true, src: src, path: path }
    code = fetchToFile(cfg, url, path, own, false)
    if code = 401 and own and cfg.user <> "" then code = fetchToFile(cfg, url, path, own, true)
    if code = 200 then return { ok: true, src: src, path: path }
    fs.Delete(path)
    return { ok: false, src: src, error: "HTTP " + code.ToStr() }
end function

'' ---------- TMDB (themoviedb.org) pictures ----------
' src: "tmdb:<year or empty>|<title>" (see tmdbSource in RecordingsScreen).
' Returns the picture's URL, or "" for none. Answers, including "none", are
' kept in cachefs:/tmdb.json so each title is only looked up once.

function tmdbImageUrl(cfg as object, src as string) as string
    key = cfg.tmdbKey.Trim()
    if key = "" then return ""
    rest = Mid(src, 6)
    bar = Instr(1, rest, "|")
    year = Left(rest, bar - 1)
    title = Mid(rest, bar + 1)
    cachePath = "cachefs:/tmdb.json"
    cache = invalid
    txt = ReadAsciiFile(cachePath)
    if txt <> "" then cache = ParseJson(txt)
    if type(cache) <> "roAssociativeArray" then cache = {}
    ck = LCase(src)
    if cache.DoesExist(ck) then return cache[ck]

    url = ""
    if year <> "" then
        r = tmdbSearch(key, "movie", title, year)
        if r = invalid then return ""   ' network error: don't remember
        url = tmdbPick(r, title, false)
    else
        for each kind in ["tv", "movie"]
            r = tmdbSearch(key, kind, title, "")
            if r = invalid then return ""
            url = tmdbPick(r, title, true)
            if url <> "" then exit for
        end for
    end if
    cache[ck] = url
    WriteAsciiFile(cachePath, FormatJson(cache))
    return url
end function

' The search results' "results" array, or invalid on a network error.
function tmdbSearch(key as string, kind as string, title as string, year as string) as dynamic
    url = "https://api.themoviedb.org/3/search/" + kind + "?language=en-GB&include_adult=false&query=" + urlEscape(title)
    if year <> "" then url = url + "&year=" + year
    xfer = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    if Len(key) > 40 then
        xfer.AddHeader("Authorization", "Bearer " + key)   ' an API read access token
    else
        url = url + "&api_key=" + key
    end if
    xfer.SetUrl(url)
    if not xfer.AsyncGetToString() then return invalid
    msg = wait(15000, port)
    if type(msg) <> "roUrlEvent" then
        xfer.AsyncCancel()
        return invalid
    end if
    if msg.GetResponseCode() <> 200 then return invalid
    json = ParseJson(msg.GetString())
    if json = invalid or type(json.results) <> "roArray" then return invalid
    return json.results
end function

' Without a year the name must match exactly, so a news programme doesn't
' get some other show's picture. Prefers the wide backdrop.
function tmdbPick(results as object, title as string, exact as boolean) as string
    want = tmdbNorm(title)
    for each r in results
        name = toStr(r.title)
        if name = "" then name = toStr(r.name)
        if not exact or tmdbNorm(name) = want or tmdbNorm(toStr(r.original_title)) = want or tmdbNorm(toStr(r.original_name)) = want then
            if toStr(r.backdrop_path) <> "" then return "https://image.tmdb.org/t/p/w780" + r.backdrop_path
            if toStr(r.poster_path) <> "" then return "https://image.tmdb.org/t/p/w342" + r.poster_path
        end if
        if not exact then return ""   ' only the best match
    end for
    return ""
end function

function tmdbNorm(s as string) as string
    out = ""
    for each ch in LCase(s).Split("")
        if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") then out = out + ch
        if ch = "&" then out = out + "and"
    end for
    return out
end function

function fetchToFile(cfg as object, url as string, path as string, withLogin as boolean, useBasic as boolean) as integer
    port = CreateObject("roMessagePort")
    xfer = CreateObject("roUrlTransfer")
    xfer.SetMessagePort(port)
    xfer.SetUrl(url)
    if LCase(Left(url, 6)) = "https:" then
        xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        xfer.InitClientCertificates()
    end if
    if withLogin and cfg.user <> "" then
        if useBasic then
            xfer.AddHeader("Authorization", basicAuthHeader(cfg))
        else
            xfer.SetUserAndPassword(cfg.user, cfg.pass)
        end if
    end if
    if not xfer.AsyncGetToFile(path) then return -1
    while true
        msg = wait(15000, port)
        if msg = invalid then
            xfer.AsyncCancel()
            return -1
        end if
        if type(msg) = "roUrlEvent" and msg.GetInt() = 1 then return msg.GetResponseCode()
    end while
    return -1
end function

' ---------- HTTP ----------

' Tries digest auth first (roUrlTransfer handles the challenge itself), then
' falls back to HTTP Basic for servers configured as "plain" only.
function httpRequest(cfg as object, method as string, path as string, body as string) as object
    url = tvhBaseUrl(cfg) + path
    res = doRequest(cfg, method, url, body, false)
    if res.code = 401 and cfg.user <> "" then
        res = doRequest(cfg, method, url, body, true)
    end if
    return res
end function

function doRequest(cfg as object, method as string, url as string, body as string, useBasic as boolean, timeoutMs = 15000 as integer) as object
    port = CreateObject("roMessagePort")
    xfer = CreateObject("roUrlTransfer")
    xfer.SetMessagePort(port)
    xfer.SetUrl(url)
    xfer.RetainBodyOnError(true)
    xfer.EnableEncodings(true)
    if LCase(Left(url, 6)) = "https:" then
        xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        xfer.InitClientCertificates()
    end if
    if cfg.user <> "" then
        if useBasic then
            xfer.AddHeader("Authorization", basicAuthHeader(cfg))
        else
            xfer.SetUserAndPassword(cfg.user, cfg.pass)
        end if
    end if

    if method = "POST" then
        xfer.AddHeader("Content-Type", "application/x-www-form-urlencoded")
        started = xfer.AsyncPostFromString(body)
    else if method = "HEAD" then
        started = xfer.AsyncHead()
    else
        started = xfer.AsyncGetToString()
    end if
    if not started then return { code: -1, body: "", reason: "could not start request" }

    while true
        msg = wait(timeoutMs, port)
        if msg = invalid then
            xfer.AsyncCancel()
            return { code: -1, body: "", reason: "connection timed out" }
        end if
        if type(msg) = "roUrlEvent" and msg.GetInt() = 1 then
            return { code: msg.GetResponseCode(), body: msg.GetString(), reason: msg.GetFailureReason() }
        end if
    end while
    return { code: -1, body: "", reason: "" }
end function

function describeError(res as object) as string
    code = res.code
    if code = 401 then return "Login failed - check the username and password in Settings."
    if code = 403 then return "Access denied - the tvheadend user needs DVR permissions."
    if code = 404 then return "Not found (HTTP 404) - check the server address."
    if code > 0 then return "Server returned HTTP " + code.ToStr() + "."
    reason = toStr(res.reason)
    if reason = "" then reason = "unknown error"
    return "Could not reach server: " + reason + "."
end function
