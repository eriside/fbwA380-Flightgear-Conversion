# A380X displays for the FlightGear canvas. GPLv3
# Geometry, colours, fonts and texts are ported from the FlyByWire A380X instruments
# (https://github.com/flybywiresim/aircraft, fbw-a380x/src/systems/instruments, GPLv3).
var GR = [0,1,0]; var CY = [0,1,1]; var WH = [1,1,1]; var AM = [0.902,0.502,0]; var MG = [1,0.58,1]; var YE = [1,1,0]; var GY = [0.31,0.329,0.404]; var RD = [1,0,0]; var BK = [0,0,0];
var LG = [0.769,0.776,0.812]; var DG = [0.525,0.541,0.612]; var MD = [0.153,0.145,0.145]; var SKY = [0,0.357,0.769]; var EARTH = [0.396,0.161,0.039]; var BL = [0.047,0.4,0.969];
var EC = "FBW-Display-EIS-A380.ttf"; var EZ = "FBW-Display-EIS-A380-SlashedZero.ttf"; var PO = "Poppins-SemiBold.ttf";
var g = func(p, d=0) { var v = getprop(p); return v == nil ? d : v; };
var clampv = func(v, a, b) { return v < a ? a : (v > b ? b : v); };
var norm180 = func(a) { while (a > 180) a -= 360; while (a < -180) a += 360; return a; };
var lerp = func(tab, x) { x = clampv(x, 0, size(tab) - 1.001); var i = int(x); return tab[i] + (tab[i+1] - tab[i]) * (x - i); };
var units = [];
var K = 1; var FONT = EC;      # text scale and font of the display being built

# --- SVG path data -> canvas path
var CMD = { m: [2,2], l: [4,2], h: [6,1], v: [8,1], q: [10,4], c: [12,6], t: [14,2], s: [16,4], z: [0,0] };
var parse = func(d) {
    var cmds = []; var co = []; var n = size(d); var i = 0; var c = nil; var args = [];
    var flush = func {
        if (c == nil) return;
        var lc = string.lc(c); var rel = (lc == c) ? 1 : 0;
        if (lc == "a") { for (var k = 0; k + 6 < size(args); k += 7) { append(cmds, (args[k+3] ? (args[k+4] ? 22 : 24) : (args[k+4] ? 18 : 20)) + rel); append(co, args[k], args[k+1], args[k+2], args[k+5], args[k+6]); } }
        elsif (lc == "z") append(cmds, 0);
        else { var m = CMD[lc]; var op = m[0]; for (var k = 0; k + m[1] <= size(args); k += m[1]) { append(cmds, op + rel); for (var j = 0; j < m[1]; j += 1) append(co, args[k+j]); if (op == 2) op = 4; } }
        args = [];
    };
    while (i < n) {
        var ch = d[i];
        if ((ch >= `a` and ch <= `z`) or (ch >= `A` and ch <= `Z`)) { flush(); c = chr(ch); i += 1; }
        elsif (ch == `-` or ch == `.` or (ch >= `0` and ch <= `9`)) {
            var s = i; var dot = ch == `.`; i += 1;
            while (i < n) { var e = d[i];
                if (e >= `0` and e <= `9`) i += 1; elsif (e == `.` and !dot) { dot = 1; i += 1; }
                elsif (e == `e`) { i += 2; dot = 1; } else break; }
            append(args, num(substr(d, s, i - s)));
        } else i += 1;
    }
    flush(); return [cmds, co];
};
# path: stroke colour + width and / or fill
var P = func(grp, d, col, w=2, fill=nil, cap="round") {
    var p = grp.createChild("path"); if (d != "") { var a = parse(d); p.setData(a[0], a[1]); }
    if (col != nil) p.setColor(col).setStrokeLineWidth(w).setStrokeLineCap(cap).setStrokeLineJoin("round"); if (fill != nil) p.setColorFill(fill); return p;
};
var T = func(grp, x, y, s, size, col, al="l", asp=1) {
    var t = grp.createChild("text").setTranslation(x, y).setFont(FONT).setFontSize(size * K, asp).setColor(col).setAlignment((al == "l" ? "left" : (al == "r" ? "right" : "center")) ~ "-baseline").setText(s);
    if (K != 1) t.setScale(1 / K); t._s = s; t._c = col; return t;
};
var B = func(grp, x, y, w, h, fill, col=nil, lw=2) { var p = grp.createChild("path").rect(x, y, w, h); if (fill != nil) p.setColorFill(fill); if (col != nil) p.setColor(col).setStrokeLineWidth(lw); return p; };
var LN = func(grp, pts, col, w=2) { var c = [2]; for (var i = 2; i < size(pts); i += 2) append(c, 4); var p = grp.createChild("path").setData(c, pts); p.setColor(col).setStrokeLineWidth(w).setStrokeLineCap("round").setStrokeLineJoin("round"); return p; };
var arcD = func(cx, cy, r, a0, a1) { var f = func(a) [cx + r * math.sin(a * D2R), cy - r * math.cos(a * D2R)]; var s = f(a0); var e = f(a1); return [[2, a1 - a0 > 180 ? 22 : 18]   # y points down, so OpenVG "ccw" is clockwise here
   , [s[0], s[1], r, r, 0, e[0], e[1]]]; };   # 0 = up, clockwise
var ARC = func(grp, cx, cy, r, a0, a1, col, w=2) { var a = arcD(cx, cy, r, a0, a1); var p = grp.createChild("path").setData(a[0], a[1]); p.setColor(col).setStrokeLineWidth(w); return p; };
var CIR = func(grp, cx, cy, r, col, w=2, fill=nil) { var p = grp.createChild("path").circle(r, cx, cy); if (col != nil) p.setColor(col).setStrokeLineWidth(w); if (fill != nil) p.setColorFill(fill); return p; };
var G = func(grp, x=0, y=0) { return grp.createChild("group").setTranslation(x, y); };
var ROT = func(grp, cx, cy) { var a = G(grp, cx, cy).createChild("group"); return [a, G(a, -cx, -cy)]; };   # [rotate this, draw into this]
# setters that only touch the canvas on a change
var st = func(e, s) { if (e["_s"] != s) { e._s = s; e.setText(s); } return e; };
var sc = func(e, c) { if (e["_c"] != c) { e._c = c; e.setColor(c); } return e; };
var sv = func(e, v) { v = v ? 1 : 0; if (e["_v"] != v) { e._v = v; e.setVisible(v); } return v; };
var clip = func(e, l, t, r, b) { e.set("clip", sprintf("rect(%.1f,%.1f,%.1f,%.1f)", t, r, b, l)); };

var DU = { new: func(obj, w, h, rate, bg=nil, div=1, click=0) {
    var m = { parents: [DU], name: obj, w: w, h: h, rate: rate, t: rand() * rate, upd: nil, side: (obj == "SCREEN_DU_PFDL" or obj == "SCREEN_DU_NDL") ? -1 : ((obj == "SCREEN_DU_PFDR" or obj == "SCREEN_DU_NDR") ? 1 : 0) };
    m.cv = canvas.new({ "name": obj, "size": [w / div, h / div], "view": [w, h], "mipmapping": 1 }); m.cv.addPlacement({ "node": obj, "capture-events": click });
    if (bg == nil) bg = BK; m.cv.setColorBackground(bg[0], bg[1], bg[2], 1); m.root = m.cv.createGroup(); append(units, m); K = 1; FONT = EC; return m; } };

# ============================== PFD ==============================
var SS = 0.378; var NS = 0.605; var TS = 0.831; var HS = 1.21;
var hzOffset = func(p) { if (p > -5 and p <= 20) return p * 1.8; if (p > 20 and p <= 30) return -0.04*p*p + 3.4*p - 16; if (p > 30) return 20 + p; if (p < -5 and p >= -15) return 0.04*p*p + 2.2*p + 1; return p - 8; };
var CONF = ["0","1","1+F","2","3","FULL"]; var confIdx = func { return clampv(int(g("/controls/flight/flaps") * 5 + 0.5), 0, 5); };
var trimToCg = func(t) { return t > 4.68 ? 34.5 - (t - 4.68) * 275 / 56 : 43 - (t + 0.18) * 425 / 243; };
var cgToTrim = func(c) { return c < 29 ? 5.8 : (c <= 34.5 ? 5.8 - (c - 29) * 56 / 275 : (c <= 43 ? 4.68 - (c - 34.5) * 243 / 425 : -0.18)); };

