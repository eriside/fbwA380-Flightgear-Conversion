# Ground proximity warning, port of the FlyByWire A380X LegacyGpws.ts (modes 1, 3, 4, 5; mode 2 is disabled there as well). GPLv3
# GP.m: current state of modes 1-5; GP.pull / GP.txt feed the PFD, the aural is repeated every 1.1 s
var GP = { m: [0, 0, 0, 0, 0], max3: nil, max4: nil, txt: "", col: "", t0: 0, light: 0, snd: "", next: 0 };
foreach (var k; ["SYS", "TERR", "GS", "FLAPS"]) if (LVX["A32NX_GPWS_" ~ k ~ "_OFF"] == nil) L_("GPWS_" ~ k ~ "_OFF", 0);
var gpOff = func(k) { return LVX["A32NX_GPWS_" ~ k ~ "_OFF"] ? 1 : 0; };
var gpTog = func(k) { L_("GPWS_" ~ k ~ "_OFF", !gpOff(k)); };
var gpMode1 = func(ra, vs) { var s = -vs; if (s <= 1000) return 0; var pu = s < 1700 ? 1.3 * s - 1940 : 0.4 * s - 410; return ra <= pu ? 2 : (ra <= 0.61 * s - 600 ? 1 : 0); };
var gpMode3 = func(ra, alt, ph) {
    if ((ph != 1 and ph != 6) or ra > 1500 or ra < 10) { GP.max3 = nil; return 0; }
    if (GP.max3 == nil or alt > GP.max3) { GP.max3 = alt; return 0; }
    return GP.max3 - alt > 0.09 * ra + 7.1 ? 1 : 0;
};
var gpMode4 = func(cur, ra, ias, ldg, gear, ph) {
    if (ra < 30 or ra > 1000) return 0; var c = cur;
    if (!gear and ph == 5) { if (ias < 190 and ra < 500) c = 1; elsif (ias >= 190) c = ra < 8.333 * ias - 1083.333 ? 3 : 0; }
    elsif (!ldg and !gpOff("FLAPS") and ph == 5) { if (ias < 159 and ra < 245) c = 2; elsif (ias >= 159) c = ra < 8.2967 * ias - 1074.18 ? 3 : 0; }
    else c = 0;
    if ((!ldg or !gear) and GP.max4 != nil and GP.max4 > 100) { if (ra < clampv(8.3333 * ias - 1083.33, 500, 1000) and ra < 0.750751 * GP.max4 - 0.750751) c = 3; }
    return c;
};
var gpMode5 = func(ra, dots) {
    if (ra > 1000 or ra < 30 or gpOff("GS") or dots == nil) return 0;
    if (dots > 2 and ra > (dots < 3.8 ? -66.66 * dots + 283.33 : 30) and ra < 350) return 2;
    return dots > 1.3 and ra > (dots < 2.9 ? -75 * dots + 247.5 : 30) ? 1 : 0;
};
# deviation below the glide slope in dots of 0.4 degrees (the needle itself stops at 0.7 degrees)
var gpDots = func(ra) {
    var N = "/instrumentation/nav[0]/"; if (!gp_(N ~ "in-range") or !gp_(N ~ "nav-loc") or !gp_(N ~ "gs-in-range")) return nil; var d = gp_(N ~ "gs-needle-deflection-norm"); if (d < 0.98) return d * 1.75;
    var dist = gp_(N ~ "gs-distance"); return dist > 50 ? math.max(1.75, (3 - math.atan2(ra * 0.3048, dist) * R2D) * 2.5) : 1.75;
};
var gpStep = func {
    if (gp_("/sim/freeze/master")) return; var ra = gp_(MX ~ "ra-ft", 9999); var gnd = gp_("/gear/gear[1]/wow"); var ph = gp_(MX ~ "phase"); var m = GP.m; var now = gp_("/sim/time/elapsed-sec");
    if (ra >= 10 and ra <= 2450 and !gpOff("SYS") and SY.acEss) {
        var ias = gp_("/instrumentation/airspeed-indicator/indicated-speed-kt"); var fl = gp_("/controls/flight/flaps"); var ldg = num(PFV("conf3")) ? math.abs(fl - 0.8) < 0.05 : fl > 0.95; var gear = gp_("/gear/gear[1]/position-norm") > 0.9;
        if (gnd or ph == 6) GP.max4 = nil; elsif (GP.max4 == nil or GP.max4 < ra) GP.max4 = ra;
        m[0] = gpMode1(ra, gp_("/velocities/vertical-speed-fps") * 60); m[2] = gpMode3(ra, gp_("/position/altitude-ft"), ph); m[3] = gpMode4(m[3], ra, ias, ldg, gear, ph); m[4] = gpMode5(ra, gpDots(ra));
    } else { for (var i = 0; i < 5; i += 1) m[i] = 0; GP.max3 = nil; if (gnd or ra < 10) GP.max4 = nil; }
    # PFD text and aural in the order of precedence of the original
    var x = m[0] == 2 ? ["PULL UP", "pullup"] : (m[3] == 3 ? ["TOO LOW TERRAIN", "tlterr"] : (m[3] == 1 ? ["TOO LOW GEAR", "tlgear"] : (m[3] == 2 ? ["TOO LOW FLAPS", "tlflaps"] : (m[4] ? ["GLIDESLOPE", "glide"] : (m[2] ? ["DONT SINK", "dontsink"] : (m[0] == 1 ? ["SINK RATE", "sinkrate"] : ["", ""]))))));
    if (x[0] != GP.txt) { GP.txt = x[0]; GP.t0 = now; GP.next = 0; } GP.light = m[0] or m[2] or m[3]; L_("GPWS_Warning_Active", GP.light ? 1 : 0); L_("GPWS_GS_Warning_Active", m[4] ? 1 : 0); setprop(MX ~ "gpws", x[0]);
    if (x[1] != "" and now >= GP.next) { GP.next = now + (x[1] == "pullup" ? 1.4 : 1.1); var p = MX ~ "snd/" ~ x[1]; setprop(p, 1); settimer(func { setprop(p, 0); }, 0.6); }
};
var startTaws = func { GP.tm = maketimer(0.125, gpStep); GP.tm.start(); };
