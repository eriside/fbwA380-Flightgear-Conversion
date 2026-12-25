# Payload: 484 seats in 14 cabin stations, 3 cargo holds, boarding, doors, centre of gravity. After payload.rs / A380Payload.tsx of FlyByWire. GPLv3
# Percent MAC is that of this flight model (same as MX cg-mac on PFD and FMS), not the separate loadsheet constants of FlyByWire.
var PLP = [[28,75.7,0],[28,75.7,0],[39,30.6,1],[50,30.6,1],[43,30.6,1],[48,-11.1,2],[40,-11.1,2],[36,-11.1,2],[42,-46.9,3],[40,-46.9,3],[14,60.8,4],[30,11.7,5],[28,11.7,5],[18,-29.3,6]];   # seats, arm ft, point mass of the flight model
var PLC = [[28577,67.4],[20310,-18.5],[2513,-52.9]]; var MAXPAX = 484; var MAXCARGO = 51400; var OEWKG = EMPTY * 0.45359237; var OEWX = 16;
# doors: 0-9 main deck 1L 1R .. 5L 5R, 10 upper deck 1L, 11 cargo forward, 12 cargo aft
var DOORN = ["M1L","M1R","M2L","M2R","M3L","M3R","M4L","M4R","M5L","M5R","U1L","CARGO FWD","CARGO AFT"]; var DP = MX ~ "door-pos["; for (var i = 0; i < 13; i += 1) props.globals.initNode(DP ~ i ~ "]", 0, "DOUBLE");
var FRONT = [10,13,12,11,1,0,9,8,7,6,5,4,3,2]; var REAR = [13,12,11,10,9,8,7,6,5,4,3,2,1,0]; var BAGENT = [[0, FRONT], [2, [1,0,9,8,7,6,5,2,3,4,10,11,12,13]], [6, REAR], [8, REAR], [10, [10,13,12,11,9,8,7,6,5,4,3,2,1,0]]];
var PL = { act: [], des: [], c: [9072, 6804, 907], cd: [9072, 6804, 907], pw: 84, bw: 20, rate: 0, on: 0, up: 0, t: 0, door: [], ver: 0, js: "", jv: -1 };
foreach (var s; PLP) { var a = []; var b = []; for (var i = 0; i < s[0]; i += 1) { append(a, 1); append(b, 1); } append(PL.act, a); append(PL.des, b); } for (var i = 0; i < 13; i += 1) append(PL.door, 0);
var plN = func(v) { var n = 0; foreach (var x; v) n += x; return n; }; var plPax = func(l) { var n = 0; foreach (var v; l) n += plN(v); return n; }; var plSum = func(v) v[0] + v[1] + v[2];
var doorOpen = func(i) gp_(DP ~ i ~ "]") > 0.99; var anyDoor = func { for (var i = 0; i < 13; i += 1) if (PL.door[i] or gp_(DP ~ i ~ "]") > 0.01) return 1; return 0; };
var plOk = func SY.gnd and gp_("/velocities/groundspeed-kt") < 1; var plInst = func gp_("/engines/engine[0]/running") or gp_("/engines/engine[3]/running");   # engines running: only instant loading, as in the flyPad
# weight in kg and moment in kg ft of a loading
var plMass = func(l, c) { var w = OEWKG; var m = OEWKG * OEWX; forindex (var i; PLP) { var k = plN(l[i]) * PL.pw; w += k; m += k * PLP[i][1]; } forindex (var i; PLC) { w += c[i]; m += c[i] * PLC[i][1]; } return [w, m]; };
var toMac = func(x) 41 + (132 - 12 * x) / 483.6 * 100;
var plApply = func { var w = [0,0,0,0,0,0,0]; forindex (var i; PLP) w[PLP[i][2]] += plN(PL.act[i]) * PL.pw; w = w ~ PL.c; forindex (var i; w) { var p = "/fdm/jsbsim/inertia/pointmass-weight-lbs[" ~ i ~ "]"; var v = w[i] / 0.45359237; if (math.abs(gp_(p) - v) > 0.5) setprop(p, v); } };
var plRnd = func(v, from, n) { var o = []; forindex (var i; v) if (v[i] == from) append(o, i); while (n > 0 and size(o)) { var k = int(rand() * size(o)); v[o[k]] = 1 - from; o[k] = o[size(o) - 1]; pop(o); n -= 1; } return n; };
var plStation = func(i, n) { n = clampv(n, 0, PLP[i][0]); var h = plN(PL.des[i]); plRnd(PL.des[i], n > h ? 0 : 1, math.abs(n - h)); };
var plSetPax = func(n) {
    n = clampv(int(n), 0, MAXPAX); if (n == plPax(PL.des)) return; var r = n; for (var i = 13; i > 0; i -= 1) { var k = math.min(int(math.ceil(PLP[i][0] / MAXPAX * 100 - 1e-6) / 100 * n + 1e-6), PLP[i][0], r); r -= k; plStation(i, k); } plStation(0, r);
    r = n - plPax(PL.des); for (var i = 1; i < 14 and r > 0; i += 1) r = plRnd(PL.des[i], 0, r);
};
var plSetCargo = func(pax, freight) { var t = clampv(math.round(pax * PL.bw + freight), 0, MAXCARGO); var r = t; foreach (var i; [2, 1]) { PL.cd[i] = math.round(t * PLC[i][0] / MAXCARGO); r -= PL.cd[i]; } PL.cd[0] = r; };
var plFreight = func math.max(plSum(PL.cd) - plPax(PL.des) * PL.bw, 0);
var plZfw = func(kg) { var x = kg - OEWKG; var u = PL.pw + PL.bw; var n = clampv(math.round(x / u), 0, MAXPAX); plSetPax(n); plSetCargo(n, clampv(x - n * u, 0, MAXCARGO)); };
# shift the planned cargo between the holds so that the zero fuel CG comes close to the middle of the envelope
var plBalance = func(want=34) { var t = plSum(PL.cd); var b = math.min(PL.cd[2], PLC[2][0]); var best = nil; for (var i = 0; i <= 100; i += 1) { var a = (t - b) * i / 100; if (a > PLC[1][0] or t - b - a > PLC[0][0]) continue; var c = [t - b - a, a, b]; var m = plMass(PL.des, c); var e = math.abs(toMac(m[1] / m[0]) - want); if (best == nil or e < best[0]) best = [e, c]; } if (best != nil) { PL.cd = [math.round(best[1][0]), math.round(best[1][1]), 0]; PL.cd[2] = t - PL.cd[0] - PL.cd[1]; } };
var plDone = func { for (var i = 0; i < 3; i += 1) if (math.abs(PL.c[i] - PL.cd[i]) > 0.5) return 0; forindex (var s; PLP) { var a = PL.act[s]; var d = PL.des[s]; forindex (var i; a) if (a[i] != d[i]) return 0; } return 1; };
var plInstant = func { forindex (var s; PLP) PL.act[s] = PL.des[s] ~ []; PL.c = PL.cd ~ []; PL.on = 0; PL.ver += 1; plApply(); };
var plSame = func(s) { var a = PL.act[s]; var d = PL.des[s]; forindex (var i; a) if (a[i] != d[i]) return 0; return 1; };
# one passenger per open door (or one in all without an open door), 60 kg cargo
var plOne = func(order) { foreach (var s; order) { if (plSame(s)) continue; var a = PL.act[s]; var d = PL.des[s]; var add = plN(d) > plN(a); var o = []; forindex (var i; a) if (a[i] != d[i] and d[i] == add) append(o, i); if (size(o)) { var k = o[int(rand() * size(o))]; a[k] = d[k]; } return; } };
var plStep = func { var any = 0; foreach (var b; BAGENT) if (doorOpen(b[0])) { any = 1; plOne(b[1]); } if (!any) plOne(FRONT); for (var i = 0; i < 3; i += 1) { var e = PL.cd[i] - PL.c[i]; if (e != 0) { PL.c[i] += clampv(e, -60, 60); break; } } };
var plTime = func { var n = 0; foreach (var b; BAGENT) n += PL.door[b[0]] ? 1 : 0; return math.max(math.abs(plPax(PL.des) - plPax(PL.act)) / math.max(n, 1), (math.abs(PL.cd[0] - PL.c[0]) + math.abs(PL.cd[1] - PL.c[1]) + math.abs(PL.cd[2] - PL.c[2])) / 60) * [0, 0.5, 5][PL.rate]; };
# cabin sounds: murmur with passengers aboard, boarding / deboarding, announcement when complete and the welcome 10 s later
var SN = MX ~ "snd/"; var PS = { wel: nil, t: 0 }; foreach (var k; ["cabin", "boarding", "deboarding", "boarded", "welcome"]) { props.globals.initNode(SN ~ k, 0, "BOOL"); props.globals.initNode(SN ~ k ~ "-vol", 1, "DOUBLE"); } foreach (var k; ["cabin-on", "announce-on"]) props.globals.initNode(SN ~ k, 1, "BOOL").setAttribute("userarchive", 1);
var plSaid = func { if (plPax(PL.act) > 0 and gp_(SN ~ "announce-on") and SY.acEss) { setprop(SN ~ "boarded", 0); setprop(SN ~ "welcome", 0); PS.wel = 0; } };
var plSounds = func(dt) {
    var on = gp_(SN ~ "cabin-on"); var n = plPax(PL.act); var d = plPax(PL.des); setprop(SN ~ "cabin", on and n > 0 ? 1 : 0); setprop(SN ~ "cabin-vol", (0.35 + 0.65 * n / MAXPAX) * (SY.gnd ? 1 : 0.35)); setprop(SN ~ "boarding", on and PL.on and d > n ? 1 : 0); setprop(SN ~ "deboarding", on and PL.on and d < n ? 1 : 0);
    if (PS.wel != nil) { PS.wel += dt; if (PS.wel > 0.4) setprop(SN ~ "boarded", 1); if (PS.wel > 10) setprop(SN ~ "welcome", 1); if (PS.wel > 45 or n == 0) { PS.wel = nil; setprop(SN ~ "boarded", 0); setprop(SN ~ "welcome", 0); } }
};
var plStart = func { if (!plOk()) return 0; PL.up = plPax(PL.des) > plPax(PL.act); if (PL.rate == 0 or plInst()) { plInstant(); if (PL.up) plSaid(); } else { PL.on = 1; PL.t = 0; PL.ver += 1; } touch(); return 1; };
var plTick = func(dt) {
    for (var i = 0; i < 13; i += 1) { var p = gp_(DP ~ i ~ "]"); if (p != PL.door[i]) { var s = dt / (i > 10 ? 25 : 8); setprop(DP ~ i ~ "]", p < PL.door[i] ? math.min(PL.door[i], p + s) : math.max(PL.door[i], p - s)); PL.ver += 1; } }
    if (PL.on) { if (!plOk()) { PL.on = 0; PL.ver += 1; } elsif (plInst()) { plInstant(); if (PL.up) plSaid(); } else { PL.t += dt; var st = [0, 0.5, 5][PL.rate]; var n = 0; while (PL.t >= st and n < 20) { PL.t -= st; n += 1; plStep(); } if (n) PL.ver += 1; if (plDone()) { PL.on = 0; PL.ver += 1; if (PL.up) plSaid(); touch(); } } } plApply(); jwTick(dt); plSounds(dt);
};
var plDoor = func(i, v) { if (i < 0 or i > 12 or (v and (!plOk() or EB.tug))) return; PL.door[i] = v ? 1 : 0; PL.ver += 1; }; var plClose = func { for (var i = 0; i < 13; i += 1) plDoor(i, 0); };
var plOfp = func {
    if (OFP.d == nil) return 0; var u = ofpGet("params/units", "kgs") == "lbs" ? 0.45359237 : 1; var N = func(a, b) { var v = num(ofpGet("weights/" ~ a)); if (v == nil) v = num(ofpGet("weights/" ~ b)); return v; };
    var pw = N("pax_weight", "pax_weight"); var bw = N("bag_weight", "bag_weight"); if (pw != nil and pw > 0) PL.pw = clampv(pw * u, 10, 250); if (bw != nil and bw > 0) PL.bw = clampv(bw * u, 1, 250);
    var n = N("pax_count_actual", "pax_count") or 0; var bags = N("bag_count_actual", "bag_count"); if (bags == nil) bags = n; var fr = N("freight_added", "freight_added"); if (fr == nil) fr = (N("cargo", "cargo") or 0) - bags * PL.bw / u; plSetPax(n); plSetCargo(bags, math.max(fr, 0) * u); PL.ver += 1; return 1;
};
loadZfw = func(t) { plZfw(t * 1000); plInstant(); };
var plJson = func {
    if (PL.jv != PL.ver) { PL.jv = PL.ver; var f = func(l) { var o = []; foreach (var v; l) { var s = ""; foreach (var x; v) s ~= x; append(o, s); } return o; }; PL.seats = "\"a\":" ~ json(f(PL.act)) ~ ",\"d\":" ~ json(f(PL.des)); }
    var A = plMass(PL.act, PL.c); var D = plMass(PL.des, PL.cd); var gw = gwT() * 1000; var fk = math.max(gw - A[0], 0); var fm = gw * (132 - (gp_(MX ~ "cg-mac") - 41) * 4.836) / 12 - A[1]; var cg = func(m, w) math.round(toMac(m / w), 0.01); var dr = []; for (var i = 0; i < 13; i += 1) append(dr, math.round(gp_(DP ~ i ~ "]"), 0.01));
    var o = json({ c: PL.c, cd: PL.cd, pax: plPax(PL.act), paxd: plPax(PL.des), pw: PL.pw, bw: PL.bw, rate: PL.rate, on: PL.on, inst: plInst() ? 1 : 0, ok: plOk() ? 1 : 0, t: plTime(), fob: fk, zfw: A[0], zfwd: D[0], gw: gw, gwd: D[0] + fk, zcg: cg(A[1], A[0]), zcgd: cg(D[1], D[0]), gcg: math.round(gp_(MX ~ "cg-mac"), 0.01), gcgd: cg(D[1] + fm, D[0] + fk), door: dr, dord: PL.door, jw: JW.st, jwm: JW.msg, sc: gp_(SN ~ "cabin-on"), sa: gp_(SN ~ "announce-on") }); return substr(o, 0, size(o) - 1) ~ "," ~ PL.seats ~ "}";
};
# commands of the browser: plan only while nobody is boarding
var plEdit = func(f) { if (!PL.on and plOk()) { f(); PL.ver += 1; } }; var plNum = func(a, lo, hi) { var v = num(a.a); return v == nil ? nil : clampv(v, lo, hi); };
var LOADC = {
    plpax: func(a) { plEdit(func { var n = plNum(a, 0, MAXPAX); if (n != nil) { var f = plFreight(); plSetPax(n); plSetCargo(n, f); } }); }, plfreight: func(a) { plEdit(func { var n = plNum(a, 0, MAXCARGO); if (n != nil) plSetCargo(plPax(PL.des), n); }); },
    plzfw: func(a) { plEdit(func { var n = plNum(a, 300, 373); if (n != nil) plZfw(n * 1000); }); }, plgw: func(a) { plEdit(func { var n = plNum(a, 300, 580); if (n != nil) plZfw(clampv(n - fobT(), 300, 373) * 1000); }); },
    plseat: func(a) { plEdit(func { var s = num(a.a); var i = num(a.b); if (s == nil or i == nil or s < 0 or s > 13 or i < 0 or i >= PLP[s][0]) return; var f = plFreight(); PL.des[s][i] = 1 - PL.des[s][i]; plSetCargo(plPax(PL.des), f); }); }, plhold: func(a) { plEdit(func { var i = num(a.a); var v = num(a.b); if (i != nil and v != nil and i >= 0 and i < 3) PL.cd[i] = clampv(math.round(v), 0, PLC[i][0]); }); },
    plpw: func(a) { plEdit(func { var n = plNum(a, 10, 250); if (n != nil) PL.pw = n; }); }, plbw: func(a) { plEdit(func { var n = plNum(a, 1, 250); if (n != nil) { var f = plFreight(); PL.bw = n; plSetCargo(plPax(PL.des), f); } }); },
    plrate: func(a) { PL.rate = clampv(int(num(a.a) or 0), 0, 2); PL.ver += 1; }, plofp: func(a) { plEdit(plOfp); }, plsnd: func(a) { setprop(SN ~ (a.a == "a" ? "announce-on" : "cabin-on"), num(a.b) ? 1 : 0); if (a.a == "a" and !num(a.b)) { PS.wel = nil; setprop(SN ~ "boarded", 0); setprop(SN ~ "welcome", 0); } }, plbal: func(a) { plEdit(func plBalance()); }, plgo: func(a) { if (num(a.a)) plStart(); else { PL.on = 0; PL.ver += 1; } }, plout: func(a) { plEdit(func { plSetPax(0); plSetCargo(0, 0); }); plStart(); }, pldoor: func(a) { plDoor(int(num(a.a) or 0), num(a.b)); }
};
foreach (var k; keys(LOADC)) EFBC[k] = LOADC[k];