# one line of the warning system on the PFD: code -> text in its colour
var fwLine = func(e, c, lim=0) { var x = ""; var F = FW.F; if (F != nil and c != nil and c != "" and c != 0) { c = "" ~ c; if (!lim) while (size(c) < 9) c = "0" ~ c; x = (lim ? F.EcamLimitations[c] : F.EcamMemos[c]) or ""; } if (e["_fw"] == x) return; e._fw = x; var s = fmtSeg(x); var t = ""; foreach (var q; s) t ~= q[0]; st(e, t); foreach (var q; s) if (string.trim(q[0]) != "") sc(e, q[1]); };
var makePFD = func(obj) {
    var d = DU.new(obj, 768, 1024, 0.05); K = 4.8378; var R = d.root.createChild("group").setScale(K, 1024 / 211.6);
    # --- horizon
    var ro = ROT(R, 68.814, 80.730); var RO = ro[1]; var PI = G(RO);
    P(PI, "m-20 80.823v-160h180v160z", nil, 0, SKY); P(PI, "m-20 80.823v160h180v-160z", nil, 0, EARTH);
    foreach (var y; [85.323,94.073,76.323,67.323,58.323,49.323,40.573,33.573]) LN(PI, [66.406,y,71.406,y], WH, NS);
    foreach (var y; [89.823,103.82,71.823,53.823,36.823]) LN(PI, [64.406,y,73.406,y], WH, NS);
    foreach (var y; [97.823,108.82,62.823,44.823]) LN(PI, [59.406,y,78.406,y], WH, NS);
    foreach (var y; [118.82,30.823]) LN(PI, [55.906,y,81.906,y], WH, NS); foreach (var y; [138.82,10.823]) LN(PI, [52.906,y,84.906,y], WH, NS); foreach (var y; [168.82,-19.177]) LN(PI, [47.906,y,89.906,y], WH, NS);
    P(PI, "m51.506 31.523h4m-4-1.4h4m30.8 1.4h-4m4-1.4h-4M59.946 104.52h4m-4-1.4h4M77.867 104.52h-4m4-1.4h-4", GR, NS);
    foreach (var s; ["m68.906 121.82-8.0829 14h2.8868l5.1962-9 5.1962 9h2.8868z","m57.359 163.82 11.547-20 11.547 20h-4.0414l-7.5056-13-7.5056 13z","m60.824 13.823h2.8868l5.1962 9 5.1962-9h2.8868l-8.0829 14z","m61.401-13.177h-4.0414l11.547 20 11.547-20h-4.0414l-7.5056 13z"]) P(PI, s, RD, NS);
    LN(PI, [-20,80.823,160,80.823], WH, NS);
    foreach (var q; [[55.73,64.81,10],[88.62,64.81,10],[54.71,46.93,20],[89.56,46.93,20],[50.87,32.91,30],[93.41,32.91,30],[48.31,12.69,50],[96.05,12.69,50],[43.05,-17.14,80],[101.48,-17.14,80],[55.78,99.81,10],[88.67,99.81,10],[54.65,110.86,20],[89.89,110.86,20],[51,120.96,30],[93.28,120.96,30],[48.22,140.7,50],[96.09,140.7,50]]) T(PI, q[0], q[1], "" ~ q[2], 5.4, WH, "r");
    P(RO, "m40.952 49.249v-20.562h55.908v20.562z", WH, NS, SKY);
    var tri = G(RO); P(tri, "m66.074 43.983 2.8604-4.2333 2.8604 4.2333z", YE, NS); var slip = P(tri, "m73.974 47.208-1.4983-2.2175h-7.0828l-1.4983 2.2175z", YE, NS);
    var rg = P(RO, "m113.95 157.74h-90.08v-45.357h90.08z", WH, NS, EARTH);
    var ht = G(RO); for (var i = -4; i <= 4; i += 1) LN(ht, [68.906 + i * 15, 80.823, 68.906 + i * 15, 82.623], WH, NS);
    var hhb = P(RO, "m68.906 80.823v-7", CY, TS); var ra = T(RO, 69.2, 121.5, "", 7, GR, "c");
    # --- fixed aircraft symbol, flight director, sidestick order
    P(R, "m67.647 82.083v-2.5198h2.5184v2.5198z", nil, 0, BK);
    var fdr = P(R, "m68.903 61.672v38.302", GR, TS); var fdp = P(R, "m49.263 80.823h39.287", GR, TS);
    P(R, "m67.647 82.083v-2.5198h2.5184v2.5198z", YE, NS); P(R, "m88.55 86.114h2.5184v-4.0317h12.592v-2.5198h-15.11z", YE, NS, BK); P(R, "m34.153 79.563h15.11v6.5516h-2.5184v-4.0317h-12.592z", YE, NS, BK);
    var bird = G(R); CIR(bird, 68.906, 80.823, 1.6, GR, TS); LN(bird, [70.6,80.823,75.4,80.823], GR, TS); LN(bird, [67.2,80.823,62.4,80.823], GR, TS); LN(bird, [68.906,79.2,68.906,76.4], GR, TS); var sd_ = d.side > 0 ? 1 : 0;
    var stk = G(R); P(stk, "m92.327 103.75h6.0441v-6.0476m-58.93 0v6.0476h6.0441m46.842-45.861h6.0441v6.0476m-58.93 0v-6.0476h6.0441", WH, NS); var stkc = P(stk, "m73.994 81.579h-4.3316v4.3341m-5.8426-4.3341h4.3316v4.3341m5.8426-5.846h-4.3316v-4.3341m-5.8426 4.3341h4.3316v-4.3341", WH, NS);
    P(R, "m 32.138 101.25 c 7.4164 13.363 21.492 21.652 36.768 21.652 c 15.277 0 29.352 -8.2886 36.768 -21.652 v -40.859 c -7.4164 -13.363 -21.492 -21.652 -36.768 -21.652 c -15.277 0 -29.352 8.2886 -36.768 21.652 z m -132.138 210.498 h 358.66 v -411.75 h -358.66 z", nil, 0, BK);
    # --- heading tape
    B(R, 32.138, 145.34, 73.536, 10.382, GY); var HT = G(R); var hi = [];
    for (var i = -4; i <= 4; i += 1) { var x = 68.913 + i * 15.11; LN(HT, [x,145.34,x,149.34], WH, NS); LN(HT, [x+7.555,145.34,x+7.555,147.02], WH, NS); append(hi, [T(HT, x + 0.066, 154.642, "", 6, WH, "c"), T(HT, x + 0.066, 154.642, "", 4.5, WH, "c")]); }
    # --- altitude tape
    B(R, 117.754, 38.087, 13.096, 85.473, GY); var AT = G(R); var ai = [];
    for (var i = 0; i < 13; i += 1) { var q = G(AT); append(ai, { g: q, c: P(q, "m115.79 81.889 1.3316-1.0783-1.3316-1.0783", WH, NS), t: T(q, 123.288, 82.64, "", 6, WH, "c") }); P(q, "m130.85 80.819h-2.0147", WH, NS); }
    # --- speed tape
    B(R, 1.9058, 38.087, 17.125, 85.473, GY); var ST = G(R); var si = [];
    for (var i = 0; i < 10; i += 1) { var q = G(ST); append(si, { g: q, t: T(q, 9.535, 82.937, "", 5.5, WH, "c") }); P(q, "m19.031 80.818h-2.8206", WH, NS); }
    var bug = { v1: G(ST), vr: G(ST), gd: G(ST), s: G(ST), f: G(ST), vfe: G(ST), prot: G(ST) };
    P(bug.v1, "m16.613 80.82h5.4899", CY, NS); T(bug.v1, 26.2, 82.96, "1", 6.5, CY, "c"); P(bug.vr, "m21.549 80.82a1.2592 1.2599 0 1 0-2.5184 0 1.2592 1.2599 0 1 0 2.5184 0z", CY, NS); P(bug.gd, "m20.29 80.85a1.2592 1.2599 0 1 0-2.5184 0 1.2592 1.2599 0 1 0 2.5184 0z", GR, TS);
    foreach (var k; ["s","f"]) { P(bug[k], "m19.031 80.82h3.8279", GR, NS); T(bug[k], 27.54, 83.328, string.uc(k), 6.5, GR, "c"); } P(bug.vfe, "m19.031 81.34h-2.8709m0-1.0079h2.8709", AM, NS); P(bug.prot, "m13.994 81.289h3.022m-3.022-1.0079h3.022", GR, NS);
    var ladder = func(col, y0, up) { var q = G(R); B(q, 21.9, up ? y0 - 90 : y0, 0.12, 90, col, col, 0.13); for (var i = 0; i < 31; i += 1) B(q, 19.031, up ? y0 - 2.42 - i * 2.9225 : y0 + i * 2.9225 + 0.75, 2.95, 1.41, col); return q; };
    var vmaxB = ladder(RD, 80.82, 1); var protB = ladder(AM, 80.82, 0); var alim = B(R, 19.031, 80.82, 3.425, 90, RD); var vlsP = R.createChild("path").setColor(AM).setStrokeLineWidth(NS);
    var trd = R.createChild("path").setColor(YE).setStrokeLineWidth(NS).setStrokeLineCap("round");
    # --- mask around the tapes
    P(R, "m 32.138 145.34 h 73.536 v 10.382 h -73.536 z m 0 -44.092 c 7.4164 13.363 21.492 21.652 36.768 21.652 c 15.277 0 29.352 -8.2886 36.768 -21.652 v -40.859 c -7.4164 -13.363 -21.492 -21.652 -36.768 -21.652 c -15.277 0 -29.352 8.2886 -36.768 21.652 z m -132.138 210.498 h 358.66 v -411.746 h -358.66 z m 215.232 -188.191 v -85.473 h 20.344 v 85.473 z m -113.422 0 v -85.473 h 27.548 v 85.473 z", nil, 0, BK);
    # --- speed, off tape
    P(R, "m1.9058 38.086h21.859", WH, NS); var spLow = P(R, "m1.9058 123.56h21.859", WH, NS); var tsLo = T(R, 24.08, 128.28, "", 5, CY, "r"); var tsUp = T(R, 24.08, 36.67, "", 5, CY, "r"); var tsB = P(R, "m19.274 81.895 5.3577 1.9512v-6.0476l-5.3577 1.9512z", CY, NS); var v1t = T(R, 21.27, 43.23, "", 4, CY);
    P(R, "m13.994 80.46v0.7257h6.5478l3.1228 1.1491v-3.0238l-3.1228 1.1491z", nil, 0, YE); P(R, "m0.092604 81.185v-0.7257h2.0147v0.7257z", nil, 0, YE); var mach = T(R, 5.567, 137.03, "", 7, GR);
    # --- ILS
    var LS = G(R); var lid = T(LS, 1.184, 143.115, "", 6.5, MG); var lfr = T(LS, 1.36, 149.116, "", 6.5, MG); var ldi = T(LS, 1.369, 155.266, "", 6.5, MG); var lnm = T(LS, 19.5, 155.226, "NM", 4.5, CY); T(LS, 104, 126, "ILS", 7, MG, "c");
    foreach (var x; [53.797,38.686,84.017,99.123]) CIR(LS, x, 130.51, 1.0074, WH, NS); foreach (var y; [50.585,65.704,95.942,111.06]) CIR(LS, 109.703, y, 1.0074, WH, NS);
    var LG_ = G(LS); var lr = P(LG_, "m99.127 133.03 3.7776-2.5198-3.7776-2.5198", MG, NS); var ll = P(LG_, "m38.686 133.03-3.7776-2.5198 3.7776-2.5198", MG, NS); var lc = P(LG_, "m65.129 130.51 3.7776 2.5198 3.7776-2.5198-3.7776-2.5198z", MG, NS); P(LS, "m68.098 134.5v-8.0635h1.5119v8.0635z", nil, 0, YE);
    var GG = G(LS); var gl = P(GG, "m107.19 111.06 2.5184 3.7798 2.5184-3.7798", MG, NS); var gu = P(GG, "m107.19 50.585 2.5184-3.7798 2.5184 3.7798", MG, NS); var gc = P(GG, "m109.7 77.043-2.5184 3.7798 2.5184 3.7798 2.5184-3.7798z", MG, NS); P(LS, "m115.52 80.067v1.5119h-8.9706v-1.5119z", nil, 0, YE);
    # --- roll scale
    P(R, "m105.64 62.887 1.5716-0.8008m-1.5716-0.78293 1.5716-0.8008M32.064 61.303l-1.5716-0.8008m1.5716 2.3845-1.5716-0.8008", GR, SS);
    foreach (var s; ["m98.645 51.067 2.8492-2.8509","m39.168 51.067-2.8492-2.8509","m90.858 44.839a42.133 42.158 0 0 0-43.904 0","m89.095 43.819 1.8313-3.1738 1.7448 1.0079-1.8313 3.1738","m84.259 41.563 0.90817-2.4967-1.8932-0.68946-0.90818 2.4966","m75.229 39.142 0.46109-2.6165 1.9841 0.35005-0.46109 2.6165","m60.6 39.492-0.46109-2.6165 1.9841-0.35005 0.46109 2.6165","m53.553 41.563-0.90818-2.4967 0.9466-0.34474 0.9466-0.34472 0.90818 2.4966","m46.973 44.827-1.8313-3.1738 1.7448-1.0079 1.8313 3.1738"]) P(R, s, WH, SS);
    P(R, "m68.906 38.650-2.5184-3.7000h5.0367l-2.5184 3.7000", YE, NS);
    # --- vertical speed
    P(R, "m151.84 131.72 4.1301-15.623v-70.556l-4.1301-15.623h-5.5404v101.8z", nil, 0, GY);
    var raG = G(R); B(raG, 151.84, 29.92, 5.5404, 101.8, GY); var raB = [];
    foreach (var q; [[1, 1500, 2000], [-1, -2000, -1500]]) { var w = G(raG); var vy = func(v) { var s = v > 0 ? 1 : -1; return 80.822 - s * (27.22 + (math.abs(v) - 1000) / 1000 * 10.1); }; var a = vy(q[2]); var b = vy(q[1]); B(w, 151.84, a, 5.5404, b - a, GR); if (q[0] > 0) B(w, 151.84, b, 5.5404, 131.72 - b, RD); else B(w, 151.84, 29.92, 5.5404, a - 29.92, RD); append(raB, w); }
    foreach (var s; ["m149.92 54.339v-1.4615h1.9151v1.4615z","m149.92 44.26v-1.4615h1.9151v1.4615z","m149.92 34.054v-1.2095h1.9151v1.2095z","m151.84 107.31h-1.9151v1.4615h1.9151z","m151.84 117.39h-1.9151v1.4615h1.9151z","m151.84 127.59h-1.9151v1.2095h1.9151z"]) P(R, s, nil, 0, WH);
    foreach (var y; [67.216,48.569,38.489,94.43,113.08,123.16]) LN(R, [149.92,y,151.7,y], WH, SS);
    foreach (var q; [[148.47,109.73,1],[148.24,119.88,2],[148.27,129.91,6],[148.5,55.32,1],[148.26,45.36,2],[148.21,35.2,6]]) T(R, q[0], q[1], "" ~ q[2], 4.5, WH, "c");
    P(R, "m145.79 80.067h6.0476v1.5119h-6.0476z", nil, 0, YE); var vsO = R.createChild("path").setColor(BK).setStrokeLineWidth(1.474).setStrokeLineCap("round"); var vsN = R.createChild("path").setColor(GR).setStrokeLineWidth(HS).setStrokeLineCap("round"); var vsT = G(R); P(vsT, "m158.4 83.011h-7.0514v-4.3989h7.0514z", nil, 0, BK); var vsV = T(vsT, 155.14, 82.555, "", 4.5, GR, "c");
    # --- heading, off tape
    P(R, "m32.138 156.23v-10.886h73.536v10.886", WH, NS); var hb = P(R, "m69.978 145.1 1.9501-5.3609h-6.0441l1.9501 5.3609", CY, NS); var hbR = T(R, 101.7, 144.35, "", 4.5, CY, "c"); var hbL = T(R, 36.42, 144.32, "", 4.5, CY, "c");
    var qfu = G(R); P(qfu, "m66.992 152.82h3.8279m-1.914-6.5471v9.4518", MG, TS); P(R, "m69.61 147.31h-1.5119v-8.0635h1.5119z", nil, 0, YE); var trk = G(R); P(trk, "m68.906 145.75-1.2592 1.7639 1.2592 1.7639 1.2592-1.7639z", BK, 1.096); P(trk, "m68.906 145.75-1.2592 1.7639 1.2592 1.7639 1.2592-1.7639z", GR, TS);
    # --- altitude, off tape
    P(R, "m 117.75,38.09 h 13.10 6.73", WH, NS); P(R, "m 117.75,123.56 h 13.10 6.73", WH, NS); var asLo = T(R, 137.75, 128.7, "", 6, CY, "r"); var flLo = T(R, 120.87, 128.72, "FL", 5, CY, "c"); var asUp = T(R, 138.23, 37.25, "", 6, CY, "r"); var flUp = T(R, 120.86, 37.13, "FL", 5, CY, "c");
    var atg = G(R); var atgF = P(atg, "m117.75 77.784h19.7v6.0476h-19.7z", nil, 0, BK); P(atg, "m122.79 83.831v6.5516h-7.0514v-8.5675l2.0147-1.0079m4.8441-3.0238v-6.5516h-6.8588v8.5675l2.0147 1.0079", CY, NS); var atgT = T(atg, 118.228, 83.067, "", 6, CY);
    var std = G(R); P(std, "m124.79 131.74h13.096v7.0556h-13.096z", YE, NS); T(std, 125.758, 137.36, "STD", 6, CY); var qn = G(R); P(qn, "m 116.83686,133.0668 h 13.93811 v 5.8933 h -13.93811 z", WH, NS); T(qn, 118.23, 138.11, "QNH", 6, WH); var qnV = T(qn, 131.6, 138.09, "", 6, CY);
    var rq = G(R); clip(rq, 130*K, 38.09*K, 138*K, 123.56*K); var rab = B(rq, 130.85, 123.56, 2.87, 90, RD);
    P(R, "m130.85 85.308h-13.13v-8.9706h13.13v-2.671h8.8647v14.313h-8.8647z", nil, 0, BK);
    var DR = G(R); clip(DR, 117.754*K, 76.337*K, 131.2*K, 85.308*K); var D2 = G(R); clip(D2, 130.85*K, 73.666*K, 139.7*K, 87.98*K); var dr = [];
    foreach (var x; [6.05, 9.7, 13.2]) { var q = G(DR, 117.754, 76.337); append(dr, [q, T(q, x - 1.1, 6.8, "", 6, GR, "c"), T(q, x - 1.1, -0.2, "", 6, GR, "c")]); }
    var tens = G(D2, 130.85, 73.666); var tn = []; for (var i = 0; i < 5; i += 1) append(tn, T(tens, 4.43, 0, "", 4.5, GR, "c"));
    P(R, "m117.75 76.337h13.096v-2.671h8.8647v14.313h-8.8647v-2.671h-13.096", YE, NS); var neg = G(R); T(neg, 121.5, 77.957, "N", 6.5, WH, "r"); T(neg, 121.5, 83.25, "E", 6.5, WH, "r"); T(neg, 121.5, 88.49, "G", 6.5, WH, "r");
    var gpG = G(R); var gpO = []; foreach (var q; [[-0.5, 0], [0.5, 0], [0, -0.5], [0, 0.5]]) append(gpO, T(gpG, 69 + q[0], 100 + q[1], "", 8, BK, "c")); var gpT = T(gpG, 69, 100, "", 8, RD, "c"); var rpG = G(R); var rpO = [[], []]; foreach (var q; [[-0.5, 0, BK], [0.5, 0, BK], [0, -0.5, BK], [0, 0.5, BK], [0, 0, RD]]) { append(rpO[0], T(rpG, 69 + q[0], 70.25 + q[1], "", 7, q[2], "c")); append(rpO[1], T(rpG, 69 + q[0], 78 + q[1], "", 7, q[2], "c")); } var rpT = ""; var rp0 = 0;
    # --- flight mode annunciator
    foreach (var x; [33.117, 66.241, 102.52, 133.72]) LN(R, [x, 0.337, x, 21.2], GY, NS);
    var man = G(R); var manB = P(man, "m25.114 1.8143v13.506h-16.952v-13.506z", WH, NS); T(man, 17.05, 7.128, "MAN", 6, WH, "c"); var manT = T(man, 16.87, 14.35, "", 6, WH, "c");
    var F = { a1: T(R, 16.78, 7.128, "", 6, GR, "c"), a2: T(R, 16.78, 14.33, "", 5.4, CY, "c"), a3: T(R, 16.99, 21.64, "", 6, WH, "c"), b1: T(R, 49.92, 7.104, "", 6, GR, "c"), b2: T(R, 49.92, 13.63, "", 5.4, CY, "c"), c1: T(R, 84.86, 6.987, "", 6, GR, "c"), c2: T(R, 84.23, 13.63, "", 5.4, CY, "c"), d1: T(R, 118.46, 7.126, "", 6, WH, "c"), d2: T(R, 118.4, 14.29, "", 6, WH, "c"), e1: T(R, 145.62, 6.956, "", 6, WH, "c"), e2: T(R, 145.95, 14.418, "", 6, WH, "c"), e3: T(R, 145.76, 21.43, "", 6, WH, "c") };
    # --- lower area: memos, slats / flaps, gear, trims
    P(R, "M 2.1 157.7 h 154.4 M 67 158 v 51.8", WH, TS); var memo = [T(R, 4, 165, "", 5.4, GR), T(R, 4, 171.1, "", 5.4, GR), T(R, 4, 177.2, "", 5.4, GR)]; var lims = [T(R, 70, 165, "", 5.4, CY), T(R, 70, 171.1, "", 5.4, CY)];
    var flT = T(R, 23.7, 202.3, "", 6, GR, "c"); var flB = P(R, "M 15.4 196.8 v 6.2 h 16.2 v -6.2 z", CY, NS); var SL = G(R); var sd = []; foreach (var q; [[14.1,194.5],[9.6,195.4],[5,196.4]]) append(sd, CIR(SL, q[0], q[1], 0.8, WH, NS)); T(SL, 3.8, 191.1, "S", 5, WH);
    var fd = []; foreach (var q; ["M 32.3 193.7 v 1.7 h 1.9 z","M 39.9 196.8 v 1.7 h 1.9 z","M 47.3 199.9 v 1.7 h 1.9 z","M 54.7 203 v 1.7 h 1.9 z","M 62.1 206.1 v 1.7 h 1.9 z"]) append(fd, P(SL, q, WH, NS, WH)); T(SL, 47.2, 210.8, "F", 5, WH);
    var slP = R.createChild("path").setStrokeLineWidth(NS); var fpP = R.createChild("path").setStrokeLineWidth(NS); P(R, "M 15.2 195.5 h 12.4 l 4.1 0.2 l -0.1 -2.6 l -4 -0.9 l -2 -0.3 l -3 -0.1 l -3.5 0.1 l -3.8 0.8 z", WH, NS);
    var SP = G(R); var spo = ROT(SP, 23.3, 191.8); P(spo[1], "M 23.3 191.8 l 3 0.2 l 4.5 0.8", GR, NS); P(SP, "M 25.8 186.8 l 1 -1.8 M 28.4 189.2 l 1.8 -1", WH, NS);
    var gear = P(R, "M 18.4 204.3 h 10 l -5 5.5 z M 20.9 204.3 v 2.6 M 23.4 204.3 v 5.5 M 25.9 204.3 v 2.6", GR, NS);
    var RT = G(R); T(RT, 41.2, 184.7, "RUD TRIM", 4.5, WH); P(RT, "M 41 186 h 23 v 3.5 h -23 z M 52.5 186 v 3.5", WH, 0.4); var rtP = P(RT, "M 52.5 186.25 l 1.5 1.5 l -1.5 1.5 l -1.5 -1.5 z", CY, 0.3, CY); var rtT = T(RT, 41.2, 194.5, "", 4.5, CY); T(RT, 57.5, 194.5, "°", 4.5, CY);
    # take-off trim wheel (pixels)
    K = 1; var PT = G(d.root, 326, 765); PT.createChild("image").setFile(getprop("/sim/aircraft-dir") ~ "/Models/du/trim.png").setSize(100, 257).setTranslation(254, 0);
    T(PT, 2, 138, "T.O THS", 21.7, WH); T(PT, 110, 138, "FOR", 21.7, WH); var ptV = T(PT, 162, 140, "", 26.6, GR); T(PT, 232, 140, "%", 21.7, CY); var cgG = G(PT); B(cgG, 360, 117, 71, 30, nil, MG, 2); var cgT = T(cgG, 362, 140, "", 21.7, MG); T(cgG, 416, 140, "%", 21.7, CY);
    var wr = G(PT); clip(wr, 645, 788, 660, 995); var wrg = G(wr); for (var i = -1; i < 8; i += 1) { B(wrg, 320, i * 37.5, 14, 15.6, [0.333,0.373,0.447]); B(wrg, 320, i * 37.5 + 15.6, 14, 21.9, WH); }
    var wl = G(PT); clip(wl, 602, 788, 632, 995); var wlg = G(wl); B(wlg, 0, 0, 28, 414, [0.333,0.373,0.447]); B(wlg, 2, 103.5, 25, 207, nil, WH, 2); B(wlg, 3, 175.95, 23, 103.5, nil, GR, 4); var opt = G(wlg); B(opt, 6, -25.9, 16, 25.9, nil, MG, 4); B(opt, 6, 0, 16, 25.9, nil, MG, 4);
    foreach (var q; [[276,30],[319,16]]) for (var i = 0; i < 7; i += 1) foreach (var y; [23 + i * 3, 227 - i * 3]) B(PT, q[0], y, q[1], 3, [0, 0, 0, 0.95 - i * 0.14]);
    P(PT, "M265,115 v23 l12,-11.5 z", nil, 0, GR); B(PT, 277, 118, 28, 4, [0.47,0.6,0.69]); B(PT, 277, 130, 28, 4, [0.47,0.6,0.69]); B(PT, 318, 113, 2, 25, [0.5,0.6,0.65]); B(PT, 334, 113, 2, 25, [0.5,0.6,0.65]);

    var lastV = nil; var tr = 0; var KT = 1;
    d.upd = func(dt) {
        var ias = math.max(30, g("/instrumentation/airspeed-indicator/indicated-speed-kt")); var altv = g("/instrumentation/altimeter/indicated-altitude-ft"); var roll = g("/orientation/roll-deg"); var pitch = g("/orientation/pitch-deg"); var hdg = g("/orientation/heading-magnetic-deg"); var agl = g("/sim/model/a380x/ra-ft"); var vs = g("/velocities/vertical-speed-fps") * 60; var gnd = g("/gear/gear[1]/wow"); var gs = g("/velocities/groundspeed-kt");
        var gd = g("/position/altitude-agl-ft") < 2500 ? agl : 9999; var ap = g("/autopilot/locks/altitude", ""); var hm = g("/autopilot/locks/heading", ""); var sm = g("/autopilot/locks/speed", ""); var tsp = g("/autopilot/settings/target-speed-kt"); var ta = g("/autopilot/settings/target-altitude-ft"); var on = g("/fdm/jsbsim/fbw/ap-on"); var bugH = norm180(g("/autopilot/settings/heading-bug-deg") - hdg);
        # horizon
        var ho = hzOffset(pitch); ro[0].setRotation(-roll * D2R); PI.setTranslation(0, ho); var vo = math.abs(roll) > 60 ? math.max(0, 41 - 35.87 / math.sin(math.abs(roll) * D2R)) : 0; tri.setTranslation(0, vo);
        slip.setTranslation(gs < 60 ? 0 : clampv(-g("/fdm/jsbsim/aero/beta-deg") * 1.5, -15, 15), 0); rg.setTranslation(0, clampv(hzOffset(pitch + 0.1 * gd) - 31.563, -63.093, 0));
        var yh = clampv(ho, -31.563, 31.563); ht.setTranslation(-(hdg - math.round(hdg / 10) * 10) * 1.5, yh); if (sv(hhb, math.abs(bugH) < 30)) hhb.setTranslation(bugH * 1.5, yh);
        if (sv(ra, gd < 2500)) { ra.setTranslation(69.2, 121.5 - vo); st(ra, sprintf("%d", gd < 5 ? math.max(0, math.round(gd)) : (gd <= 50 ? math.round(gd, 5) : math.round(gd, 10)))); sc(ra, gd > 400 ? GR : AM); }
        var vv = getprop(EF(sd_, "vv")) and gs > 50; if (sv(bird, vv)) { var da_ = clampv(norm180(g("/orientation/track-magnetic-deg") - hdg), -21, 21); var fp_ = math.atan2(vs / 60, gs * 1.688) * R2D; var dx = da_ * 1.5; var dy = clampv(ho - hzOffset(fp_), -40, 40); var cr = math.cos(roll * D2R); var sr = math.sin(-roll * D2R); bird.setTranslation(dx * cr - dy * sr, dx * sr + dy * cr); } if (!getprop(MX ~ "fd")) on = 0; if (sv(fdp, on)) fdp.setTranslation(0, -clampv((g("/fdm/jsbsim/fbw/ap-vs-cmd-fps") - vs / 60) * 0.5, -20, 20)); if (sv(fdr, on)) fdr.setTranslation(clampv((g("/fdm/jsbsim/fbw/ap-bank-cmd-deg") - roll) * 0.6, -20, 20), 0);
        if (sv(stk, gnd and gs < 60 and g("/engines/engine[1]/running"))) stkc.setTranslation(clampv(g("/controls/flight/aileron") * 20, -20, 20) * 1.478, clampv(g("/controls/flight/elevator") * 16, -16, 16) * 1.375);
        # heading
        var hc = math.round(hdg / 10) * 10; HT.setTranslation(-(hdg - hc) * 1.511, 0);
        for (var i = 0; i < 9; i += 1) { var k = math.mod(hc / 10 + i - 4 + 72, 36); var big = math.mod(k, 3) == 0; st(hi[i][0], big ? sprintf("%d", k) : ""); st(hi[i][1], big ? "" : sprintf("%d", k)); }
        if (sv(hb, math.abs(bugH) < 24)) hb.setTranslation(bugH * 1.511, 0); var bt = sprintf("%03d", math.mod(g("/autopilot/settings/heading-bug-deg") + 360, 360)); st(hbR, bugH >= 24 ? bt : ""); st(hbL, bugH <= -24 ? bt : "");
        var tk = norm180(g("/orientation/track-magnetic-deg") - hdg); if (sv(trk, gs > 30 and math.abs(tk) < 24)) trk.setTranslation(tk * 1.511, 0);
        # speed
        ST.setTranslation(0, ias); var b = int((ias - 42) / 10) + 1; for (var i = 0; i < 10; i += 1) { var k = (b + i) * 10; if (sv(si[i].g, k >= 30 and k < ias + 44)) { si[i].g.setTranslation(0, -k); st(si[i].t, math.mod(k, 20) == 0 ? sprintf("%03d", k) : ""); } } sv(spLow, ias > 72);
        if (lastV == nil) lastV = ias; if (dt > 0) tr += (clampv((ias - lastV) / dt * 10, -60, 60) - tr) * 0.05; lastV = ias; if (sv(trd, math.abs(tr) > 2 and ias > 40)) { var y = 80.823 - tr; var s = tr > 0 ? 1 : -1; trd.setData([2,4,2,4,2,4], [15.455,80.823,15.455,y, 15.455,y,14.202,y+s*2.46, 15.455,y,16.708,y+s*2.46]); }
        var set = func(e, v, vis) { if (sv(e, vis and math.abs(v - ias) < 47)) e.setTranslation(0, -v); }; var S = "/sim/model/a380x/"; var c = confIdx(); var v2 = g(S ~ "v2");
        set(bug.v1, v2 - 8, gnd); set(bug.vr, v2 - 4, gnd); st(v1t, gnd and v2 - 8 > ias + 42 ? sprintf("%d", v2 - 8) : ""); set(bug.gd, g(S ~ "vgd"), !gnd and c == 0); set(bug.s, g(S ~ "vs-ret"), !gnd and (c == 1 or c == 2)); set(bug.f, g(S ~ "vf-ret"), !gnd and (c == 3 or c == 4)); set(bug.vfe, g(S ~ "vfe-next"), !gnd and altv < 20000 and c < 5); set(bug.prot, g(S ~ "vmax", 340) + 10, 1);
        if (sv(vmaxB, g(S ~ "vmax", 340) - ias < 45)) vmaxB.setTranslation(0, ias - g(S ~ "vmax", 340)); var vls = g(S ~ "vls"); var vm = vls / 1.23; var ok = !gnd and ias - vls < 45; if (sv(protB, ok)) protB.setTranslation(0, ias - vm * 1.1); if (sv(alim, ok)) alim.setTranslation(0, ias - vm * 1.02);
        if (sv(vlsP, ok)) { var y = ias - vls + 80.818; vlsP.setData([2,7,9], [19.031, y, 1.9748, vls - vm * 1.1]); }
        var dv = tsp - ias; var tx = sprintf("%03d", tsp); if (sv(tsB, tsp > 0 and math.abs(dv) < 42.7)) tsB.setTranslation(0, -dv); st(tsUp, dv >= 42.7 ? tx : ""); st(tsLo, tsp > 0 and dv <= -42.7 ? tx : ""); var m = g("/velocities/mach"); st(mach, m > 0.5 ? sprintf(".%03d", m * 1000) : "");
        # altitude
        AT.setTranslation(0, altv * 0.075); var b = math.floor((altv - 600) / 100); for (var i = 0; i < 13; i += 1) { var k = (b + i) * 100; ai[i].g.setTranslation(0, -k * 0.075); var f = math.mod(k, 500) == 0; sv(ai[i].c, f); st(ai[i].t, f ? sprintf("%03d", math.abs(k) / 100) : ""); }
        var a = math.abs(altv); var tv = math.fmod(a, 100); var h = math.mod(int(a / 100), 10); var t = math.mod(int(a / 1000), 10); var tt = int(a / 10000); var ph = tv > 80 ? tv / 20 - 4 : 0; var pt = h == 9 ? ph : 0; var ptt = t == 9 ? pt : 0;
        dr[0][0].setTranslation(117.754, 76.337 + ptt * 7); st(dr[0][1], tt > 0 ? sprintf("%d", tt) : ""); st(dr[0][2], sprintf("%d", tt + 1)); dr[1][0].setTranslation(117.754, 76.337 + pt * 7); st(dr[1][1], tt > 0 or t > 0 ? sprintf("%d", t) : ""); st(dr[1][2], sprintf("%d", math.mod(t + 1, 10))); dr[2][0].setTranslation(117.754, 76.337 + ph * 7); st(dr[2][1], sprintf("%d", h)); st(dr[2][2], sprintf("%d", math.mod(h + 1, 10)));
        var tb = int(tv / 20); for (var i = 0; i < 5; i += 1) { var k = (tb + 2 - i) * 20; tn[i].setTranslation(4.43, 8.9133 - (k - tv) / 20 * 4.7); st(tn[i], sprintf("%02d", math.mod(k + 100, 100))); } sv(neg, altv < -10);
        var da = ta - altv; var fl = g("/instrumentation/altimeter/setting-hpa", 1013) == 1013.25 and ta >= 5000; var tx = fl ? sprintf("%d", ta / 100) : sprintf("%5d", ta); st(asUp, da > 570 ? tx : ""); sv(flUp, da > 570 and fl); st(asLo, da < -570 ? tx : ""); sv(flLo, da < -570 and fl); if (sv(atg, math.abs(da) <= 570)) { atg.setTranslation(0, -da * 0.075); st(atgT, fl ? sprintf("FL%03d", ta / 100) : sprintf("%5d", ta)); }
        var q = g("/instrumentation/altimeter/setting-hpa", 1013); var isStd = math.abs(q - 1013.25) < 0.01 and altv > 5000; sv(std, isStd); sv(qn, !isStd); st(qnV, sprintf("%d", math.round(q))); if (sv(rab, gd < 570)) rab.setTranslation(0, -42.7 + gd * 0.075);
        # vertical speed
        var ta_ = g(MX ~ "tcas-ra"); if (sv(raG, ta_ != 0)) { raB[0].setVisible(ta_ > 0); raB[1].setVisible(ta_ < 0); } var rw_ = BT.warn != "" ? BT.warn : (BT.ahead ? "RWY AHEAD" : ""); var re = g("/sim/time/elapsed-sec"); if (rw_ != rpT) { rpT = rw_; rp0 = re; foreach (var o; rpO[0]) st(o, rw_); foreach (var o; rpO[1]) st(o, rw_ == "MAX BRAKING" ? "MAX REVERSE" : ""); sc(rpO[0][4], rw_ == "RWY AHEAD" ? YE : (find("IF WET", rw_) == 0 ? AM : RD)); } sv(rpG, rw_ != "" and (re - rp0 > 9 or math.mod(re, 1) < 0.6)); var gt = GP.txt; var ge = g("/sim/time/elapsed-sec") - GP.t0; if (sv(gpG, gt != "" and (ge > 9 or math.mod(ge, 1) < 0.6))) { foreach (var o; gpO) st(o, gt); st(gpT, gt); sc(gpT, gt == "PULL UP" ? RD : AM); }
        var s = vs > 0 ? 1 : -1; var av = math.min(math.abs(vs), 6000); var yo = av < 1000 ? vs / 1000 * -27.22 : (av < 2000 ? (av - 1000) / 1000 * -10.1 * s - s * 27.22 : (av - 2000) / 4000 * -10.1 * s - s * 37.32);
        var dat = [157.74, 80.822 + 5/12 * yo, -7, 7/12 * yo]; vsO.setData([2,5], dat); vsN.setData([2,5], dat); var vc = math.abs(vs) > 6000 or (gd < 2500 and gd > 1000 and vs < -2000) or (gd <= 1000 and gd > 5 and vs < -1200) ? AM : GR; sc(vsN, vc); if (sv(vsT, math.abs(vs) >= 200)) { vsT.setTranslation(0, yo - s * 2.4); st(vsV, sprintf("%02d", math.round(math.abs(vs) / 100))); sc(vsV, vc); }
        # ILS
        var N = "/instrumentation/nav[0]/"; var il = getprop(EF(sd_, "ls")) and g(N ~ "nav-loc") and g(N ~ "in-range"); if (sv(LS, il)) { st(lid, g(N ~ "nav-id", "")); st(lfr, sprintf("%.2f", g(N ~ "frequencies/selected-mhz"))); var dm = g("/instrumentation/dme/in-range") ? g("/instrumentation/dme/indicated-distance-nm") : g(N ~ "nav-distance") / 1852; st(ldi, sprintf(dm < 20 ? "%.1f" : "%d", dm)); lnm.setTranslation(dm < 20 and dm >= 10 ? 18.4 : 14.4, 155.226);
            var x = g(N ~ "heading-needle-deflection-norm"); sv(lr, x >= 1); sv(ll, x <= -1); if (sv(lc, math.abs(x) < 1)) lc.setTranslation(x * 30.22, 0); if (sv(GG, g(N ~ "gs-in-range"))) { var y = g(N ~ "gs-needle-deflection-norm"); sv(gu, y >= 1); sv(gl, y <= -1); if (sv(gc, math.abs(y) < 1)) gc.setTranslation(0, -y * 30.24); }
            var dc = norm180(g(N ~ "radials/target-radial-deg") - hdg - (g(N ~ "radials/target-radial-deg") == g(N ~ "radials/selected-deg") ? 0 : 0)); } else var dc = 99; if (sv(qfu, il and math.abs(dc) < 24)) qfu.setTranslation(dc * 1.511, 0);
        # mode annunciator
        var th = g("/controls/engines/engine[0]/throttle"); var at = sm == "speed-with-throttle"; var bk = g(MX ~ "autobrk"); var ba = g(MX ~ "autobrk-act"); var fxm = TH.act and th > 0.85 and th < 0.97; if (sv(man, (!at and th > 0.85 or fxm) and !ba)) { st(manT, th > 0.96 ? "TOGA" : (TH.act ? (TH.lim[2] != nil ? sprintf("FLX %d", TH.lim[2]) : TH.lim[0]) : "MCT")); if (man["_w"] != (TH.lim[2] != nil)) { man._w = TH.lim[2] != nil; var W_ = man._w ? 23.5 : 16.952; manB.setData([2, 4, 4, 4, 0], [17.05 + W_ / 2, 1.8143, 17.05 + W_ / 2, 15.32, 17.05 - W_ / 2, 15.32, 17.05 - W_ / 2, 1.8143]); } } var vm = g("/sim/model/a380x/vmode", ""); st(F.a1, at ? (g("/sim/model/a380x/thr-mode") == 1 ? "THR CLB" : (g("/sim/model/a380x/thr-mode") == 2 or (vm == "DES" and th < 0.03) ? "THR IDLE" : (m > 0.7 ? "MACH" : "SPEED"))) : ""); var bt_ = ["", "BTV", "BRK LO", "BRK 2", "BRK 3", "BRK HI", "BRK RTO"][clampv(bk, 0, 6)]; if (ba and bk != 6) st(F.a1, bt_); st(F.a3, bk == 6 or (bk and !ba) ? bt_ : ""); sc(F.a3, ba ? GR : CY);
        st(F.b1, ap == "altitude-hold" ? (g("/sim/model/a380x/alt-cst") ? "ALT CST" : (math.abs(da) < 40 ? (g("/sim/model/a380x/phase") == 3 ? "ALT CRZ" : "ALT") : (math.abs(da) < 300 and vm != "ALT" ? "ALT*" : vm))) : (ap == "vertical-speed-hold" ? sprintf("V/S%+5d", g("/autopilot/settings/vertical-speed-fpm")) : (ap == "gs1-hold" ? "G/S" : "")));
        st(F.b2, a380x.gsArm ? "G/S" : (ap == "vertical-speed-hold" or (ap == "altitude-hold" and math.abs(da) >= 300) ? "ALT" : "")); st(F.c1, hm == "dg-heading-hold" ? "HDG" : (hm == "true-heading-hold" ? "NAV" : (hm == "nav1-hold" ? "LOC" : (RLO.on ? "ROLL OUT" : ""))));
        var land = ap == "gs1-hold" and hm == "nav1-hold"; st(F.d1, land ? "CAT3" : ""); st(F.d2, land ? "DUAL" : ""); st(F.e1, g("/fdm/jsbsim/fbw/ap-on") or RLO.on ? "AP1" : ""); st(F.e2, getprop(MX ~ "fd") ? "1 FD 2" : ""); st(F.e3, at ? "A/THR" : "");
        # lower area
        for (var i = 0; i < 3; i += 1) fwLine(memo[i], LVX["A32NX_PFD_MEMO_LINE_" ~ (i + 1)]);
        forindex (var i; lims) fwLine(lims[i], LVX["A32NX_PFD_LIMITATIONS_LINE_" ~ (i + 1)], 1); var fp = g("/fdm/jsbsim/fcs/flap-pos-norm") * 5; var mov = math.abs(fp - c) > 0.1; var clean = fp < 0.05 and c == 0; sv(flB, mov); st(flT, clean ? "" : CONF[c]); sc(flT, mov ? CY : GR); sv(SL, !clean);
        var ds = c == 0 ? 0 : (c < 4 ? 1 : 2); for (var i = 0; i < 3; i += 1) { var k = i == ds; if (i == 0) sv(sd[0], k); sd[i].setColor(k ? CY : WH); sd[i].setColorFill(k ? CY : [0,0,0,0]); } var df = c < 2 ? 0 : c - 1; for (var i = 0; i < 5; i += 1) { var k = i == df; if (i == 0) sv(fd[0], k); fd[i].setColor(k ? CY : WH); fd[i].setColorFill(k ? CY : WH); }
        var col = clean ? WH : GR; var v = lerp([0,13,13,13,23.7,23.7,23.7], fp); var x = 15.2 - 0.43 * v; var y = 195.3 + 0.09 * v; slP.setData([2,4,21,5,0], [15.2,195.4,x,y, 0.2,0.2,0,-1.3,-1.9, 1.4,-0.7]).setColor(col); var v = lerp([0,0,9.3,17.8,26.3,34.8,34.8], fp); var x = 31.8 + 0.87 * v; var y = 193.1 + 0.365 * v; fpP.setData([2,4,9,7,0], [31.8,193.1,x,y, 2.6, 3.9]).setColor(col);
        var sb = g("/fdm/jsbsim/fcs/speedbrake-pos-norm"); if (sv(SP, sb > 0.02 or g("/controls/flight/speedbrake") > 0.02)) spo[0].setRotation(-sb * 58 * D2R); var dn = 1; for (var i = 0; i < 5; i += 1) if (g("/gear/gear[" ~ i ~ "]/position-norm") < 0.99) dn = 0; sv(gear, dn);
        var rt = g("/controls/flight/rudder-trim") * 25; if (sv(RT, math.abs(rt) > 0.3)) { rtP.setTranslation(clampv(rt * 0.5, -11, 11), 0); st(rtT, sprintf("%s%5.1f", rt > 0 ? "R" : "L", math.abs(rt))); }
        if (sv(PT, gnd and gs < 30 and g("/engines/engine[1]/running"))) { var tm = clampv(-g("/fdm/jsbsim/fbw/ths-state"), -2, 10); var cg = g(S ~ "cg-mac"); st(ptV, sprintf("%.1f", trimToCg(tm))); st(cgT, sprintf("%.1f", cg)); var o = cgToTrim(cg); cgG.setTranslation(0, clampv((tm - o) * 17.25 - 5, -100, 95)); wlg.setTranslation(276, -(10 - tm) * 17.25 + 23); opt.setTranslation(0, (10 - o) * 17.25 + 103.5); wrg.setTranslation(0, math.fmod((tm + 5) * 140 / 4, 37.5)); }
    };
};

