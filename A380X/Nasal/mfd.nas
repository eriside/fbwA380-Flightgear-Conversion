# A380X MFD: FMS, ATCCOM and SURV pages with mouse, KCCU and PC keyboard input. GPLv3
# Page structure, texts and layout ported from the FlyByWire A380X MFD (instruments/src/MFD). FlyByWire has not finished
# CONNECT, REQUEST, REPORT, MSG RECORD and EMER; their function (Hoppie CPDLC) was written for this conversion.
var MFDS = []; var BG2 = [0.4,0.4,0.42]; var DK = [0.13,0.13,0.13]; var fld = nil;   # active input field [mfd, key]
var AIRP = func(v) { if (size(v) != 4) return "FORMAT ERROR"; var a = airportinfo(v); return a == nil or a.id != v ? "NOT IN DATABASE" : nil; };
var fobT = func { var f = 0; for (var i = 0; i < 11; i += 1) f += g("/consumables/fuel/tank[" ~ i ~ "]/level-lbs") * 0.0004536; return f; };
var ffT = func { var f = 0; for (var i = 0; i < 4; i += 1) f += g("/engines/engine[" ~ i ~ "]/fuel-flow_pph") * 0.0004536; return f; };
var planSize = func { var fp = flightplan(); return fp == nil ? 0 : fp.getPlanSize(); };
var activate = func { fgcommand("activate-flightplan", props.Node.new({ activate: 1 })); touch(); };
var tri = func(q, x, y) P(q, sprintf("M%d,%d h14 l-7,11 z", x, y), nil, 0, WH);
var NAVM = { "FMS": [["ACTIVE", [["F-PLN","fpln"],["PERF","perf"],["FUEL&LOAD","fuel"],["WIND",nil],["INIT","init"]]], ["POSITION", [["MONITOR","mon"],["REPORT",nil],["NAVAIDS","nav"],["IRS",nil],["GNSS",nil]]], ["SEC INDEX", [["SEC 1",nil],["SEC 2",nil],["SEC 3",nil]]], ["DATA", [["STATUS","status"],["WAYPOINT",nil],["NAVAID",nil],["ROUTE",nil],["AIRPORT",nil]]]],
    "ATCCOM": [["CONNECT","connect"],["REQUEST","request"],["REPORT\n& NOTIFY","report"],["MSG RECORD","record"],["D-ATIS","datis"],["EMER","emer"]], "FCU BKUP": [["AFS CP","bkafs"],["EFIS CP","bkefis"]], "SURV": [["CONTROLS","surv"],["STATUS &\nSWITCHING",nil]] };
var TITLES = { fpln: "ACTIVE/F-PLN", perf: "ACTIVE/PERF", fuel: "ACTIVE/FUEL&LOAD", init: "ACTIVE/INIT", mon: "POSITION/MONITOR", nav: "POSITION/NAVAIDS", status: "DATA/STATUS", dir: "ACTIVE/F-PLN/DIRECT-TO", ins: "ACTIVE/F-PLN/NEXT WPT", connect: "CONNECT", request: "REQUEST", report: "REPORT & NOTIFY", record: "MSG RECORD/ALL MSG", datis: "D-ATIS/LIST", emer: "EMER", surv: "CONTROLS", bkafs: "AFS CONTROL PANEL", bkefis: "EFIS CONTROL PANEL", expand: "MSG RECORD/ALL MSG/EXPAND", atis: "D-ATIS/RECEIVED" };
var sysOf = func(p) { foreach (var k; ["connect","request","report","record","datis","emer","expand","atis"]) if (k == p) return "ATCCOM"; return p == "surv" ? "SURV" : (p == "bkafs" or p == "bkefis" ? "FCU BKUP" : "FMS"); };

