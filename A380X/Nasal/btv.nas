# Brake to vacate, runway overrun warning / protection (ROW / ROP) and the airport map (OANS) on the ND. GPLv3
# Port of FlyByWire autobrakes.rs (BtvDecelScheduler, BrakingDistanceCalculator), OansBrakeToVacateSelection.ts and BtvRunwayInfo.tsx.
# Exits: Data/exits/<ICAO>.txt (tools/exits.py). Units here: metres, m/s, decelerations positive.
var BT = { apt: "", rows: [], rwy: nil, exit: nil, st: 0, req: 0, dry: 0, wet: 0, live: 0, rem: 0, toExit: 0, toEnd: 0, rot: 0, tMax: 0, tIdle: 0, lost: 0, miss: 0, sel: "", warn: "", ahead: 0, dec: 0, row: nil, tr: 9, auto: "", des: 2, tout: 0, note: "" };
var mps = 0.514444;
var exitsOf = func(icao) {
    var r = []; if (icao == nil or size(icao) < 3) return r; var f = getprop("/sim/aircraft-dir") ~ "/Data/exits/" ~ icao ~ ".txt"; if (io.stat(f) == nil) { var a = aptOf(icao); if (a == nil) return r; foreach (var k; sort(keys(a.runways), cmp)) { var w = a.runways[k]; if (w.length < 600) continue; append(r, { id: k, len: w.length - w.threshold, w: w.width, lat: geoAlong(w.lat, w.lon, w.heading, w.threshold).lat(), lon: geoAlong(w.lat, w.lon, w.heading, w.threshold).lon(), hdg: w.heading, elev: a.elevation * 3.2808, dis: w.threshold, ex: [] }); } return r; }
    foreach (var l; split("\n", io.readfile(f))) { var c = split("|", string.trim(l)); if (size(c) < 9) continue; var o = { id: c[0], len: num(c[1]), lat: num(c[2]), lon: num(c[3]), hdg: num(c[4]), elev: num(c[5]), dis: num(c[6]), w: num(c[7]), ex: [] }; foreach (var e; split(";", c[8])) { var q = split(":", e); if (size(q) == 4) append(o.ex, { id: q[0], d: num(q[1]), s: q[2] == "R" ? 1 : -1, a: num(q[3]) }); } append(r, o); }
    return r;
};
var geoAlong = func(la, lo, h, d) { return geo.Coord.new().set_latlon(la, lo).apply_course_distance(h, d); };
var btvApt = func(icao) { if (icao == BT.apt) return; BT.apt = icao; BT.rows = exitsOf(icao); BT.rwy = nil; BT.exit = nil; };
var btvRwy = func(id) { BT.rwy = nil; BT.exit = nil; foreach (var r; BT.rows) if (r.id == id) BT.rwy = r; if (gp_(MX ~ "autobrk") == 1) setprop(MX ~ "autobrk", 0); };
var btvClear = func { BT.rwy = nil; BT.exit = nil; if (gp_(MX ~ "autobrk") == 1) setprop(MX ~ "autobrk", 0); };
# along / across the runway [m] from the landing threshold
var rwyXY = func(r, c) { var t = geo.Coord.new().set_latlon(r.lat, r.lon); var d = t.distance_to(c); var b = (t.course_to(c) - r.hdg) * D2R; return [d * math.cos(b), d * math.sin(b)]; };
var TDZ = 400; var stopDist = func(v, a) { return v * 5 + math.min(5000, v * v / (2 * a)); };
var btvVtd = func { return math.max(100, (gp_(MX ~ "vapp") or 140) - 5) * mps; };   # predicted touchdown speed
var btvDry = func { return TDZ + stopDist(btvVtd(), 2.8); }; var btvWet = func { return TDZ + stopDist(btvVtd(), 1.8); };
var exitOk = func(e) { return BT.rwy != nil and e.d > btvDry() and e.d < BT.rwy.len - 0 and e.a < 120; };
var btvExit = func(id) { if (BT.rwy == nil) return; foreach (var e; BT.rwy.ex) if (e.id == id) { if (!exitOk(e)) { BT.note = "EXIT " ~ id ~ " NOT REACHABLE"; return; } BT.note = ""; BT.exit = e; if (gp_(MX ~ "autobrk") == 1) setprop(MX ~ "autobrk", 0); } };
var btvCan = func { return BT.rwy != nil and BT.exit != nil and BT.rwy.len >= 1500 and !FAIL["abrk"] and !SY.gnd ? 1 : 0; };
# --- landing runway detected on short final (or the one we are on)
var btvDetect = func {
    var ra = gp_(MX ~ "ra-ft", 9999); var h = gp_("/orientation/heading-deg"); var pos = geo.aircraft_position(); var icao = nil; var a = airportinfo(); if (a != nil) icao = a.id; if (icao == nil) return nil; if (BT["dApt"] != icao) { BT.dApt = icao; BT.dRows = icao == BT.apt ? BT.rows : exitsOf(icao); }
    var tp = SY.gnd ? pos : geo.Coord.new(pos).apply_course_distance(h, ra * 0.3048 / math.tan(3 * D2R)); var best = nil; var bd = SY.gnd ? 200 : 3704;
    foreach (var r; BT.dRows) { if (math.abs(norm180(r.hdg - h)) > 30) continue; var q = rwyXY(r, tp); var d = SY.gnd ? (q[0] > -400 and q[0] < r.len + 100 ? math.abs(q[1]) : 9999) : math.sqrt(q[0] * q[0] + q[1] * q[1]); if (d < bd) { bd = d; best = r; } }
    return best;
};
# --- every 0.1 s from ctlStep; dec = present deceleration in m/s2
var btvStep = func(dt, dec) {
    if (dt <= 0) return; var gs = gp_("/velocities/groundspeed-kt") * mps; var ra = gp_(MX ~ "ra-ft", 9999); var gnd = SY.gnd; BT.dec += (dec - BT.dec) * 0.2; var pos = geo.aircraft_position();
    # runway of the flight plan is preselected once, the exit is the crew's choice
    BT.tr += dt; if (BT.tr > 2) { BT.tr = 0; var da = "" ~ gp_(RM ~ "destination/airport", ""); var dr = "" ~ gp_(RM ~ "destination/runway", ""); if (!gnd and da != "" and dr != "" and gp_(RM ~ "distance-remaining-nm", 999) < 250 and BT.auto != da ~ dr and gp_(RM ~ "active")) { BT.auto = da ~ dr; btvApt(da); btvRwy(dr); } BT.dis = !gnd and BT.rwy != nil and da == BT.apt and dr != "" and dr != BT.rwy.id; }
    var fast = gs > 15; var near_ = !gnd and ra < 500; if ((near_ or (gnd and fast)) and gp_("/velocities/vertical-speed-fps") < 3) { BT.tw = (BT["tw"] or 0) + dt; if (BT.row == nil or BT.tw > 1) { BT.tw = 0; BT.row = btvDetect(); } } elsif (!gnd and ra > 700 or !fast) BT.row = nil;
    # ROW / ROP
    var w = 0; var x = ""; if (BT.row != nil and gp_(MX ~ "phase", 0) >= 4 and gp_(MX ~ "phase", 0) < 8) { var q = rwyXY(BT.row, pos); var end = BT.row.len - q[0]; var v = gs; if (!gnd) { var td = math.max(TDZ, q[0] + ra * 0.3048 / math.tan(3 * D2R)); end = BT.row.len - td; if (ra < 400 and end > 0 or ra < 400 and q[0] > 0) { if (stopDist(v, 2.8) > end) { w = 15; x = "RWY TOO SHORT"; } elsif (stopDist(v, 1.8) > end) { w = 14; x = "IF WET:RWY TOO SHORT"; } } } elsif (CT.act or CT.dep) { var a = math.max(BT.dec, 2.8); if (gs > 7 and gs * gs / (2 * a) > end - 40) { w = 11; x = "MAX BRAKING"; if (gs > 80 * mps) BT.kr = 1; } } }
    if (!gnd or gs < 7) BT.kr = 0; L_("ROW_ROP_WORD_1", w == 11 ? bw(11, 1, 12, 1, 13, BT.kr) : (w ? bw(w, 1) : 0)); BT.warn = x;
    # runway ahead while taxiing: a runway edge within 7 s
    BT.ta = (BT["ta"] or 0) + dt; if (BT.ta > 0.5) { BT.ta = 0; BT.ahead = 0; if (gnd and gs > 1.5 and gs < 21) { if (BT["dApt"] == nil or rand() < 0.05) { BT.dRows = BT["dRows"] or []; btvDetect(); } var h = gp_("/orientation/heading-deg"); foreach (var r; BT["dRows"] or []) { var q = rwyXY(r, pos); var hw = r.w / 2; var k = math.abs(norm180(h - r.hdg)); if (q[0] < -r.dis or q[0] > r.len or math.abs(q[1]) < hw or k < 20 or k > 160) continue; var vy = gs * math.sin((h - r.hdg) * D2R); if (vy * q[1] < 0 and (math.abs(q[1]) - hw - 35) / math.abs(vy) < 7) BT.ahead = 1; } } }
    # predictions and the state machine
    if (BT.rwy == nil) { BT.st = 0; BT.req = 0; return; } var q = rwyXY(BT.rwy, pos); BT.x = q[0]; BT.on = gnd and math.abs(q[1]) < BT.rwy.w and q[0] > -300 and q[0] < BT.rwy.len + 100;
    if (gnd and fast) { BT.dry = q[0] + stopDist(gs, 2.8); BT.wet = q[0] + stopDist(gs, 1.8); BT.live = BT.dec > 0.2 ? q[0] + gs * gs / (2 * BT.dec) + 40 : 0; } elsif (!gnd) { var o = TDZ; if (ra < 500) o = math.max(TDZ, q[0] + ra * 0.3048 / math.tan(3 * D2R)); var v = ra < 500 ? gs : btvVtd(); BT.dry = o + stopDist(v, 2.8); BT.wet = o + stopDist(v, 1.8); BT.live = 0; } else { BT.live = 0; BT.dry = 0; BT.wet = 0; }
    var e = BT.exit; if (e == nil) { BT.st = 0; BT.req = 0; return; } BT.toExit = e.d - (gnd ? q[0] : TDZ); BT.toEnd = BT.rwy.len - q[0];
    if (!gnd) { BT.rot = clampv((e.d - TDZ) * 0.0335, 30, 200); var mx_ = 0.00495 * BT.rot * BT.rot - 1.2244 * BT.rot + 204; BT.tMax = mx_; BT.tIdle = mx_ * 1.15; }
    var m = gp_(MX ~ "autobrk"); if (m != 1) { BT.st = 0; BT.req = 0; BT.miss = 0; return; }
    if (BT.row != nil and near_ and (BT.row.id != BT.rwy.id or BT["dApt"] != BT.apt)) { setprop(MX ~ "autobrk", 5); BT.note = "BTV LOST - BRK HI"; return; }
    if (BT.st == 0) { BT.st = 1; BT.miss = 0; BT.req = 0; }
    var rem = clampv(BT.toExit - 65.5, 0, math.max(0, BT.toEnd - 300)); BT.rem = rem; var vt = 5.15 * 0.9; var want = rem > 0 ? (gs * gs - vt * vt) / (2 * rem) : 9;
    if (BT.st == 1 and CT.dep and gnd) { BT.st = 2; BT.des = BT.toExit < stopDist(gs, 1.8) ? 3.0 : 2.0; }
    if (BT.st == 2) { BT.req = 0.2; if (want * 1.4 > BT.des * 0.98) BT.st = 3; }
    if (BT.st == 3) { var sf = clampv(1 + 0.4 * math.sqrt(math.max(0, want / BT.des)), 1.15, 1.4); BT.req = clampv(want * sf, 0.2, BT.des + 1); if (rem < 50 or gs <= 5.15) BT.st = 4; if (want > 3 and gs - vt > 5.15) { BT.miss += dt; if (BT.miss > 5) { BT.note = "EXIT MISSED"; BT.req = 3; } } }
    if (BT.st == 4) { BT.req = math.max(BT.req, 1); if (gs <= 5.15) { setprop(MX ~ "autobrk", 0); BT.st = 0; } }
};