# ============================== ND (arc) + vertical display ==============================
var makeND = func(obj, side) {
    var d = DU.new(obj, 768, 1024, 0.1, nil, 1, 1); var R = d.root; var cx = 384; var cy = 620; var rad = 492; var WXG = makeWxr(R);
    var TG = G(R); clip(TG, 0, 60, 768, 768); var tR = ROT(TG, cx, cy); var tP = []; foreach (var c; [[0.75,0,0,0.75],[0.8,0.45,0,0.6],[0.45,0.28,0,0.55],[0,0.42,0,0.5]]) append(tP, tR[1].createChild("path").setColorFill(c)); var map = G(R); clip(map, 0, 60, 768, 768); var AG = G(R); var RS = G(R); var PL = G(R); var route = map.createChild("path").setStrokeLineWidth(1.75).setColor(GR); var actl = map.createChild("path").setStrokeLineWidth(1.75).setColor(WH); var wps = []; for (var i = 0; i < 30; i += 1) append(wps, { s: LN(map, [0,-6.4,6.4,0,0,6.4,-6.4,0,0,-6.4], GR, 1.75), t: T(map, 0, 0, "", 21, GR) });
    var cst = []; for (var i = 0; i < 30; i += 1) append(cst, T(map, 0, 0, "", 19, MG)); var OSH = { wpt: "M0,-9 L8,6 L-8,6 Z", ndb: "M0,-10 L9,7 L-9,7 Z M0,-4 L0,1", vord: "M-12,0 h24 M0,-12 v24 M-7,0 a7,7 0 1 0 14,0 a7,7 0 1 0 -14,0", arpt: "M-13,0 h26 M0,-13 v26 M-9.2,-9.2 l18.4,18.4 M9.2,-9.2 l-18.4,18.4" }; foreach (var k; keys(OSH)) OSH[k] = parse(OSH[k]); var aps = []; for (var i = 0; i < 40; i += 1) append(aps, { s: P(map, "", MG, 1.75), t: T(map, 0, 0, "", 20, MG), k: "" });
    var tf = []; for (var i = 0; i < 24; i += 1) { var q = G(map); append(tf, { g: q, p: P(q, "M0,-11 L11,0 L0,11 L-11,0 Z", WH, 2), t: T(q, 0, 0, "", 19, WH, "c"), a: P(q, "M17,-9 v18 m-4,-5 l4,5 l4,-5", WH, 2), l: -1 }); }
    P(AG, "M0,0 L0,312 A492,492 0 0 1 768,312 L768,0 z", nil, 0, BK); P(AG, "M0,625 L122,625 L174,683 L174,768 L0,768 z", nil, 0, BK); P(AG, "M768,562 L648,562 L591,625 L591,768 L768,768 z", nil, 0, BK); B(R, 0, 768, 768, 256, BK);
    var rose = ROT(AG, cx, cy); CIR(rose[1], cx, cy, rad, WH, 2); clip(rose[1], 0, 0, 768, 700);
    for (var a = 0; a < 72; a += 1) { var r = ROT(rose[1], cx, cy); r[0].setRotation(a * 5 * D2R); var t10 = math.mod(a, 2) == 0; LN(r[1], [cx, 128, cx, t10 ? 99 : 113], WH, 2); if (t10) T(r[1], cx, 91, sprintf("%d", a / 2), math.mod(a, 6) == 0 ? 34 : 22, WH, "c"); }
    B(AG, 0, 700, 60, 70, BK);
    ARC(AG, cx, cy, 369, -98, 98, WH, 2).setStrokeDashArray([15, 10.5]); ARC(AG, cx, cy, 246, -82, 83, WH, 2).setStrokeDashArray([15, 10]); ARC(AG, cx, cy, 123, -91, 97, WH, 2).setStrokeDashArray([15, 10]);
    var rt = [[T(AG, 58, 482, "", 22.5, CY), 0.75], [T(AG, 709, 482, "", 22.5, CY, "r"), 0.75], [T(AG, 175, 528, "", 22.5, CY), 0.5], [T(AG, 592, 528, "", 22.5, CY, "r"), 0.5]];
    var hb = ROT(AG, cx, cy); P(hb[1], "M382,126 L370,99 L398,99 L386,126", CY, 3); var ht = ROT(AG, cx, cy); var htT = T(ht[1], cx, 60, "", 22, CY, "c");
    var tl = ROT(AG, cx, cy); LN(tl[1], [cx,149,cx,620], GR, 2.5); var tb = ROT(AG, cx, cy); P(tb[1], "M384,128 L378,138 L384,148 L390,138 L384,128", GR, 3);
    P(AG, "M 343,620 h 82 m -41,-29.5 v 70.25 m -11.5,-9.75 h 23.5", BK, 8); P(AG, "M 343,620 h 82 m -41,-29.5 v 70.25 m -11.5,-9.75 h 23.5", YE, 5); LN(AG, [cx,108,cx,148], BK, 5.5); LN(AG, [cx,108,cx,148], YE, 5);
    # rose (ROSE LS / VOR / NAV) and PLAN: radius 250 around the middle of the map
    var rr = ROT(RS, cx, 384); CIR(rr[1], cx, 384, 250, WH, 2); for (var a = 0; a < 72; a += 1) { var r = ROT(rr[1], cx, 384); r[0].setRotation(a * 5 * D2R); var t10 = math.mod(a, 2) == 0; LN(r[1], [cx, 134, cx, t10 ? 119 : 126], WH, 2); if (math.mod(a, 6) == 0) T(r[1], cx, 113, sprintf("%d", a / 2), 26, WH, "c"); }
    CIR(RS, cx, 384, 125, WH, 2).setStrokeDashArray([15, 10]); for (var a = 45; a < 360; a += 45) { var r = ROT(RS, cx, 384); r[0].setRotation(a * D2R); LN(r[1], [cx,134,cx,122], WH, 2.5); } var rl = [T(RS, 291, 473, "", 22.5, CY), T(RS, 203, 562, "", 22.5, CY)]; var rhb = ROT(RS, cx, 384); P(rhb[1], "M382,134 L370,107 L398,107 L386,134", CY, 3); var rtb = ROT(RS, cx, 384); P(rtb[1], "M384,134 L378,144 L384,154 L390,144 L384,134", GR, 3);
    P(RS, "M 343,384 h 82 m -41,-29.5 v 70.25 m -11.5,-9.75 h 23.5", BK, 8); P(RS, "M 343,384 h 82 m -41,-29.5 v 70.25 m -11.5,-9.75 h 23.5", YE, 5); LN(RS, [cx,118,cx,152], YE, 5); var cd = ROT(RS, cx, 384); LN(cd[1], [cx,144,cx,264], CY, 4); LN(cd[1], [cx,504,cx,624], CY, 4); LN(cd[1], [cx - 16,180,cx + 16,180], CY, 4); foreach (var x; [-100, -50, 50, 100]) CIR(cd[1], cx + x, 384, 5, WH, 2); var cdi = LN(cd[1], [cx,270,cx,498], CY, 4); var rgs = G(RS); foreach (var y; [-100, -50, 50, 100]) CIR(rgs, 740, 384 + y, 5, WH, 2); var rgd = P(rgs, "M728,384 l12,-9 l12,9 l-12,9 z", MG, 3); LN(rgs, [724,384,756,384], YE, 4);
    CIR(PL, cx, 384, 250, WH, 2); CIR(PL, cx, 384, 125, WH, 2).setStrokeDashArray([15, 10]); foreach (var q; [["N",384,160],["S",384,626],["W",146,392],["E",622,392]]) T(PL, q[1], q[2], q[0], 26, WH, "c"); foreach (var a; [0, 90, 180, 270]) { var r = ROT(PL, cx, 384); r[0].setRotation(a * D2R); P(r[1], "M384,134 l-7,12 h14 z", WH, 2, WH); } var pll = [T(PL, 291, 473, "", 22.5, CY), T(PL, 203, 562, "", 22.5, CY)]; var plp = G(map); P(plp, "M-21,0 h42 M0,-15 v36 M-6,16 h12", YE, 5); var lsT = [T(R, 762, 25, "", 25, WH, "r"), T(R, 762, 57, "", 25, MG, "r"), T(R, 762, 89, "", 25, MG, "r")];
    T(R, 2, 25, "GS", 22.5, WH); var gsT = T(R, 91, 25, "", 27.5, GR, "r"); T(R, 97, 25, "TAS", 22.5, WH); var tas = T(R, 203, 25, "", 27.5, GR, "r"); var wdD = T(R, 48, 58, "", 25, GR, "r"); T(R, 54, 57, "/", 22.5, WH); var wdS = T(R, 73, 58, "", 25, GR); var wa = G(R, 26, 83).createChild("group"); P(wa, "M 0 15 v -30 m -6.5 12 l 6.5 -12 l 6.5 12", GR, 2.5);
    var TW = G(R); var wn = T(TW, 560, 25, "", 27.5, WH); var wb = T(TW, 747, 25, "", 27.5, GR, "r"); T(TW, 763, 27, "°", 27.5, CY, "r"); var wd = T(TW, 729, 57, "", 27.5, GR, "r"); T(TW, 762, 57, "NM", 22.5, CY, "r"); var we = T(TW, 762, 91, "", 27.5, GR, "r"); var ap = T(R, 384, 25, "", 27.5, GR, "c");
    var nv = []; foreach (var i; [0, 1]) { var q = G(R); P(q, i == 0 ? "M25,675 L25,680 L37,696 L13,696 L25,680 M25,696 L25,719" : "M749,719 L749,696 L755,696 L743,680 L731,696 L737,696 L737,719 M743,680 L743,675", WH, 2.5); var x = i == 0 ? 48 : 640; T(q, x, 692, "VOR" ~ (i + 1), 22.5, WH); append(nv, [q, T(q, x, 721, "", 22.5, GR), T(q, x, 751, "", 22.5, GR), T(q, x + 54, 751, "NM", 20, CY)]); }
    # --- vertical display: x 150..690, y 800..1000
    var V = G(R); clip(V, 151, 801, 689, 1000); var vT = V.createChild("path").setColorFill([0.42,0.24,0.09]).setColor([0.55,0.33,0.13]).setStrokeLineWidth(1); var vA = V.createChild("path").setColor(CY).setStrokeLineWidth(2).setStrokeDashArray([10, 8]); var vP = V.createChild("path").setColor(GR).setStrokeLineWidth(2.5);
    foreach (var x; [150, 285, 420, 555]) LN(R, [x,800,x,1000], WH, 2).setStrokeDashArray([8, 8]); LN(R, [150,800,690,800,690,1000], WH, 2); LN(R, [105,800,105,1000], WH, 2); var vk = []; foreach (var x; [150,285,420,555,690]) append(vk, T(R, x, 797, "", 22.5, CY, "c"));
    var vg = G(R); clip(vg, 0, 795, 135, 1003); var va = []; for (var i = 0; i < 7; i += 1) { var q = G(vg); LN(q, [105,0,120,0], WH, 2); append(va, [q, T(q, 95, 7.5, "", 22.5, WH, "r")]); } var vSel = P(vg, "m105,17 l0,-34 l12,0 l0,12 l-6,6 l6,6 l0,12 l-12,0 z", CY, 2); var vSelT = T(R, 100, 790, "", 22, CY, "r"); var vm = LN(vg, [97,0,115,0], YE, 4);
    var pl = G(R, 152, 0); var plr = pl.createChild("group"); LN(plr, [-15,4,11,4], YE, 4); P(plr, "m-15,4 l0,-10 l10,10", YE, 3, YE);
    var VW = []; for (var k = 0; k < 3; k += 1) append(VW, V.createChild("path").setColorFill(WXC[k])); var vwx = []; var bbox = makeBtvBox(R); var wsT = T(R, 384, 740, "", 30, AM, "c"); var OA = makeOans(d, side); d.cv.addEventListener("mousedown", func(e) { if (OA.g["_v"]) OA.click(e.clientX, e.clientY); });
    var tA = 9; var near = []; var tG = 0; var tk0 = 0; var tM = nil; var tC = [[], [], [], []]; var tH = 0; var tT = 9; var terr = [];
    d.upd = func(dt) {
        var hdg = g("/orientation/heading-magnetic-deg"); var mv = g("/environment/magnetic-variation-deg"); var rng = g("/instrumentation/efis[" ~ side ~ "]/range-nm", 40); var gs = g("/velocities/groundspeed-kt"); var hm = g("/autopilot/locks/heading", "");
        rose[0].setRotation(-hdg * D2R); var bd = norm180(g("/autopilot/settings/heading-bug-deg") - hdg); if (sv(hb[0], math.abs(bd) <= 48)) hb[0].setRotation(bd * D2R); if (sv(ht[0], math.abs(bd) > 48)) { ht[0].setRotation((bd < 0 ? -38 : 38) * D2R); st(htT, sprintf("%03d", math.mod(g("/autopilot/settings/heading-bug-deg") + 360, 360))); }
        var tk = norm180(g("/orientation/track-magnetic-deg") - hdg); if (sv(tb[0], gs > 30)) tb[0].setRotation(tk * D2R); if (sv(tl[0], gs > 30 and hm != "true-heading-hold" and hm != "nav1-hold")) tl[0].setRotation(tk * D2R);
        st(gsT, sprintf("%d", gs)); var ts = g("/instrumentation/airspeed-indicator/true-speed-kt"); st(tas, ts < 60 ? "---" : sprintf("%d", ts)); var ws = g("/environment/wind-speed-kt"); var wf = g("/environment/wind-from-heading-deg"); var wok = ts >= 100; st(wdD, wok ? sprintf("%03d", wf) : "---"); st(wdS, wok ? sprintf("%02d", ws) : "---"); if (sv(wa, wok and ws > 2)) wa.setRotation((wf + 180 - hdg - mv) * D2R);
        bbox(); st(wsT, WX.ws ? "W/S AHEAD" : ""); sc(wsT, WX.ws == 2 ? RD : AM); if (sv(OA.g, gp_(EF(side, "zoom"), -1) >= 0)) { OA.upd(dt, hdg); return; }
        var md = getprop(EF(side, "mode")); var arc = md == 3; var pln = md == 4; var ros = md < 3; sv(AG, arc); sv(RS, ros); sv(PL, pln); if (ros) { rr[0].setRotation(-hdg * D2R); if (sv(rhb[0], 1)) rhb[0].setRotation(bd * D2R); if (sv(rtb[0], gs > 30)) rtb[0].setRotation(tk * D2R); st(rl[0], sprintf(rng < 20 ? "%.1f" : "%d", rng / 4)); st(rl[1], sprintf("%d", rng / 2)); } if (pln) { st(pll[0], sprintf(rng < 20 ? "%.1f" : "%d", rng / 4)); st(pll[1], sprintf("%d", rng / 2)); }
        var N0 = "/instrumentation/nav[" ~ (md == 1 ? side : 0) ~ "]/"; var cdv = md < 2; if (sv(cd[0], cdv)) { var cr = g(N0 ~ "radials/target-radial-deg"); if (!g(N0 ~ "nav-loc")) cr = g(N0 ~ "radials/selected-deg"); cd[0].setRotation((cr - (g(N0 ~ "nav-loc") ? mv : 0) - hdg) * D2R); if (sv(cdi, g(N0 ~ "in-range"))) { cdi.setTranslation(clampv(g(N0 ~ "heading-needle-deflection-norm"), -1.2, 1.2) * 100, 0); sc(cdi, md == 0 ? MG : CY); } st(lsT[0], (md == 0 ? "ILS1 " : "VOR" ~ (side + 1) ~ " ") ~ g(N0 ~ "nav-id", "")); st(lsT[1], sprintf("%.2f", g(N0 ~ "frequencies/selected-mhz"))); st(lsT[2], sprintf("CRS %03d°", math.mod(cr - (g(N0 ~ "nav-loc") ? mv : 0) + 360, 360))); } foreach (var e; lsT) sv(e, cdv); if (sv(rgs, md == 0 and g(N0 ~ "gs-in-range"))) rgd.setTranslation(0, -clampv(g(N0 ~ "gs-needle-deflection-norm"), -1.1, 1.1) * 100);
        foreach (var q; rt) { var x = rng * q[1]; st(q[0], x == int(x) ? sprintf("%d", x) : sprintf("%.1f", x)); } st(ap, hm == "nav1-hold" ? "ILS " ~ g("/instrumentation/nav[0]/nav-id", "") : "");
        var pos = geo.aircraft_position(); var own = pos; var my = arc ? cy : 384; var pp = arc ? rad / (rng * 1852) : 250 / (rng * 926); var th = pln ? 0 : hdg + mv; var xy = func(la, lo) { var c = geo.Coord.new().set_latlon(la, lo); var b = (pos.course_to(c) - th) * D2R; var s = pos.distance_to(c) * pp; return [cx + s * math.sin(b), my - s * math.cos(b), s]; };
        var fp = flightplan(); var n = fp == nil ? 0 : fp.getPlanSize(); var cur = g("/autopilot/route-manager/current-wp", -1); if (!g("/autopilot/route-manager/active")) n = 0; var k0 = math.max(0, cur); var nc = []; var pt = []; if (pln and n > 0) { var w = fp.getWP(math.min(k0, n - 1)); pos = geo.Coord.new().set_latlon(w.lat, w.lon); } var ox = [cx, my]; if (sv(plp, pln)) { ox = xy(own.lat(), own.lon()); plp.setTranslation(ox[0], ox[1]).setRotation((hdg + mv) * D2R); } var shC = getprop(EF(side, "cstr")); var nav = hm == "true-heading-hold";
        for (var i = 0; i < 30; i += 1) { var k = k0 + i; if (k >= n) { sv(wps[i].s, 0); sv(wps[i].t, 0); sv(cst[i], 0); continue; } var w = fp.getWP(k); var q = xy(w.lat, w.lon); var near_ = q[2] < 1600; if (sv(wps[i].s, near_)) wps[i].s.setTranslation(q[0], q[1]); if (sv(wps[i].t, near_)) { wps[i].t.setTranslation(q[0] + 15, q[1] + 17); st(wps[i].t, w.id); } var ct = near_ and shC ? cstrText(w) : ""; if (sv(cst[i], ct != "")) { cst[i].setTranslation(q[0] + 15, q[1] + 38); st(cst[i], ct); } var c = k == cur ? WH : GR; sc(wps[i].s, c); sc(wps[i].t, c); append(nc, size(nc) ? 4 : 2); append(pt, q[0], q[1]); }
        if (sv(route, size(nc) > 1)) route.setData(nc, pt); if (sv(actl, size(nc) > 0)) actl.setData([2,4], [ox[0], ox[1], pt[0], pt[1]]); foreach (var e; [route, actl]) if (e["_n"] != nav) { e._n = nav; e.setStrokeDashArray(nav ? [] : [15, 12]); } sc(actl, GR);
        if (sv(TW, !cdv and n > 0 and cur >= 0 and cur < n)) { var dn = g("/autopilot/route-manager/wp/dist"); st(wn, fp.getWP(cur).id); st(wb, sprintf("%03d", g("/autopilot/route-manager/wp/bearing-deg"))); st(wd, sprintf(dn < 20 ? "%.1f" : "%d", dn)); var e = g("/sim/time/utc/day-seconds") + (gs > 60 ? dn / gs * 3600 : 0); st(we, sprintf("%02d:%02d", math.mod(int(e / 3600), 24), math.mod(int(e / 60), 60))); }
        foreach (var i; [0, 1]) { var N = "/instrumentation/nav[" ~ i ~ "]/"; if (sv(nv[i][0], g(N ~ "in-range") and !g(N ~ "nav-loc"))) { st(nv[i][1], g(N ~ "nav-id", "")); st(nv[i][2], sprintf("%d", g(N ~ "nav-distance") / 1852)); } }
        # overlay symbols (WPT / VOR.D / NDB / ARPT), traffic, terrain
        var ov_ = getprop(EF(side, "ovl")); tA += dt; if (tA > 8 or ov_ != tM) { tA = 0; tM = ov_; var rq = math.min(rng, ov_ == "wpt" ? 40 : 160); near = ov_ == "" ? [] : (ov_ == "arpt" ? findAirportsWithinRange(own, rq) : findNavaidsWithinRange(own, rq, { wpt: "fix", vord: "vor", ndb: "ndb" }[ov_])); }
        for (var i = 0; i < 40; i += 1) { var e = aps[i]; var on = i < size(near); if (on) { var q = xy(near[i].lat, near[i].lon); on = q[2] > 20 and q[2] < 900; } if (sv(e.s, on)) { if (e.k != ov_) { e.k = ov_; e.s.setData(OSH[ov_][0], OSH[ov_][1]); } e.s.setTranslation(q[0], q[1]); } if (sv(e.t, on)) { e.t.setTranslation(q[0] + 13, q[1] + 18); st(e.t, near[i].id); } }
        var trf = getprop(EF(side, "traf")); for (var i = 0; i < 24; i += 1) { var e = tf[i]; var on = i < size(TRF) and !pln; if (on) { var t = TRF[i]; on = t[3] > 1 or (trf and math.abs(t[1]) < 2700); } if (on) { var q = xy(t[0].lat(), t[0].lon()); on = q[2] < 700; } if (!sv(e.g, on)) continue; e.g.setTranslation(q[0], q[1]); if (e.l != t[3]) { e.l = t[3]; e.p.setData([[2,4,4,4,0],[2,4,4,4,0],[2,18,18,0]][math.min(2, t[3])], t[3] < 2 ? [0,-11,11,0,0,11,-11,0] : [-10,0,10,10,0,10,0,10,10,0,-10,0]); var c = t[3] > 1 ? AM : WH; e.p.setColor(c); if (t[3]) e.p.setColorFill(c); else e.p.set("fill", "none"); sc(e.t, c); e.a.setColor(c); } st(e.t, sprintf("%s%02d", t[1] < 0 ? "-" : "+", math.round(math.abs(t[1]) / 100))); e.t.setTranslation(0, t[1] < 0 ? 30 : -16); if (sv(e.a, math.abs(t[2]) > 500)) e.a.setRotation(t[2] > 0 ? 180 * D2R : 0).setTranslation(t[2] > 0 ? 34 : 0, 0); }
        var ton = getprop(EF(side, "terr")) and !gpOff("TERR") and !pln; if (sv(TG, ton)) { var rm_ = math.min(rng, 40); if (tG == 0) { tk0 = th; tC = [[], [], [], []]; } var al_ = g("/position/altitude-ft"); for (var z = 0; z < 60; z += 1) { var ai_ = math.mod(tG, 24); var ri = int(tG / 24); var a0 = -66 + ai_ * 5.5; var r0 = (ri + 0.5) / 20; var c = geo.Coord.new(own).apply_course_distance(tk0 + a0 + 2.75, r0 * rm_ * 1852); var e = geo.elevation(c.lat(), c.lon()); if (e != nil) { var d_ = e * 3.2808 - al_; var low = g(MX ~ "ra-ft", 9999) < 1500; var k = low and d_ < 300 ? -1 : (d_ > 2000 ? 0 : (d_ > -250 ? 1 : (d_ > -1000 ? 2 : (d_ > -2000 ? 3 : -1)))); if (k >= 0) append(tC[k], [a0, ri / 20 * rm_, (ri + 1) / 20 * rm_]); } tG += 1; if (tG >= 480) { tG = 0; var A_ = tC; forindex (var k; tP) { var dc = []; var dp = []; foreach (var e; A_[k]) { append(dc, 2, 4, 4, 4, 0); foreach (var h; [[0, 1], [5.6, 1], [5.6, 2], [0, 2]]) { var x = e[h[1]] * 1852 * pp; append(dp, cx + x * math.sin((e[0] + h[0]) * D2R), my - x * math.cos((e[0] + h[0]) * D2R)); } } if (sv(tP[k], size(dc))) tP[k].setData(dc, dp); } tH = tk0; break; } } tR[0].setRotation(0); }
        WXG.draw(getprop(EF(side, "wx")) and !pln, own, th, rng, cx, my, pp);
        # vertical display
        var alt = g("/position/altitude-ft"); var vr = clampv(rng, 10, 160); var H = vr <= 40 ? 10000 : 24000; var lo = math.max(-500, alt - H * 0.55); lo = math.floor(lo / 500) * 500; var Y = func(a) { return 1000 - (a - lo) / H * 200; }; for (var i = 0; i < 5; i += 1) { var x = vr * i / 4; st(vk[i], x == int(x) ? sprintf("%d", x) : sprintf("%.1f", x)); }
        var step = H == 10000 ? 2000 : 5000; var b = math.ceil(lo / step); var tr = g("/instrumentation/altimeter/setting-hpa") == 1013.25 and alt > 5000; for (var i = 0; i < 7; i += 1) { var k = (b + i) * step; if (sv(va[i][0], k <= lo + H)) { va[i][0].setTranslation(0, Y(k)); st(va[i][1], tr ? sprintf("%d", k / 100) : sprintf("%d", k)); } }
        var ya = Y(alt); vm.setTranslation(0, ya); pl.setTranslation(152, ya); var fpa = gs > 40 ? math.atan2(g("/velocities/vertical-speed-fps"), gs * 1.688) : 0; var slope = math.tan(fpa) * vr * 6076 / H * 200; plr.setRotation(-math.atan2(slope, 540)); var ta = g("/autopilot/settings/target-altitude-ft"); var tin = ta >= lo and ta <= lo + H; if (sv(vSel, tin)) vSel.setTranslation(0, Y(ta)); st(vSelT, ta > lo + H ? sprintf("%d", ta) : "");
        var ye = ya - slope; var xe = 690; if (slope != 0 and tin and ((slope > 0 and ye < Y(ta)) or (slope < 0 and ye > Y(ta)))) { xe = 150 + (ya - Y(ta)) / slope * 540; ye = Y(ta); } if (sv(vP, gs > 40)) { if (xe > 170) vP.setData([2,4,4], [170, ya - slope * 20 / 540, xe, ye, 690, ye]); else vP.setData([2,4], [170, ya, 690, ya]); } if (sv(vA, tin)) vA.setData([2,4], [150, Y(ta), 690, Y(ta)]);
        tT += dt; if (tT > 1.5) { tT = 0; terr = []; var trk = g("/orientation/track-deg"); if (gs < 30) trk = g("/orientation/heading-deg"); for (var i = 0; i <= 27; i += 1) { var c = geo.Coord.new(pos).apply_course_distance(trk, vr * 1852 * i / 27); var e = geo.elevation(c.lat(), c.lon()); append(terr, e == nil ? nil : e * 3.2808); } vwx = wxVd(own, trk, vr); } for (var k = 0; k < 3; k += 1) { var dc = []; var dp = []; foreach (var e; vwx) if (e[1] == k + 1) { var x = 150 + e[0] * 20; var y0 = clampv(Y(e[2]), 795, 1005); var y1 = clampv(Y(e[3]), 795, 1005); append(dc, 2, 4, 4, 4, 0); append(dp, x, y0, x + 20, y0, x + 20, y1, x, y1); } if (sv(VW[k], size(dc))) VW[k].setData(dc, dp); }
        var cm = [2]; var co = [150, 1005]; var last = nil; forindex (var i; terr) { if (terr[i] == nil) break; last = 150 + i * 20; append(cm, 4); append(co, last, clampv(Y(terr[i]), 790, 1005)); } if (sv(vT, last != nil)) { append(cm, 4, 0); append(co, last, 1005); vT.setData(cm, co); }
    };
};

