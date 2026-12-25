# Weather radar: image on the ND, weather on the vertical display, controls on the MFD SURV page (after MfdSurvControls.tsx). GPLv3
# Echoes come from the weather the simulator really has: precipitation volumes of the advanced weather model, precipitation reported by
# the stations around (METAR, for the basic weather model) and the rain at the aircraft.
var WR = MX ~ "wxr/"; var WXD = [["on", 1], ["ws", 1], ["turb", 1], ["gauto", 1], ["gain", 0], ["mode", 1], ["vd", 1], ["elv", 0], ["fl", 100], ["tilt", 0]]; foreach (var k; WXD) props.globals.initNode(WR ~ k[0], k[1], "DOUBLE"); var wr = func(k) { return getprop(WR ~ k) or 0; };
var WX = { st: [], t: 0, vol: [], hit: 0, ws: 0, tv: 9 };
# stations with precipitation within 200 NM
var wxStations = func {
    if (!wr("on")) return; var o = geo.aircraft_position(); var l = findAirportsWithinRange(o, 170, "airport"); var n = 0; var K_ = []; foreach (var a; l) { if (!a.has_metar) continue; var far = 1; foreach (var k; K_) if (k.distance_to(geo.Coord.new().set_latlon(a.lat, a.lon)) < 26000) far = 0; if (!far) continue; append(K_, geo.Coord.new().set_latlon(a.lat, a.lon)); var p = WR ~ "stn[" ~ n ~ "]"; if (getprop(p ~ "/id") != a.id) { setprop(p ~ "/id", a.id); setprop(p ~ "/lat", a.lat); setprop(p ~ "/lon", a.lon); fgcommand("request-metar", props.Node.new({ path: p ~ "/metar", station: a.id, "time-to-live": 900 })); } n += 1; if (n > 14) break; } WX.n = n;
};
var wxRead = func {
    var r = []; for (var i = 0; i < (WX["n"] or 0); i += 1) { var p = WR ~ "stn[" ~ i ~ "]/"; if (!gp_(p ~ "metar/valid")) continue; var v = math.max(gp_(p ~ "metar/rain-norm"), 0.6 * gp_(p ~ "metar/snow-norm")); var d = " " ~ gp_(p ~ "metar/data", "") ~ " "; var ts = find("TS", d) > 0 ? 1 : 0; if (find(" SH", d) > 0 or find(" -SH", d) > 0 or find(" +SH", d) > 0) v = math.max(v, 0.35); if (ts) v = math.max(v, 0.8); if (find("CB", d) > 0) v = math.max(v, 0.45); append(r, [gp_(p ~ "lat"), gp_(p ~ "lon"), v, ts]); } WX.st = r;
    var V = []; if (globals["local_weather"] != nil and gp_("/local-weather/tiles/tile[4]/generated-flag", -1) != -1) { var A = local_weather["effectVolumeArray"]; if (A != nil) foreach (var e; A) if (e.rain > 0 or e.snow > 0 or e.turb > 0) append(V, e); } WX.vol = V;
};
# smooth noise in 0..1 with cells of about 4 NM
var wxH = func(i, j) { var v = math.sin(i * 127.1 + j * 311.7) * 43758.5453; return v - math.floor(v); };
var wxNoise = func(la, lo) { var x = lo * 15 * math.cos(la * D2R); var y = la * 15; var i = math.floor(x); var j = math.floor(y); var u = x - i; var v = y - j; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); return (wxH(i, j) * (1 - u) + wxH(i + 1, j) * u) * (1 - v) + (wxH(i, j + 1) * (1 - u) + wxH(i + 1, j + 1) * u) * v; };
# echo at a place: [strength 0..1, turbulence, base ft, top ft]
var wxAt = func(la, lo) {
    var s = 0; var tu = 0; var lo_ = 0; var hi = 0; var cl = math.cos(la * D2R);
    foreach (var e; WX.vol) { var y = (la - e.lat) * 110950; var x = (lo - e.lon) * 111320 * cl; var in_ = 0; if (e.geometry == 1) in_ = x * x + y * y < e.r1 * e.r1; else { var c = math.cos(e.phi); var q = math.sin(e.phi); var a = x * c - y * q; var b = x * q + y * c; in_ = e.geometry == 2 ? (a * a / (e.r1 * e.r1) + b * b / (e.r2 * e.r2) < 1) : (math.abs(a) < e.r1 and math.abs(b) < e.r2); } if (in_) { var v = math.max(e.rain, 0.6 * e.snow); if (v > s) { s = v; lo_ = e.alt_low; hi = e.alt_high; } if (e.turb > tu) tu = e.turb; } }
    if (!size(WX.vol) and size(WX.st)) { var w = 0; var v = 0; var ts = 0; foreach (var e; WX.st) { var y = (la - e[0]) * 60; var x = (lo - e[1]) * 60 * cl; var d = x * x + y * y; if (d > 2500) continue; var k = 1 / (d + 30); w += k; v += k * e[2]; ts += k * e[3]; } if (w > 0 and v > 0) { v /= w; ts /= w; var n = wxNoise(la, lo) * 0.65 + wxNoise(la * 2.3 + 7, lo * 2.3 + 3) * 0.35; s = clampv((n - (0.72 - 0.35 * v)) * 2.6, 0, 1) * (0.35 + v); tu = ts > 0.3 and s > 0.85 ? 0.6 : 0; hi = ts > 0.3 ? 38000 : 9000 + 12000 * v; } }
    return [s, tu, lo_, hi];
};
# what the antenna sees at a distance, with the elevation mode set on the SURV page
var wxLevel = func(la, lo, dnm, alt) { var e = wxAt(la, lo); if (e[0] <= 0 and e[1] <= 0) return 0; var m = wr("elv"); var h = m == 1 ? wr("fl") * 100 : (m == 2 ? alt + dnm * 6076 * math.tan(wr("tilt") * D2R) : nil); if (h != nil) { var b = m == 2 ? math.max(1500, dnm * 180) : 1500; if (h - b > e[3] or h + b < e[2]) return 0; } var s = e[0] * (wr("gauto") ? 1 : math.pow(10, wr("gain") / 20)); if (wr("turb") and wr("mode") and e[1] > 0.35 and dnm <= 40) return 4; return s > 0.55 ? 3 : (s > 0.28 ? 2 : (s > 0.07 ? 1 : 0)); };
var WXC = [[0,0.72,0,0.85],[0.95,0.9,0,0.9],[0.95,0.08,0.08,0.9],[0.95,0.2,0.95,0.95]];
# image for one ND: 40 rays of 4.5 degrees, 22 rings, 110 cells per pass (a sweep of under a second); drawn in place so that it stays with the ground
var makeWxr = func(R) {
    var W = G(R); clip(W, 0, 60, 768, 768); var pt = []; foreach (var c; WXC) append(pt, W.createChild("path").setColorFill(c)); var lb = [T(R, 762, 640, "", 19, CY, "r"), T(R, 762, 662, "", 19, CY, "r")]; var i = 0; var A = [[], [], [], []]; var D = [[], [], [], []]; var o0 = nil; var h0 = 0; var oD = nil; var hD = 0; var rD = 0; var NA = 40; var NR = 22;
    return { g: W, draw: func(on, own, th, rng, cx, my, pp) {
        foreach (var l; lb) sv(l, on); if (!sv(W, on)) { i = 0; return; } st(lb[0], !wr("on") ? "WXR OFF" : (wr("gauto") ? "" : sprintf("MAN GAIN %+d", wr("gain")))); sc(lb[0], wr("on") ? CY : AM); st(lb[1], wr("elv") == 2 ? sprintf("TILT %+.1f°", wr("tilt")) : (wr("elv") == 1 ? sprintf("ELEVN FL%03d", wr("fl")) : "")); if (!wr("on") or FAIL["wxr"] or !SY.acEss) { foreach (var p; pt) sv(p, 0); i = 0; if (FAIL["wxr"]) { st(lb[0], "WXR FAULT"); sc(lb[0], AM); } return; }
        var rm = math.min(rng, 320); if (i == 0) { o0 = geo.Coord.new(own); h0 = th; A = [[], [], [], []]; } var alt = gp_("/position/altitude-ft"); var la0 = o0.lat(); var lo0 = o0.lon(); var cl = math.cos(la0 * D2R); if (size(WX.vol) or size(WX.st)) { for (var z = 0; z < 110 and i < NA * NR; z += 1) { var a = math.mod(i, NA); var r = int(i / NA); i += 1; var d = (r + 0.5) / NR * rm; var b = (h0 - 90 + a * 4.5 + 2.25) * D2R; var k = wxLevel(la0 + d / 60 * math.cos(b), lo0 + d / 60 * math.sin(b) / cl, d, alt); if (k) append(A[k - 1], [a * 4.5 - 90, r / NR * rm, (r + 1) / NR * rm]); } } else i = NA * NR;
        if (i >= NA * NR) { i = 0; oD = o0; hD = h0; D = A; rD = 0; }
        if (oD != nil and rD != pp) { rD = pp; forindex (var k; pt) { var dc = []; var dp = []; foreach (var e; D[k]) { append(dc, 2, 4, 4, 4, 0); foreach (var h; [[0, 1], [4.6, 1], [4.6, 2], [0, 2]]) { var x = e[h[1]] * 1852 * pp; append(dp, x * math.sin((e[0] + h[0]) * D2R), -x * math.cos((e[0] + h[0]) * D2R)); } } if (sv(pt[k], size(dc))) pt[k].setData(dc, dp); } }
        if (oD != nil) { var b = (own.course_to(oD) - th) * D2R; var s = own.distance_to(oD) * pp; W.setTranslation(0, 0); foreach (var p; pt) p.setTranslation(cx + s * math.sin(b), my - s * math.cos(b)).setRotation((hD - th) * D2R); }
    } };
};
# weather on the vertical display: [distance step index, level, base ft, top ft]
var wxVd = func(own, trk, vr) { var r = []; if (!wr("on") or !wr("vd") or FAIL["wxr"] or (!size(WX.vol) and !size(WX.st))) return r; for (var i = 0; i < 27; i += 1) { var c = geo.Coord.new(own).apply_course_distance(trk, vr * 1852 * (i + 0.5) / 27); var e = wxAt(c.lat(), c.lon()); var k = e[0] > 0.55 ? 3 : (e[0] > 0.28 ? 2 : (e[0] > 0.07 ? 1 : 0)); if (k) append(r, [i, k, e[2], e[3]]); } return r; };
# predictive windshear: heavy turbulent cell within 3 NM ahead below 1500 ft
var wxWs = func { WX.ws = 0; if (!wr("ws") or FAIL["wxr"] or gp_(MX ~ "ra-ft", 9999) > 1500 or gp_("/velocities/groundspeed-kt") < 60) return; var o = geo.aircraft_position(); var h = gp_("/orientation/heading-deg"); foreach (var d; [0.5, 1, 1.5, 2, 3]) { var c = geo.Coord.new(o).apply_course_distance(h, d * 1852); var e = wxAt(c.lat(), c.lon()); if (e[0] > 0.6 and e[1] > 0.5) { WX.ws = d <= 1.5 ? 2 : 1; return; } } };
var wxReset = func { foreach (var k; WXD) setprop(WR ~ k[0], k[1]); };
var startWxr = func { WX.a = maketimer(3, func { wxRead(); wxWs(); }); WX.a.start(); WX.b = maketimer(180, wxStations); WX.b.start(); settimer(wxStations, 20); };
