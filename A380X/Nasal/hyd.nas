# What a loss of hydraulic or electric power does to the flight controls, landing gear and brakes; failures; take-off thrust ratings. GPLv3
# Allocation of the actuators as on the F/CTL page (fctl.nas) and in the FlyByWire Rust sources: gear and normal brakes GREEN,
# alternate brakes (with accumulator) and steering YELLOW. The flight model reads the authorities (tools/gen_fdm.py).
var FB = "/fdm/jsbsim/fbw/"; var HY = { acc: 1, lb: 0, grv: 0, sp: [1,1,1,1,1,1,1,1,1], half: "" };
foreach (var i; [1,2,3,4,5,6,7,8]) props.globals.initNode(MX ~ "sp-pw[" ~ i ~ "]", 1, "DOUBLE"); props.globals.initNode(MX ~ "clb-thr", 0.95, "DOUBLE");
# failures: key, title, group. Keys of overhead buttons act through ov(), the others are looked up where they matter
var FAILS = [["fire1","Engine 1 fire",26],["fire2","Engine 2 fire",26],["fire3","Engine 3 fire",26],["fire4","Engine 4 fire",26],["fireapu","APU fire",26],
    ["eng1","Engine 1 flame-out",70],["eng2","Engine 2 flame-out",70],["eng3","Engine 3 flame-out",70],["eng4","Engine 4 flame-out",70],
    ["hydG","Green hydraulic leak",29],["hydY","Yellow hydraulic leak",29],["hyd1a","Engine 1 pump A",29],["hyd1b","Engine 1 pump B",29],["hyd2a","Engine 2 pump A",29],["hyd2b","Engine 2 pump B",29],["hyd3a","Engine 3 pump A",29],["hyd3b","Engine 3 pump B",29],["hyd4a","Engine 4 pump A",29],["hyd4b","Engine 4 pump B",29],
    ["gen1","Generator 1",24],["gen2","Generator 2",24],["gen3","Generator 3",24],["gen4","Generator 4",24],["apugen1","APU generator A",24],["apugen2","APU generator B",24],["essfeed","AC ESS feed",24],["bustie","Bus tie",24],
    ["prim1","PRIM 1",27],["prim2","PRIM 2",27],["prim3","PRIM 3",27],["sec1","SEC 1",27],["sec2","SEC 2",27],["sec3","SEC 3",27],["flaps","Flaps jammed",27],["slats","Slats jammed",27],["ths","Stabilizer jammed",27],
    ["bld1","Engine 1 bleed",36],["bld2","Engine 2 bleed",36],["bld3","Engine 3 bleed",36],["bld4","Engine 4 bleed",36],["pack1","Pack 1",21],["pack2","Pack 2",21],
    ["gearx","Gear extension / retraction",32],["brk","Normal and alternate brakes",32],["abrk","Autobrake / BTV",32],["nws","Nose wheel steering",32],["adr1","ADR 1",34],["adr2","ADR 2",34],["adr3","ADR 3",34],["ir1","IR 1",34],["ir2","IR 2",34],["ir3","IR 3",34],["wxr","Weather radar",34]];
var FATA = { "21": "AIR CONDITIONING", "24": "ELECTRICAL", "26": "FIRE", "27": "FLIGHT CONTROLS", "29": "HYDRAULICS", "32": "LANDING GEAR", "34": "NAVIGATION", "36": "PNEUMATIC", "70": "ENGINES" };
var failOn = func(k) { return substr(k, 0, 4) == "fire" ? (SY.fire[k] ? 1 : 0) : (FAIL[k] ? 1 : 0); };
var relight = func(i) { if (gp_(MX ~ "master[" ~ i ~ "]")) { setprop("/controls/engines/engine[" ~ i ~ "]/cutoff", 0); setprop("/fdm/jsbsim/propulsion/set-running", i); } };
var failSet = func(k, v) { if (FAIL[k] and !v and substr(k, 0, 3) == "eng") settimer(func relight(num(substr(k, 3)) - 1), 0.5); if (substr(k, 0, 4) == "fire") { SY.fire[k] = v; if (v and k != "fireapu") { SY.fire["dag" ~ substr(k, 4) ~ "1"] = 0; SY.fire["dag" ~ substr(k, 4) ~ "2"] = 0; } } else FAIL[k] = v; };
var failClear = func { SY.fire = {}; foreach (var k; keys(FAIL)) { failSet(k, 0); delete(FAIL, k); } HY.grv = 0; };
# gravity extension: only with the lever down, cannot be reversed without green pressure
var gearGravity = func { if (!gp_("/controls/gear/gear-down")) { gui.popupTip("L/G GRVTY: erst den Fahrwerkshebel auf DOWN"); return 0; } HY.grv = 1; return 1; };