# ============================== EWD ==============================
var makeEWD = func {
    var d = DU.new("SCREEN_DU_EWD", 768, 1024, 0.1); var R = G(d.root, 8, 0); var E = []; var xs = [93, 262, 497, 668];
    var pol = func(cx, cy, r, a) [cx + r * math.sin(a * D2R), cy - r * math.cos(a * D2R)];
    var tick = func(q, cx, cy, r, a, in_, col=nil, w=2) { var s = pol(cx, cy, r * in_, a); var e = pol(cx, cy, r, a); LN(q, [s[0], s[1], e[0], e[1]], col == nil ? WH : col, w); };
    for (var i = 0; i < 4; i += 1) {
        var x = xs[i] + 2; var y = 123; var o = { on: G(R), off: G(R), x: x };
        ARC(o.off, x, y + 20, 64, -40, 40, AM, 2); T(o.off, x + 55, y - 48, "THR XX", 26, AM, "r"); ARC(o.off, xs[i], 191, 64, 230, 450, WH, 2); T(o.off, xs[i] + 48, 236, "XX", 26, AM, "r"); ARC(o.off, xs[i] + 4, 338, 68, -90, 90, WH, 2); T(o.off, xs[i] + 21, 349.7, "XX", 26, AM, "r");
        # thrust
        var q = o.on; var a = arcD(x, y, 64, 239.2, 450); q.createChild("path").setData([2, 4, a[0][1], 0], [x, y, a[1][0], a[1][1], a[1][2], a[1][3], 0, a[1][5], a[1][6]]).setColorFill(GY); ARC(q, x, y, 64, 230, 450, WH, 2);
        foreach (var k; [0, 0.25, 0.5, 0.75, 1]) tick(q, x, y, 64, 230 + 220 * k, 0.9); foreach (var k; [[0, 10, -2, "0"], [0.5, 5, 15, "5"], [1, -27, 7, "10"]]) { var p = pol(x, y, 57.6, 230 + 220 * k[0]); T(q, p[0] + k[1], p[1] + k[2], k[3], 20, WH); }
        o.fw = G(q); B(o.fw, x - 11, y + 21, 96, 30, BK, GY, 2); o.v = T(o.fw, x + 62, y + 47, "", 26, GR, "r"); o.vd = T(o.fw, x + 78, y + 47, "", 20, GR, "r"); var nn = ROT(o.fw, x, y); o.n = nn[0]; LN(nn[1], [x, y, x, y - 70.4], GR, 3); o.dn = ROT(o.fw, x, y); CIR(o.dn[1], x, y - 71.7, 4, CY, 2);
        o.rv = G(q); ARC(o.rv, x, y, 58, 130, 230, WH, 2); o.rn = ROT(o.rv, x, y); LN(o.rn[1], [x, y, x, y - 64], GR, 3); B(o.rv, x - 46, y - 27, 90, 24, BK, GY, 2); o.rt = T(o.rv, x - 43, y - 5, "REV " ~ (i + 1), 26, AM);
        # N1 and EGT
        o.m = T(q, xs[i] + 20, 236, "", 26, GR, "r"); o.md = T(q, xs[i] + 36, 236, "", 20, GR, "r"); var ex = xs[i] + 4; var ey = 338; ARC(q, ex, ey, 68, -90, 90, WH, 2); ARC(q, ex, ey, 66, 70, 90, RD, 6); tick(q, ex, ey, 68, -90, 0.85); tick(q, ex, ey, 68, 0, 0.85); tick(q, ex, ey, 68, 90, 0.85, RD);
        var ma = ROT(q, ex, ey); ma[0].setRotation(63 * D2R); B(ma[1], ex - 6, ey - 70, 4, 10, AM); B(q, ex - 36, ey - 11, 72, 26, nil, GY, 2); o.e = T(q, ex + 33, ey + 11.7, "", 23, GR, "r"); var en = ROT(q, ex, ey); o.en = en[0]; LN(en[1], [ex, ey - 51, ex, ey - 78], GR, 3); append(E, o);
    }
    T(R, 386, 121, "THR", 26, WH, "c"); T(R, 386, 142, "%", 20, CY, "c"); T(R, 386, 220, "N1", 26, WH, "c"); T(R, 386, 243, "%", 20, CY, "c"); T(R, 384, 316, "EGT", 26, WH, "c"); T(R, 384, 339, "°C", 20, CY, "c"); var idle = T(R, 386, 90, "IDLE", 26, GR, "c");
    var ln = P(R, "M171 228 l24 -2 M335 216 l20 -2 M416 216 l20 2 M576 226 l24 2", LG, 3); var lim = T(R, 330, 30, "", 30, CY, "r"); var lv = T(R, 416, 28, "", 26, GR, "r"); var lvd = T(R, 431, 28, "", 20, GR, "r"); var lpc = T(R, 447, 28, "%", 20, CY, "r"); var bl = T(R, 750, 30, "PACKS", 26, GR, "r"); var lft = T(R, 484, 30, "", 20, CY);
    B(d.root, 8, 375, 752, 4, LG);
    var wd = makeWD(d.root);
    d.upd = func(dt) {
        var th = g("/controls/engines/engine[0]/throttle"); var any = 0; var allIdle = 1; for (var i = 0; i < 4; i += 1) any = any or g("/engines/engine[" ~ i ~ "]/running"); var ld = TH.lim;
        for (var i = 0; i < 4; i += 1) { var p = "/engines/engine[" ~ i ~ "]/"; var o = E[i]; var run = g(p ~ "running"); var tt = g("/controls/engines/engine[" ~ i ~ "]/throttle"); var n1 = g(p ~ "n1"); if (n1 > 30) allIdle = 0; run = run or SY.st[i] == 2; sv(o.off, !run); if (!sv(o.on, run)) continue; var t = clampv((n1 - 17) / 80.2 * 100, 0, 110); var rp = g(p ~ "reverser-pos-norm"); var s = sprintf("%.1f", t); var c = size(s) - 1;
            if (sv(o.fw, rp < 0.05)) { st(o.v, substr(s, 0, c)); st(o.vd, substr(s, c)); o.n.setRotation((230 + t * 2.2) * D2R); o.dn[0].setRotation((230 + clampv(tt, 0, 1) * 220) * D2R); } if (sv(o.rv, rp >= 0.05)) { sc(o.rt, rp > 0.95 ? GR : AM); o.rn[0].setRotation((230 - t) * D2R); }
            var s = sprintf("%.1f", n1); var c = size(s) - 1; st(o.m, substr(s, 0, c)); st(o.md, substr(s, c)); var e = (g(p ~ "egt-degf") - 32) / 1.8; st(o.e, sprintf("%d", math.round(math.min(e, 900)))); o.en.setRotation((-90 + clampv(e, 0, 1000) * 0.18) * D2R); }
        sv(ln, any); sv(idle, any and allIdle and !g("/gear/gear[1]/wow")); st(lim, any ? ld[0] : ""); var lx = sprintf("%.1f", ld[1]); st(lv, any ? substr(lx, 0, size(lx) - 1) : ""); st(lvd, any ? substr(lx, size(lx) - 1) : ""); st(lft, any and ld[2] != nil ? sprintf("%d°C", ld[2]) : ""); sv(lpc, any); sv(bl, any);
        wd();
    };
};

