# Electronic flight bag: performance, ground services, presets, flight log and the link to the browser app in EFB/. GPLv3
# The browser talks to the web server of FlightGear: state in MX efb/state (JSON), commands through the fgcommand "a380x-efb".
var EB = { seen: -99, rate: 1, refuel: nil, zfw: nil, tug: 0, log: { out: nil, off: nil, on: nil, in_: nil }, met: {}, charts: [], cur: nil, buf: nil, n: 0, dir: getprop("/sim/fg-home") ~ "/Export/A380X-charts" };
foreach (var k; ["state", "ofp-rev", "checklists", "load"]) props.globals.initNode(MX ~ "efb/" ~ k, "", "STRING");
var jstr = func(s) { s = "" ~ s; var o = ""; for (var i = 0; i < size(s); i += 1) { var c = s[i]; o ~= c == `"` ? "\\\"" : (c == `\\` ? "\\\\" : (c == 10 ? "\\n" : (c < 32 ? " " : chr(c)))); } return "\"" ~ o ~ "\""; };
var json = func(v) {
    if (v == nil) return "null"; var t = typeof(v); if (t == "vector") { var o = "["; forindex (var i; v) o ~= (i ? "," : "") ~ json(v[i]); return o ~ "]"; }
    if (t == "hash") { var o = "{"; var n = 0; foreach (var k; keys(v)) { o ~= (n ? "," : "") ~ jstr(k) ~ ":" ~ json(v[k]); n += 1; } return o ~ "}"; }
    if (isstr(v)) return jstr(v); var s = "" ~ v; return s == "nan" or s == "-nan" or find("inf", s) >= 0 ? "null" : s;
};
var gwT = func g("/fdm/jsbsim/inertia/weight-lbs") * 0.00045359237;

# ---------- take-off performance (own calculation with the thrust and drag of this flight model, not Airbus data) ----------
# q: icao, rwy, tow t, oat C, qnh hPa, wind kt (+ = headwind), flaps 1..3, cond 0 dry 1 wet 2 contaminated, short m (intersection), ice
var rwyOf = func(icao, id) { foreach (var r; exitsOf(icao)) if (r.id == id) return r; return nil; };
var toRun = func(m, v, pos, rho, alt, cond) { var th = 1364000 * pos * pos * math.pow(rho / 1.225, 0.8); return math.max(0.15, th * 0.87 / m - 9.81 * (cond == 2 ? 0.05 : 0.022)); };
var toCalc = func(q) {
    var r = rwyOf(q.icao, q.rwy); if (r == nil) return { err: "RUNWAY NOT FOUND" }; var L_r = r.len + r.dis - (q["short"] or 0); var m = q.tow * 1000; if (m < 270000 or m > 580000) return { err: "TOW OUT OF RANGE" };
    var pa = r.elev + (1013.25 - q.qnh) * 27; var rho = 1.225 * math.pow(1 - 2.25577e-5 * pa * 0.3048, 5.2559) * 288.15 / (q.oat + 273.15); var isa = 15 - 1.98 * pa / 1000;
    var v2 = math.sqrt(q.tow / 510) * [0, 158, 153, 149][q.flaps]; v2 = math.max(v2, 128); var vr = v2 - 5; var tas = vr * mps * math.sqrt(1.225 / rho) - (q.wind > 0 ? q.wind * 0.5 : q.wind * 1.5) * mps; var gam = [0, 0.95, 0.985, 1][q.flaps];
    var need = func(pos, v1f) { var a = toRun(m, tas, pos, rho, pa, q.cond); var run = tas * tas / (2 * a) / gam; var tod = 1.15 * (run + 330); var v1 = tas * v1f; var a1 = toRun(m, v1, pos * math.sqrt(0.74), rho, pa, q.cond); var eo = v1 * v1 / (2 * a) + (tas * tas - v1 * v1) / (2 * a1) + 300; var dec = [3.0, 2.2, 1.4][q.cond]; var asd = v1 * v1 / (2 * a) + 2.5 * v1 + v1 * v1 / (2 * dec); return [math.max(tod, eo), asd]; };
    var best = func(pos) { for (var f = 0.99; f > 0.83; f -= 0.01) { var n = need(pos, f); if (n[0] <= L_r and n[1] <= L_r) return [f, n[0], n[1]]; } return nil; };
    var full = best(1); if (full == nil) { var n = need(1, 0.95); return { err: "RUNWAY TOO SHORT", need: math.max(n[0], n[1]), len: L_r }; }
    # assumed temperature: at most 25 % less thrust, never on a contaminated runway
    var flex = nil; var use = full; var pos = 1; if (q.cond < 2) for (var t = int(math.max(q.oat, isa + 29)) + 1; t <= 74; t += 1) { var p = flexPos(t, q.oat, pa); if (p < 0.866) break; var b = best(p); if (b == nil) break; flex = t; use = b; pos = p; }
    var v1 = math.min(vr - 1, vr * use[0]); return { v1: int(v1), vr: int(vr), v2: math.round(v2), flex: flex, thr: pos * 100, tod: use[1], asd: use[2], len: L_r, margin: L_r - math.max(use[1], use[2]), acc: r.elev + 1500, elev: r.elev };
};
# landing distance: the same braking model as brake to vacate; cond 0 dry 1 good (wet) 2 good-medium 3 medium 4 medium-poor 5 poor
var ldCalc = func(q) {
    var r = rwyOf(q.icao, q.rwy); if (r == nil) return { err: "RUNWAY NOT FOUND" }; var vls = math.sqrt(q.lw / 386) * (q["conf3"] ? 143 : 138); var va = q["vapp"] or 0; if (va < 100) va = vls + clampv(q.wind / 3, 5, 15); var pa = r.elev + (1013.25 - q.qnh) * 27; var rho = 1.225 * math.pow(1 - 2.25577e-5 * pa * 0.3048, 5.2559) * 288.15 / (q.oat + 273.15);
    var gs = va * mps * math.sqrt(1.225 / rho) - q.wind * mps; var cap = [3.0, 2.2, 1.9, 1.6, 1.2, 0.9][q.cond] + (q["rev"] ? [0, 0.15, 0.2, 0.25, 0.3, 0.3][q.cond] : 0); var o = []; foreach (var a; [["MAX MANUAL", 9], ["BRK HI", 3.5], ["BRK 3", 3.0], ["BRK 2", 2.5], ["BRK LO", 2.0]]) { var d = 400 + stopDist(gs * 0.98, math.min(a[1], cap)); append(o, [a[0], d, d * 1.15]); }
    return { vapp: math.round(va), vls: math.round(vls), lda: r.len, rows: o };
};

