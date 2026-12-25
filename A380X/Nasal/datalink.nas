# A380X datalink: CPDLC and departure clearance over Hoppie ACARS, D-ATIS from the public VATSIM feed. GPLv3
# Loaded into the namespace of displays.nas (a380x_du).
# Protocol: https://www.hoppie.nl/acars/tech/   /data2/<number>/<reply to>/<response attribute>/<text>
# The personal logon code is kept in <FG_HOME>/Export/A380X-hoppie.xml, never in the aircraft files.
var HURL = "https://www.hoppie.nl/acars/system/connect.html"; var AURL = "https://data.vatsim.net/v3/afv-atis-data.json";
var CODE = props.globals.initNode("/network/hoppie/logon-code", "", "STRING");
var HCODE = "";   # kept out of the property tree, which the web server of FlightGear shows to browsers
var FLT = props.globals.initNode("/network/hoppie/flight-no", "", "STRING");
var HSTAT = props.globals.initNode("/network/hoppie/status", "OFFLINE", "STRING");
var hoppieFile = func getprop("/sim/fg-home") ~ "/Export/A380X-hoppie.xml";
var utcNow = func substr(g("/sim/time/gmt-string", "00:00:00"), 0, 5);
var rev = 1; var touch = func { rev += 1; };      # pages compare this counter and redraw themselves