# ============================== SD ==============================
var reactPage = func(R, comp, unit) { var q = G(R); q.hide(); var r = React.new(q, comp, unit); var t = 1; return { g: q, r: r, upd: func(dt) { t += dt; if (t > 0.45) { t = 0; r.draw(); } } }; };
var title = func(q, s) { T(q, 6, 29, s, 36, WH); B(q, 6, 33, size(s) * 22.5, 3, WH); };
var sdDoor = func(R) {
    var q = G(R); title(q, "DOOR"); T(q, 599, 29, "OXYGEN", 36, WH); B(q, 599, 33, 136, 3, WH); LN(q, [567,2,567,661], WH, 3);
    foreach (var o; [["CKPT", 108, 0, "1829"], ["CABIN", 232, 15, "1854"]]) { T(q, 634 + o[2], o[1], o[0], 22, WH, "r"); T(q, 720, o[1], o[3], 25, GR, "r"); T(q, 725, o[1], "PSI", 22, CY); } LN(q, [608,165,730,165], WH, 2);
    foreach (var s; ["m224,110 c-19,22,-31,46,-39,73 c-3,13,-5,27,-5,41 l0,408 c0,9,3,16,5,24","m65,400 l116,-24","m344,110 c19,22,31,46,39,73 c3,13,5,27,5,41 l0,408 c0,9,-3,16,-5,24","m503,400 l-116,-24"]) P(q, s, WH, 3);
    P(q, "M263,184 c-11,10,-26,34,-26,49 v380 c0,5,0,14,5,22 h82 c0,-5,0,14,6,-22 v-380 c0,-9,0,-20,-29,-49 z", nil, 0, GY); P(q, "M263,184 c-11,10,-26,34,-26,49 v380 c0,5,0,14,5,22 M301,184 c12,9,29,34,29,49 v380 c0,5,0,14,-6,22", WH, 2); P(q, "m261,261 h43 l3,21 h-50 z", BK, 1, BK);
    foreach (var s; ["m257,282 h50 l-2,-6 h-46 z","m262,276 h40 l-1,-4 h-38 z","m265,272 h34 l-2,-4 h-30 z","m269,268 h26 l-1,-2 h-24 z","m272,266 h20 l-1,-2 h-18 z"]) P(q, s, BK, 1, GY); foreach (var s; ["M282,75 l-33,21 l2,26 l31,-22 z","M285,75 l33,21 l-2,26 l-31,-22 z","M243,138 h-15 l-7,19 h1 l16,-12 z","M325,138 h15 l7,19 h-1 l-16,-12 z"]) P(q, s, nil, 0, GY); foreach (var s; ["M244,102 l-14,30 h14 l2,-5 z","M323,102 l14,30 h-14 l-2,-5 z"]) P(q, s, GR, 3);
    T(q, 285, 159, "MAIN", 22, WH, "c"); T(q, 285, 216, "UPPER", 22, WH, "c"); var sl = []; var dl = []; var dn = 0; var door = func(x, y, n, l) { var b = q.createChild("path").rect(x, y, 18, 26, { "border-radius": 5 }).setColor(GR).setStrokeLineWidth(3).setColorFill(BK); var t = T(q, x + 3, y + 21, n, 22, GR); append(dl, [(dn < 11 ? dn : nil), [b], t]); dn += 1; append(sl, T(q, l ? x - 6 : x + 23, y + 38, "S", 30, WH, l ? "r" : "l")); };
    foreach (var v; [[201,"1"],[314,"2"],[402,"3"],[477,"4"],[621,"5"]]) { door(183, v[0], v[1], 1); door(368, v[0], v[1], 0); } foreach (var v; [[350,"1"],[440,"2"],[556,"3"]]) { door(239, v[0], v[1], 1); door(310, v[0], v[1], 0); }
    foreach (var c; [[222,165,27,20,nil],[359,250,26,46,11],[359,515,26,42,12],[359,590,26,26,nil]]) { var b0 = q.createChild("path").rect(c[0], c[1], c[2], c[3], { "border-radius": 4 }).setColor(GR).setStrokeLineWidth(2); var b1 = q.createChild("path").rect(c[0]+3, c[1]+4, c[2]-6, c[3]-8, { "border-radius": 4 }).setColor(GR).setStrokeLineWidth(2); append(dl, [c[4], [b0, b1], nil]); }
    return { g: q, upd: func(dt) { var b = g("/controls/lighting/beacon"); forindex (var i; sl) sv(sl[i], b and (dl[i][0] == nil or g("/sim/model/a380x/door-pos[" ~ dl[i][0] ~ "]") < 0.01)); foreach (var d; dl) if (d[0] != nil) { var o = g("/sim/model/a380x/door-pos[" ~ d[0] ~ "]") > 0.01; if (size(d) < 4) append(d, 0); if (o != d[3]) { d[3] = o; var k = o ? AM : GR; foreach (var x; d[1]) x.setColor(k); if (d[2] != nil) d[2].setColor(k); } } } };
};
var sdWheel = func(R) {
    var q = G(R); title(q, "WHEEL"); T(q, 157, 28, "MORE", 26, WH); T(q, 126, 28, "..", 24, WH);
    P(q, "m 5,207 l 31,4 m 98,7 c 3,14 14,30 27,34 h 43 m 106,0 h 149 m 106,0 h43 m27,-34 c -3,14 -14,30 -27,34 m 125,-41 l 31,-4", GY, 2);
    var pw = func(x, y, s) { B(q, x, y, 21, 21, GY); if (s == "E") P(q, "M" ~ (x + 14) ~ "," ~ (y + 4) ~ " l -7,7 h 7 l -7,7", GR, 4); else T(q, x + 5, y + 19, s, 22, GR); };
    var gears = []; foreach (var v; [[351,59,0,0],[48,223,1,3],[223,260,2,1],[479,260,2,2],[654,223,3,4]]) { var o = G(q, v[0], v[1]); pw(v[0] + 23, v[1] + (v[2] == 0 ? -32 : -36), v[2] == 2 ? "Y" : "G"); var p = G(o); var tr = []; foreach (var s; ["m0 0h29v26z M13 0v12 M21 0v19", "m67 0h-29v26z M46 0v19 M54 0v12"]) append(tr, P(p, s, GR, 2));
        var dc = G(o); var dopen = G(o); var y = v[2] == 2 ? -8 : -6; if (v[2] == 0 or v[2] == 2) { LN(dc, [-14,y,32,y], GR, 2); LN(dc, [35,y,81,y], GR, 2); CIR(dc, -15, y, 3, GR, 2); CIR(dc, 82, y, 3, GR, 2); LN(dopen, [-15,y,11,y+38], AM, 2); LN(dopen, [82,y,56,y+38], AM, 2); CIR(dopen, -15, y, 3, AM, 2); CIR(dopen, 82, y, 3, AM, 2); }
        else { var l = v[2] == 1; var x = l ? 83 : -16; LN(dc, [x, -7, l ? x - 94 : x + 94, -12], GR, 2); CIR(dc, x, -7, 3, GR, 2); LN(dopen, [x, -7, l ? x - 57 : x + 57, 67], AM, 2); CIR(dopen, x, -7, 3, AM, 2); } append(gears, [p, tr, dc, dopen, v[3]]); }
    T(q, 370, 580, "°C", 24, CY); T(q, 366, 320, "BRK", 22, WH); P(q, "m 145,311 h 46 m 110,0 h 40 m 88,0 h 40 m 110,0 h 46", WH, 2); foreach (var v; [[81,"G"],[258,"Y"],[513,"Y"],[690,"G"]]) { pw(v[0] - 23, 298, v[1]); pw(v[0] + 1, 298, "E"); }
    var bt = []; var wheel = func(x, y, n, l) { var s = l ? -1 : 1; var X = func(a) x + s * a; LN(q, [X(51),y-28,X(51),y-38], GY, 2); P(q, sprintf("M%d,%d c%d,-6 %d,-5 %d,0 v10", X(51), y - 38, -s*10, -s*30, -s*35), GY, 2); P(q, sprintf("M%d,%d c%d,4 %d,3 %d,-1 v-10", X(51), y + 40, -s*10, -s*30, -s*35), GY, 2); if (n == 0) return;
        if (n < 17) { foreach (var a; [15,21,27,33]) LN(q, [X(a),y+18,X(a),y-18], GY, 2); B(q, l ? x - 68 : x + 20, y - 37, 50, 24, BK); append(bt, T(q, l ? x - 16 : x + 72, y - 16, "", 26, GR, "r")); } T(q, l ? x - 38 : x + 42, y + 7, "" ~ n, 22, WH, l ? "r" : "l"); };
    wheel(392, 140, 0, 1); wheel(379, 140, 0, 0); foreach (var b; [[81,403,1,2,92],[257,417,9,3,90],[513,417,11,3,90],[690,403,3,2,92]]) { P(q, b[3] == 2 ? sprintf("M%d,%d v92 M%d,%d h26 M%d,%d h26", b[0], b[1], b[0]-13, b[1], b[0]-13, b[1]+92) : sprintf("M%d,%d v176 M%d,%d h26 M%d,%d h26", b[0], b[1], b[0]-13, b[1], b[0]-13, b[1]+91), GY, 4); for (var i = 0; i < b[3]; i += 1) { wheel(b[0], b[1] + i * b[4], b[2] + i * 4, 1); wheel(b[0], b[1] + i * b[4], b[2] + i * 4 + 1, 0); } }
    P(q, "M365,150 h13 M403,150 h-13", GR, 3); CIR(q, 384, 150, 5, GR, 3); pw(361, 120, "G"); pw(386, 120, "E"); foreach (var x; [257, 513]) { LN(q, [x-10,598,x-6,598], GR, 3); LN(q, [x+6,598,x+10,598], GR, 3); CIR(q, x, 598, 4, GR, 3); pw(x - 11, 566, "Y"); }
    var temp = nil;
    return { g: q, upd: func(dt) { foreach (var o; gears) { var p = g("/gear/gear[" ~ o[4] ~ "]/position-norm"); if (sv(o[0], p > 0.02)) foreach (var t; o[1]) sc(t, p > 0.98 ? GR : RD); var mv = p > 0.02 and p < 0.98; sv(o[2], !mv); sv(o[3], mv); } var t = g("/sim/model/a380x/brake-temp", 20); forindex (var i; bt) { st(bt[i], sprintf("%d", clampv(math.round(t + math.mod(i * 7, 3) * 5 * (t > 60), 5), 0, 995))); sc(bt[i], t > 300 ? AM : GR); } } };
};
var sdCruise = func(R) {
    var q = G(R); title(q, "CRUISE"); var u = func(x, y, s) { T(q, x, y, s, 29, WH); B(q, x, y + 4, size(s) * 18, 2, WH); }; u(15, 80, "FUEL"); u(18, 330, "AIR"); var a = G(q, 0, -4);
    foreach (var s; ["M325.04,565.99l0.98,42.94h64.27c3.35,0,6.05-2.74,6-6.09l-1.81-123.07c-0.05-3.28-2.72-5.91-6-5.91H123.91 v133.75","M65.11,608.93 L191.61,608.93 L191.61,568.14","M123.91 522.06 H394.39","M123.91 566.65 H394.39","M123.91,473.85c-21.31-1-38.87,7.37-51.53,18.82","M65.11,608.93c-15.76-2.46-30.88-10.29-45.08-25.76c-7.68-8.03-10.07-15.85-2.34-26.13 c1.62-2.15,3.41-4.16,5.45-5.93c6.8-5.92,16.95-14.76,27.28-23.76"]) P(a, s, WH, 4);
    P(a, "M76.81,488.95v9.88h-9.22C70.17,493.52,73.22,490.12,76.81,488.95z", nil, 0, WH); P(a, "M53.58,520.52 V531.26 H46.61 z", nil, 0, WH); P(a, "M71.89,492.21 c-8.54,10.04 -16.3,22.2 -23.45,35.98", WH, 2);
    P(q, "M130,117 l27,0 M285,117 l27,0 M451,117 l27,0 M601,117 l27,0 M134,217 l27,0 M285,217 l27,0 M451,217 l27,0 M601,217 l27,0", WH, 3); T(q, 383, 99, "FF", 26, WH, "c"); T(q, 383, 131, "KG/H", 22, CY, "c"); T(q, 383, 199, "FU", 26, WH, "c"); T(q, 383, 228, "TOTAL", 26, WH, "c"); T(q, 383, 285, "KG", 22, CY, "c");
    var ff = []; var fu = []; foreach (var x; [112,263,578,730]) { append(ff, T(q, x, 127, "", 29, GR, "r")); append(fu, T(q, x + 10, 227, "", 29, GR, "r")); } var ft = T(q, 428, 265, "", 29, GR, "r");
    T(q, 470, 355, "LDG ELEVN", 26, WH, "c"); var le = T(q, 653, 359, "", 29, GR, "r"); T(q, 658, 359, "FT", 22, CY); T(q, 175, 425, "DELTA P", 26, WH); var dp = T(q, 332, 425, "", 29, GR, "r"); T(q, 348, 425, ".", 29, GR, "r"); var dpd = T(q, 350, 425, "", 29, GR); T(q, 374, 425, "PSI", 22, CY);
    T(q, 522, 450, "AUTO", 24, GR); T(q, 606, 450, "CAB V/S", 24, WH); var cv = T(q, 660, 484, "", 29, GR, "r"); T(q, 664, 484, "FT/MIN", 22, CY); T(q, 520, 585, "AUTO", 24, GR); T(q, 605, 585, "CAB ALT", 24, WH); var ca = T(q, 652, 616, "", 29, GR, "r"); T(q, 661, 616, "FT", 22, CY);
    T(q, 19, 506, "°C", 22, CY); foreach (var c; [[109,528,22],[210,506,22],[340,506,23],[210,552,22],[340,552,23],[178,595,15],[378,595,15]]) T(q, c[0], c[1], "" ~ c[2], 29, GR, "r"); T(q, 239, 506, "TO", 24, WH); T(q, 239, 552, "TO", 24, WH);
    var used = [0,0,0,0]; var cab = nil; var va = G(q); P(va, "M433,405 h7 L446,395", GR, 2); P(va, "M452,388 l-7.4,5 l7.2,6.8 z", GR, 2);
    return { g: q, always: func(dt) { for (var i = 0; i < 4; i += 1) used[i] += g("/engines/engine[" ~ i ~ "]/fuel-flow_pph") * 0.4536 * dt / 3600;
            var p = "/sim/model/a380x/cabin-alt-ft"; var alt = g("/position/altitude-ft"); var tgt = math.max(math.min(alt, 7600), alt < 5000 ? math.min(alt, 7600) : 7600 * clampv((alt - 1000) / 38000, 0, 1)); tgt = alt < 1500 ? alt : 1500 + (tgt - 1500) * clampv((alt - 1500) / 30000, 0, 1); if (cab == nil) cab = tgt; var r = clampv(tgt - cab, -300 / 60 * dt, 500 / 60 * dt); cab += r; setprop(p, cab); setprop("/sim/model/a380x/cabin-vs-fpm", dt > 0 ? r / dt * 60 : 0); },
        upd: func(dt) { var s = 0; for (var i = 0; i < 4; i += 1) { st(ff[i], sprintf("%d", math.round(g("/engines/engine[" ~ i ~ "]/fuel-flow_pph") * 0.4536, 20))); st(fu[i], sprintf("%d", math.round(used[i], 10))); s += used[i]; } st(ft, sprintf("%d", math.round(s, 10)));
            var v = g("/sim/model/a380x/cabin-vs-fpm"); st(cv, sprintf("%d", math.round(v, 50))); if (sv(va, math.abs(v) >= 25)) { va.setTranslation(130, v < 0 ? 870 : 77); va.setScale(1, v < 0 ? -1 : 1); } st(ca, sprintf("%d", math.round(cab or 0, 50))); var pc = 14.696 * math.pow(1 - 6.8756e-6 * (cab or 0), 5.2559); var dl = math.max(0, pc - g("/environment/pressure-inhg", 29.92) * 0.49115); st(dp, sprintf("%d", int(dl + 0.05))); st(dpd, sprintf("%d", math.mod(int(dl * 10 + 0.5), 10))); var e = g("/autopilot/route-manager/destination/field-elevation-ft", nil); st(le, e == nil or g("/autopilot/route-manager/destination/airport", "") == "" ? "" : sprintf("%d", math.round(e, 50))); } };
};
var makeSD = func {
    var d = DU.new("SCREEN_DU_SD", 768, 1024, 0.25, nil, 1, 1); var R = d.root; var pg = { door: sdDoor(R), wheel: sdWheel(R), cruise: sdCruise(R), sts: makeSTS(R) }; foreach (var e; [["fctl", FctlPage],["eng", Engine_EngPage_EngPage],["apu", Apu_ApuPage_ApuPage],["bleed", Bleed_BleedPage_BleedPage],["cond", Cond_CondPage_CondPage],["press", Press_PressPage_PressPage],["elac", ElecAc_ElecAcPage_ElecAcPage],["eldc", ElecDc_ElecDcPage_ElecDcPage],["fuel", FuelPage_FuelPage],["hyd", Hyd_HydPage_HydPage],["cb", CbPage_CbPage]]) pg[e[0]] = reactPage(R, e[1], "sd-" ~ e[0]);
    P(R, "M7,667 l754,0 M257,667 l0,92 M512,667 l0,92", WH, 4); P(R, "M0,765 l768,0", WH, 4); foreach (var q; [["TAT",696],["SAT",725],["ISA",754]]) { T(R, 34, q[1], q[0], 26, WH); T(R, 185, q[1], "°C", 26, CY); }
    var tat = T(R, 158, 696, "", 26, GR, "r"); var sat = T(R, 158, 725, "", 26, GR, "r"); var isa = T(R, 158, 754, "", 25, GR, "r"); var gl = T(R, 296, 702, "", 27, AM); var ck = T(R, 290, 730, "", 29, GR); T(R, 378, 730, ":", 26, GR); var cs = T(R, 394, 730, "", 26, GR); T(R, 434, 729, "GPS", 22, GR);
    T(R, 529, 696, "GW", 25, WH); T(R, 529, 724, "GWCG", 25, WH); T(R, 529, 752, "FOB", 25, WH); var gw = T(R, 705, 696, "", 25, GR, "r"); var cg = T(R, 705, 724, "", 25, GR, "r"); var fo = T(R, 705, 752, "", 25, GR, "r"); T(R, 711, 696, "KG", 22, CY); T(R, 711, 724, "%", 22, CY); T(R, 711, 752, "KG", 22, CY);
    var mail = makeMailbox(d);
    d.upd = func(dt) {
        mail(); var any = 0; for (var i = 0; i < 4; i += 1) any = any or g("/engines/engine[" ~ i ~ "]/running"); var gnd = g("/gear/gear[1]/wow"); var man = g("/sim/model/a380x/sd-page", ""); var p = contains(pg, man) ? man : "cruise"; foreach (var k; keys(pg)) if (sv(pg[k].g, k == p)) pg[k].upd(dt); pg.cruise.always(dt);
        var br = "/sim/model/a380x/brake-temp"; var gs = g("/velocities/groundspeed-kt"); var t = g("/environment/temperature-degc"); var b = g(br, t); b += math.max(g("/controls/gear/brake-left"), g("/controls/gear/brake-right")) * gs * 0.12 * dt * (gnd ? 1 : 0) + (t - b) * dt / 1500; setprop(br, b);
        var m = g("/velocities/mach"); st(tat, sprintf("%+d", math.round((t + 273.15) * (1 + 0.2 * m * m) - 273.15))); st(sat, sprintf("%+d", math.round(t))); st(isa, sprintf("%+d", math.round(t - math.max(-56.5, 15 - 0.0019812 * g("/position/altitude-ft"))))); var nz = g("/fdm/jsbsim/accelerations/Nz", 1); st(gl, !gnd and (nz > 1.4 or nz < 0.7) ? sprintf("G LOAD %.1f", nz) : "");
        var z = g("/sim/time/gmt-string", "00:00:00"); st(ck, substr(z, 0, 5)); st(cs, substr(z, 6, 2)); var f = 0; for (var i = 0; i < 11; i += 1) f += g("/consumables/fuel/tank[" ~ i ~ "]/level-lbs") * 0.4536; st(gw, sprintf("%d", math.round(g("/fdm/jsbsim/inertia/weight-lbs") * 0.4536, 100))); st(cg, sprintf("%.1f", g("/sim/model/a380x/cg-mac"))); st(fo, sprintf("%d", math.round(f, 20)));
    };
};

