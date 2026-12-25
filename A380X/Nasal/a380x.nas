# A380X for FlightGear - systems glue. GPLv3
var speedT = nil;
# characteristic speeds from the lift curve of the flight model (1.23 x stall, 1.13 x for T.O)
var CLM = [1.70, 1.82, 2.2, 2.4, 2.55, 2.7]; var VFE = [340, 263, 222, 220, 196, 182];
var speeds = func {
    var w = getprop("/fdm/jsbsim/inertia/weight-lbs") or 1; var c = int((getprop("/controls/flight/flaps") or 0) * 5 + 0.5); if (c > 5) c = 5;
    var vs = func(cl) { return math.sqrt(w / (0.5 * 0.0023769 * 9096 * cl)) / 1.68781; };
    setprop("/sim/model/a380x/vls", 1.23 * vs(CLM[c])); setprop("/sim/model/a380x/v2", 1.29 * vs(CLM[2])); setprop("/sim/model/a380x/vapp", 1.23 * vs(CLM[5]) + 5);
    setprop("/sim/model/a380x/vgd", 1.6 * vs(CLM[0])); setprop("/sim/model/a380x/vs-ret", 1.4 * vs(CLM[1])); setprop("/sim/model/a380x/vf-ret", 1.38 * vs(CLM[2])); setprop("/sim/model/a380x/vfe-next", c < 5 ? VFE[c + 1] : 0);   # estimates
    var vm = VFE[c]; if ((getprop("/gear/gear[0]/position-norm") or 0) > 0 and vm > 250) vm = 250;
    var m = getprop("/velocities/mach") or 0; var ias = getprop("/instrumentation/airspeed-indicator/indicated-speed-kt") or 0; if (m > 0.6) vm = math.min(vm, ias * 0.89 / m);
    setprop("/sim/model/a380x/vmax", vm); setprop("/sim/model/a380x/overspeed", ias > vm + 4);
    setprop("/sim/model/a380x/cg-mac", 41 + ((getprop("/fdm/jsbsim/inertia/cg-x-in") or 0) + 132) / 483.6 * 100);
}
var ap = props.globals.getNode("/fdm/jsbsim/fbw/ap-on", 1);
var apUpdate = func {
    var h = getprop("/autopilot/locks/heading") or ""; var a = getprop("/autopilot/locks/altitude") or "";
    var on = (h != "" or a != "");
    if (on and !ap.getValue()) {
        setprop("/fdm/jsbsim/fbw/ap-bank-cmd-deg", 0); setprop("/fdm/jsbsim/fbw/ap-vs-cmd-fps", getprop("/velocities/vertical-speed-fps") or 0);
    }
    ap.setValue(on ? 1 : 0);
}
var reverse = func {
    var on = !(getprop("/controls/engines/engine[1]/reverser") or 0);
    if (on and !(getprop("/gear/gear[1]/wow") or 0)) return;
    foreach (var i; [1, 2]) { setprop("/controls/engines/engine["~i~"]/reverser", on); setprop("/fdm/jsbsim/propulsion/engine["~i~"]/reverser-angle-rad", on ? 2.2 : 0); interpolate("/engines/engine["~i~"]/reverser-pos-norm", on, 1.5); }
}
var start = func { foreach (var i; [0,1,2,3]) { setprop("/controls/engines/engine["~i~"]/cutoff", 0); } setprop("/fdm/jsbsim/propulsion/set-running", -1); }
var stop = func { foreach (var i; [0,1,2,3]) setprop("/controls/engines/engine["~i~"]/cutoff", 1); }
setlistener("/sim/signals/fdm-initialized", func {
    # the initial trim of FlightGear leaves nearly full aileron behind on in-air starts
    foreach (var c; ["aileron", "elevator", "rudder", "aileron-trim", "rudder-trim", "elevator-trim"]) setprop("/controls/flight/" ~ c, 0);
    foreach (var l; ["heading", "altitude"]) setlistener("/autopilot/locks/" ~ l, apUpdate, 1, 0);
    if ((getprop("/position/altitude-agl-ft") or 0) > 100) setprop("/controls/gear/brake-parking", 0);   # airborne start
    settimer(func { if (getprop("/sim/model/a380x/start-running")) start(); }, 1);
    speedT = maketimer(0.5, speeds); speedT.start();
    settimer(func { a380x_du.init(); }, 2);
    aircraft.livery.init("Aircraft/A380X/Models/Liveries");
    print("A380X: initialised");
});