# ============================== airport map ==============================
# taxi network from the scenery's ground network, metres east / north of the airport reference point
var GN = { apt: "", arcs: [], names: [], stands: [], o: nil };
var gnNum = func(s) { s = string.trim(s); var v = split(" ", s); if (size(v) < 2) return num(s) or 0; var d = num(substr(v[0], 1)) or 0; var r = d + (num(v[size(v) - 1]) or 0) / 60; return s[0] == `S` or s[0] == `W` ? -r : r; };
var gnXY = func(la, lo) { return [(lo - GN.lon) * 111320 * GN.cl, (la - GN.lat) * 110950 + 0]; };
var gnLoad = func(icao) {
    if (GN.apt == icao) return; GN.apt = icao; GN.arcs = []; GN.names = []; GN.stands = []; var a = aptOf(icao); if (a == nil) return; GN.lat = a.lat; GN.lon = a.lon; GN.cl = math.cos(a.lat * D2R); if (size(icao) < 4) return;
    var rel = "Airports/" ~ chr(icao[0]) ~ "/" ~ chr(icao[1]) ~ "/" ~ chr(icao[2]) ~ "/" ~ icao ~ ".groundnet.xml"; var f = nil; var ds = []; foreach (var n; props.globals.getNode("/sim").getChildren("fg-scenery")) append(ds, n.getValue()); append(ds, getprop("/sim/terrasync/scenery-dir")); foreach (var d; ds) if (f == nil and d != nil and d != "" and io.stat(d ~ "/" ~ rel) != nil) f = d ~ "/" ~ rel; if (f == nil) return;
    var N = {}; var seen = {}; var cnt = {}; call(func { parsexml(f, func(n, at) {
        if (n == "node") { N[at.index] = gnXY(gnNum(at.lat), gnNum(at.lon)); }
        elsif (n == "Parking") { var p = gnXY(gnNum(at.lat), gnNum(at.lon)); N[at.index] = p; append(GN.stands, [p, (at["name"] or "") ~ (at["number"] or "")]); }
        elsif (n == "arc") { var b = at.begin; var e = at.end; if (seen[e ~ "_" ~ b] or N[b] == nil or N[e] == nil) return; seen[b ~ "_" ~ e] = 1; if (at["isPushBackRoute"] == "1") return; append(GN.arcs, [N[b], N[e]]); var t = string.trim(at["name"] or ""); if (t != "" and size(t) < 4 and t != "Route") { var c = (cnt[t] or 0) + 1; cnt[t] = c; if (math.mod(c, 6) == 1) append(GN.names, [[(N[b][0] + N[e][0]) / 2, (N[b][1] + N[e][1]) / 2], t]); } }
    }); }, nil, var err = []); if (size(err)) print("OANS: ", err[0]);
};
var OZ = [5, 2, 1, 0.5, 0.2]; foreach (var s; [0, 1]) props.globals.initNode(EF(s, "zoom"), -1, "INT");
var makeOans = func(d, side) {
    var o = { g: G(d.root), tab: 0, apt: "", hot: [], t: 9, rv: -1, lab: [] }; var g0 = o.g; B(g0, 0, 100, 768, 924, BK); var MP = G(g0); clip(MP, 0, 100, 768, 768); var tr = MP.createChild("group"); var ro = tr.createChild("group"); var geoG = ro.createChild("group"); var L = G(g0); clip(L, 0, 100, 768, 768); var TX = []; for (var i = 0; i < 70; i += 1) append(TX, { b: B(L, 0, 0, 1, 1, BK), t: T(L, 0, 0, "", 19, YE, "c"), w: 0 });
    var LG_ = geoG.createChild("group"); var BL_ = []; foreach (var c; [MG, MG, GR]) append(BL_, geoG.createChild("path").setColor(c).set("fill", "none")); var ac = P(G(g0), "M-20,0 h40 M0,-15 v34 M-6,15 h12", YE, 5); var none = T(g0, 384, 420, "", 26, AM, "c"); var PN = G(g0); var rgT = T(g0, 750, 125, "", 22, CY, "r"); var head = T(g0, 384, 128, "", 26, WH, "c"); var cx = 384; var cy = 520;
    o.build = func {
        LG_.removeAllChildren(); var a = o.apt; if (a == "") return; gnLoad(a); if (GN["lat"] == nil or GN.apt != a) return; var rows = a == BT.apt ? BT.rows : exitsOf(a); o.rows = rows; var c = []; var p = []; foreach (var e; GN.arcs) { append(c, 2, 4); append(p, e[0][0], -e[0][1], e[1][0], -e[1][1]); }
        if (size(c)) { LG_.createChild("path").setData(c, p).setColor(0.4, 0.4, 0.42).setStrokeLineWidth(26).setStrokeLineCap("round"); o.cl = LG_.createChild("path").setData(c, p).setColor(YE[0], YE[1], YE[2], 0.85); } else o.cl = nil; o.edge = [];
        foreach (var r_; rows) (func(r) { var q = gnXY(r.lat, r.lon); var h = r.hdg * D2R; var s = math.sin(h); var k = -math.cos(h); var f = func(x, y) { return [q[0] + x * s - y * k, -q[1] + x * k + y * s]; }; r.f = f; r.p0 = q; var w = r.w / 2; var A = [f(-r.dis, -w), f(-r.dis, w), f(r.len, w), f(r.len, -w)]; append(o.edge, LG_.createChild("path").setData([2,4,4,4,0], [A[0][0], A[0][1], A[1][0], A[1][1], A[2][0], A[2][1], A[3][0], A[3][1]]).setColorFill(0.36, 0.36, 0.38).setColor(WH)); })(r_);
        o.panel();
    };
    var zero = "";
    o.panel = func {
        PN.removeAllChildren(); o.hot = []; K = 1; FONT = EC; B(PN, 0, 768, 768, 256, [0.1,0.1,0.1]); LN(PN, [0,768,768,768], LG, 2); var bt = func(x, y, w, h, s, cb, col=nil, on=0) { B(PN, x + 1, y + 1, w - 2, h - 2, on ? DG : MD, on ? CY : LG, 2); T(PN, x + w / 2, y + h / 2 + 7, s, size(s) > 9 ? 17 : 20, cb == nil ? DG : (col or WH), "c"); if (cb != nil) append(o.hot, [x, y, x + w, y + h, cb]); };
        var tn = ["MAP DATA", "ARPT SEL", "STATUS"]; for (var i = 0; i < 3; i += 1) (func(i) { bt(i * 256, 770, 256, 36, tn[i], func { o.tab = i; o.panel(); }, nil, o.tab == i); })(i);
        if (o.tab == 0) {
            T(PN, 8, 836, "RWY", 20, WH); var x = 62; var y = 812; foreach (var r; (o["rows"] or [])) { (func(r) { bt(x, y, 66, 34, r.id, func { btvApt(o.apt); if (BT.rwy != nil and BT.rwy.id == r.id) btvClear(); else btvRwy(r.id); o.panel(); }, CY, BT.rwy != nil and BT.apt == o.apt and BT.rwy.id == r.id); })(r); x += 70; if (x > 690) { x = 62; y += 36; } if (y > 860) break; }
            var R_ = BT.rwy; if (R_ != nil and BT.apt == o.apt) { var y2 = 892; T(PN, 8, y2 + 24, "EXIT", 20, WH); x = 62; foreach (var e; R_.ex) { if (e.d < 700 or e.a >= 120) continue; (func(e) { bt(x, y2, 66, 34, e.id, exitOk(e) ? func { btvExit(e.id); o.panel(); } : nil, YE, BT.exit != nil and BT.exit.id == e.id and BT.exit.d == e.d); })(e); x += 70; if (x > 690) { x = 62; y2 += 36; } if (y2 > 930) break; }
                T(PN, 8, 992, sprintf("LDA %d M", R_.len), 20, GR); T(PN, 180, 992, sprintf("DRY %d M  WET %d M", BT.dry or btvDry(), BT.wet or btvWet()), 20, MG); bt(600, 972, 160, 36, "CLEAR BTV", func { btvClear(); o.panel(); }); if (BT.exit != nil) T(PN, 8, 1016, sprintf("BTV %s EXIT %s  %d M  ROT %d\"  TURNAROUND %d'/%d'", R_.id, BT.exit.id, BT.exit.d, BT.rot, BT.tMax, BT.tIdle), 18, CY); else T(PN, 8, 1016, BT.note != "" ? BT.note : "FOR BTV:SELECT EXIT", 18, BT.note != "" ? AM : WH); }
            else T(PN, 8, 992, "SELECT LANDING RUNWAY FOR BTV", 20, WH);
        } elsif (o.tab == 1) { var L_1 = [["ORIGIN", gp_(RM ~ "departure/airport", "")], ["DEST", gp_(RM ~ "destination/airport", "")], ["ALTN", gp_(RM ~ "alternate/airport", "")]]; var a = airportinfo(); append(L_1, ["NEAREST", a == nil ? "" : a.id]); var y = 820; foreach (var e; L_1) { (func(e) { T(PN, 30, y + 25, e[0], 22, WH); bt(200, y, 130, 36, e[1] == "" ? "----" : e[1], e[1] == "" ? nil : func { o.man = 1; o.apt = e[1]; o.build(); }, CY, e[1] == o.apt); var i = e[1] == "" ? nil : aptOf(e[1]); if (i != nil) T(PN, 350, y + 25, substr(i.name, 0, 30), 18, GR); })(e); y += 44; } }
        else { T(PN, 20, 845, "AIRPORT MAP", 22, WH); T(PN, 300, 845, size(GN.arcs) ? GN.apt ~ " GROUND NETWORK" : "NO TAXIWAY DATA", 22, size(GN.arcs) ? GR : AM); T(PN, 20, 885, "BTV / ROW / ROP", 22, WH); T(PN, 300, 885, FAIL["abrk"] ? "FAULT" : "AVAILABLE", 22, FAIL["abrk"] ? AM : GR); T(PN, 20, 925, "RUNWAYS / EXITS", 22, WH); T(PN, 300, 925, sprintf("%d RUNWAYS", size(o["rows"] or [])), 22, GR); }
    };
    o.click = func(x, y) { if (y > 768) { foreach (var h; o.hot) if (x >= h[0] and x <= h[2] and y >= h[1] and y <= h[3]) { h[4](); return; } return; } foreach (var l; o.lab) if (math.abs(x - l[0]) < 24 and math.abs(y - l[1]) < 15) { l[2](); o.panel(); return; } };
    o.upd = func(dt, hdg) {
        o.t += dt; if (o.t < 0.2) return; o.t = 0; var pos = geo.aircraft_position(); var ds = "" ~ gp_(RM ~ "destination/airport", ""); if (!o["man"]) { var a = airportinfo(); var w = SY.gnd or ds == "" ? (a == nil ? "" : a.id) : ds; if (w != o.apt) { o.apt = w; o.build(); } } if (o["rows"] == nil or o.apt == "") { st(none, "NO AIRPORT SELECTED"); return; }
        var k = BT.apt ~ (BT.rwy == nil ? "" : BT.rwy.id) ~ (BT.exit == nil ? "" : BT.exit.id) ~ BT.note ~ int(BT.rot / 5) ~ int(BT.dry / 50); if (k != o.rv) { o.rv = k; if (o.apt == BT.apt and size(BT.rows) and BT.rows[0]["f"] == nil) o.build(); else o.panel(); }
        var z = OZ[clampv(gp_(EF(side, "zoom")), 0, 4)]; st(rgT, z ~ " NM"); st(head, o.apt); var sc_ = 380 / (z * 1852); var own = gnXY(pos.lat(), pos.lon()); var far = math.sqrt(own[0] * own[0] + own[1] * own[1]) > 9000; var c = far or !SY.gnd ? (BT.rwy != nil and BT.apt == o.apt and BT.rwy["f"] != nil ? BT.rwy.f(BT.rwy.len / 2, 0) : [0, 0]) : [own[0], -own[1]]; var h = far ? 0 : hdg + gp_("/environment/magnetic-variation-deg"); if (far and BT.rwy != nil and BT.apt == o.apt) h = BT.rwy.hdg;
        geoG.setTranslation(-c[0], -c[1]); ro.setRotation(-h * D2R); tr.setTranslation(cx, cy).setScale(sc_, sc_); if (o["cl"] != nil) o.cl.setStrokeLineWidth(1.5 / sc_); foreach (var e; o.edge) e.setStrokeLineWidth(2 / sc_); var cs = math.cos(h * D2R); var sn = math.sin(h * D2R); var S_ = func(x, y) { var a = x - c[0]; var b = y - c[1]; return [cx + (a * cs + b * sn) * sc_, cy + (b * cs - a * sn) * sc_]; };
        var i = 0; o.lab = []; var put = func(x, y, s, col, cb, box=0) { if (i >= 70) return; var q = S_(x, y); if (q[0] < 15 or q[0] > 753 or q[1] < 145 or q[1] > 752) return; foreach (var l; o.lab) if (math.abs(l[0] - q[0]) < 34 and math.abs(l[1] - q[1]) < 19) return; var e = TX[i]; i += 1; st(e.t, s); sc(e.t, col); e.t.setTranslation(q[0], q[1] + 7); var w = size(s) * 12.5 + 4; if (e.w != w * 10 + box) { e.w = w * 10 + box; e.b.setData([2,4,4,4,0], [-w/2,-11,w/2,-11,w/2,11,-w/2,11]).setColorFill(BK); if (box) e.b.setColor(CY).setStrokeLineWidth(3); else e.b.set("stroke", "none"); } e.b.setTranslation(q[0], q[1]); sv(e.t, 1); sv(e.b, 1); append(o.lab, [q[0], q[1], cb]); };
        foreach (var r; o.rows) { if (r["f"] == nil) continue; var on = BT.rwy != nil and BT.apt == o.apt and BT.rwy.id == r.id; var q = r.f(-r.dis - 28 / sc_, 0); (func(r) { put(q[0], q[1], r.id, on ? CY : WH, func { btvApt(o.apt); btvRwy(r.id); }, on); })(r); if (on) foreach (var e; r.ex) { if (e.d < 700 or e.a >= 120) continue; var q = r.f(e.d + 60 * math.cos(e.a * D2R), e.s * (r.w / 2 + 34 / sc_)); var se = BT.exit != nil and BT.exit.id == e.id and BT.exit.d == e.d; (func(e) { put(q[0], q[1], e.id, se ? CY : YE, func btvExit(e.id), se); })(e); } }
        if (z < 3) foreach (var n; GN.names) put(n[0][0], -n[0][1], n[1], YE, func { }); if (z < 0.6) foreach (var n; GN.stands) put(n[0][0], -n[0][1], n[1], CY, func { }); for (var j = i; j < 70; j += 1) { sv(TX[j].t, 0); sv(TX[j].b, 0); } sv(none, 0);
        var on = BT.rwy != nil and BT.apt == o.apt and BT.rwy["f"] != nil; var V = [BT.dry, BT.wet, BT.live]; for (var j = 0; j < 3; j += 1) { if (!sv(BL_[j], on and V[j] > 0)) continue; var r = BT.rwy; var v = math.min(V[j], r.len + 60); var w = r.w * 0.9 + 6 / sc_; var a = r.f(v, -w); var b = r.f(v, w); BL_[j].setData([2, 4], [a[0], a[1], b[0], b[1]]).setStrokeLineWidth((j == 2 ? 6 : 4) / sc_); sc(BL_[j], V[j] > r.len ? RD : (j == 2 ? GR : MG)); if (j < 2) { var q = r.f(v, w + 26 / sc_); put(q[0], q[1], j ? "WET" : "DRY", V[j] > r.len ? RD : MG, func { }); } }
        var q = S_(own[0], -own[1]); if (sv(ac, !far)) ac.setTranslation(q[0], q[1]).setRotation((gp_("/orientation/heading-deg") - h) * D2R);
    };
    return o;
};
# information box on the ND (BtvRunwayInfo.tsx)
var makeBtvBox = func(R) {
    var q = G(R, 2, 112); var bk = B(q, -2, -20, 236, 112, BK); var bh = 0; var e = { rw: T(q, 0, 0, "", 22, GR), dis: T(q, 0, 28, "", 20, AM), ex: T(q, 0, 28, "", 22, GR), ro: T(q, 0, 56, "", 22, GR), ta: T(q, 0, 84, "", 20, GR) };
    return func { if (!sv(q, BT.rwy != nil and (!SY.gnd or BT["on"]))) return; var r = BT.rwy; var x = BT.exit; var h = x == nil ? 56 : 112; if (h != bh) { bh = h; bk.setData([2,4,4,4,0], [-2,-20,234,-20,234,h-20,-2,h-20]); } st(e.rw, sprintf("RWY %s %dM-%03d°", r.id, r.len, math.mod(r.hdg - gp_("/environment/magnetic-variation-deg") + 360, 360))); st(e.dis, BT["dis"] ? "BTV/FMS RWY DISAGREE" : ""); st(e.ex, BT["dis"] ? "" : (x == nil ? "FOR BTV:SELECT EXIT" : sprintf("EXIT %s %dM", x.id, x.d))); sc(e.ex, x == nil ? WH : GR); st(e.ro, x == nil ? "" : sprintf("ROT %d\"", BT.rot)); st(e.ta, x == nil ? "" : sprintf("TURNAROUND %d'/%d'", BT.tMax, BT.tIdle)); };
};
