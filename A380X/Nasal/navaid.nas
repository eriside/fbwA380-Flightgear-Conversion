# VOR / ADF for display: receivers, tuning, needles and data blocks of the ND, buttons VOR1 and VOR2 of the EFIS panel. GPLv3
# Needles and texts after FlyByWire RadioNeedle.tsx / RadioNavInfo.tsx. The LS receivers nav[0..1] are separate, as in the aircraft.
var VR = func(i) "/instrumentation/nav[" ~ (2 + i) ~ "]/"; var AR = func(i) "/instrumentation/adf[" ~ i ~ "]/";
var NVT = { man: [0, 0], aman: [0, 0], df: [0, 0], dme: [0, 0], n: 0 }; foreach (var s; [0, 1]) foreach (var i; [1, 2]) props.globals.initNode(EF(s, "nav" ~ i), 0, "INT");   # 0 off, 1 VOR, 2 ADF
var navBtn = func(s, i) { var p = EF(s, "nav" ~ i); setprop(p, math.mod(gp_(p) + 1, 3)); };
var vorTune = func(i, mhz, man) { NVT.man[i] = man; setprop(VR(i) ~ "frequencies/selected-mhz", mhz); };
var adfTune = func(i, khz, man) { NVT.aman[i] = man; setprop(AR(i) ~ "frequencies/selected-khz", khz); };
# automatic tuning: the nearest stations; a tuned one is kept until it is far away or clearly farther than the nearest
var autoTune = func {
    foreach (var a; [["vor", 130, NVT.man, func(i) VR(i) ~ "frequencies/selected-mhz", 100, vorTune], ["ndb", 75, NVT.aman, func(i) AR(i) ~ "frequencies/selected-khz", 100, adfTune]]) {
        if (a[2][0] and a[2][1]) continue; var pos = geo.aircraft_position(); var l = [];
        foreach (var n; findNavaidsWithinRange(pos, a[1], a[0])) { var d = pos.distance_to(geo.Coord.new().set_latlon(n.lat, n.lon)); if (d < 0.95 * n.range_nm * 1852) append(l, [d, n.frequency / a[4]]); }
        if (!size(l)) continue; l = sort(l, func(x, y) x[0] < y[0] ? -1 : (x[0] > y[0] ? 1 : 0)); var used = func(f, i) math.abs(gp_(a[3](1 - i)) - f) < 0.01;
        foreach (var i; [0, 1]) { if (a[2][i]) continue; var c = gp_(a[3](i)); var dc = nil; var b = nil; foreach (var q; l) { if (dc == nil and math.abs(q[1] - c) < 0.01) dc = q[0]; if (b == nil and !used(q[1], i)) b = q; }
            if (b != nil and (dc == nil or used(c, i) or dc > 2 * b[0] + 9260)) a[5](i, b[1], 0); }
    }
};
# entries of the page POSITION/NAVAIDS; CLR gives the receiver back to the automatic tuning
var navIdent = func(i, t, v) {
    if (v == "") { (t == "vor" ? NVT.man : NVT.aman)[i] = 0; autoTune(); return nil; } var l = findNavaidsByID(v, t); if (l == nil or !size(l)) return "NOT IN DATABASE";
    if (t == "vor") vorTune(i, l[0].frequency / 100, 1); else adfTune(i, l[0].frequency / 100, 1); return nil;
};
var navFreq = func(i, t, v) { if (v == "") return navIdent(i, t, v); var n = num(v); var o = t == "vor" ? [108, 117.95] : [190, 1799]; if (n == nil or n < o[0] or n > o[1]) return "ENTRY OUT OF RANGE"; if (t == "vor") vorTune(i, n, 1); else adfTune(i, n, 1); return nil; };
# DME on the same frequency (looked up when the frequency changes)
var hasDme = func(i) { var f = gp_(VR(i) ~ "frequencies/selected-mhz"); if (NVT.df[i] != f) { NVT.df[i] = f; var n = findNavaidByFrequencyMHz(f, "dme"); NVT.dme[i] = n != nil and geo.aircraft_position().distance_to(geo.Coord.new().set_latlon(n.lat, n.lon)) < 370400; } return vorOn(i) and NVT.dme[i]; };
var vorOn = func(i) gp_(VR(i) ~ "in-range") and !gp_(VR(i) ~ "nav-loc");