# ---------- ground services, presets ----------
var efbPreset = func(n) {   # as the FlyByWire presets: 0 cold and dark, 1 powered, 2 ready for pushback, 3 ready for taxi, 4 ready for take-off
    if (!SY.gnd) return; setprop("/controls/gear/brake-parking", 1); for (var i = 0; i < 4; i += 1) setprop("/controls/engines/engine[" ~ i ~ "]/throttle", 0); setprop(AL_ ~ "speed", ""); if (n >= 2) { jwUndock(); plClose(); } if (n == 0) return setState(0); if (n >= 3) { setState(1); setprop("/controls/lighting/taxi-light", n == 3); setprop("/controls/lighting/strobe", n == 4); setprop("/controls/lighting/landing-lights", n == 4); if (n == 4) { setprop("/controls/flight/flaps", clampv(num(PFV("toflaps", 1)) or 1, 1, 3) * 0.2); setprop("/controls/flight/ground-spoilers-armed", 1); setprop(MX ~ "autobrk", 6); setprop("/instrumentation/transponder/inputs/knob-mode", 5); } return; }
    for (var i = 0; i < 4; i += 1) engMaster(i, 0); foreach (var k; ["bat1", "bat2", "batess", "batapu"]) ovs(k, 1); foreach (var k; ["ir1", "ir2", "ir3"]) setprop(MX ~ "kn/" ~ k, 1); setprop("/controls/lighting/nav-lights", 1); if (n == 1) { SY.gpu = 1; setprop(MX ~ "gpu", 1); foreach (var i; [1, 2, 3, 4]) ovs("ext" ~ i, 1); } else { ovs("apumaster", 1); settimer(func { pb("apustart"); }, 3); setprop("/controls/lighting/beacon", 1); setprop(MX ~ "kn/signs", 1); }
};
var efbTug = func(d) { if (d and (anyDoor() or JW.st or !SY.gnd or gp_("/velocities/groundspeed-kt") > 8)) return; if (d == 0 and EB.tug) d = 3; if (d == 9) d = 0; EB.tug = d; if (d == 1 or d == 2) setprop("/controls/gear/brake-parking", 0); if (!d) { setprop(FB ~ "tug", 0); setprop("/controls/flight/rudder", 0); } };   # 3 = slowing down, then the parking brake is set
var efbGround = func(dt) {
    if (EB.tug) { var u = gp_("/velocities/uBody-fps"); var w = [0, -4.5, 5.5, 0][EB.tug]; if (EB.tug == 3 and math.abs(u) < 0.4) setprop("/controls/gear/brake-parking", 1); if (!SY.gnd or gp_("/controls/gear/brake-parking") > 0.5) return efbTug(9); setprop(FB ~ "tug", clampv((w - u) * 60000, -130000, 130000)); }
    if (EB.refuel != nil) { var f = fobT(); var s = [9999, 2.0, 0.045][EB.rate] * dt; if (!SY.gnd) EB.refuel = nil; elsif (math.abs(EB.refuel - f) <= s) { loadFuel(EB.refuel); EB.refuel = nil; } else loadFuel(f + (EB.refuel > f ? s : -s)); }
};
# OUT / OFF / ON / IN times for COMPANY COM and the browser
var efbLog = func { var g_ = SY.gnd; var gs = gp_("/velocities/groundspeed-kt"); var pk = gp_("/controls/gear/brake-parking") > 0.5; var L = EB.log; var s = func [utcNow(), fobT(), gp_("/sim/time/elapsed-sec")]; if (g_ and !pk and gs > 1.5 and L.out == nil) L.out = s(); if (!g_ and L.off == nil and gp_(MX ~ "ra-ft") > 50) { if (L.out == nil) L.out = s(); L.off = s(); } if (L.off != nil and g_ and L.on == nil and gs < 60) L.on = s(); if (L.on != nil and L.in_ == nil and pk and gs < 1) L.in_ = s(); if (L.in_ != nil and g_ and !pk and gs > 3) EB.log = { out: nil, off: nil, on: nil, in_: nil }; };
var hhmm = func(a, b) { if (a == nil) return "--:--"; var t = (b == nil ? gp_("/sim/time/elapsed-sec") : b[2]) - a[2]; return sprintf("%02d:%02d", t / 3600, math.mod(t / 60, 60)); };