var pwN = func(l) { var n = 0; foreach (var o; l) { var ok = 0; foreach (var k; o) if (fcPow(k)) ok = 1; n += ok; } return n / size(l); };
var spPow = func(n) { return fcPow(math.mod(n, 2) ? "Y" : "G") or ((n == 5 or n == 6) and (SY.acEss or SY.ac[2])) ? 1 : 0; };
var auth = func(k, v) { var p = FB ~ "auth-" ~ k; var o = gp_(p, 1); if (math.abs(o - v) > 0.001) setprop(p, math.abs(v - o) < 0.03 ? v : o + clampv(v - o, -0.15, 0.15)); };
var authN = func(k, v) { var p = FB ~ "auth-" ~ k; if (gp_(p, 1) != v) setprop(p, v); };
var hydStep = func(dt) {
    var comp = 0; foreach (var k; ["prim1","prim2","prim3","sec1","sec2","sec3"]) if (ov(k)) comp = 1; var G_ = fcPow("G") ? 1 : 0; var Y_ = fcPow("Y") ? 1 : 0;
    var roll = 0; for (var i = 1; i < 9; i += 1) { var s = spPow(i) and comp; HY.sp[i] += clampv(s - HY.sp[i], -dt, dt * 1.5); setprop(MX ~ "sp-pw[" ~ i ~ "]", HY.sp[i]); if (i > 2) roll += s; } var all = 0; for (var i = 1; i < 9; i += 1) all += HY.sp[i];
    auth("elev", comp * pwN([["G","EHA"],["G","ESS"],["Y","EHA"],["Y","ESS"]])); auth("ail", comp * (0.6 * pwN([["G","Y"],["Y","ESS"],["G","EHA"]]) + 0.4 * roll / 6)); auth("rud", pwN([["Y","ESS","G","EHA"],["G","ESS","Y","AC1"]]));
    authN("ths", (G_ or Y_) and !FAIL["ths"] ? 1 : 0); authN("flap", FAIL["flaps"] ? 0 : (G_ + Y_) / 2); authN("slat", FAIL["slats"] ? 0 : (G_ + (SY.acEss ? 1 : 0)) / 2); authN("spl", all / 8); authN("gear", G_ and !FAIL["gearx"] ? 1 : 0); authN("nws", Y_ and !FAIL["nws"] ? 1 : 0);
    # brakes: pressure of green or yellow, then about seven applications from the accumulator
    var b = math.max(gp_("/controls/gear/brake-left"), gp_("/controls/gear/brake-right")); if (FAIL["brk"]) { authN("brk", 0); } elsif (G_ or Y_) { HY.acc = Y_ ? math.min(1, HY.acc + dt / 20) : HY.acc; authN("brk", 1); } else { HY.acc = math.max(0, HY.acc - math.max(0, b - HY.lb) / 7); authN("brk", HY.acc > 0.02 ? 0.7 : 0); } HY.lb = b; L_("HYD_BRAKE_ALTN_ACC_PRESS", 3000 * math.max(Y_, HY.acc)); setprop(MX ~ "brk-acc", HY.acc);
    if (HY.grv and !gp_("/controls/gear/gear-down") and G_) HY.grv = 0; var gv = HY.grv and gp_("/controls/gear/gear-down") ? 1 : 0; if (gp_(FB ~ "gear-grv") != gv) setprop(FB ~ "gear-grv", gv);
    thrStep(dt);
};