# ND: returns the update function (mode of the ND, true heading, time step)
var NDL = {
    vor: [["M384,251 L384,179 M384,128 L384,155 L370,179 L398,179 L384,155 M384,1112 L384,1085 M384,989 L384,1061 L370,1085 L398,1085 L384,1061", "M377,251 L377,219 L370,219 L384,195 L398,219 L391,219 L391,251 M384,195 L384,128 M384,1112 L384,1045 M377,989 L377,1045 L391,1045 L391,989"],
          ["M384,257 L384,185 M384,134 L384,161 L370,185 L398,185 L384,161 M384,634 L384,607 M384,511 L384,583 L370,607 L398,607 L384,583", "M377,257 L377,225 L370,225 L384,201 L398,225 L391,225 L391,256 M384,201 L384,134 M384,634 L384,567 M377,511 L377,567 L391,567 L391,511"]],
    adf: [["M384,251 L384,128 M370,179 L384,155 L398,179 M384,1112 L384,989 M370,1085 L384,1061 L398,1085", "M370,251 L370,219 L384,195 L398,219 L398,251 M384,195 L384,128 M384,1112 L384,1023 M370,989 L370,1040 L384,1023 L398,1040 L398,989"],
          ["M384,257 L384,134 M370,185 L384,161 L398,185 M384,634 L384,511 M370,607 L384,583 L398,607", "M370,257 L370,225 L384,201 L398,225 L398,257 M384,201 L384,134 M384,634 L384,545 M370,511 L370,562 L384,545 L398,562 L398,511"]],
    iv: ["M25,675 L25,680 L37,696 L13,696 L25,680 M25,696 L25,719", "M749,719 L749,696 L755,696 L743,680 L731,696 L737,696 L737,719 M743,680 L743,675"], ia: ["M31,686 L25,680 L19,686 M25,680 L25,719", "M749,719 L749,696 L743,690 L737,696 L737,719 M743,690 L743,675"] };