# --- live pages, drawn once and updated
var fplnPage = func(q, m) {
    FONT = EZ; T(q, 3, 154, "FROM", 20, WH); T(q, 236, 154, "UTC", 20, WH, "c"); B(q, 282, 126, 260, 43, MD, LG, 2); T(q, 345, 155, "SPD", 22, WH, "c"); T(q, 450, 155, "ALT", 22, WH, "c"); T(q, 591, 154, "TRK", 20, WH); T(q, 706, 154, "DIST", 20, WH, "r"); T(q, 766, 154, "FPA", 20, WH, "r"); LN(q, [0,173,768,173], LG, 1); var S = [];
    for (var i = 0; i < 9; i += 1) { var y = 219 + i * 72; var e = G(q); append(S, { g: e, id: T(e, 3, y, "", 30, GR), an: T(e, 14, y - 35, "", 22, WH), t: T(e, 236, y - 3, "", 22, GR, "c"), sp: T(e, 344, y - 3, "", 22, GR, "c"), al: T(e, 450, y - 3, "", 22, GR, "c"), tr: T(e, 591, y - 35, "", 22, GR), di: T(e, 706, y - 35, "", 22, GR, "r"), sy: LN(e, [571,y+3,564,y-9,571,y-23,578,y-9,571,y+3], GR, 2), li: i > 0 ? LN(e, [571,y-23,571,y-69], GR, 2) : nil }); }
    LN(q, [0,852,768,852], LG, 1); B(q, 2, 860, 150, 58, MD, LG, 2); var dst = T(q, 77, 900, "", 30, WH, "c"); var dT = T(q, 215, 896, "", 22, GR, "c"); var dF = T(q, 360, 896, "", 22, GR, "r"); T(q, 366, 896, "T", 20, BL); var dD = T(q, 490, 896, "", 22, GR, "r"); T(q, 496, 896, "NM", 20, BL); LN(q, [0,926,768,926], LG, 1); var none = T(q, 384, 500, "", 26, WH, "c");
    return func {
        var fp = plan(); var act = g(RM ~ "active") or TMP != nil; var n = fp == nil or !act ? 0 : fp.getPlanSize(); var cur = TMP != nil ? TMP.current : g(RM ~ "current-wp", -1); var NC = TMP != nil ? YL : GR; var s0 = clampv(math.max(0, cur - 1) + m.scroll, 0, math.max(0, n - 1)); m.first = s0; m.n = n; var gs = math.max(g("/velocities/groundspeed-kt"), 250); var now = g("/sim/time/utc/day-seconds"); var utc = func(dst) { var e = now + dst / gs * 3600; return sprintf("%02d:%02d", math.mod(int(e / 3600), 24), math.mod(int(e / 60), 60)); }; st(none, n == 0 ? "NO ACTIVE F-PLN" : "");
        var acc = g(RM ~ "wp/dist"); for (var k = cur + 1; k < s0 and k < n; k += 1) acc += fp.getWP(k).leg_distance;
        for (var i = 0; i < 9; i += 1) { var k = s0 + i; var o = S[i]; if (!sv(o.g, k < n)) continue; var w = fp.getWP(k); var a = k == cur; st(o.id, w.id); foreach (var e; [o.id, o.sy, o.li]) if (e != nil) sc(e, a ? WH : NC); if (k > cur) acc += w.leg_distance; st(o.t, k < cur ? "--:--" : utc(acc)); st(o.sp, w.speed_cstr != nil and w.speed_cstr > 0 ? sprintf("%d", w.speed_cstr) : "---"); st(o.al, cstrText(w) or "-----"); sc(o.al, cstrText(w) == "" ? GR : MG); st(o.tr, i ? sprintf("%03d°", math.mod(w.leg_bearing - g("/environment/magnetic-variation-deg") + 360, 360)) : ""); st(o.di, i ? sprintf("%d", w.leg_distance) : ""); st(o.an, i and w.wp_parent != nil ? "" ~ w.wp_parent.id : ""); }
        var rem = g(RM ~ "distance-remaining-nm"); st(dst, n > 0 ? g(RM ~ "destination/airport", "") ~ g(RM ~ "destination/runway", "") : "------"); st(dT, n > 0 ? utc(rem) : "--:--"); st(dD, n > 0 ? sprintf("%d", rem) : "----"); st(dF, n > 0 ? sprintf("%.1f", fobT() - rem / gs * ffT()) : "---.-");
    };
};
var perfPage = func(Q) {
    FONT = EZ; var fl_ = func(x, y, w, lab, unit) { T(Q, x - 12, y, lab, 20, WH, "r"); B(Q, x, y - 28, w, 37, BK, LG, 2); if (unit != "") T(Q, x + w + 6, y, unit, 20, BL); return T(Q, x + w - 8, y, "", 27, CY, "r"); }; var val = func(x, y, lab, unit) { T(Q, x - 12, y, lab, 20, WH, "r"); T(Q, x + 78, y, unit, 20, BL); return T(Q, x + 72, y, "", 25, GR, "r"); };
    var crz = fl_(82, 158, 118, "CRZ", ""); T(Q, 340, 158, "OPT", 20, WH); T(Q, 395, 158, "FL", 20, BL); T(Q, 424, 158, "---", 25, WH); T(Q, 580, 158, "REC MAX", 20, WH); T(Q, 675, 158, "FL", 20, BL); T(Q, 704, 158, "430", 25, GR);
    var x = 10; foreach (var s; ["T.O","CLB","CRZ","DES","APPR","GA"]) { P(Q, sprintf("M%d,232 l10,-38 h102 l10,38", x), LG, 2, s == "T.O" ? BK : MD); T(Q, x + 61, 222, s, 22, s == "T.O" ? WH : DG, "c"); x += 124; } P(Q, "M132,232 H760 V975 H8 V232 H10", LG, 2);
    var rw = T(Q, 90, 280, "", 25, GR); T(Q, 24, 280, "RWY", 20, WH); var f = { v1: fl_(90, 345, 80, "V1", "KT"), vr: fl_(90, 400, 80, "VR", "KT"), v2: fl_(90, 455, 80, "V2", "KT"), f: val(430, 345, "F", "KT"), s: val(430, 400, "S", "KT"), o: val(430, 455, "", "KT") }; CIR(Q, 412, 447, 5, GR, 2); LN(Q, [20,485,748,485], LG, 1);
    CIR(Q, 40, 520, 9, LG, 2, BK); CIR(Q, 40, 520, 5, nil, 0, CY); T(Q, 60, 528, "TOGA", 22, WH); CIR(Q, 40, 560, 9, LG, 2, BK); T(Q, 60, 568, "FLEX", 22, WH); CIR(Q, 40, 600, 9, LG, 2, BK); T(Q, 60, 608, "DERATED", 22, WH); LN(Q, [20,630,748,630], LG, 1); T(Q, 40, 665, "FLAPS", 20, WH); T(Q, 170, 665, "THS FOR", 20, WH); T(Q, 420, 665, "PACKS", 20, WH); T(Q, 590, 665, "ANTI ICE", 20, WH);
    B(Q, 40, 680, 75, 40, BK, LG, 2); var fl = T(Q, 77, 709, "", 27, CY, "c"); B(Q, 170, 680, 90, 40, BK, LG, 2); var th = T(Q, 252, 709, "", 27, CY, "r"); T(Q, 266, 709, "%", 20, BL); B(Q, 420, 680, 110, 40, BK, LG, 2); T(Q, 475, 709, "ON", 25, CY, "c"); B(Q, 590, 680, 110, 40, BK, LG, 2); T(Q, 645, 709, "OFF", 25, CY, "c"); LN(Q, [20,745,748,745], LG, 1);
    var o = { gw: val(130, 785, "GW", "T"), cg: val(130, 830, "GWCG", "%"), va: val(130, 875, "VAPP", "KT"), vl: val(430, 785, "VLS", "KT"), vx: val(430, 830, "VMAX", "KT"), fb: val(430, 875, "FOB", "T") }; T(Q, 24, 945, "NAV1", 20, WH); var n1 = T(Q, 90, 945, "", 25, GR); T(Q, 380, 945, "COM1", 20, WH); var c1 = T(Q, 440, 945, "", 25, GR);
    return func {
        var M = "/sim/model/a380x/"; var v2 = g(M ~ "v2"); var i_ = func(e, v) st(e, sprintf("%d", math.round(v))); i_(f.v1, v2 - 8); i_(f.vr, v2 - 4); i_(f.v2, v2); i_(f.f, g(M ~ "vf-ret")); i_(f.s, g(M ~ "vs-ret")); i_(f.o, g(M ~ "vgd")); st(fl, "1"); st(th, sprintf("%.1f", g(M ~ "cg-mac"))); st(rw, g(RM ~ "departure/runway", "") != "" ? g(RM ~ "departure/airport", "") ~ g(RM ~ "departure/runway", "") : "-----");
        var ca = g(RM ~ "cruise/altitude-ft"); st(crz, ca > 0 ? sprintf("FL%03d", ca / 100) : "FL---"); st(o.gw, sprintf("%.1f", g("/fdm/jsbsim/inertia/weight-lbs") * 0.0004536)); st(o.cg, sprintf("%.1f", g(M ~ "cg-mac"))); i_(o.va, g(M ~ "vapp")); i_(o.vl, g(M ~ "vls")); i_(o.vx, g(M ~ "vmax")); st(o.fb, sprintf("%.1f", fobT())); st(n1, sprintf("%.2f %s", g("/instrumentation/nav[0]/frequencies/selected-mhz"), g("/instrumentation/nav[0]/nav-id", ""))); st(c1, sprintf("%.3f", g("/instrumentation/comm[0]/frequencies/selected-mhz")));
    };
};