# ---------- take-off thrust: TOGA, FLEX, DERATED; derated climb ----------
# corrected N1 of the Trent 900 take-off rating from ThrustLimits_A380X.hpp: altitude, corner point, limit point, flat, last, flex at 100 deg
var TOL = [[-2000,48,55,81.351,79.37,61.535],[-1000,46,55,82.605,80.12,62.105],[0,44,55,83.832,80.776,62.655],[500,42,52,84.21,81.618,62.655],[1000,42,52,84.579,81.712,62.655],[2000,40,50,85.594,82.72,62.655],[3000,36,48,86.657,83.167,61.96],[4000,32,46,87.452,83.332,61.206],[5000,29,44,88.833,84.166,61.206],[6000,25,42,90.232,84.815,61.206],[7000,21,40,91.711,85.565,61.258],[8000,17,38,93.247,86.225,61.777],[9000,15,36,94.031,86.889,60.968],[10000,13,34,94.957,88.044,60.935],[12000,11,30,95.568,88.818,58.677],[14000,10,26,95.372,89.311,59.965],[16600,5,22,96.56,89.816,57.189]];
var toCn1 = func(alt, t) { var i = 0; while (i < size(TOL) - 2 and TOL[i + 1][0] < alt) i += 1; var a = TOL[i]; var b = TOL[i + 1]; var f = clampv((alt - a[0]) / (b[0] - a[0]), 0, 1); var v = []; for (var k = 1; k < 6; k += 1) append(v, a[k] + (b[k] - a[k]) * f); if (t <= v[0]) return v[2]; if (t > v[1]) return v[3] + (v[4] - v[3]) * (t - v[1]) / (100 - v[1]); return v[2] + (v[3] - v[2]) * (t - v[0]) / (v[1] - v[0]); };
# throttle position of the flight model that gives the thrust of a flex temperature (thrust goes with about N1^3.3, in the model with the square of the position)
var flexPos = func(t, oat=nil, alt=nil) { if (oat == nil) oat = gp_("/environment/temperature-degc", 15); if (alt == nil) alt = gp_("/instrumentation/altimeter/pressure-alt-ft"); return clampv(math.pow(toCn1(alt, t) / toCn1(alt, oat), 1.65), 0.8, 1); };
var TH = { on: 0, pos: 1, lim: ["TOGA", 100, nil], act: 0 };
var thrStep = func(dt) {
    var m = num(PFV("tomode")) or 0; var ft = num(PFV("flextemp")) or 0; var dr = num(PFV("derate")) or 0; var oat = gp_("/environment/temperature-degc", 15); var ok = (m == 1 and ft > oat) or (m == 2 and dr > 0); var gnd = SY.gnd; var ph = gp_(MX ~ "phase"); var lv = 0; for (var i = 0; i < 4; i += 1) lv = math.max(lv, gp_("/controls/engines/engine[" ~ i ~ "]/throttle"));
    if (ok and gnd and gp_("/velocities/groundspeed-kt") < 40) TH.pos = m == 1 ? flexPos(ft, oat) : math.sqrt(1 - 0.04 * dr); TH.act = ok and (gnd and ph < 5 or ph == 1); var to = TH.act ? 1 : 0; TH.on = gnd and lv < 0.3 ? to : TH.on + clampv(to - TH.on, -0.12 * dt, 0.5 * dt); setprop(FB ~ "flex-pos", TH.pos); setprop(FB ~ "flex-on", TH.on);
    setprop(MX ~ "clb-thr", 0.95 * math.sqrt(1 - 0.05 * (num(PFV("clbder")) or 0))); var at = atOn(); var c = gp_(MX ~ "clb-thr") * 100;
    if (TH.act and lv < 0.97) TH.lim = [m == 1 ? "FLX" : sprintf("D%02d", dr), TH.pos * 100, m == 1 ? ft : nil]; elsif (gnd or (lv > 0.96 and !at) or (ph == 1 and !at)) TH.lim = ["TOGA", 100, nil]; elsif (at or lv < 0.85) TH.lim = ["CLB", c, nil]; else TH.lim = ["MCT", 97, nil];
    L_("AUTOTHRUST_THRUST_LIMIT_TYPE", { TOGA: 4, MCT: 2, CLB: 1 }[TH.lim[0]] or 3); L_("AUTOTHRUST_THRUST_LIMIT", TH.lim[1]); L_("AIRLINER_TO_FLEX_TEMP", m == 1 and ft ? ft : 0);
};