var makeNavInfo = func(R, side) {
    var NG = G(R); clip(NG, 0, 60, 768, 768); var nd = [];
    foreach (var i; [0, 1]) { var q = []; foreach (var t; ["vor", "adf"]) foreach (var m; [0, 1]) { var r = ROT(NG, 384, m ? 384 : 620); P(r[1], NDL[t][m][i], BK, 6); P(r[1], NDL[t][m][i], t == "vor" ? WH : GR, 3.2); append(q, r[0]); } append(nd, q); }
    var MK = G(NG); P(MK, "M0,625 L122,625 L174,683 L174,768 L0,768 z", nil, 0, BK); P(MK, "M768,562 L648,562 L591,625 L591,768 L768,768 z", nil, 0, BK); var inf = [];
    foreach (var i; [0, 1]) { var x = i ? 668 : 37; var g = G(R); append(inf, { g: g, v: P(g, NDL.iv[i], WH, 2), a: P(g, NDL.ia[i], GR, 2), t: T(g, x, 692, "", 24, WH), id: T(g, x, 722, "", 24, WH), d: T(g, x + (i ? 58 : 42), 759, "", 24, GR, "r"), u: T(g, x + (i ? 66 : 50), 759, "NM", 20, CY), m: T(g, i ? 616 : 138, 720, "M", 20, WH), ml: LN(g, [i ? 616 : 138, 723, i ? 630 : 152, 723], WH, 1.5) }); }
    var br = [0, 0]; var was = [0, 0];
    return func(md, th, dt) {
        sv(MK, md == 3);
        foreach (var i; [0, 1]) {
            var mo = md == 4 ? 0 : gp_(EF(side, "nav" ~ (i + 1))); var e = inf[i]; var on = 0; var rel = 0;
            if (mo == 1) { on = vorOn(i); rel = gp_(VR(i) ~ "heading-deg") - th; } elsif (mo == 2) { on = gp_(AR(i) ~ "in-range"); rel = gp_(AR(i) ~ "indicated-bearing-deg"); }
            if (on) { if (was[i] != mo) br[i] = rel; else br[i] += norm180(rel - br[i]) * math.min(1, dt / 0.8); was[i] = mo; } else was[i] = 0;
            for (var k = 0; k < 4; k += 1) if (sv(nd[i][k], on and k == (mo - 1) * 2 + (md == 3 ? 0 : 1))) nd[i][k].setRotation(br[i] * D2R);
            if (!sv(e.g, mo)) continue; var vor = mo == 1; sv(e.v, vor); sv(e.a, !vor); st(e.t, (vor ? "VOR" : "ADF") ~ (i + 1)); var c = vor ? WH : GR; sc(e.t, c); sc(e.id, c);
            st(e.id, vor ? (on ? "" ~ gp_(VR(i) ~ "nav-id", "") : sprintf("%.2f", gp_(VR(i) ~ "frequencies/selected-mhz"))) : (on ? "" ~ gp_(AR(i) ~ "ident", "") : sprintf("%d", gp_(AR(i) ~ "frequencies/selected-khz"))));
            var man = (vor ? NVT.man : NVT.aman)[i]; sv(e.m, man); sv(e.ml, man); sv(e.d, vor); sv(e.u, vor); if (vor) { var d = gp_(VR(i) ~ "nav-distance") / 1852; st(e.d, on and hasDme(i) ? sprintf(d < 20 ? "%.1f" : "%d", d) : "---"); }
        }
    };
};
# FCU: legends under the buttons (POINTER / VOR / ADF) and the lamp test
var makeEfisLabels = func(R) {
    var dir = getprop("/sim/aircraft-dir") ~ "/Models/du/"; var im = func(f, x, y) R.createChild("image").setFile(dir ~ f ~ ".png").setSize(155, 44).setTranslation(x, y); var X = [0, 222, 460, 697, 935]; var norm = G(R); var tst = G(R); var pt = [];
    foreach (var o; [[60, 437, 0], [75, 725, 1]]) for (var r = 0; r < 2; r += 1) for (var i = 0; i < 5; i += 1) { var x = o[0] + X[i]; var y = o[1] + r * 137; var q = im("TEST", x, y); append(pt, [q, nil, 0]);
        if (r and (i == 0 or i == 4)) { var n = i ? 2 : 1; forindex (var k; ["POINTER", "VOR", "ADF"]) append(pt, [im(["POINTER", "VOR", "ADF"][k] ~ n, x, y), EF(o[2], "nav" ~ n), k]); } else append(pt, [im([["CSTR","WPT","VORD","NDB","ARPT"],["","WX","TERR","TRAF",""]][r][i], x, y), "", 0]); }
    return func { var t = kn("annlt") == 2; foreach (var p; pt) sv(p[0], p[1] == nil ? t : (!t and (p[1] == "" or gp_(p[1]) == p[2]))); };
};
var navLights = func { var t = kn("annlt") == 2; foreach (var s; [0, 1]) foreach (var i; [1, 2]) setprop(MX ~ "lt/efis-" ~ (s ? "fo" : "cs") ~ "-" ~ (i == 1 ? "vor" : "adf") ~ "-2", gp_(EF(s, "nav" ~ i)) or t ? 1 : 0); };
var startNavaid = func {
    foreach (var i; [0, 1]) { setprop(VR(i) ~ "audio-btn", 0); setprop(VR(i) ~ "volume", 0); setprop(AR(i) ~ "ident-audible", 0); setprop(AR(i) ~ "volume-norm", 0); setprop(AR(i) ~ "mode", "adf"); setprop(AR(i) ~ "power-btn", 1); }
    NVT.t = maketimer(0.25, func { navLights(); NVT.n -= 1; if (NVT.n < 0) { NVT.n = 40; autoTune(); } }); NVT.t.start();
};