# --- cockpit controls, called from Models/click.xml (tools/click.py)
var adj = func(p, d, lo, hi, wrap) { var v = (getprop(p) or 0) + d; if (wrap != nil) v = math.mod(v + wrap, wrap); if (lo != nil and v < lo) v = lo; if (hi != nil and v > hi) v = hi; setprop(p, v); };
var tog = func(p) { setprop(p, !(getprop(p) or 0)); };
var astep = 1000; var altstep = func { astep = astep == 1000 ? 100 : 1000; gui.popupTip("ALT " ~ astep ~ " ft"); };
var alt = func(d) { var v = getprop("/autopilot/settings/target-altitude-ft") or 0; v = d > 0 ? (int(v / astep + 0.001) + 1) * astep : (math.ceil(v / astep - 0.001) - 1) * astep; setprop("/autopilot/settings/target-altitude-ft", math.max(100, math.min(43000, v))); };
var L = "/autopilot/locks/"; var gsArm = 0;
var lat = func(m) { gsArm = 0; if (m == "dg-heading-hold" and (getprop(L ~ "heading") or "") == "") setprop("/autopilot/settings/heading-bug-deg", math.round(getprop("/orientation/heading-magnetic-deg"))); if (m == "true-heading-hold" and !(getprop("/autopilot/route-manager/active") or 0)) { gui.popupTip("NAV: kein aktiver Flugplan"); return; } setprop(L ~ "heading", m); };
var vert = func(m) { gsArm = 0; if (m == "vertical-speed-hold" and getprop(L ~ "altitude") != m) setprop("/autopilot/settings/vertical-speed-fpm", math.round((getprop("/velocities/vertical-speed-fps") or 0) * 60, 100)); setprop(L ~ "altitude", m); };
var apToggle = func { if (a380x_du.RLO.on) { a380x_du.RLO.on = 0; setprop("/controls/flight/rudder", 0); return; } if (ap.getValue()) { setprop(L ~ "heading", ""); setprop(L ~ "altitude", ""); gsArm = 0; } else { lat("dg-heading-hold"); vert("altitude-hold"); } };
var athr = func { if (getprop("/gear/gear[1]/wow") and (getprop(L ~ "speed") or "") == "" and (getprop("/engines/engine[1]/n1") or 0) < 60) return gui.popupTip("A/THR: at take-off thrust only"); setprop(L ~ "speed", (getprop(L ~ "speed") or "") == "speed-with-throttle" ? "" : "speed-with-throttle"); };
var appr = func { lat("nav1-hold"); gsArm = 1; };
var gsT = maketimer(0.5, func { if (gsArm and (getprop("/instrumentation/nav[0]/gs-in-range") or 0) and math.abs(getprop("/instrumentation/nav[0]/gs-needle-deflection-norm") or 1) < 0.15) { setprop(L ~ "altitude", "gs1-hold"); gsArm = 0; } }); gsT.start();
# autoland: thrust idle in the flare, autopilot off after touchdown
var retard = 0; var landT = maketimer(0.2, func { if (getprop(L ~ "altitude") != "gs1-hold") { retard = 0; return; }
    if (!retard and (getprop("/sim/model/a380x/ra-ft") or 0) < 25) { retard = 1; setprop(L ~ "speed", ""); foreach (var i; [0,1,2,3]) setprop("/controls/engines/engine[" ~ i ~ "]/throttle", 0); gui.popupTip("RETARD"); }
    if (retard and getprop("/gear/gear[1]/wow") and getprop("/gear/gear[2]/wow")) { setprop(L ~ "heading", ""); setprop(L ~ "altitude", ""); a380x_du.RLO.on = 1; } }); landT.start();
aircraft.light.new("/sim/model/a380x/beacon", [0.12, 0.95], "/controls/lighting/beacon"); aircraft.light.new("/sim/model/a380x/strobe", [0.06, 0.1, 0.06, 1.3], "/controls/lighting/strobe");
var baro = func(d) { var p = "/instrumentation/altimeter/setting-hpa"; setprop(p, d == 0 ? 1013.25 : (getprop(p) or 1013) + d); };
var RG = [10, 20, 40, 80, 160, 320, 640]; var rng = func(i, d) { var p = "/instrumentation/efis[" ~ i ~ "]/range-nm"; var c = getprop(p) or 20; var zp = "/sim/model/a380x/efis[" ~ i ~ "]/zoom"; var z = getprop(zp); if (z == nil) z = -1; if (z >= 0 or (c == 10 and d < 0)) { setprop(zp, math.max(-1, math.min(4, z - d))); return; } forindex (var k; RG) if (RG[k] == c) { setprop(p, RG[math.max(0, math.min(6, k + d))]); return; } setprop(p, 20); };
var master = func(i) { a380x_du.engMaster(i); };