var urlEnc = func(s) { var o = ""; for (var k = 0; k < size(s); k += 1) { var c = s[k]; o ~= ((c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 45 or c == 46 or c == 95) ? chr(c) : sprintf("%%%02X", c); } return o; };
var wrap = func(text, width) {
    var out = [];
    foreach (var para; split("\n", text)) { var line = "";
        foreach (var w; split(" ", para)) { if (w == "") continue;
            while (size(w) > width) { if (line != "") append(out, line); line = ""; append(out, substr(w, 0, width)); w = substr(w, width); }
            if (line == "") line = w; elsif (size(line) + 1 + size(w) <= width) line ~= " " ~ w; else { append(out, line); line = w; } }
        append(out, line); }
    while (size(out) > 1 and out[-1] == "") pop(out);
    return out;
};
var chime = func { fgcommand("play-audio-sample", props.Node.new({ path: getprop("/sim/aircraft-dir") ~ "/Sounds", file: "atcmsg.wav", volume: 0.7 })); };

var Hoppie = {
    busy: 0, timer: nil, fast: 0,
    callsign: func { var c = string.uc(string.trim(FLT.getValue() or "")); if (c == "") { c = string.uc(string.trim("" ~ g("/sim/multiplay/callsign", ""))); if (c == "CALLSIGN") c = ""; } return c; },
    code: func { var c = string.trim(CODE.getValue() or ""); return c == "" ? HCODE : (c == "-" ? "" : c); },
    lack: func me.code() == "" ? "NO HOPPIE CODE - SEE A380X MENU" : (me.callsign() == "" ? "CHECK FLT NBR IN FMS INIT PAGE" : ""),
    request: func(to, type, packet, ok=nil, bad=nil) {
        if (me.code() == "") { HSTAT.setValue("NO LOGON CODE"); if (bad != nil) bad("NO LOGON CODE"); return; }
        var cs = me.callsign(); if (cs == "") cs = "NOCALL";
        http.load(HURL ~ "?logon=" ~ urlEnc(me.code()) ~ "&from=" ~ urlEnc(cs) ~ "&to=" ~ urlEnc(to) ~ "&type=" ~ type ~ "&packet=" ~ urlEnc(packet)).done(func(r) {
            var a = string.trim(r.response or "");
            if (size(a) > 1 and substr(a, 0, 2) == "ok") { HSTAT.setValue("ONLINE"); if (ok != nil) ok(a); }
            else { if (size(a) > 7 and substr(a, 0, 7) == "error {") a = substr(a, 7, size(a) - 8); a = a == "" ? "NO ANSWER" : string.uc(a); HSTAT.setValue(a); if (bad != nil) bad(a); }
        }).fail(func(r) { HSTAT.setValue("NETWORK ERROR"); if (bad != nil) bad("NETWORK ERROR"); });
    },
    # "ok {FROM type {packet}} {FROM type {packet}}"
    parse: func(a) {
        var out = []; var depth = 0; var s = -1;
        for (var k = 0; k < size(a); k += 1) {
            if (a[k] == `{`) { depth += 1; if (depth == 1) s = k + 1; }
            elsif (a[k] == `}`) {
                if (depth == 1 and s >= 0) { var b = substr(a, s, k - s); var p = find(" ", b); var q = find("{", b); var e = size(b) - 1; while (e >= 0 and b[e] != `}`) e -= 1;
                    if (p > 0 and q > p and e > q) append(out, { from: string.uc(substr(b, 0, p)), type: string.lc(string.trim(substr(b, p + 1, q - p - 1))), packet: substr(b, q + 1, e - q - 1) }); }
                depth = math.max(0, depth - 1);
            }
        }
        return out;
    },
    poll: func {
        if (me.lack() != "" or me.busy) return;
        me.busy = 1;
        me.request("SERVER", "poll", "", func(a) { Hoppie.busy = 0; foreach (var m; Hoppie.parse(a)) { var e = []; call(Cpdlc.receive, [m.from, m.type, m.packet], Cpdlc, nil, e); if (size(e)) print("A380X datalink: ", e[0]); } }, func(a) { Hoppie.busy = 0; });
    },
    # the network asks for 45..75 s, and allows 20 s for a short time while an answer is expected
    start: func { if (me.timer != nil) return; me.timer = maketimer(10, func { Hoppie.poll(); Hoppie.timer.restart(systime() < Hoppie.fast ? 20 : 45 + rand() * 30); }); me.timer.start(); },
    soon: func { me.fast = systime() + 120; if (me.timer != nil) me.timer.restart(20); }
};

# response attributes: WU wilco/unable, AN affirm/negative, R roger, Y answer expected, N/NE nothing
var ANSWER = { "WU": ["WILCO", "UNABLE"], "AN": ["AFFIRM", "NEGATIVE"], "R": ["ROGER", "UNABLE"], "Y": ["ROGER", "UNABLE"] };
var Cpdlc = {
    link: 0, station: "", next: "", num: 0, logon: -1, log: [], cur: nil, note: "", silent: 1,
    nextNum: func { me.num = me.num >= 63 ? 1 : me.num + 1; return me.num; },
    msg: func(up, station, text, ra, id, mrn="", kind="cpdlc") { var m = { up: up, station: station, text: text, ra: ra, id: id, mrn: mrn, kind: kind, time: utcNow(), status: up ? "OPEN" : "SENDING" }; append(me.log, m); if (size(me.log) > 60) me.log = subvec(me.log, size(me.log) - 60); return m; },
    open: func(m) m != nil and m.up and m.kind == "cpdlc" and contains(ANSWER, m.ra) and (m.status == "OPEN" or m.status == "STANDBY"),
    pending: func { var o = []; foreach (var m; me.log) if (m.up and (m.status == "OPEN" or m.status == "STANDBY")) append(o, m); return o; },
    # message in the mailbox: the chosen one, else the oldest unanswered
    current: func { if (me.cur != nil) return me.cur; var p = me.pending(); me.cur = size(p) ? p[0] : nil; return me.cur; },
    setLink: func(l, s) { me.link = l; if (l == 0) me.logon = -1; me.station = s; touch(); },
    fail: func(m, why) { m.status = "FAILED"; me.note = why; touch(); },
    connect: func(to) {
        to = string.uc(string.trim(to)); me.note = to == "" ? "ENTER ATC CENTER" : Hoppie.lack(); touch(); if (me.note != "") return;
        if (me.link and me.station != to) me.disconnect();
        me.logon = me.nextNum(); var id = me.logon; me.setLink(1, to); Hoppie.start(); var m = me.msg(0, to, "REQUEST LOGON", "Y", id);
        Hoppie.request(to, "cpdlc", "/data2/" ~ id ~ "//Y/REQUEST LOGON", func(a) { m.status = "SENT"; Hoppie.soon(); touch(); }, func(a) { if (Cpdlc.logon == id) Cpdlc.setLink(0, ""); Cpdlc.fail(m, "NOTIFICATION FAILED: " ~ a); });
    },
    disconnect: func {
        if (me.link) { var m = me.msg(0, me.station, "LOGOFF", "N", me.nextNum()); Hoppie.request(me.station, "cpdlc", "/data2/" ~ m.id ~ "//N/LOGOFF", func(a) { m.status = "SENT"; touch(); }, func(a) { m.status = "FAILED"; touch(); }); }
        me.next = ""; me.setLink(0, "");
    },
    clean: func(t) { t = string.replace(t, "@_@", "\n"); t = string.replace(t, "@", ""); return string.uc(string.trim(t)); },
    receive: func(from, type, packet) {
        if (type == "telex") { me.arrive(me.msg(1, from, me.clean(packet), "N", 0, "", "telex")); return; }
        if (type != "cpdlc" or size(packet) < 8 or substr(packet, 0, 7) != "/data2/") return;
        var rest = substr(packet, 7); var f = []; for (var k = 0; k < 3; k += 1) { var p = find("/", rest); if (p < 0) return; append(f, substr(rest, 0, p)); rest = substr(rest, p + 1); }
        var id = num(f[0]); if (id == nil) id = 0; var mrn = num(f[1]); var ra = string.uc(f[2]); var text = me.clean(rest); var mineSt = from == me.station;
        var is = func(s) find(s, text) == 0; var last = func string.trim(split(" ", text)[-1]); var closed = func { me.msg(1, from, text, "N", id).status = "CLOSED"; touch(); };
        var mine = mrn != nil and mrn == me.logon and me.link == 1 and mineSt;
        if (me.link == 1 and mineSt and (is("LOGON ACCEPTED") or (mine and !is("UNABLE")))) { closed(); me.setLink(2, from); me.note = ""; chime(); return; }
        if (is("LOGON ACCEPTED")) { closed(); return; }      # not asked for
        if (mine) { me.setLink(0, ""); me.note = "NOTIFICATION REJECTED BY " ~ from; }
        # only the connected center may control the link
        if (mineSt and (text == "LOGOFF" or is("SERVICE TERMINATED") or is("END SERVICE"))) { closed(); var n = me.next; me.next = ""; me.setLink(0, ""); chime(); if (n != "" and n != from) me.connect(n); return; }
        if (mineSt and is("HANDOVER")) { closed(); var n = last(); if (n != "" and n != from) me.connect(n); return; }
        if (mineSt and is("NEXT DATA AUTHORITY")) me.next = last();
        if (mineSt and is("CURRENT ATC UNIT")) { closed(); if (me.link == 1) me.setLink(2, from); return; }
        if (mrn != nil) foreach (var d; me.log) if (!d.up and d.id == mrn and d.station == from and d.status == "SENT") d.status = "ANSWERED";
        me.arrive(me.msg(1, from, text, ra == "NE" ? "N" : ra, id, f[1]));
    },
    arrive: func(m) { if (me.cur != nil and me.cur.status != "OPEN" and me.cur.status != "STANDBY" and me.cur.status != "SENDING") me.cur = nil; me.silent = 0; chime(); touch(); },
    # a: 0 accept, 1 reject, 2 standby
    answer: func(a) {
        var m = me.current(); if (!me.open(m)) return;
        var t = a == 2 ? "STANDBY" : ANSWER[m.ra][a]; var old = m.status; m.status = "SENDING"; me.silent = 1; var id = me.nextNum(); touch(); var d = me.msg(0, m.station, t, "N", id, "" ~ m.id);
        Hoppie.request(m.station, "cpdlc", "/data2/" ~ id ~ "/" ~ m.id ~ "/N/" ~ t, func(r) { m.status = a == 2 ? "STANDBY" : t; d.status = "SENT"; Hoppie.soon(); touch(); }, func(r) { m.status = old; Cpdlc.fail(d, "SEND FAILED: " ~ r); });
    },
    # CLOSE key of the mailbox: only messages that need no answer
    close: func { var m = me.current(); if (m == nil or m.status == "SENDING") return; if (me.open(m)) { me.note = "ANSWER MSG FIRST"; touch(); return; } if (m.status == "OPEN") m.status = "CLOSED"; me.cur = nil; me.silent = 1; me.note = ""; touch(); },
    recall: func { for (var i = size(me.log) - 1; i >= 0; i -= 1) if (me.log[i].up and me.log[i] != me.cur) { me.cur = me.log[i]; touch(); return; } },
    send: func(text) {
        me.note = me.link != 2 ? "MSG ABORTED - NO ACTIVE ATC" : ""; touch(); if (me.note != "") return 0;
        var m = me.msg(0, me.station, text, "Y", me.nextNum()); Hoppie.request(me.station, "cpdlc", "/data2/" ~ m.id ~ "//Y/" ~ text, func(a) { m.status = "SENT"; Hoppie.soon(); touch(); }, func(a) { Cpdlc.fail(m, "SEND FAILED: " ~ a); });
        return 1;
    },
    telex: func(to, text) {
        me.note = Hoppie.lack(); touch(); if (me.note != "") return 0;
        Hoppie.start(); var m = me.msg(0, to, text, "N", 0, "", "telex"); Hoppie.request(to, "telex", text, func(a) { m.status = "SENT"; Hoppie.soon(); touch(); }, func(a) { Cpdlc.fail(m, "SEND FAILED: " ~ a); });
        return 1;
    }
};
# the ATC MSG ring repeats until the message is answered or the ATC MSG key is pressed
var ringT = maketimer(15, func { if (!Cpdlc.silent and size(Cpdlc.pending())) chime(); }); ringT.start();
var atcMsg = func { Cpdlc.silent = 1; };

# ---- D-ATIS: three blocks as in the FlyByWire page
var Atis = {
    b: [], text: "", at: 0, busy: 0,
    init: func { for (var i = 0; i < 3; i += 1) append(me.b, { icao: "", dep: i == 0, code: "", time: "", msg: "", status: "", auto: 0, isnew: 0 }); me.t = maketimer(300, func { foreach (var b; Atis.b) if (b.auto) Atis.request(b); }); me.t.start(); },
    prefill: func { if (me.b[0].icao == "") me.b[0].icao = "" ~ g("/autopilot/route-manager/departure/airport", ""); if (me.b[1].icao == "") me.b[1].icao = "" ~ g("/autopilot/route-manager/destination/airport", ""); },
    # one station out of the VATSIM feed, read as text (the whole file is too long for a JSON parser in Nasal)
    find: func(cs) {
        var p = find("\"callsign\":\"" ~ cs ~ "\"", me.text); if (p < 0) return nil; var t = find("\"text_atis\":[", me.text, p); var nx = find("\"cid\":", me.text, p); if (t < 0 or (nx > 0 and t > nx)) return nil;
        var o = ""; var inside = 0; var k = t + 13;
        while (k < size(me.text)) { var c = me.text[k]; if (inside) { if (c == `\\`) { k += 1; var e = me.text[k]; o ~= e == `n` ? " " : (e == `u` ? "" : chr(e)); if (e == `u`) k += 4; } elsif (c == `"`) { inside = 0; o ~= " "; } else o ~= chr(c); } elsif (c == `"`) inside = 1; elsif (c == `]`) break; k += 1; }
        var q = find("\"atis_code\":\"", me.text, p); return [q > 0 and q < t ? substr(me.text, q + 13, 1) : "", string.uc(string.trim(o))];
    },
    take: func(b) {
        var r = me.find(b.icao ~ (b.dep ? "_D_ATIS" : "_A_ATIS")); if (r == nil) r = me.find(b.icao ~ "_ATIS"); if (r == nil) { b.status = "NO REPLY"; Cpdlc.note = "D-ATIS NO REPLY"; }
        else { if (b.msg != r[1]) { if (b.auto and b.msg != "") chime(); b.isnew = 1; } b.code = r[0] == "\"" ? "" : r[0]; b.msg = r[1]; b.time = substr(utcNow(), 0, 2) ~ substr(utcNow(), 3, 2) ~ "Z"; b.status = ""; } touch();
    },
    request: func(b) {
        if (b.icao == "") return; b.status = "SENDING"; touch(); if (systime() - me.at < 60) { me.take(b); return; }
        http.load(AURL).done(func(r) { if (r.status == 200) { Atis.text = r.response; Atis.at = systime(); Atis.take(b); } else { b.status = "SEND FAILED"; touch(); } }).fail(func(r) { b.status = "SEND FAILED"; touch(); });
    }
};
Atis.init();

# ---- what the crew has typed on the request pages (both MFD sides share it)
var RQ = { station: "", alt: "", spd: "", dct: "", hdg: "", wx: "", free: "", stand: "", atis: "", pdc: "" }; var rqDue = 0;
var flText = func(v) { var n = num(v); return n == nil ? v : (n < 1000 ? sprintf("FL%03d", n) : sprintf("%d FT", n)); };
var requestText = func {
    var o = []; var alt = g("/instrumentation/altimeter/indicated-altitude-ft"); var f = RQ;
    if (f.alt != "") { var n = num(f.alt); var ft = n == nil ? alt : (n < 1000 ? n * 100 : n); append(o, math.abs(ft - alt) < 300 ? "REQUEST " ~ flText(f.alt) : "REQUEST " ~ (ft > alt ? "CLIMB" : "DESCENT") ~ " TO " ~ flText(f.alt)); }
    if (f.spd != "") { var n = num(f.spd); append(o, "REQUEST " ~ (n != nil and n < 1 ? "M" ~ substr(sprintf("%.2f", n), 1) : f.spd ~ " KT")); }
    if (f.dct != "") append(o, "REQUEST DIRECT TO " ~ f.dct); if (f.hdg != "") append(o, "REQUEST HEADING " ~ f.hdg); if (f.wx != "") append(o, "REQUEST WEATHER DEVIATION UP TO " ~ f.wx ~ " OF ROUTE");
    var t = ""; foreach (var e; o) t ~= (t == "" ? "" : " ") ~ e; if (t != "" and rqDue) t ~= " DUE TO " ~ ["", "WEATHER", "A/C PERFORMANCE"][rqDue]; if (f.free != "") t ~= (t == "" ? "" : " ") ~ f.free; return t;
};
var clearRequest = func { foreach (var k; ["alt", "spd", "dct", "hdg", "wx", "free"]) RQ[k] = ""; rqDue = 0; touch(); };
var RM = "/autopilot/route-manager/";
var depText = func { var d = "" ~ g(RM ~ "departure/airport", ""); var a = "" ~ g(RM ~ "destination/airport", ""); if (d == "" or a == "" or RQ.atis == "" or Hoppie.callsign() == "") return ""; return "REQUEST PREDEP CLEARANCE " ~ Hoppie.callsign() ~ " A388 TO " ~ a ~ " AT " ~ d ~ (RQ.stand == "" ? "" : " STAND " ~ RQ.stand) ~ " ATIS " ~ RQ.atis; };
var posReport = func {
    var fp = flightplan(); var c = g(RM ~ "current-wp", -1); var n = fp == nil ? 0 : fp.getPlanSize(); if (!g(RM ~ "active") or c < 1 or c >= n) return ""; var alt = g("/instrumentation/altimeter/indicated-altitude-ft"); var now = g("/sim/time/utc/day-seconds"); var e = now + g(RM ~ "wp/dist") / math.max(100, g("/velocities/groundspeed-kt")) * 3600;
    return sprintf("POSITION REPORT OVERHEAD %s AT %s %s NEXT %s AT %02d%02dZ", fp.getWP(c - 1).id, utcNow() ~ "Z", alt > 10000 ? sprintf("FL%03d", math.round(alt / 100)) : sprintf("%d FT", math.round(alt, 100)), fp.getWP(c).id, math.mod(int(e / 3600), 24), math.mod(int(e / 60), 60)) ~ (c + 1 < n ? " ENSUING " ~ fp.getWP(c + 1).id : "");
};
var saveHoppie = func { HCODE = Hoppie.code(); CODE.setValue(""); io.write_properties(hoppieFile(), props.Node.new({ "logon-code": Hoppie.code(), "flight-no": FLT.getValue() or "", "simbrief-user": getprop("/network/simbrief/username") or "" })); touch(); };
var loadHoppie = func {
    var rd = func(p) io.stat(p) == nil ? nil : io.read_properties(p); var n = rd(hoppieFile()); if (n != nil) { HCODE = "" ~ (n.getValue("logon-code") or ""); FLT.setValue(n.getValue("flight-no") or ""); setprop("/network/simbrief/username", "" ~ (n.getValue("simbrief-user") or "")); }
    if (Hoppie.code() != "") return;
    foreach (var f; ["787-hoppie.xml", "A320-family-config.xml"]) {      # first use: take over the code already entered in another aircraft
        n = rd(getprop("/sim/fg-home") ~ "/Export/" ~ f); if (n == nil) continue; var srch = nil; srch = func(x) { var nm = x.getName(); if (nm == "hoppie-logon-code" or nm == "logon-code") return x.getValue(); foreach (var c; x.getChildren()) { var v = srch(c); if (v != nil) return v; } return nil; }; var v = srch(n);
        if (v != nil and v != "") { HCODE = "" ~ v; saveHoppie(); return; } }
};
var startDatalink = func { loadHoppie(); if (Hoppie.code() != "") Hoppie.start(); };