# ============================== standby instrument ==============================
var makeISIS = func(obj) {
    var d = DU.new(obj, 512, 512, 0.1); K = 1; FONT = "ISISFontTemporary.ttf"; var R = G(d.root, -33, -33); R.setScale(1.1); var W = 3.332; var skyc = [0.024,0.596,1]; var ear = [0.612,0.282,0.047]; var px = func(v) (v - 30) * 1.1;
    var ro = ROT(R, 256, 256); var pi = G(ro[1]); B(pi, -256, -770, 1024, 1040, skyc); B(pi, -256, 270, 1024, 1040, ear); LN(pi, [-256,270,768,270], WH, W); foreach (var a; [-30,-20,-10,10,20,30]) { var y = 270 - a * 6.7; T(pi, 225, y + 10, sprintf("%d", math.abs(a)), 28, WH, "r"); LN(pi, [231.8,y,280.2,y], WH, W); } for (var a = -25; a <= 25; a += 10) LN(pi, [243.5,270-a*6.7,268.5,270-a*6.7], WH, W); for (var a = -27.5; a <= 27.5; a += 5) LN(pi, [248.5,270-a*6.7,263.5,270-a*6.7], WH, W);
    B(ro[1], -256, -256, 1024, 409, skyc); P(ro[1], "M256 131 l10 18 h-20z", WH, W, BK); var sl = P(ro[1], "M 246 149 h 20 l 5 9 h -30 z", WH, W, BK); B(ro[1], -256, 388, 1024, 396, ear);
    ARC(R, 256, 269, 138, -30, 30, WH, 3); foreach (var a; [-60,-45,-30,-20,-10,10,20,30,45,60]) { var s = math.sin(a*D2R); var c = math.cos(a*D2R); LN(R, [256+138*s,269-138*c,256+158*s,269-158*c], WH, 3); } P(R, "M 256 130 l -15 -22 h 30 z", nil, 0, YE);
    P(R, "M -10 -10 v 540 h 540 v -540 z M 122.1 123.5 c 43.9 -23.5 217.9 -25.5 271.4 0 v 266 c -43.9 23.5 -217.9 25.5 -271.4 0 z", nil, 0, BK);
    var q = G(R); clip(q, 0, px(112), px(120), px(408)); var S = G(q, 12, 112); var si = []; for (var i = 0; i < 23; i += 1) { var e = G(S); append(si, [e, T(e, 104, 170, "", 30, WH, "r"), LN(e, [94.5,158,108,158], WH, 4), LN(e, [103,158,108,158], WH, 4)]); } var q = G(R); clip(q, px(395), px(112), 512, px(408)); var A = G(q, 395, 112); var ai = []; for (var i = 0; i < 16; i += 1) { var e = G(A); append(ai, [e, T(e, 7, 170, "", 30, WH), LN(e, [0,158,19,158], WH, W), LN(e, [0.5,158,5.5,158], WH, 6)]); }
    B(R, 121.9, 250.8, 23.3, 35.4, BK); P(R, "M 143.545 285.827 v -31.654 l -19.992 15.827 z", nil, 0, YE); P(R, "M 466.749 243.344 h -49.147 v 8.33 h -76.636 v 36.652 h 76.636 v 8.33 h 49.147", nil, 0, BK); var dA = T(R, 414, 284, "", 36, GR, "r"); var q = G(R); clip(q, px(418), px(243.3), px(500), px(296.6)); var dT = G(q); var tn = []; for (var i = 0; i < 5; i += 1) append(tn, T(dT, 424, 0, "", 28, GR)); P(R, "M 466.749 243.344 h -49.147 v 8.33 h -76.636 v 36.652 h 76.636 v 8.33 h 49.147", YE, 5);
    P(R, "M 176.032 263.336 h 46.648 v 16.66 h -9.996 v -6.664 h -36.652 z", YE, 5, BK); P(R, "M 249.336 263.336 h 13.328 v 13.328 h -13.328 z", YE, 5, BK); P(R, "M 335.968 263.336 h -46.648 v 16.66 h 9.996 v -6.664 h 36.652 z", YE, 5, BK); var mt = T(R, 68, 445, "", 30, GR); var bt = T(R, 256, 450, "", 28, CY, "c");
    d.upd = func(dt) {
        ro[0].setRotation(-g("/orientation/roll-deg") * D2R); pi.setTranslation(0, g("/orientation/pitch-deg") * 6.7); sl.setTranslation(g("/velocities/groundspeed-kt") < 60 ? 0 : clampv(-g("/fdm/jsbsim/aero/beta-deg") * 3, -30, 30), 0);
        var v = math.max(30, g("/instrumentation/airspeed-indicator/indicated-speed-kt")); S.setTranslation(12, 112 + v * 3.3); var b = math.max(6, int((v - 55) / 5) + 1); for (var i = 0; i < 23; i += 1) { var k = (b + i) * 5; si[i][0].setTranslation(0, -k * 3.3); st(si[i][1], math.mod(k, 20) == 0 ? sprintf("%d", k) : ""); var l = math.mod(k, 20) == 10; sv(si[i][2], l); sv(si[i][3], !l and !(k > 250 and math.mod(k, 10) == 5)); }
        var a = g("/instrumentation/altimeter/indicated-altitude-ft"); A.setTranslation(395, 112 + a * 0.215); var b = math.floor((a - 750) / 100); for (var i = 0; i < 16; i += 1) { var k = (b + i) * 100; ai[i][0].setTranslation(0, -k * 0.215); var f = math.mod(k, 500) == 0; st(ai[i][1], f ? sprintf("%03d", math.abs(k) / 100) : ""); sv(ai[i][2], !f); sv(ai[i][3], f); }
        var h = math.abs(a); st(dA, sprintf("%d", int(h / 100))); var tv = math.fmod(h, 100); var tb = int(tv / 20); for (var i = 0; i < 5; i += 1) { var k = (tb + 2 - i) * 20; tn[i].setTranslation(424, 280 - (k - tv) * 2); st(tn[i], sprintf("%02d", math.mod(k + 100, 100))); } var m = g("/velocities/mach"); st(mt, m > 0.5 ? sprintf(".%02d", m * 100) : ""); st(bt, sprintf("%4d", math.round(g("/instrumentation/altimeter/setting-hpa", 1013))));
    };
};