# ---------- METAR of the airports of the flight plan ----------
var efbMet = func(ic) { if (ic == "" or ic == nil) return ""; var p = MX ~ "efb/met/" ~ ic; if (EB.met[ic] == nil) { EB.met[ic] = 1; fgcommand("request-metar", props.Node.new({ path: p, station: ic, "time-to-live": 600 })); } return gp_(p ~ "/valid") ? "" ~ gp_(p ~ "/data", "") : ""; };

# ---------- charts sent by the browser: base64 in pieces, stored under <FG_HOME>/Export/A380X-charts ----------
var B64 = nil; var b64dec = func(s) {
    if (B64 == nil) { B64 = []; setsize(B64, 128); var a = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"; for (var i = 0; i < 64; i += 1) B64[a[i]] = i; } var n = size(s); while (n > 0 and s[n - 1] == `=`) n -= 1; var out = bits.buf(int(n * 3 / 4)); var j = 0; var T_ = B64; for (var i = 0; i < n; i += 4) { var a = T_[s[i]]; var b = T_[s[i + 1]]; out[j] = a * 4 + int(b / 16); j += 1; if (i + 2 < n) { var c = T_[s[i + 2]]; out[j] = math.mod(b, 16) * 16 + int(c / 4); j += 1; if (i + 3 < n) { out[j] = math.mod(c, 4) * 64 + T_[s[i + 3]]; j += 1; } } } return out;
};
var efbChart = func(name, i, n, w, h, data) {
    if (i == 0) EB.buf = { name: name, n: 0, p: [], w: w, h: h }; var b = EB.buf; if (b == nil or b.name != name or i != b.n) { EB.buf = nil; return; } append(b.p, b64dec(data)); b.n += 1; if (b.n < n) return;
    EB.buf = nil; EB.n = math.mod(EB.n, 12) + 1; var f = EB.dir ~ "/chart" ~ EB.n ~ "_" ~ int(systime()) ~ ".jpg"; var e = []; call(func { os.path.new(f).create_dir(); var o = io.open(f, "wb"); foreach (var x; b.p) io.write(o, x); io.close(o); }, [], nil, nil, e); if (size(e)) { print("EFB: ", e[0]); return; }
    foreach (var c; EB.charts) if (c.name == name) { c.file = f; c.w = w; c.h = h; EB.cur = c; touch(); return; } var c = { name: name, file: f, w: w, h: h }; append(EB.charts, c); if (size(EB.charts) > 12) EB.charts = subvec(EB.charts, 1); EB.cur = c; touch();
};

# ---------- link ----------
var EFBC = {
    ping: func(a) { }, fuel: func(a) { EB.refuel = clampv(num(a.a) or 0, 3, 253); }, fuelstop: func(a) { EB.refuel = nil; }, rate: func(a) { EB.rate = clampv(int(num(a.a) or 0), 0, 2); }, zfw: func(a) { if (SY.gnd) loadZfw(clampv(num(a.a), 300, 373)); },
    gpu: func(a) { setprop(MX ~ "gpu", num(a.a) ? 1 : 0); }, preset: func(a) { efbPreset(num(a.a)); }, fail: func(a) { foreach (var f; FAILS) if (f[0] == a.a) failSet(f[0], num(a.b) ? 1 : 0); }, failclear: func(a) { failClear(); }, gravity: func(a) { gearGravity(); }, tug: func(a) { efbTug(num(a.a)); }, steer: func(a) { if (EB.tug) setprop("/controls/flight/rudder", clampv(num(a.a), -1, 1)); },
    ofp: func(a) { if (a.a != "") { setprop("/network/simbrief/username", a.a); saveHoppie(); } requestOfp(); }, ofpinsert: func(a) { if (OFP.d != nil) insertOfp(); }, ofpload: func(a) { if (OFP.d == nil or !SY.gnd) return; EB.refuel = ofpT("fuel/plan_ramp"); if (!PL.on and plOk() and plOfp()) plStart(); },
    tocalc: func(a) { EB.to = toCalc(efbQ(a.a)); }, ldcalc: func(a) { EB.ld = ldCalc(efbQ(a.a)); },
    toset: func(a) { var t = EB["to"]; if (t == nil or t["v1"] == nil or !SY.gnd) return; foreach (var k; ["v1", "vr", "v2"]) setprop(MX ~ "pf/" ~ k, t[k]); setprop(MX ~ "pf/toflaps", EB.toq.flaps); setprop(MX ~ "pf/tomode", t.flex == nil or num(a.a) ? 0 : 1); setprop(MX ~ "pf/flextemp", t.flex or 0); touch(); },
    metar: func(a) { EB.met = {}; }, atis: func(a) { foreach (var b; Atis.b) if (b.icao == a.a) Atis.request(b); }, btvapt: func(a) { btvApt(a.a); }, btvrwy: func(a) { btvRwy(a.a); }, btvexit: func(a) { btvExit(a.a); }, chartshow: func(a) { foreach (var c; EB.charts) if (c.name == a.a) EB.cur = c; touch(); }
};
var ofpT = func(p) { var v = ofpNum(p); return ofpGet("params/units", "kgs") == "lbs" ? v * 0.00045359237 : v / 1000; };
var efbQ = func(s) { var q = {}; foreach (var e; split(";", s)) { var k = split("=", e); if (size(k) == 2) q[k[0]] = (k[0] == "icao" or k[0] == "rwy") ? k[1] : (num(k[1]) or 0); } foreach (var k; ["tow", "lw", "oat", "wind", "cond"]) if (q[k] == nil) q[k] = 0; if (q["qnh"] == nil or q.qnh < 900) q.qnh = 1013; q.flaps = clampv(int(q["flaps"] or 1), 1, 3); q.cond = clampv(int(q.cond), 0, 5); if (q.tow) { q.cond = math.min(2, q.cond); EB.toq = q; } return q; };
var efbCmd = func(n) {
    var c = "" ~ (n.getValue("c") or ""); EB.seen = systime(); if (c == "chart") { efbChart("" ~ n.getValue("name"), num(n.getValue("i")), num(n.getValue("n")), num(n.getValue("w")), num(n.getValue("h")), n.getValue("data")); return 1; }
    var a = n.getValue("a"); var b = n.getValue("b"); if (EFBC[c] == nil) return 0; var e = []; call(EFBC[c], [{ a: a == nil ? "" : "" ~ a, b: b == nil ? "" : "" ~ b }], nil, nil, e); if (size(e)) print("EFB ", c, ": ", e[0]); efbState(1); return 1;
};
var efbState = func(force=0) {
    if (systime() - EB.seen > 20) return; var dep = "" ~ gp_(RM ~ "departure/airport", ""); var des = "" ~ gp_(RM ~ "destination/airport", ""); var alt = "" ~ gp_(RM ~ "alternate/airport", ""); var F_ = []; foreach (var f; FAILS) if (failOn(f[0])) append(F_, f[0]); var fp = flightplan(); setprop(MX ~ "efb/load", plJson()); var W = []; if (gp_(RM ~ "active") and fp != nil) for (var i = 0; i < fp.getPlanSize(); i += 1) { var w = fp.getWP(i); append(W, [w.id, math.round(w.lat, 0.0001), math.round(w.lon, 0.0001), cstrText(w)]); }
    var L = {}; foreach (var k; keys(EB.log)) L[k] = EB.log[k] == nil ? nil : [EB.log[k][0], math.round(EB.log[k][1], 0.1)]; var ch = []; foreach (var c; EB.charts) append(ch, c.name);
    setprop(MX ~ "efb/state", json({ utc: gp_("/sim/time/gmt-string", ""), cs: Hoppie.callsign(), sb: "" ~ gp_("/network/simbrief/username", ""), livery: "" ~ gp_("/sim/model/livery/name", ""), dep: dep, drw: "" ~ gp_(RM ~ "departure/runway", ""), des: des, arw: "" ~ gp_(RM ~ "destination/runway", ""), alt: alt, crz: gp_(RM ~ "cruise/altitude-ft"), rem: gp_(RM ~ "distance-remaining-nm"), cur: gp_(RM ~ "current-wp", -1), wp: W, ph: gp_(MX ~ "phase"), gnd: SY.gnd,
        lat: gp_("/position/latitude-deg"), lon: gp_("/position/longitude-deg"), hdg: gp_("/orientation/heading-deg"), gs: gp_("/velocities/groundspeed-kt"), ias: gp_("/instrumentation/airspeed-indicator/indicated-speed-kt"), al: gp_("/instrumentation/altimeter/indicated-altitude-ft"), vs: gp_("/velocities/vertical-speed-fps") * 60, oat: gp_("/environment/temperature-degc"), qnh: gp_("/environment/pressure-sea-level-inhg") * 33.8639, wd: gp_("/environment/wind-from-heading-deg"), ws: gp_("/environment/wind-speed-kt"),
        fob: fobT(), ff: ffT(), gw: gwT(), zfw: gwT() - fobT(), cg: gp_(MX ~ "cg-mac"), refuel: EB.refuel, rate: EB.rate, doors: anyDoor() or JW.st, pax: plPax(PL.act), brd: PL.on, gpu: SY.gpu, park: gp_("/controls/gear/brake-parking") > 0.5, eng: SY.st, tug: EB.tug, ofp: OFP.state, ofpr: OFP.d == nil ? "" : ofpGet("params/request_id") ~ "", msg: size(MFDS) ? MFDS[0].msg : "", fail: F_, grv: HY.grv, log: L, flt: hhmm(EB.log.off, EB.log.on), blk: hhmm(EB.log.out, EB.log.in_), to: EB["to"], ld: EB["ld"],
        met: { dep: efbMet(dep), des: efbMet(des), alt: efbMet(alt) }, btv: { apt: BT.apt, rwy: BT.rwy == nil ? "" : BT.rwy.id, exit: BT.exit == nil ? "" : BT.exit.id, rot: BT.rot }, charts: ch }));
};
var efbStatic = func { var f = []; foreach (var x; FAILS) append(f, [x[0], x[1], FATA["" ~ x[2]]]); setprop(MX ~ "efb/failures", json(f)); var F = FW.F; var P_ = globals["a380x_fws"] == nil ? nil : a380x_fws["EcamNormalProcedures"]; if (P_ == nil) return; var o = []; foreach (var k; sort(keys(P_), cmp)) { var it = []; foreach (var x; P_[k].items) append(it, [x.name, x["labelNotCompleted"] or ""]); append(o, [P_[k].title, it]); } setprop(MX ~ "efb/checklists", json(o)); };
var efbOpen = func { fgcommand("open-browser", props.Node.new({ url: "http://localhost:8080/aircraft-dir/EFB/index.html" })); };
var startEfb = func { addcommand("a380x-efb", efbCmd); setprop(FB ~ "tug", 0); EB.last = gp_("/sim/time/elapsed-sec"); EB.a = maketimer(0.5, func { var t = gp_("/sim/time/elapsed-sec"); var dt = clampv(t - EB.last, 0, 5); EB.last = t; efbGround(dt); plTick(dt); efbLog(); }); EB.a.start(); EB.b = maketimer(1, func efbState()); EB.b.start(); settimer(efbStatic, 12); };
