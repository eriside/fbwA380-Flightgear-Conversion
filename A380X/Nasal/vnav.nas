# A380X flight phases, managed speed and managed climb / descent. GPLv3
# Phases as in the FlyByWire FMGC: 0 preflight, 1 take-off, 2 climb, 3 cruise, 4 descent, 5 approach, 6 go-around, 7 done.
# Speeds and the descent path are own estimates, not the FlyByWire performance tables.
var PH = MX ~ "phase"; var VM = MX ~ "vmode"; var AL = "/autopilot/locks/"; var AS_ = "/autopilot/settings/";
foreach (var p; [["phase", 0], ["tod-nm", 0], ["alt-cmd", 10000], ["vs-max", 33], ["vs-min", -30], ["dep-elev", 0], ["spd-managed", 0], ["thr-mode", 0]]) props.globals.initNode(MX ~ p[0], p[1], "DOUBLE"); props.globals.initNode(VM, "", "STRING");
var optFl = func { var w = g("/fdm/jsbsim/inertia/weight-lbs", 1e6) * 0.0004536; return clampv(math.round(430 - (w - 360) * 0.40, 10), 250, 430); };
var econ = func(t) { var ci = clampv(g(MX ~ "ci"), 0, 200); return t == 1 ? [clampv(300 + ci * 0.25, 290, 325), 0.84] : (t == 2 ? [clampv(290 + ci * 0.2, 280, 320), clampv(0.84 + ci * 0.0002, 0.83, 0.87)] : [clampv(290 + ci * 0.2, 280, 320), 0.84]); };
var vappT = func { PFV("vapp") > 0 ? PFV("vapp") : g(MX ~ "vapp") + (PFV("conf3") ? 5 : 0) + math.min(10, PFV("wspd") / 3) };
var activateAppr = func { setprop(PH, 5); fmsMsg("APPR PHASE ACTIVATED"); };
var iasOf = func(kt, mach) { var m = g("/velocities/mach"); var i = g("/instrumentation/airspeed-indicator/indicated-speed-kt"); return m > 0.4 ? math.min(kt, mach * i / m) : kt; };
# next constraint ahead: role climb / descent
var cstr = func(up) {
    var f = flightplan(); if (f == nil or !g(RM ~ "active")) return nil; var n = f.getPlanSize(); var alt = g("/instrumentation/altimeter/indicated-altitude-ft");
    for (var k = math.max(1, f.current); k < n; k += 1) { var w = f.getWP(k); var r = w.wp_role; if (w.alt_cstr == nil or w.alt_cstr <= 0 or r == "missed") continue; var ty = w.alt_cstr_type; if (up) { if (r != "sid") { if (r == "star" or r == "approach") return nil; } if (ty != "above" and w.alt_cstr > alt - 200) return w.alt_cstr; } elsif (r != "sid" and ty != "below" and w.alt_cstr < alt + 200) return w.alt_cstr; }
    return nil;
};
# height of the 3 degree path over the present position, respecting at / at-or-below constraints and a slow-down segment
var profile = func {
    var f = flightplan(); if (f == nil or f.destination == nil) return nil; var n = f.getPlanSize(); var c = math.max(0, f.current); if (c >= n) return nil; var d = g(RM ~ "wp/dist"); var e = f.destination.elevation * M2FT; var L = []; var tot = d;
    for (var k = c; k < n; k += 1) { if (k > c) d += f.getWP(k).leg_distance; var w = f.getWP(k); if (w.wp_role == "missed") break; tot = d; if (w.alt_cstr != nil and w.alt_cstr > 0 and w.wp_role != "sid" and w.alt_cstr_type != "above") append(L, [d, w.alt_cstr]); if (w.wp_type == "runway" and k > 0) break; }
    var h = func(x) { var a = e + 50 + x * 318; if (x > 12) a = e + 50 + 12 * 318 + (x - 12) * 300; if (a > e + 3800) a = math.max(e + 3800, a - 1500); if (a > 10000) a = math.max(10000, a - 1500); return a; }; var a = h(tot); foreach (var q; L) a = math.min(a, q[1] + q[0] * 300);
    return [a, tot, func(top) { var x = 0; while (x < 300 and h(x) < top) x += 1; var t = tot - x; foreach (var q; L) if (q[1] < top) t = math.min(t, q[0] - (top - q[1]) / 300); return t; }];
};
var spdMan = func { setprop(MX ~ "spd-managed", 1); manSpeed(); }; var spdPull = func { setprop(MX ~ "spd-managed", 0); setprop(AS_ ~ "target-speed-kt", math.round(g("/instrumentation/airspeed-indicator/indicated-speed-kt") > 100 ? g("/instrumentation/airspeed-indicator/indicated-speed-kt") : 160)); }; var spdTurn = func(d) { if (g(MX ~ "spd-managed")) spdPull(); a380x.adj(AS_ ~ "target-speed-kt", d, 100, 340, nil); };
var dLim = [0, 999]; var manSpeed = func {
    if (!g(MX ~ "spd-managed")) return; var p = g(PH); var alt = g("/instrumentation/altimeter/indicated-altitude-ft"); var c = confIdx(); var v = 0;
    if (p <= 1) v = VSP("v2") + (g("/gear/gear[1]/wow") ? 0 : 10); elsif (p == 6) v = c >= 3 ? vappT() + 5 : (c > 0 ? g(MX ~ "vs-ret") : g(MX ~ "vgd"));
    elsif (p == 5 or p == 7) v = c == 0 ? g(MX ~ "vgd") : (c <= 2 ? g(MX ~ "vs-ret") : (c == 3 ? g(MX ~ "vf-ret") : vappT()));
    else { var e = econ(p == 2 ? 1 : (p == 3 ? 2 : 3)); v = iasOf(e[0], e[1]); if (alt < (p == 4 ? 10800 : 9900)) v = math.min(v, 250); }
    if (p != dLim[0]) { if (p < 4 or p > 5) dLim[1] = 999; dLim[0] = p; }
    if (p == 2 or p == 4 or p == 5) { var f = flightplan(); if (f != nil and g(RM ~ "active")) { var d = g(RM ~ "wp/dist"); var i = g("/instrumentation/airspeed-indicator/indicated-speed-kt");
        for (var k = math.max(1, f.current); k < f.getPlanSize() and k < f.current + 8; k += 1) { var w = f.getWP(k); if (k > f.current) d += w.leg_distance; var r = w.wp_role; if (r == "missed" or w.speed_cstr == nil or w.speed_cstr < 100) continue; if (p == 2) { if (r == "sid") v = math.min(v, w.speed_cstr); break; }
            if (r == "sid") continue; if (d < 1.5 + math.max(0, i - w.speed_cstr) * 0.13) dLim[1] = math.min(dLim[1], w.speed_cstr); else break; } } }      # descent: slow down in time and keep the limit after the waypoint
    if (p == 4 or p == 5) v = math.min(v, dLim[1]);
    v = clampv(v, g(MX ~ "vls") * (g("/gear/gear[1]/wow") ? 0 : 1), g(MX ~ "vmax", 340) - 5); setprop(AS_ ~ "target-speed-kt", math.round(v));
};
# FCU altitude knob: push = managed CLB / DES, pull = open climb / descent
var altEng = func(man) { var d = g(AS_ ~ "target-altitude-ft") - g("/instrumentation/altimeter/indicated-altitude-ft"); if (man and !(g(RM ~ "active") and g(AL ~ "heading", "") == "true-heading-hold")) man = 0; a380x.vert("altitude-hold"); setprop(MX ~ "vs-max", clampv(g("/velocities/vertical-speed-fps"), 8, 60)); setprop(MX ~ "vs-min", clampv(g("/velocities/vertical-speed-fps"), -60, -8)); setprop(VM, math.abs(d) < 250 ? "ALT" : (d > 0 ? (man ? "CLB" : "OP CLB") : (man ? "DES" : "OP DES"))); vnavStep(); };
# speed on pitch: what the present thrust leaves over (Ps) is split between vertical speed and acceleration
var Ps = nil; var rI = nil; var rT = 0; var rate = 0;
var rateStep = func { var t = g("/sim/time/elapsed-sec"); var i = g("/instrumentation/airspeed-indicator/indicated-speed-kt"); if (rI != nil and t > rT) rate += (clampv((i - rI) / (t - rT), -4, 4) - rate) * clampv((t - rT) / 1.5, 0, 1); rI = i; rT = t; setprop(MX ~ "ias-rate", rate); };
var spdVs = func(tgt) {
    var V = math.max(120, g("/velocities/groundspeed-kt")) * 1.688; var i = math.max(100, g("/instrumentation/airspeed-indicator/indicated-speed-kt")); var q = V / (i * 1.688) * 1.688 * V / 32.17; var now = g("/velocities/vertical-speed-fps") + q * rate;
    Ps = Ps == nil ? now : Ps + (now - Ps) * 0.12; return Ps - q * clampv((tgt - i) * 0.06, -1, 1);
};
var vnavStep = func {
    var fcu = g(AS_ ~ "target-altitude-ft"); var alt = g("/instrumentation/altimeter/indicated-altitude-ft"); var m = g(VM, ""); if (g(AL ~ "altitude", "") != "altitude-hold") { if (m != "") setprop(VM, ""); setprop(MX ~ "alt-cmd", fcu); setprop(MX ~ "thr-mode", 0); return; }
    if (m == "" ) { m = math.abs(fcu - alt) < 250 ? "ALT" : (fcu > alt ? "OP CLB" : "OP DES"); setprop(VM, m); } if (m == "ALT" and math.abs(fcu - g(MX ~ "alt-cmd")) > 50) return;      # a new FCU altitude waits for the knob
    var cmd = fcu; var cs = 0; if (m == "CLB") { var c = cstr(1); if (c != nil and c < fcu) { cmd = c; cs = 1; } } elsif (m == "DES") { var c = cstr(0); if (c != nil and c > fcu) { cmd = c; cs = 1; } }
    setprop(MX ~ "alt-cmd", cmd); setprop(MX ~ "alt-cst", cs and math.abs(alt - cmd) < 250); if (!cs and math.abs(fcu - alt) < 60 and m != "ALT") { setprop(VM, "ALT"); m = "ALT"; }
    var ias = g(MX ~ "ias-pred"); var tgt = g(AS_ ~ "target-speed-kt"); var up = g(MX ~ "vs-max"); var dn = g(MX ~ "vs-min");
    var tm = 0; var cap = (cmd - alt) * 0.1;      # inside the altitude capture the thrust goes back to speed
    if (m == "CLB" or m == "OP CLB") { var w = math.max(spdVs(tgt), math.max(8, Ps * 0.3)); up += clampv(w - up, -3, 3); if (cap > up) tm = 1; setprop(MX ~ "vs-max", clampv(up, 5, 85)); setprop(MX ~ "vs-min", -30); }
    elsif (m == "OP DES") { var w = math.min(spdVs(tgt), math.min(-8, Ps * 0.3)); dn += clampv(w - dn, -3, 3); if (cap < dn) tm = 2; setprop(MX ~ "vs-min", clampv(dn, -60, -5)); setprop(MX ~ "vs-max", 33); }
    elsif (m == "DES") { var p = profile(); var gs = g("/velocities/groundspeed-kt"); var v = -17; if (p != nil) { var er = alt - p[0]; setprop(MX ~ "vdev", er); v = er < -150 ? -12 : -gs * 300 / 3600 - clampv(er * 0.02, -8, 16); v = math.max(v, math.min(-8, spdVs(tgt + 10))); if (er > 2500 and !g(MX ~ "drag-msg")) { setprop(MX ~ "drag-msg", 1); fmsMsg("MORE DRAG"); } elsif (er < 800) setprop(MX ~ "drag-msg", 0); } setprop(MX ~ "vs-min", clampv(v, -62, -4)); setprop(MX ~ "vs-max", 33); }
    else { Ps = nil; setprop(MX ~ "vs-max", 33); setprop(MX ~ "vs-min", -30); }
    setprop(MX ~ "thr-mode", tm);
};
var gaT = 0; var landed = 0;
var phaseStep = func {
    var p = g(PH); var gnd = g("/gear/gear[1]/wow"); var alt = g("/instrumentation/altimeter/indicated-altitude-ft"); var thr = g("/controls/engines/engine[1]/throttle"); var gs = g("/velocities/groundspeed-kt"); var crz = g(RM ~ "cruise/altitude-ft"); if (gnd and p == 0) setprop(MX ~ "dep-elev", g("/position/ground-elev-ft")); var acc = PFV("accel") or g(MX ~ "dep-elev") + 1500; var n = p; var vm = g(VM, "");
    if (p == 0) { if (gnd and thr > 0.7 and gs > 30) n = 1; elsif (!gnd) n = g("/position/altitude-agl-ft") < 4000 and g("/controls/flight/flaps") > 0.5 ? 5 : (alt > 24000 ? 3 : 2); }
    elsif (p == 1) { if (!gnd and alt > acc) n = 2; elsif (gnd and gs < 20 and thr < 0.3) n = 0; } elsif (p == 2) { if (crz > 0 and alt > crz - 250) n = 3; elsif (vm == "DES" or vm == "OP DES") { if (g(RM ~ "distance-remaining-nm") < 200) n = 4; } }
    elsif (p == 3) { if (g("/velocities/vertical-speed-fps") < -8 and alt < crz - 400) n = 4; } elsif (p == 4) { if (g(RM ~ "active") and g(RM ~ "distance-remaining-nm") < 15 and alt < g(MX ~ "dep-elev") + 12000) n = 5; }
    elsif (p == 5) { if (!gnd and thr > 0.97 and g(AL ~ "speed", "") == "" and g("/controls/flight/flaps") > 0.1) n = 6; } elsif (p == 6) { if (alt > (flightplan().destination == nil ? 0 : flightplan().destination.elevation * M2FT) + 1500 and g("/controls/flight/flaps") < 0.1) n = 5; }
    if (p >= 3 and gnd and gs < 40) n = 7; if (p == 7 and gnd and gs < 1 and !g("/engines/engine[1]/running")) n = 0; if (p == 7 and thr > 0.7 and gs > 40) n = 1; if (n != p) { setprop(PH, n); foreach (var m; MFDS) m.ptab = -1; touch(); }
    var q = profile(); if (q != nil and (crz > 0 or alt > 5000)) { var e = flightplan().destination.elevation * M2FT; var top = math.max(alt, p < 3 ? crz : alt); setprop(MX ~ "tod-nm", q[2](top) - 2); var t = g(MX ~ "tod-nm"); if (p == 3 and t < 0 and t > -3 and vm != "DES" and !g(MX ~ "tod-msg")) { setprop(MX ~ "tod-msg", 1); fmsMsg("T/D REACHED"); chime(); } }
    if (p >= 4 and q != nil and q[1] < 40 and !landed) { landed = 1; tuneIls(flightplan().destination_runway); }
};
var vT = maketimer(0.25, func { rateStep(); vnavStep(); }); var pT = maketimer(0.5, func { phaseStep(); manSpeed(); });
var startVnav = func { vT.start(); pT.start(); };