# ============================== FCU and small displays ==============================
var makeFCU = func {
    var bg = [0.102,0.02,0.4]; var d = DU.new("FCU", 2560, 1280, 0.1, bg); var R = d.root; var L = func(x, y, s, al="l") { FONT = PO; return T(R, x, y, s, 57.5, WH, al); }; var V = func(x, y, sz=137.5, al="l") { FONT = "A380X_FCU.ttf"; return T(R, x, y, "", sz, WH, al); };
    var sL = L(244, 92, "SPD"); var mL = L(64, 92, "MACH"); var spd = V(87, 250); var kt = L(367, 250, "KT"); L(691, 92, "HDG"); var hdg = V(685, 250); V(954, 250).setText("°"); L(1708, 92, "ALT"); var alt = V(1536, 250); L(2422, 92, "V/S", "r"); var vs = V(2094, 250); var ql = L(1557, 511, "QNH"); var qv = V(1550, 667, 128); var rl = L(2069, 511, "QNH"); var rv = V(2062, 667, 128);
    var dir = getprop("/sim/aircraft-dir") ~ "/Models/du/"; foreach (var o; [[60, 437], [75, 725]]) for (var r = 0; r < 2; r += 1) for (var i = 0; i < 5; i += 1) R.createChild("image").setFile(dir ~ [["CSTR","WPT","VORD","NDB","ARPT"],["VOR1","WX","TERR","TRAF","VOR2"]][r][i] ~ ".png").setSize(155, 44).setTranslation(o[0] + [0,222,460,697,935][i], o[1] + r * 137);
    d.upd = func(dt) {
        var ts = g("/autopilot/settings/target-speed-kt"); sv(mL, 0); st(spd, g("/sim/model/a380x/spd-managed") ? "---" : sprintf("%03d", ts)); st(hdg, sprintf("%03d", math.mod(g("/autopilot/settings/heading-bug-deg") + 360, 360))); st(alt, sprintf("%5d", g("/autopilot/settings/target-altitude-ft"))); var f = g("/autopilot/settings/vertical-speed-fpm"); st(vs, g("/autopilot/locks/altitude", "") == "vertical-speed-hold" ? sprintf("%s%02doo", f < 0 ? "-" : "+", math.abs(f) / 100) : "-----");
        var q = g("/instrumentation/altimeter/setting-hpa", 1013); var s = math.abs(q - 1013.25) < 0.01; foreach (var e; [qv, rv]) st(e, s ? "Std" : sprintf("%4d", math.round(q))); sv(ql, !s); sv(rl, !s);
    };
};
var makeSmall = func {
    var W = [0.86,0.86,0.86]; var c = DU.new("CLOCK", 256, 256, 0.5, [0.008,0.008,0.03]); FONT = "AirbusChronometer.ttf"; var t1 = T(c.root, 47, 60, "", 65, W); var t2 = T(c.root, 11, 151, "", 65, W); var t2s = T(c.root, 185, 151, "", 48, W); var t3 = T(c.root, 47, 243, "", 65, W);
    c.upd = func(dt) { var z = g("/sim/time/gmt-string", "00:00:00"); st(t2, substr(z, 0, 5)); st(t2s, ":" ~ substr(z, 6, 2)); var e = g("/sim/time/elapsed-sec"); st(t3, sprintf("%02d:%02d", e / 3600, math.mod(int(e / 60), 60))); };
    var A = [1,0.667,0]; var r = DU.new("RTPI", 338, 128, 0.5, [0.036,0.034,0.004]); FONT = "AirbusRTPI.ttf"; var rd = T(r.root, 4, 110, "", 135, A); var rt = T(r.root, 330, 110, "", 135, A, "r"); r.upd = func(dt) { var v = g("/controls/flight/rudder-trim") * 25; st(rd, v < -0.05 ? "L" : (v > 0.05 ? "R" : "")); st(rt, sprintf("%.1f", math.abs(v))); };
    var b = DU.new("BAT", 256, 128, 5, [0.09,0.02,0.52]); FONT = "AirbusBAT.ttf"; T(b.root, 250, 61, "28.0V", 66, WH, "r"); b.upd = func(dt) {};
    for (var i = 1; i <= 3; i += 1) makeRMP(i);
};
# which bus feeds the screen: captain side, E/WD, SD and MFD on AC ESS, first officer side on AC 2 / 4, standby and small displays on DC ESS
var duPwr = func(u) { var n = u.name; if (n == "BAT") return ov("bat1") or ov("bat2") or SY.dcEss; if (n == "SCREEN_DU_PFDR" or n == "SCREEN_DU_NDR") return SY.ac[1] or SY.ac[3]; if (find("SCREEN_OIT", n) == 0) return SY.acEss or SY.ac[1]; if (n == "SCREEN_EFB") return 1; if (find("SCREEN_DU_RMP", n) == 0 or find("SCREEN_ISIS", n) == 0 or n == "FCU" or n == "CLOCK" or n == "RTPI") return SY.dcEss; return SY.acEss; };
var init = func {
    makeFCU(); makeSmall(); makePFD("SCREEN_DU_PFDL"); makeND("SCREEN_DU_NDL", 0); makePFD("SCREEN_DU_PFDR"); makeND("SCREEN_DU_NDR", 1); makeEWD(); makeSD(); makeMFD(); makeOit(); makeISIS("SCREEN_ISIS_1"); makeISIS("SCREEN_ISIS_2");
    var last = systime(); var run = func { var now = systime(); var dt = math.min(now - last, 0.5); last = now;
        var x = g("/sim/current-view/x-offset-m");   # the screens of the other seat run slower to save frame rate
        if (g("/sim/current-view/internal")) foreach (var u; units) { if (!sv(u.root, duPwr(u))) { u.t = 9; continue; } u.t += dt; if (u.t >= (u.side * x < 0 ? u.rate * 4 : u.rate)) { u.upd(u.t); u.t = 0; } } };
    t = maketimer(0, run); t.start(); print("A380X: displays running"); xpdrSet(); startDatalink(); startVnav(); startSystems(); settimer(startFws, 4); startCtl(); startWxr(); startEfb();
};
var t = nil;