# --- one side of the MFD
var Mfd = {
    new: func(R, i) {
        var m = { parents: [Mfd], i: i, x0: i * 878, page: i ? "perf" : "fpln", rev: -1, hot: [], buf: "", menu: nil, scroll: 0, first: 0, n: 0, logpos: 0, sel: nil, at: 0, msg: "", dep: 0, live: [], mvt: nil, item: nil, inp_: {} };
        var c = G(R, m.x0, 0); m.fp = G(c); m.pf = G(c); m.ufp = fplnPage(m.fp, m); m.upf = perfPage(m.pf); m.g = G(c); append(MFDS, m); return m;
    },
    go: func(p) { if (p == nil) { me.msg = "PAGE NOT AVAILABLE"; } else { if (fld != nil and fld[0] == me) stopEdit(); me.page = p; me.msg = ""; if (p != "fpln") me.scroll = 0; if (p == "datis") Atis.prefill(); if (p == "record") me.logpos = 0; } me.menu = nil; touch(); },
    hit: func(x, y, w, h, cb) append(me.hot, [x, y, x + w, y + h, cb]),
    click: func(x, y) {
        for (var i = size(me.hot) - 1; i >= 0; i -= 1) { var h = me.hot[i]; if (x >= h[0] and x <= h[2] and y >= h[1] and y <= h[3]) { var ed = fld; h[4](); if (ed != nil and fld == ed) stopEdit(); touch(); return; } }
        stopEdit(); me.menu = nil; touch();
    },
    lines: func(x, y, s, fs, col, al="c") { var l = split("\n", s); forindex (var k; l) T(me.g, x, y + fs * 0.38 + (k - (size(l) - 1) / 2) * fs * 1.12, l[k], fs, col, al); },
    btn: func(x, y, w, h, s, cb, fs=22, col=nil, bg=nil) { B(me.g, x + 1, y + 1, w - 2, h - 2, bg == nil ? MD : bg, LG, 2); me.lines(x + w / 2, y + h / 2, s, fs, cb == nil ? DG : (col == nil ? WH : col)); if (cb != nil) me.hit(x, y, w, h, cb); },
    lab: func(x, y, s, al="r", fs=22, col=nil) T(me.g, x, y, s, fs, col == nil ? WH : col, al),
    val: func(x, y, f, col=nil, al="l", fs=25) { var e = T(me.g, x, y, f(), fs, col == nil ? GR : col, al); append(me.live, [e, f]); return e; },
    # input field: set returns an error text or nil
    inp: func(x, y, w, key, get, put, max=4, hint="", mand=0) {
        var a = fld != nil and fld[0] == me and fld[1] == key; var v = get(); me.inp_[key] = { set: put, max: max }; B(me.g, x + 1, y + 1, w - 2, 38, BK, a ? CY : LG, 2); var s = a ? me.buf ~ "_" : (v == "" ? hint : v);
        if (v == "" and mand and !a) { for (var k = 0; k < max; k += 1) B(me.g, x + w / 2 + (k - max / 2) * 19 + 2, y + 8, 15, 24, nil, AM, 2); } else T(me.g, x + w / 2, y + 30, s, 27, v == "" and !a ? WH : CY, "c");
        var m = me; me.hit(x, y, w, 40, func { if (!(fld != nil and fld[0] == m and fld[1] == key)) startEdit(m, key); });
    },
    arrow: func(x, y, w, h, up, cb) { me.btn(x, y, w, h, "", cb); var d = up ? -1 : 1; foreach (var k; [-6, 6]) P(me.g, sprintf("M%d,%d l10,%d l10,%d", x + w / 2 - 10, y + h / 2 + k - 5 * d, 10 * d, -10 * d), WH, 3); },
    radio: func(x, y, s, on, cb, col=nil) { CIR(me.g, x, y, 10, LG, 2, BK); if (on) CIR(me.g, x, y, 6, nil, 0, col == nil ? CY : col); T(me.g, x + 20, y + 8, s, 24, on ? (col == nil ? CY : col) : WH); me.hit(x - 14, y - 18, 40 + size(s) * 16, 36, cb); },
    toggle: func(x, y, w, h, a, b, on, cb) { B(me.g, x + 1, y + 1, w - 2, h - 2, MD, LG, 2); me.lines(x + w * 0.27, y + h / 2, a, 22, on ? DG : AM); me.lines(x + w * 0.73, y + h / 2, b, 22, on ? GR : DG); LN(me.g, [x + w / 2, y + 6, x + w / 2, y + h - 6], DG, 2); me.hit(x, y, w, h, cb); },
    popmenu: func(x, y, w, items) { me.menu = [x, y, w, items]; },
    key: func(k) {
        if (fld != nil and fld[0] == me and !contains(me.inp_, fld[1])) stopEdit();
        if (fld == nil or fld[0] != me) { if (k == "UP" or k == "DOWN") { me.move(k == "UP" ? -1 : 1); touch(); } elsif (k == "ESC") { me.menu = nil; touch(); } return; }
        if (k == "ENT") { var d = me.inp_[fld[1]]; var b = me.buf; var e = nil; if (b != "") { e = d.set(b); me.msg = e == nil ? "" : e; } if (e == nil) stopEdit(); else me.buf = ""; }
        elsif (k == "ESC") stopEdit(); elsif (k == "BACKSPACE") me.buf = size(me.buf) ? substr(me.buf, 0, size(me.buf) - 1) : ""; elsif (k == "CLR") { me.inp_[fld[1]].set(""); stopEdit(); }
        elsif (size(k) == 1 and size(me.buf) < me.inp_[fld[1]].max) me.buf ~= k;
        touch();
    },
    move: func(d) { if (me.page == "fpln") me.scroll = clampv(me.scroll + d, -me.first, math.max(0, me.n - 2)); elsif (me.page == "record") me.logpos = clampv(me.logpos + d, 0, math.max(0, size(Cpdlc.log) - 1)); elsif (me.page == "dir") me.logpos = clampv(me.logpos + d, 0, math.max(0, planSize() - 2)); },
    draw: func {
        me.rev = rev; me.hot = []; me.live = []; me.inp_ = {}; me.g.removeAllChildren(); K = 1; FONT = EZ; var q = me.g; var m = me; var sy = sysOf(me.page); sv(me.fp, me.page == "fpln"); sv(me.pf, me.page == "perf");
        # header
        B(q, 1, 1, 190, 42, MD, LG, 2); B(q, 3, 3, 160, 38, BK); T(q, 12, 31, sy == "FMS" ? "FMS " ~ (me.i + 1) : sy, 25, CY); tri(q, 169, 16); T(q, 204, 30, Hoppie.callsign() == "" ? "----------" : Hoppie.callsign(), 24, WH);
        me.hit(0, 0, 192, 44, func m.popmenu(0, 44, 190, [["FMS " ~ (m.i + 1), func m.go("fpln")], ["ATCCOM", func m.go("connect")], ["SURV", func m.go("surv")], ["FCU BKUP", func m.go("bkafs")]]));
        if (sy == "FMS") { var x = 0; foreach (var s; NAVM.FMS) { me.tab(x, s); x += 192; } }
        elsif (sy == "ATCCOM") { var x = 0; foreach (var s; NAVM.ATCCOM) { var w = s[1] == "report" ? 148 : 124; var on = s[1] == me.page or (s[1] == "record" and me.page == "expand") or (s[1] == "datis" and me.page == "atis"); me.tab2(x, w, s, on); x += w; } }
        elsif (sy == "FCU BKUP") { forindex (var k; NAVM[sy]) me.tab2(k * 192, 192, NAVM[sy][k], NAVM[sy][k][1] == me.page); }
        else { me.tab2(0, 192, NAVM.SURV[0], 1); me.tab2(192, 192, NAVM.SURV[1], 0); }
        B(q, 0, 83, 768, 36, DG); T(q, 7, 112, TITLES[me.page], 30, DK);
        call(Mfd["p_" ~ me.page], [], me);
        # footer
        LN(q, [0,984,768,984], MD, 2); var note = me.msg != "" ? me.msg : (sy == "ATCCOM" ? Cpdlc.note : ""); me.btn(5, 986, 100, 37, sy == "ATCCOM" or note != "" ? "CLEAR\nINFO" : "MSG LIST", func { m.msg = ""; if (sysOf(m.page) == "ATCCOM") Cpdlc.note = ""; }, 15); T(q, 120, 1014, note, 24, AM);
        if (me.menu != nil) { var n = me.menu; me.hit(0, 0, 768, 1024, func { m.menu = nil; }); B(q, n[0], n[1], n[2], size(n[3]) * 40 + 4, MD, LG, 2); forindex (var k; n[3]) { var it = n[3][k]; T(q, n[0] + 12, n[1] + 31 + k * 40, it[0], 22, it[1] == nil ? DG : WH); if (it[1] != nil) me.menuHit(n, k, it[1]); } }
    },
    menuHit: func(n, k, cb) { var m = me; me.hit(n[0], n[1] + k * 40, n[2], 40, func { m.menu = nil; cb(); }); },
    tab: func(x, s) { var m = me; var on = 0; foreach (var e; s[1]) if (e[1] == me.page) on = 1; if (s[0] == "ACTIVE" and (me.page == "dir" or me.page == "ins")) on = 1; var q = me.g; B(q, x + 1, 45, 190, 36, MD, LG, 2); T(q, x + 84, 71, s[0], 22, WH, "c"); if (on) B(q, x + 78 - size(s[0]) * 7, 50, 14 + size(s[0]) * 14, 27, nil, WH, 1); tri(q, x + 169, 58); me.hit(x, 44, 192, 38, func { var it = []; foreach (var e; s[1]) append(it, m.item_(e)); m.popmenu(x, 82, 190, it); }); },
    item_: func(e) { var m = me; return [e[0], e[1] == nil ? nil : func { m.go(e[1]); }]; },
    tab2: func(x, w, s, on) { var m = me; var em = s[1] == "emer"; B(me.g, x + 1, 45, w - 2, 36, em ? [1,0.588,0.004] : MD, LG, 2); me.lines(x + w / 2, 63, s[0], find("\n", s[0]) >= 0 ? 15 : (size(s[0]) > 9 ? 17 : 20), em ? BK : (s[1] == nil ? DG : WH)); if (on) B(me.g, x + 5, 49, w - 10, 28, nil, em ? BK : WH, 1); me.hit(x, 44, w, 38, func m.go(s[1])); },
    opt: func(key) { return func RQ[key]; }, put: func(key) { return func(v) { RQ[key] = v; return nil; }; },

    # ===== FMS =====
    p_fpln: func {
        var m = me; me.btn(540, 860, 60, 58, "", func m.move(4)); me.btn(602, 860, 60, 58, "", func m.move(-4)); foreach (var a; [[570,1],[632,-1]]) foreach (var k; [-6, 6]) P(me.g, sprintf("M%d,%d l10,%d l10,%d", a[0] - 10, 889 + k - 5 * a[1], 10 * a[1], -10 * a[1]), WH, 3);
        me.btn(672, 860, 90, 58, "DEST", func { m.scroll += math.max(0, m.n - 8 - m.first); }); me.btn(2, 935, 125, 44, "INIT", func m.go("init")); me.btn(290, 935, 190, 44, "F-PLN INFO", nil); me.btn(640, 935, 122, 44, "DIR TO", func m.go("dir"));
        for (var i = 0; i < 9; i += 1) me.wptHit(i);
    },
    wptHit: func(i) { var m = me; me.hit(0, 185 + i * 72, 200, 46, func { var k = m.first + i; if (k >= m.n) return; m.sel = k; var gnd = k == 0; m.popmenu(120, math.min(700, 190 + i * 72), 270, [["DIRECT TO", gnd ? nil : func { directTo(m, k); }], ["INSERT NEXT WPT", func m.go("ins")], ["DELETE *", gnd or k == m.n - 1 ? nil : func { setprop(RM ~ "input", "@DELETE" ~ k); }], ["HOLD", nil], ["AIRWAYS", nil]]); }); },
    p_perf: func { },
    p_ins: func { var m = me; var fp = flightplan(); var k = me.sel; if (k == nil or fp == nil or k >= fp.getPlanSize()) return me.go("fpln"); me.lab(40, 180, "NEXT WPT AFTER " ~ fp.getWP(k).id, "l", 25); me.inp(40, 210, 180, "ins", func "", func(v) { var r = insertWpt(k + 1, v); if (r == nil) settimer(func m.go("fpln"), 0); return r; }, 7, "-------"); me.btn(5, 930, 150, 48, "RETURN", func m.go("fpln")); },
    p_dir: func {
        var m = me; var fp = flightplan(); var n = planSize(); var c = math.max(1, g(RM ~ "current-wp", 1)); me.lab(110, 178, "WPT"); me.inp(125, 150, 180, "dir", func "", func(v) { var i = -1; for (var k = 0; k < n; k += 1) if (fp.getWP(k).id == v) i = k; if (i < 0) { var r = insertWpt(c, v); if (r != nil) return r; i = c; } directTo(m, i); return nil; }, 7, "-------");
        LN(me.g, [0,210,768,210], LG, 1); if (!g(RM ~ "active")) { T(me.g, 384, 500, "NO ACTIVE F-PLN", 26, WH, "c"); } else for (var i = 0; i < 14; i += 1) { var k = c + i + me.logpos; if (k < n) me.dirRow(k, 222 + i * 48, fp.getWP(k).id); } me.btn(5, 930, 150, 48, "RETURN", func m.go("fpln")); me.arrow(540, 922, 60, 58, 0, func m.move(5)); me.arrow(602, 922, 60, 58, 1, func m.move(-5));
    },
    dirRow: func(k, y, id) { var m = me; me.btn(125, y, 260, 44, id, func directTo(m, k), 25, GR); },
    p_init: func {
        var m = me; me.lab(145, 160, "FLT NBR"); me.inp(150, 131, 200, "flt", Hoppie.callsign, func(v) { FLT.setValue(v); saveHoppie(); return nil; }, 8, "", 1); me.btn(355, 131, 200, 40, "ACFT STATUS", func m.go("status")); me.btn(588, 129, 175, 52, "RECEIVE\nCPNY F-PLN", nil, 18);
        var ap = func(w) { return func "" ~ g(RM ~ w ~ "/airport", ""); }; var sp = func(w) { return func(v) { if (v == "") return nil; var e = AIRP(v); if (e != nil) return e; setprop(RM ~ w ~ "/airport", v); if (ap("departure")() != "" and ap("destination")() != "") activate(); return nil; }; };
        me.lab(145, 222, "FROM"); me.inp(150, 193, 100, "from", ap("departure"), sp("departure"), 4, "", 1); me.lab(300, 222, "TO"); me.inp(310, 193, 100, "to", ap("destination"), sp("destination"), 4, "", 1); me.lab(480, 222, "ALTN"); me.inp(490, 193, 100, "altn", func "" ~ g(RM ~ "alternate/airport", ""), func(v) { if (v != "") { var e = AIRP(v); if (e != nil) return e; } setprop(RM ~ "alternate/airport", v); return nil; }, 4, "----");
        me.lab(145, 282, "CPNY RTE"); B(me.g, 151, 254, 198, 38, nil, DG, 2); me.btn(355, 253, 200, 40, "RTE SEL", nil); me.lab(145, 328, "ALTN RTE"); B(me.g, 151, 300, 198, 38, nil, DG, 2); me.btn(355, 299, 200, 40, "ALTN RTE SEL", nil); LN(me.g, [0,364,768,364], LG, 1);
        me.lab(145, 422, "CRZ FL"); me.inp(150, 393, 110, "crz", func { var a = g(RM ~ "cruise/altitude-ft"); return a > 0 ? sprintf("FL%03d", a / 100) : ""; }, func(v) { v = string.replace(v, "FL", ""); var n = num(v); if (n == nil) return "FORMAT ERROR"; if (n < 10 or n > 430) return "ENTRY OUT OF RANGE"; setprop(RM ~ "cruise/altitude-ft", n * 100); return nil; }, 5, "", 1);
        me.lab(145, 476, "CI"); me.inp(150, 447, 70, "ci", func "" ~ g("/sim/model/a380x/ci", ""), func(v) { var n = num(v); if (n == nil or n < 0 or n > 999) return "ENTRY OUT OF RANGE"; setprop("/sim/model/a380x/ci", int(n)); return nil; }, 3, "", 1); LN(me.g, [0,520,768,520], LG, 1);
        var y = 545; foreach (var b; [["IRS",nil],["DEPARTURE","rm"],["NAVAIDS","nav"],["FUEL&LOAD","fuel"],["T.O. PERF","perf"]]) { me.initBtn(y, b); y += 52; } me.btn(355, 597, 200, 42, "RTE SUMMARY", nil);
    },
    initBtn: func(y, b) { var m = me; me.btn(150, y, 160, 42, b[0], b[1] == nil ? nil : func { if (b[1] == "rm") gui.showDialog("route-manager"); else m.go(b[1]); }); },
    table: func(y, rows) { foreach (var r; rows) { if (r != nil) { me.lab(330, y, r[0]); me.val(350, y, r[1]); } y += 44; } },
    p_fuel: func { var W = "/fdm/jsbsim/inertia/weight-lbs"; var gs = func math.max(g("/velocities/groundspeed-kt"), 250); var trip = func g(RM ~ "distance-remaining-nm") / gs() * ffT(); me.table(190, [["GW", func sprintf("%.1f T", g(W) * 0.0004536)], ["CG", func sprintf("%.1f %%", g("/sim/model/a380x/cg-mac"))], ["FOB", func sprintf("%.1f T", fobT())], nil, ["ZFW", func sprintf("%.1f T", g(W) * 0.0004536 - fobT())], ["FUEL FLOW", func sprintf("%.1f T/H", ffT())], nil, ["TRIP (CURRENT FF, GS)", func { return g(RM ~ "active") ? sprintf("%.1f T", trip()) : "---.-"; }], ["EFOB AT DEST", func { return g(RM ~ "active") ? sprintf("%.1f T", fobT() - trip()) : "---.-"; }], ["LW AT DEST", func { return g(RM ~ "active") ? sprintf("%.1f T", g(W) * 0.0004536 - trip()) : "---.-"; }]]); },
    p_mon: func { var ll = func(v, a, b, d) sprintf("%0" ~ d ~ "d°%04.1f%s", int(math.abs(v)), (math.abs(v) - int(math.abs(v))) * 60, v < 0 ? b : a); me.table(190, [["ACTIVE WPT", func { var s = "" ~ g(RM ~ "wp/id", ""); return s == "" ? "-------" : s; }], ["ACCURACY", func "HIGH"], nil, ["FMS " ~ (me.i + 1), func ll(g("/position/latitude-deg"), "N", "S", 2) ~ "/" ~ ll(g("/position/longitude-deg"), "E", "W", 3)], ["GNSS", func ll(g("/position/latitude-deg"), "N", "S", 2) ~ "/" ~ ll(g("/position/longitude-deg"), "E", "W", 3)], nil, ["GS", func sprintf("%d KT", g("/velocities/groundspeed-kt"))], ["TRK", func sprintf("%03d°", g("/orientation/track-magnetic-deg"))], ["WIND", func sprintf("%03d°/%d KT", g("/environment/wind-from-heading-deg"), g("/environment/wind-speed-kt"))]]); },
    p_nav: func {
        var m = me; me.lab(384, 185, "TUNED FOR DISPLAY", "c", 24); LN(me.g, [20,205,748,205], LG, 1); var y = 262; foreach (var q; ["IDENT", "FREQ", "CRS", "CLASS"]) { me.lab(384, y + 30, q, "c", 24); y += 50; }
        foreach (var i; [0, 1]) (func(i) { var x = i ? 498 : 130; var p = VR(i); m.lab(x + 70, 245, "VOR" ~ (i + 1), "c", 25); m.inp(x, 262, 140, "vi" ~ i, func { vorOn(i) ? "" ~ g(p ~ "nav-id", "") : "" }, func(v) navIdent(i, "vor", v), 4, "----"); m.inp(x, 312, 140, "vf" ~ i, func sprintf("%.2f", g(p ~ "frequencies/selected-mhz")), func(v) navFreq(i, "vor", v), 6);
            m.navCrs(x, 362, 140, "vc" ~ i, p); m.val(x + 70, 442, func { !vorOn(i) ? "" : (hasDme(i) ? "VOR/DME" : "VOR") }, nil, "c"); })(i);
        LN(me.g, [20,470,748,470], LG, 1); var p = "/instrumentation/nav[0]/"; me.lab(100, 530, "LS", "r", 25); me.val(125, 530, func "" ~ (g(p ~ "in-range") ? g(p ~ "nav-id", "") : "----")); me.lab(330, 530, "FREQ"); me.inp(345, 500, 130, "lf", func sprintf("%.2f", g(p ~ "frequencies/selected-mhz")), func(v) { var n = num(v); if (n == nil or n < 108 or n > 117.95) return "ENTRY OUT OF RANGE"; setprop(p ~ "frequencies/selected-mhz", n); return nil; }, 6); me.lab(570, 530, "CRS"); me.navCrs(585, 500, 110, "lc", p); LN(me.g, [20,560,748,560], LG, 1);
        foreach (var i; [0, 1]) (func(i) { var y = 580 + i * 50; m.lab(100, y + 30, "ADF" ~ (i + 1), "r", 25); m.lab(215, y + 30, "IDENT"); m.inp(230, y, 110, "ai" ~ i, func { g(AR(i) ~ "in-range") ? "" ~ g(AR(i) ~ "ident", "") : "" }, func(v) navIdent(i, "ndb", v), 4, "---"); m.lab(430, y + 30, "FREQ"); m.inp(445, y, 130, "af" ~ i, func sprintf("%d", g(AR(i) ~ "frequencies/selected-khz")), func(v) navFreq(i, "ndb", v), 4); })(i);
    },
    navCrs: func(x, y, w, k, p) me.inp(x, y, w, k, func sprintf("%03d", g(p ~ "radials/selected-deg")), func(v) { var n = num(v); if (n == nil or n < 0 or n > 360) return "ENTRY OUT OF RANGE"; setprop(p ~ "radials/selected-deg", n); return nil; }, 3),
    p_status: func me.table(190, [["AIRCRAFT", func "A380-800"], ["ENGINE", func "TRENT 972B-84"], nil, ["FLT NBR", func Hoppie.callsign()], ["HOPPIE ACARS", func HSTAT.getValue()], ["SQWK", squawk]]),

    # ===== ATCCOM =====
    p_connect: func {
        var m = me; var C = Cpdlc; me.lab(285, 182, "NOTIFY TO ATC :"); me.inp(305, 153, 150, "station", me.opt("station"), me.put("station"), 4, "----"); me.btn(560, 148, 120, 50, "NOTIFY", RQ.station == "" ? nil : func { C.connect(RQ.station); }); me.lab(305, 238, C.link == 1 ? "NOTIFYING " ~ C.station : (C.link == 2 ? "NOTIFIED" : "NOTIFY"), "l", 22, C.link == 1 ? CY : (C.link == 2 ? GR : WH));
        me.lab(285, 318, "ACTIVE ATC :"); me.lab(305, 319, C.link == 2 ? C.station : "----", "l", 27, C.link == 2 ? GR : WH); me.lab(285, 374, "NEXT ATC :"); me.lab(305, 375, C.next == "" ? "----" : C.next, "l", 27, C.next == "" ? WH : GR); me.btn(490, 316, 260, 50, "DISCONNECT ALL", C.link ? func { C.disconnect(); } : nil); me.btn(490, 396, 260, 62, "MODIFY\nMAX UPLINK DELAY", nil); LN(me.g, [0,480,768,480], LG, 2);
        me.lab(384, 530, "ADS-C", "c"); B(me.g, 285, 541, 198, 68, MD, DG, 2); T(me.g, 384, 584, "NOT AVAIL", 24, DG, "c"); me.lab(384, 660, "ADS-C CONNECTED GROUND STATIONS :   NONE", "c");
        LN(me.g, [0,690,768,690], LG, 1); me.lab(285, 740, "FLT NBR :"); me.inp(305, 711, 200, "flt", Hoppie.callsign, func(v) { FLT.setValue(v); saveHoppie(); return nil; }, 8, "", 1); var h = HSTAT.getValue(); me.lab(285, 796, "ACARS NETWORK :"); me.val(305, 797, func substr(HSTAT.getValue(), 0, 26), h == "ONLINE" ? GR : AM); me.lab(285, 850, "LOGON CODE :"); me.lab(305, 851, Hoppie.code() == "" ? "NOT SET - A380X MENU" : "SET", "l", 25, Hoppie.code() == "" ? AM : GR);
        me.btn(305, 880, 200, 50, "TEST NETWORK", Hoppie.code() == "" ? nil : func { HSTAT.setValue("TESTING"); Hoppie.request("SERVER", "ping", "", func(a) { touch(); }, func(a) { touch(); }); });
    },
    box: func(y, h, s, ok) { B(me.g, 14, y, 740, h, BK, LG, 2); var ls = wrap(s, 42); forindex (var i; ls) if (i * 34 + 40 < h) T(me.g, 28, y + 36 + i * 34, ls[i], 26, ok ? CY : DG); },
    p_request: func {
        var m = me; me.btn(14, 130, 200, 44, "ENROUTE", func { m.dep = 0; }, 22, me.dep ? DG : WH); me.btn(220, 130, 200, 44, "DEPARTURE", func { m.dep = 1; }, 22, me.dep ? WH : DG); var dir = me.dep;
        if (!dir) {
            foreach (var f; [["ALT / FL",190,200,"alt",5,"FL..."],["SPD / MACH",560,200,"spd",4,".."],["DIR TO",190,256,"dct",5,"-----"],["HDG",560,256,"hdg",3,"---"],["WX DEV UP TO",190,312,"wx",12,"-- NM ----"]]) { me.lab(f[1] - 10, f[2] + 29, f[0]); me.inp(f[1], f[2], f[3] == "wx" ? 250 : 150, f[3], me.opt(f[3]), me.put(f[3]), f[4], f[5]); }
            me.lab(180, 397, "FREE TEXT"); me.inp(190, 368, 560, "free", me.opt("free"), me.put("free"), 60); me.lab(180, 452, "DUE TO"); me.radio(210, 444, "NONE", rqDue == 0, func { rqDue = 0; }); me.radio(360, 444, "WEATHER", rqDue == 1, func { rqDue = 1; }); me.radio(550, 444, "A/C PERF", rqDue == 2, func { rqDue = 2; });
            me.btn(190, 490, 260, 44, "VOICE CONTACT", func { RQ.free = "REQUEST VOICE CONTACT"; }); var t = requestText(); me.box(570, 230, t == "" ? "SELECT A REQUEST" : t, t != ""); me.btn(14, 820, 190, 64, "ERASE", func clearRequest()); me.btn(564, 820, 190, 64, "SEND", t == "" or Cpdlc.link != 2 ? nil : func { if (Cpdlc.send(t)) { clearRequest(); m.go("record"); } }); if (Cpdlc.link != 2) T(me.g, 384, 930, "NO ACTIVE ATC - NOTIFY FIRST", 24, AM, "c");
        } else {
            var a = "" ~ g(RM ~ "departure/airport", ""); if (RQ.pdc == "") RQ.pdc = a; me.lab(180, 229, "FROM / TO"); me.lab(190, 229, (a == "" ? "----" : a) ~ " / " ~ (g(RM ~ "destination/airport", "") or "----"), "l", 27, GR); me.btn(520, 200, 150, 42, "INIT", func m.go("init"));
            foreach (var f; [["ATIS CODE",190,256,"atis",1,"-"],["STAND",560,256,"stand",5,"-----"],["SEND TO",190,312,"pdc",8,"----"]]) { me.lab(f[1] - 10, f[2] + 29, f[0]); me.inp(f[1], f[2], 150, f[3], me.opt(f[3]), me.put(f[3]), f[4], f[5]); }
            var t = depText(); me.box(400, 230, t == "" ? "FLT NBR, FROM, TO AND ATIS CODE REQUIRED" : t, t != ""); me.btn(564, 650, 190, 64, "SEND", t == "" or RQ.pdc == "" ? nil : func { if (Cpdlc.telex(RQ.pdc, t)) m.go("record"); });
        }
    },
    p_report: func { var m = me; var t = posReport(); me.lab(14, 170, "POSITION REPORT", "l", 25); me.box(190, 230, t == "" ? "NO ACTIVE F-PLN" : t, t != ""); me.btn(14, 440, 190, 64, "UPDATE", func { }); me.btn(564, 440, 190, 64, "SEND", t == "" or Cpdlc.link != 2 ? nil : func { if (Cpdlc.send(t)) m.go("record"); }); if (Cpdlc.link != 2) T(me.g, 384, 560, "NO ACTIVE ATC - NOTIFY FIRST", 24, AM, "c"); },
    p_emer: func {
        var m = me; var alt = g("/instrumentation/altimeter/indicated-altitude-ft"); var y = 160; if (Cpdlc.link != 2) { T(me.g, 384, 560, "NO ACTIVE ATC - NOTIFY FIRST", 24, AM, "c"); me.item = nil; } foreach (var e; [["MAYDAY","MAYDAY MAYDAY MAYDAY"],["PAN PAN","PAN PAN PAN"],["CANCEL EMERGENCY","CANCEL EMERGENCY"]]) { me.emerBtn(y, e); y += 76; }
        if (me.item != nil) { me.box(420, 110, me.item, 1); me.btn(14, 560, 190, 64, "ERASE", func { m.item = nil; }); me.btn(564, 560, 190, 64, "SEND", func { if (Cpdlc.send(m.item)) { m.item = nil; m.go("record"); } }, 22, BK, [1,0.588,0.004]); }
    },
    emerBtn: func(y, e) { var m = me; me.btn(234, y, 300, 60, e[0], Cpdlc.link != 2 ? nil : func { m.item = e[1]; }, 24, AM); },
    p_record: func {
        var m = me; var L = Cpdlc.log; var n = size(L); if (!n) T(me.g, 384, 500, "NO MESSAGES", 26, WH, "c"); for (var i = 0; i < 6; i += 1) { var j = n - 1 - i - me.logpos; if (j < 0) break; me.recRow(L[j], 132 + i * 126); }
        me.arrow(700, 145, 60, 60, 1, func m.move(-1)); me.arrow(700, 820, 60, 60, 0, func m.move(1)); me.btn(2, 910, 190, 64, "ERASE ALL", n ? func { Cpdlc.log = Cpdlc.pending(); Cpdlc.cur = nil; } : nil); me.btn(574, 910, 190, 64, "PRINT", nil);
    },
    recRow: func(r, y) { var m = me; var q = me.g; var c = r.up ? GR : CY; LN(q, [0,y + 122,690,y + 122], WH, 1); T(q, 16, y + 34, string.replace(r.time, ":", "") ~ "Z", 22, c); T(q, 146, y + 34, (r.up ? "FROM " : "TO ") ~ r.station, 22, c); B(q, 520, y + 12, 160, 28, r.status == "FAILED" ? AM : (r.status == "OPEN" ? CY : c)); T(q, 600, y + 34, r.status, 22, BK, "c"); var ls = wrap(r.text, 28); T(q, 16, y + 70, ls[0], 26, c); if (size(ls) > 1) T(q, 16, y + 102, ls[1], 26, c); if (size(ls) > 2) T(q, 590, y + 104, "... >>>", 24, WH, "c"); me.hit(0, y, 690, 122, func { m.item = r; m.go("expand"); }); },
    p_expand: func { var m = me; var r = me.item; if (typeof(r) != "hash") return; T(me.g, 16, 170, string.replace(r.time, ":", "") ~ "Z", 22, GR); T(me.g, 146, 170, (r.up ? "FROM " : "TO ") ~ r.station, 22, GR); B(me.g, 590, 148, 160, 28, GR); T(me.g, 670, 170, r.status, 22, BK, "c"); var ls = wrap(r.text, 44); forindex (var i; ls) if (i < 17) T(me.g, 16, 220 + i * 40, ls[i], 27, GR); me.btn(2, 910, 190, 64, "RETURN\nTO LIST", func { m.item = nil; m.go("record"); }); me.btn(574, 910, 190, 64, "PRINT", nil); },
    p_datis: func { for (var i = 0; i < 3; i += 1) me.atisBlock(i, 121 + i * 255); var m = me; me.btn(386, 910, 190, 64, "PRINT\nALL", nil); me.btn(576, 910, 190, 64, "UPDATE\nALL", func { foreach (var b; Atis.b) Atis.request(b); }); },
    atisBlock: func(i, y) {
        var m = me; var b = Atis.b[i]; var q = me.g; LN(q, [0,y + 254,768,y + 254], LG, 1); me.inp(5, y + 12, 106, "at" ~ i, func b.icao, func(v) { if (v != "") { var e = AIRP(v); if (e != nil) return e; } b.icao = v; b.msg = ""; b.code = ""; b.time = ""; b.status = ""; return nil; }, 4, "----"); me.btn(115, y + 10, 106, 44, b.dep ? "DEP" : "ARR", func m.popmenu(115, y + 56, 106, [["DEP", func { b.dep = 1; }], ["ARR", func { b.dep = 0; }]]), 24, CY);
        T(q, 232, y + 42, b.code, 22, GR); T(q, 264, y + 42, b.time, 22, GR); if (b.isnew) T(q, 340, y + 42, "NEW", 20, CY); if (b.auto) T(q, 390, y + 42, "AUTO", 20, GR); if (b.status != "") me.btn(469, y + 7, 131, 54, string.replace(b.status, " ", "\n"), func { }, 18, CY);
        me.btn(602, y + 7, 160, 54, "SEND\nREQUEST", b.icao == "" ? nil : func { Atis.request(b); }, 20); me.btn(602, y + 63, 160, 54, "AUTO\nUPDATE", b.icao == "" ? nil : func { b.auto = !b.auto; }, 20, b.auto ? GR : WH); var ls = wrap(b.msg, 34); for (var k = 0; k < 4 and k < size(ls); k += 1) T(q, 7, y + 92 + k * 38, ls[k], 26, GR); if (size(ls) > 4) me.btn(690, y + 213, 70, 36, ">>>", func { m.at = i; b.isnew = 0; m.go("atis"); });
    },
    p_atis: func { var m = me; var b = Atis.b[me.at]; T(me.g, 7, 160, sprintf("%s %s  %s  %s", b.icao, b.dep ? "DEP" : "ARR", b.code, b.time), 25, GR); var ls = wrap(b.msg, 46); forindex (var i; ls) if (i < 18) T(me.g, 7, 210 + i * 38, ls[i], 25, GR); me.btn(2, 910, 190, 64, "RETURN\nTO LIST", func m.go("datis")); },

    # ===== SURV =====
    p_surv: func {
        var m = me; var q = me.g; var X = func(k) XM ~ k; var set = func(k, v) { return func { setprop(X(k), v); xpdrSet(); }; }; var au = g(X("auto")); LN(q, [305,122,305,440], LG, 2); LN(q, [0,440,768,440], LG, 2);
        me.lab(100, 156, "XPDR", "l", 28); me.lab(80, 206, "SQWK", "c"); me.inp(30, 216, 100, "sq", squawk, func(v) { if (size(v) != 4) return "SQWK CODE NOT VALID"; for (var k = 0; k < 4; k += 1) if (v[k] < `0` or v[k] > `7`) return "SQWK CODE NOT VALID"; setprop(XP ~ "id-code", num(v)); return nil; }, 4); me.btn(30, 264, 100, 44, "IDENT", func ident(), 22, g(X("ident")) ? GR : WH); me.lab(80, 344, "ALT RPTG", "c"); me.toggle(15, 356, 130, 60, "OFF", "ON", g(X("alt")), func { setprop(X("alt"), !g(X("alt"))); xpdrSet(); });
        me.radio(190, 240, "AUTO", au, set("auto", 1), GR); me.radio(190, 320, "STBY", !au, set("auto", 0), AM); me.lab(460, 156, "TCAS", "l", 28); var tc = g(X("tcas")); forindex (var k; ["TA/RA","TA ONLY","STBY"]) me.radio(350, 230 + k * 60, ["TA/RA","TA ONLY","STBY"][k], tc == k, set("tcas", k), k == 2 ? AM : GR);
        me.lab(20, 474, "WXR", "l", 28, FAIL["wxr"] ? AM : WH); var wst = func(k, v) { return func { setprop(WR ~ k, v); }; }; var el = wr("elv"); me.lab(20, 508, "ELEVN/TILT", "l", 20); forindex (var k; ["AUTO", "ELEVN", "TILT"]) me.radio(30, 540 + k * 42, ["AUTO", "ELEVN", "TILT"][k], el == k, wst("elv", k), GR);
        if (el == 1) me.inp(140, 562, 90, "wfl", func sprintf("%03d", wr("fl")), func(v) { var n = num(v); if (n == nil or n < 0 or n > 600) return "ENTRY OUT OF RANGE"; setprop(WR ~ "fl", n); return nil; }, 3); if (el == 2) me.inp(140, 604, 90, "wti", func sprintf("%+.1f", wr("tilt")), func(v) { var n = num(v); if (n == nil or math.abs(n) > 15) return "ENTRY OUT OF RANGE"; setprop(WR ~ "tilt", n); return nil; }, 5);
        var wtg = func(k) { return func { setprop(WR ~ k, !wr(k)); }; }; forindex (var k; WXB) (func(e, x, y) { me.lab(x + 62, y - 8, e[0], "c", 20); me.toggle(x, y, 124, 50, e[1], e[2], wr(e[3]), wtg(e[3])); })(WXB[k], 262 + math.mod(k, 3) * 165, 484 + int(k / 3) * 90);
        if (!wr("gauto")) { me.btn(262, 632, 50, 42, "-", func { setprop(WR ~ "gain", math.max(-16, wr("gain") - 4)); }); me.lab(350, 662, sprintf("%+d DB", wr("gain")), "c", 22, CY); me.btn(390, 632, 50, 42, "+", func { setprop(WR ~ "gain", math.min(16, wr("gain") + 4)); }); } LN(q, [0,690,768,690], LG, 2); me.lab(100, 730, "TAWS", "l", 28); var tw = [["TERR SYS", "TERR"], ["GPWS", "SYS"], ["G/S MODE", "GS"], ["FLAP MODE", "FLAPS"]]; forindex (var k; tw) (func(e, x) { me.lab(x + 65, 780, e[0], "c"); me.toggle(x, 795, 130, 60, "OFF", "ON", !gpOff(e[1]), func gpTog(e[1])); })(tw[k], 40 + k * 185); me.btn(600, 890, 150, 62, "DEFAULT\nSETTINGS", func { setprop(X("auto"), 1); setprop(X("alt"), 1); setprop(X("tcas"), 0); wxReset(); foreach (var k; ["TERR", "SYS", "GS", "FLAPS"]) L_("GPWS_" ~ k ~ "_OFF", 0); xpdrSet(); }, 20);
    },
    update: func { if (me.page == "fpln") me.ufp(); elsif (me.page == "perf") me.upf(); if (me.rev != rev) me.draw(); foreach (var l; me.live) st(l[0], l[1]()); }
};
var WXB = [["WXR", "OFF", "AUTO", "on"], ["PRED W/S", "OFF", "AUTO", "ws"], ["TURB", "OFF", "AUTO", "turb"], ["GAIN", "MAN", "AUTO", "gauto"], ["MODE", "MAP", "WX", "mode"], ["WX ON VD", "OFF", "AUTO", "vd"]];
# FCU BKUP: the control panels on the MFD when the FCU has failed. FlyByWire has only the header of these pages; the contents follow the aircraft
Mfd.bk = func(x, y, w, s, on, cb) { me.btn(x, y, w, 54, s, cb, 22, on ? GR : WH, on ? DK : MD); if (on) B(me.g, x + 6, y + 46, w - 12, 4, GR); };
Mfd.p_bkafs = func {
    var m = me; var S_ = "/autopilot/settings/"; var sm = gp_(AL_ ~ "speed", ""); var hm = gp_(AL_ ~ "heading", ""); var vm = gp_(AL_ ~ "altitude", ""); var man = gp_(MX ~ "spd-managed"); var ma = gp_(MX ~ "spd-mach");
    var rng_ = func(p, a, b, k=1) { return func(v) { var n = num(v); if (n == nil or n < a or n > b) return "ENTRY OUT OF RANGE"; setprop(p, n * k); return nil; }; }; var step = func(p, d, a, b, w=nil) { return func { var v = gp_(p) + d; if (w != nil) v = math.mod(v + w, w); setprop(p, clampv(v, a, b)); }; };
    var row = func(y, lab, key, p, fmt, a, b, d, unit, w=nil) { m.lab(150, y + 30, lab, "r", 25); m.inp(170, y, 120, key, func sprintf(fmt, gp_(p)), rng_(p, a, b), 5); m.lab(300, y + 30, unit, "l", 20, BL); m.btn(370, y, 56, 42, "-", step(p, -d, a, b, w)); m.btn(430, y, 56, 42, "+", step(p, d, a, b, w)); };
    row(150, "SPD", "bs", S_ ~ "target-speed-kt", "%03d", 100, 340, 1, "KT"); me.bk(520, 144, 110, "SEL", !man, func spdPull()); me.bk(636, 144, 124, "MANAGED", man, func spdMan()); LN(me.g, [0,215,768,215], LG, 1);
    row(240, "HDG", "bh", S_ ~ "heading-bug-deg", "%03d", 0, 360, 1, "°", 360); me.bk(520, 234, 110, "SEL", hm == "dg-heading-hold", func a380x.lat("dg-heading-hold")); me.bk(636, 234, 124, "NAV", hm == "true-heading-hold", func a380x.lat("true-heading-hold")); LN(me.g, [0,305,768,305], LG, 1);
    row(330, "ALT", "ba", S_ ~ "target-altitude-ft", "%05d", 100, 43000, 1000, "FT"); me.bk(520, 324, 110, "SEL", 0, func altEng(0)); me.bk(636, 324, 124, "MANAGED", 0, func altEng(1)); LN(me.g, [0,395,768,395], LG, 1);
    row(420, "V/S", "bv", S_ ~ "vertical-speed-fpm", "%+05d", -6000, 6000, 100, "FT/MN"); me.bk(520, 414, 110, "V/S", vm == "vertical-speed-hold", func a380x.vert("vertical-speed-hold")); me.bk(636, 414, 124, "LEVEL OFF", 0, func { a380x.vert("vertical-speed-hold"); setprop(S_ ~ "vertical-speed-fpm", 0); }); LN(me.g, [0,485,768,485], LG, 1);
    var x = 20; foreach (var e; [["AP 1", apOn(), func a380x.apToggle()], ["AP 2", 0, func a380x.apToggle()], ["A/THR", atOn(), func a380x.athr()], ["FD", gp_(MX ~ "fd"), func fdBtn()]]) { m.bk(x, 520, 176, e[0], e[1], e[2]); x += 184; }
    x = 20; foreach (var e; [["LOC", hm == "nav1-hold" and vm != "gs1-hold" and !a380x.gsArm, func a380x.lat("nav1-hold")], ["APPR", vm == "gs1-hold" or a380x.gsArm, func a380x.appr()], ["ALT HOLD", vm == "altitude-hold", func a380x.vert("altitude-hold")]]) { m.bk(x, 600, 238, e[0], e[1], e[2]); x += 246; }
};
Mfd.p_bkefis = func {
    var m = me; var s = me.i; var bp = "/instrumentation/altimeter/setting-hpa"; var std = math.abs(gp_(bp, 1013) - 1013.25) < 0.1; me.lab(150, 180, "BARO REF", "r", 25); me.inp(170, 151, 120, "bq", func { std ? "STD" : sprintf("%d", gp_(bp)) }, func(v) { var n = num(v); if (n == nil or n < 745 or n > 1100) return "ENTRY OUT OF RANGE"; setprop(bp, n); return nil; }, 4); me.lab(300, 180, "HPA", "l", 20, BL); me.btn(370, 151, 56, 42, "-", func a380x.baro(-1)); me.btn(430, 151, 56, 42, "+", func a380x.baro(1)); me.bk(520, 144, 110, "STD", std, func a380x.baro(0)); me.bk(636, 144, 124, "QNH", !std, func setprop(bp, math.round(gp_("/environment/pressure-sea-level-inhg", 29.92) * 33.8639))); LN(me.g, [0,215,768,215], LG, 1);
    me.lab(20, 260, "PFD", "l", 25); var x = 170; foreach (var k; ["ls", "vv"]) { (func(k) { m.bk(x, 230, 140, string.uc(k), gp_(EF(s, k)), func efisBtn(s, k)); })(k); x += 148; } me.lab(20, 350, "ND MODE", "l", 25); var md = gp_(EF(s, "mode")); forindex (var k; EMODE) (func(k) { m.bk(170 + k * 118, 320, 112, string.uc(EMODE[k]), md == k, func setprop(EF(s, "mode"), k)); })(k);
    me.lab(20, 440, "ND RANGE", "l", 25); var r = gp_("/instrumentation/efis[" ~ s ~ "]/range-nm"); var z = gp_(EF(s, "zoom")); forindex (var k; a380x.RG) (func(k) { m.bk(250 + k * 73, 410, 70, "" ~ a380x.RG[k], z < 0 and r == a380x.RG[k], func { setprop(EF(s, "zoom"), -1); setprop("/instrumentation/efis[" ~ s ~ "]/range-nm", a380x.RG[k]); }); })(k); me.bk(170, 410, 77, "ZOOM", z >= 0, func setprop(EF(s, "zoom"), z >= 0 ? -1 : 1)); LN(me.g, [0,490,768,490], LG, 1);
    me.lab(20, 550, "OVERLAY", "l", 25); x = 170; foreach (var k; ["cstr", "traf", "terr", "wx"]) { (func(k) { m.bk(x, 520, 140, string.uc(k), gp_(EF(s, k)), func efisBtn(s, k)); })(k); x += 148; } me.lab(20, 640, "NAVAIDS", "l", 25); x = 170; foreach (var k; ["wpt", "vord", "ndb", "arpt"]) { (func(k) { m.bk(x, 610, 140, k == "vord" ? "VOR.D" : string.uc(k), gp_(EF(s, "ovl"), "") == k, func efisBtn(s, k)); })(k); x += 148; } me.lab(20, 730, "POINTER", "l", 25); foreach (var i; [1, 2]) (func(i) { var v = gp_(EF(s, "nav" ~ i)); m.bk(22 + i * 148, 700, 140, ["OFF", "VOR", "ADF"][v] ~ (v ? i : " " ~ i), v, func navBtn(s, i)); })(i);
};
var insertWpt = func(k, v, m=nil) { if (v == "") return nil; if (!size(findNavaidsByID(v)) and !size(findFixesByID(v)) and airportinfo(v) == nil) return "NOT IN DATABASE"; setprop(RM ~ "input", "@INSERT" ~ k ~ ":" ~ v); return nil; };
var directTo = func(m, k) { setprop(RM ~ "input", "@JUMP" ~ k); settimer(func m.go("fpln"), 0); };
# --- typing: PC keyboard while a field is active, or the KCCU keys
var kbd = nil;
var startEdit = func(m, key) {
    stopEdit(); fld = [m, key]; m.buf = ""; touch();
    kbd = setlistener("/devices/status/keyboard/event", func(ev) {
        if (!ev.getNode("pressed").getValue()) return; var n = ev.getNode("key"); var c = n.getValue(); if (c == nil or fld == nil) return; if (!g("/sim/current-view/internal")) { stopEdit(); return; }
        if (c == 13 or c == 10) fld[0].key("ENT"); elsif (c == 27) fld[0].key("ESC"); elsif (c == 8) fld[0].key("BACKSPACE"); elsif (c == 127) fld[0].key("CLR"); elsif (c >= 32 and c < 127) fld[0].key(string.uc(chr(c))); else return; n.setValue(-1);
    }, 0, 1);
};
var stopEdit = func { if (kbd != nil) { removelistener(kbd); kbd = nil; } fld = nil; touch(); };
var KP = { FPLN: "fpln", DIR: "dir", PERF: "perf", INIT: "init", NAVAID: "nav", SURV: "surv", ATCCOM: "connect", DEST: "fpln", SECINDEX: nil };
var kccu = func(s, k) {
    if (!size(MFDS)) return; var m = MFDS[s]; if (fld != nil and !contains(m.inp_, fld[1]) and fld[0] == m) stopEdit(); if (contains(KP, k)) { m.go(KP[k]); if (k == "DEST") { m.ufp(); m.scroll = math.max(0, m.n - 8 - m.first); } return; }
    if (k == "CLRINFO") { m.msg = ""; Cpdlc.note = ""; touch(); } elsif (k == "MAILBOX") Cpdlc.recall(); else m.key(k == "DOT" ? "." : (k == "SLASH" ? "/" : (k == "SP" ? " " : (k == "PLUSMINUS" ? (find("-", m.buf) == 0 ? "+" : "-") : (k == "ESC2" ? "ESC" : k)))));
};
var makeMFD = func { var d = DU.new("SCREEN_DU_MFD", 1646, 1024, 0.5, nil, 1, 1); Mfd.new(d.root, 0); Mfd.new(d.root, 1); d.upd = func(dt) { MFDS[0].update(); MFDS[1].update(); d.rev = rev; };
    d.cv.addEventListener("mousedown", func(e) { var x = e.clientX; var i = x >= 878 ? 1 : 0; if (i or x <= 768) { MFDS[i].click(x - i * 878, e.clientY); d.t = 9; } }); };