# ============================== lateral guidance ==============================
# Tracks the leg between two waypoints, turns before the waypoint (fly-by) and sequences abeam, so a missed point is never circled.
var LN_ = { k: -1, from: nil, leg: nil }; props.globals.initNode(MX ~ "lnav-hdg", 0, "DOUBLE"); props.globals.initNode(MX ~ "xtk-nm", 0, "DOUBLE");
var wpPos = func(w) { return geo.Coord.new().set_latlon(w.wp_lat, w.wp_lon); };
var lnavStep = func {
    var FGH = "/autopilot/settings/true-heading-deg"; var f = flightplan(); if (!g(RM ~ "active") or f == nil) { setprop(MX ~ "lnav-hdg", g(FGH)); return; } var n = f.getPlanSize(); var k = f.current; if (k < 0 or k >= n) return; var air = !g("/gear/gear[1]/wow");
    var w = f.getWP(k); var ty = w.wp_type; var hd = g("/orientation/heading-deg"); var tr = g("/orientation/track-deg"); var gs = math.max(60, g("/velocities/groundspeed-kt"));
    if (k == 0) { if (air and n > 1) f.current = 1; return; }
    if (ty == "hdgToAlt") { setprop(MX ~ "lnav-hdg", w.leg_bearing); if (air and g("/instrumentation/altimeter/indicated-altitude-ft") >= (w.alt_cstr or 0) and k < n - 1) f.current = k + 1; return; }
    if (ty == "vectors" or w.hold_count) { setprop(MX ~ "lnav-hdg", ty == "vectors" ? hd : g(FGH)); return; }
    var p = geo.aircraft_position(); var t = wpPos(w); var key = k ~ w.id;
    if (LN_.leg != key) { var a = f.getWP(k - 1); var c = wpPos(a); var seq = LN_.k == k - 1; LN_.leg = key; LN_.k = k; LN_.from = seq and a.wp_type != "hdgToAlt" and a.wp_type != "vectors" and c.distance_to(t) > 200 ? c : geo.Coord.new(p); }
    var d = p.distance_to(t); var crs = LN_.from.distance_to(t) > 100 ? LN_.from.course_to(t) : p.course_to(t); var a = norm180(p.course_to(t) - LN_.from.course_to(t)) * D2R; var along = d * math.cos(a); var x = d * math.sin(a); setprop(MX ~ "xtk-nm", -x / 1852);      # x > 0: leg is to the right
    var v = gs * 0.5144; var R = v * v / (9.81 * 0.424); var cut = clampv(x / math.max(300, R * 0.35) * 14, -45, 45); setprop(MX ~ "lnav-hdg", geo.normdeg(crs + cut + norm180(hd - tr) * (gs > 80 ? 1 : 0)));
    if (!air or k >= n - 1 or w.wp_role == "approach" and w.wp_type == "runway") return; var nx = f.getWP(k + 1); var tn = math.abs(norm180(t.course_to(wpPos(nx)) - crs)); var over = w.fly_type == "flyOver" or nx.wp_type == "hdgToAlt" or nx.wp_type == "vectors";
    var lead = over ? 0 : math.min(R * math.tan(math.min(tn, 130) / 2 * D2R), R * 2) + v * 2.5; if (along < lead and math.abs(x) < math.max(3700, 2.2 * R)) f.current = k + 1;
};
var lT = maketimer(0.2, lnavStep); var sv0 = startVnav; startVnav = func { sv0(); lT.start();
    if (contains(globals, "route_manager") and contains(globals.route_manager, "DefaultGPSDeleagte")) globals.route_manager.DefaultGPSDeleagte.currentWaypointChanged = func {};      # FlightGear would write waypoint constraints into the FCU altitude
};
