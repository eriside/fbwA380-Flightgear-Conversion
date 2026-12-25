# A380X radio management panels: VHF and transponder pages. GPLv3
# Entry rules, texts and layout ported from the FlyByWire A380X RMP (instruments/src/RMP).
var XP = "/instrumentation/transponder/"; var XM = "/sim/model/a380x/xpdr/";
props.globals.initNode(XM ~ "auto", 1, "BOOL"); props.globals.initNode(XM ~ "alt", 1, "BOOL"); props.globals.initNode(XM ~ "tcas", 0, "INT");
var xpdrSet = func { setprop(XP ~ "inputs/knob-mode", g(XM ~ "auto") ? (g(XM ~ "alt") ? 5 : 4) : 1); setprop("/instrumentation/tcas/inputs/mode", [3, 2, 1][g(XM ~ "tcas")]); touch(); };
var squawk = func sprintf("%04d", g(XP ~ "id-code"));
var ident = func { if (g(XM ~ "ident")) return; setprop(XM ~ "ident", 1); setprop(XP ~ "inputs/ident-btn", 1); settimer(func setprop(XP ~ "inputs/ident-btn", 0), 1); settimer(func setprop(XM ~ "ident", 0), 5); };
var comP = func(k, w) "/instrumentation/comm[" ~ k ~ "]/frequencies/" ~ w ~ "-mhz";
# VHF3: 0 data, 1 emergency, 2 frequency
var v3 = { act: 0, stby: 1, saved: 122.8 }; var TITLE = ["STBY", "EMER", "STBY"];
var goodChan = func(s) { if (size(s) != 6) return 0; var f = num(s); if (f == nil or f < 118000 or f > 136990) return 0; var c = math.mod(f, 100); return math.mod(c, 5) == 0 and c != 20 and c != 45 and c != 70 and c != 95; };
var pad = func(s, n, c) { while (size(s) < n) s ~= c; return size(s) > n ? substr(s, 0, n) : s; };
var RMPS = [];
var Rmp = {
    new: func(i) { var m = { parents: [Rmp], i: i, page: "vhf", row: i == 2 ? 1 : 0, tx: i == 2 ? 1 : 0, rx: [1, 1, 0], msg: nil, sq: nil, bad: 0 }; m.empty(); return m; },
    empty: func { me.ent = ""; me.off = 0; me.disp = ""; me.f = ""; },
    invalid: func me.f != "" and me.f != "110000" and !goodChan(me.f),
    say: func(s) { me.msg = s; },
    set: func(e, off, disp, f) { me.ent = e; me.off = off; me.disp = disp; me.f = f; },
    mode: func me.row == 2 ? v3.stby : 2,
    digit: func(d) {
        if (me.mode() != 2) return; if (me.ent == "" and d == 1) { me.set("1", 0, "1_____", ""); return; } if (size(me.ent) >= 6 or me.invalid()) return;
        var e = me.ent ~ d; var f = pad(e, 6, "0"); if (goodChan(f) or size(e) == 6) { me.set(e, 0, f, f); return; }
        if (e[0] == `3`) { f = "1" ~ pad(e, 5, "0"); me.set(e, 1, "1" ~ pad(e, 5, "_"), size(e) < 5 and num(f) < 136990 ? "" : f); return; }
        for (var i = 0; i < 3; i += 1) { f = pad(["", "1", "11"][i] ~ e, 6, "0"); if (i and goodChan(f)) { me.set(e, i, f, f); return; }
            if (me.off + size(e) == 5) foreach (var l; ["0", "5"]) { var c = substr(f, 0, 5) ~ l; if (goodChan(c)) { me.set(e, i, c, c); return; } } }
        me.set(e, 0, pad(e, 6, "_"), pad(e, 6, "0"));
    },
    clear: func(one=1) {
        var o = me.ent; if (o == "") return; me.empty(); if (one and size(o) > 1) { for (var i = 0; i < size(o) - 1; i += 1) me.digit(o[i] - `0`); me.disp = pad(substr(me.disp, 0, me.off + size(me.ent)), 6, "_"); }
        else me.say("VHF" ~ (me.row + 1) ~ " STBY REVERTED TO PREV ENTRY");
    },
    select: func(r) { if (r == me.row) return 0; me.row = r; me.empty(); return 1; },
    adk: func(r) { if (me.select(r)) return; me.empty(); if (r == 2) { var a = v3.act; v3.act = v3.stby; v3.stby = a; } var a = g(comP(r, "selected"), 121.5); setprop(comP(r, "selected"), g(comP(r, "standby"), 121.5)); setprop(comP(r, "standby"), a); },
    lsk: func(r) { if (me.select(r)) return; var n = "VHF" ~ (r + 1); if (me.ent == "") { me.say(n ~ " FREQ NOT COMPLETED"); return; } if (goodChan(me.f)) setprop(comP(r, "standby"), num(me.f) / 1000); else me.say(n ~ " STBY REVERTED TO PREV ENTRY"); me.empty(); },
    updown: func(d) { if (me.row != 2) return; var n = v3.stby + d; if (n < 0 or n > 2) return; if (v3.stby == 2) v3.saved = g(comP(2, "standby"), 122.8); v3.stby = n; me.empty(); if (n) setprop(comP(2, "standby"), n == 1 ? 121.5 : v3.saved); },
    # transponder page
    sqDigit: func(d) { if (me.bad or (me.sq != nil and size(me.sq) == 4)) return; me.sq = (me.sq == nil ? "" : me.sq) ~ d; if (d > 7) { me.bad = 1; me.say("SQUAWK CODE NOT VALID"); } elsif (size(me.sq) == 4) { var m = me; var s = me.sq; settimer(func { if (m.sq == s) m.sqOk(); }, 1); } },
    sqOk: func { if (me.sq == nil) return; if (me.bad or size(me.sq) != 4) me.say("SQUAWK CODE REVERTED TO PREV ENTRY"); else setprop(XP ~ "id-code", num(me.sq)); me.sq = nil; me.bad = 0; touch(); },
    sqClear: func { if (me.sq == nil) return; me.bad = 0; if (size(me.sq) > 1) me.sq = substr(me.sq, 0, size(me.sq) - 1); else { me.sq = nil; me.say("SQUAWK CODE REVERTED TO PREV ENTRY"); } },
    key: func(k) {
        var n = num(k); var t = substr(k, 0, 3); var r = size(k) == 4 ? k[3] - `1` : 0; var v = me.page == "vhf";
        if (n != nil) { v ? me.digit(n) : me.sqDigit(n); } elsif (k == "CLR") { v ? me.clear() : me.sqClear(); } elsif (t == "ADK") { if (v) me.adk(r); elsif (r == 2) { ident(); me.say("TRANSMITTING IDENT"); } } elsif (t == "LSK") { v ? me.lsk(r) : me.sqOk(); }
        elsif (k == "UP") me.updown(1); elsif (k == "DOWN") me.updown(-1); elsif (k == "MSG_CLR") me.msg = nil; elsif (k == "VHF" or k == "SQWK") { me.page = k == "VHF" ? "vhf" : "sqwk"; me.sq = nil; me.bad = 0; me.empty(); }
        elsif (size(k) == 4 and t == "VHF") { me.tx = r; me.rx[r] = 1; } elsif (k == "RST") { me.empty(); me.msg = nil; me.page = "vhf"; }
        elsif (k == "HF" or k == "TEL" or k == "MENU" or k == "NAV") gui.popupTip("RMP: " ~ k ~ " ist auch bei FlyByWire nicht umgesetzt");
    },
    vol: func(k, d) { if (d == 0) { me.rx[k] = !me.rx[k]; return; } var p = "/instrumentation/comm[" ~ k ~ "]/volume"; setprop(p, clampv(g(p, 1) + d, 0, 1)); gui.popupTip(sprintf("VHF%d VOL %d%%", k + 1, g(p) * 100)); },
    line: func { if (me.msg == "TRANSMITTING IDENT" and !g(XM ~ "ident")) me.msg = nil; if (me.msg != nil) return me.msg; var a = g(XM ~ "auto"); return me.page == "vhf" or !a ? "SQUAWK : " ~ squawk() ~ (a ? "" : " - STBY") : ""; }
};
var RF = func(n) "FBW-Display-RMP-" ~ n ~ ".ttf";
var makeRMP = func(i) {
    var m = Rmp.new(i); append(RMPS, m); var d = DU.new("SCREEN_DU_RMP_" ~ i, 1664, 1024, 0.15, BK, 2); var R = d.root; var V = G(R); var Q = G(R); var W = [];
    for (var k = 0; k < 3; k += 1) { var y = 10 + k * 301; if (k) B(V, 17, y - 2, 1630, 4, WH); FONT = RF(19); var o = { ac: T(V, 314, y + 220, "", 120, WH, "c"), dg: [] };
        var sg = G(V, 640, y + 122); P(sg, "M 1.5 28.6 h 27.8 v -5.4 h5.4 v-5.4 h5.4 v-5.4 h5.4 v-5.4 h5.4 v-5.4 h5.4 v85 h-5.4 v-5.4 h-5.4 v-5.4 h-5.4 v-5.4 h-5.4 v-5.4 h-5.4 v-5.4 h-27.8 z", nil, 0, WH); o.sg = sg; o.cr = LN(sg, [2,2,56,87], AM, 6); o.cr2 = LN(sg, [56,2,2,87], AM, 6);
        o.tb = B(V, 745, y + 118, 250, 92, GR); FONT = RF(13); o.nm = T(V, 870, y + 196, "VHF" ~ (k + 1), 80, WH, "c"); o.box = B(V, 1118, y + 60, 526, 232, nil, CY, 4); o.sb = T(V, 1381, y + 250, "", 80, WH, "c"); FONT = RF(19); o.da = T(V, 1381, y + 250, "DATA", 120, WH, "c"); FONT = RF(10); o.ti = T(V, 1381, y + 130, "STBY", 60, WH, "c");
        FONT = RF(16); for (var j = 0; j < 7; j += 1) { var e = T(V, 1165 + j * 72, y + 250, j == 3 ? "." : "", 96, CY, "c"); e._f = 16; append(o.dg, e); } append(W, o); }
    B(R, 17, 918, 1630, 4, WH); FONT = RF(10); var ms = T(R, 49, 995, "", 60, WH);
    FONT = RF(11); var mo = T(Q, 832, 180, "", 60, GR, "c"); var id = T(Q, 27, 710, "", 60, CY); B(Q, 567, 325, 530, 280, nil, CY, 4); FONT = RF(10); T(Q, 832, 405, "SQWK", 60, WH, "c"); FONT = RF(19); var cd = T(Q, 832, 560, "", 120, CY, "c"); cd._f = 19;
    var ff = func(e, n) { if (e._f != n) { e._f = n; e.setFont(RF(n)).setFontSize({ 13: 80, 16: 96, 19: 120 }[n], 1); } };
    d.upd = func(dt) {
        var vhf = m.page == "vhf"; sv(V, vhf); sv(Q, !vhf); st(ms, m.line());
        if (vhf) for (var k = 0; k < 3; k += 1) { var o = W[k]; var sel = k == m.row; var ent = sel and m.ent != ""; var md = k == 2 ? v3.stby : 2; st(o.ac, k == 2 and v3.act == 0 ? "DATA" : sprintf("%.3f", g(comP(k, "selected"), 121.5)));
            var tx = k == m.tx; sv(o.tb, tx); sc(o.nm, tx ? BK : WH); sv(o.sg, tx or m.rx[k]); sv(o.cr, tx and !m.rx[k]); sv(o.cr2, tx and !m.rx[k]); sv(o.box, sel); sv(o.ti, sel); st(o.ti, TITLE[md]); var c = ent and m.invalid() ? AM : (sel ? CY : WH);
            sv(o.da, md == 0); sc(o.da, c); sv(o.sb, md and !ent); if (md) { st(o.sb, sprintf("%.3f", g(comP(k, "standby"), 121.5))); sc(o.sb, c); }
            for (var j = 0; j < 7; j += 1) { var e = o.dg[j]; if (!sv(e, ent)) continue; sc(e, c); if (j == 3) continue; var q = j > 3 ? j - 1 : j; st(e, substr(m.disp, q, 1)); ff(e, q >= m.off and q < m.off + size(m.ent) ? 19 : 16); } }
        else { var a = g(XM ~ "auto"); st(mo, a ? "AUTO" : "STBY"); sc(mo, a ? GR : WH); st(id, g(XM ~ "ident") ? " IDENT" : "*IDENT"); st(cd, m.sq == nil ? squawk() : pad(m.sq, 4, "_")); ff(cd, m.sq == nil ? 19 : 16); sc(cd, m.bad ? AM : CY); }
    };
};
var rmpKey = func(i, k) { RMPS[i - 1].key(k); }; var rmpVol = func(i, k, d) { RMPS[i - 1].vol(k, d); };