# ============================== ATC mailbox on the SD ==============================
var makeMailbox = func(d) {
    var q = G(d.root); var hot = []; var seen = -1; d.cv.addEventListener("mousedown", func(e) { foreach (var h; hot) if (e.clientX >= h[0] and e.clientX <= h[2] and e.clientY >= h[1] and e.clientY <= h[3]) { h[4](); d.t = 9; return; } });
    return func {
        if (seen == rev) return; seen = rev; q.removeAllChildren(); hot = []; K = 1; FONT = EZ; var C = Cpdlc; var m = C.current(); var op = C.open(m);
        LN(q, [100,768,100,1024], WH, 2); LN(q, [630,768,630,1024], WH, 2); LN(q, [100,995,630,995], WH, 2); LN(q, [365,995,365,1024], WH, 2);
        var b = func(x, y, w, s, cb, c=nil) { B(q, x + 1, y + 1, w - 2, 46, MD, LG, 2); T(q, x + w / 2, y + 32, s, 22, c == nil ? WH : c, "c"); if (cb != nil) append(hot, [x, y, x + w, y + 48, cb]); };
        b(0, 972, 98, "RECALL", func C.recall()); b(632, 770, 136, "CLOSE", func C.close()); b(632, 972, 136, "PRINT", nil, DG);
        if (op) { var a = ANSWER[m.ra]; b(632, 822, 136, a[0], func C.answer(0), CY); b(632, 872, 136, a[1], func C.answer(1), CY); if (m.status == "OPEN") b(632, 922, 136, "STBY", func C.answer(2), CY); }
        if (m != nil) { T(q, 112, 794, string.replace(m.time, ":", "") ~ "Z  FROM " ~ m.station, 22, GR); if (m.status != "OPEN") { B(q, 480, 773, 146, 27, GR); T(q, 553, 795, m.status, 20, BK, "c"); } var ls = wrap(m.text, 30); forindex (var i; ls) if (i < 6) T(q, 112, 828 + i * 31, i == 5 and size(ls) > 6 ? "... SEE MSG RECORD" : ls[i], 26, op ? WH : GR); }
        var n = size(C.pending()); if (n) T(q, 112, 1018, sprintf("%d MSG OPEN", n), 20, CY); T(q, 377, 1018, C.link == 2 ? "ATC " ~ C.station : (C.link ? "NOTIFYING " ~ C.station : ""), 20, C.link == 2 ? GR : CY); if (C.note != "") { B(q, 104, 966, 522, 27, BK); T(q, 112, 988, substr(C.note, 0, 40), 20, AM); }
    };
};
