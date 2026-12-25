# Passenger bridges at the doors M1L and M2L. Uses the animated jetways of FlightGear (Nasal/jetways); where none is in reach two are set up beside the aircraft. GPLv3
var JW = { st: 0, b: [], own: [], t: 0, msg: "" };   # st 0 none 1 docking 2 docked 3 doors closing 4 retracting; b: [jetway, door]
var JWD = [[0, -28.84, -3.0, 1.0, 14], [2, -18.65, -3.6, 1.0, 3]];   # door, position m (aft, right, up), hood angle
var jwMod = func globals["jetways"]; var jwHdg = func gp_("/orientation/heading-deg");
setprop("/nasal/jetways/enabled", 1);   # loads the jetways of the airport in time
# FlightGear announces a jetway model before it has written its file: with a new FG home they stay invisible. So the files are made beforehand.
var jwFiles = func { var h = string.normpath(gp_("/sim/fg-home", "")) ~ "/runtime-jetways/"; for (var i = 0; i < 25; i += 1) if (io.stat(h ~ i ~ ".xml") == nil) io.write_properties(h ~ i ~ ".xml", props.Node.new({ "is-animated-jetway": 1 })); }; jwFiles();
var jwAt = func(x, y, z) { var c = geo.aircraft_position(); var h = jwHdg(); var p = gp_("/orientation/pitch-deg"); c.apply_course_distance(h, -x); c.apply_course_distance(h + 90, y); c.set_alt(c.alt() + z - x * math.tan(p * D2R)); return c; };
var jwDoor = func(k) jwAt(JWD[k][1], JWD[k][2], JWD[k][3]);
var jwRot = func(j) { var c = geo.Coord.new(); c.set_latlon(j.lat, j.lon, j.alt + j.rotunda_z); c.apply_course_distance(j.heading, j.rotunda_x); c.apply_course_distance(j.heading - 90, j.rotunda_y); return c; };
# distance rotunda - bridge head minus the shortest tunnel; nil when the bridge cannot reach the door
var jwReach = func(j, k) { var r = jwRot(j); var d = jwDoor(k); d.apply_course_distance(jwHdg() - 90, j.offset_entrance); var e = r.distance_to(d) - j.offset_extend; if (e < j.min_extend or e > j.max_extend) return nil; var side = geo.normdeg180(jwDoor(k).course_to(r) - jwHdg()); return side < -15 and side > -165 ? e : nil; };
# forward position of a bridge along the aircraft, so that two tunnels do not cross
var jwFwd = func(j) { var r = jwRot(j); var o = geo.aircraft_position(); return o.distance_to(r) * math.cos((o.course_to(r) - jwHdg()) * D2R); };
var jwFind = func {
    var A = []; var m = jwMod(); if (m == nil) return A; foreach (var j; m.jetways) { if (j == nil or j.extended or j.door_object.getpos() > 0.01) continue; var e = [jwReach(j, 0), jwReach(j, 1)]; if (e[0] != nil or e[1] != nil) append(A, [j, e, jwFwd(j)]); }
    var best = nil; foreach (var a; A) foreach (var b; A) if (a[0].id != b[0].id and a[1][0] != nil and b[1][1] != nil and a[2] > b[2]) { var s = a[1][0] + b[1][1]; if (best == nil or s < best[0]) best = [s, [[a[0], 0], [b[0], 1]]]; } if (best != nil) return best[1];
    foreach (var a; A) foreach (var k; [0, 1]) if (a[1][k] != nil and (best == nil or a[1][k] < best[0])) best = [a[1][k], [[a[0], k]]]; return best == nil ? [] : best[1];
};
# own bridge: rotunda m ahead of and m left of the door
var jwOwn = func(k, fwd, left) { var m = jwMod(); var D = JWD[k]; var r = jwAt(D[1] - fwd, D[2] - left, 0); var to = jwDoor(k); to.apply_course_distance(jwHdg() - 90, 2.4); var h = r.course_to(to) + (k ? -14 : 14); var o = geo.Coord.new(r); o.apply_course_distance(h, -2.04); var alt = geo.elevation(o.lat(), o.lon()); if (alt == nil) alt = gp_("/position/ground-elev-ft") * 0.3048; var j = m.Jetway.new("A380X", "glass", "", k, "None", o.lat(), o.lon(), alt, geo.normdeg(180 - h), 0, 0, 0, -60); if (j != nil) append(JW.own, j); return j; };
var jwEng = func { for (var i = 0; i < 4; i += 1) if (gp_("/engines/engine[" ~ i ~ "]/running")) return 1; return 0; };
var jwDock = func {
    if (JW.st) return; JW.msg = !plOk() or gp_("/controls/gear/brake-parking") < 0.5 ? "park" : (jwEng() ? "eng" : ""); if (JW.msg != "") return; setprop("/nasal/jetways/enabled", 1); if (jwMod() == nil or jwMod()["on_switch"] == nil) { JW.msg = "mod"; return; }
    foreach (var k; [0, 2]) plDoor(k, 0); var b = jwFind(); JW.msg = size(b) ? "found" : "own"; JW.t = 0; JW.st = 1; JW.b = b; if (!size(b)) { foreach (var q; [[0, 13, 17], [1, 5, 21]]) { var j = jwOwn(q[0], q[1], q[2]); if (j != nil) append(JW.b, [j, q[0]]); } }
    foreach (var e; JW.b) append(e, 0); if (!size(JW.b)) JW.st = 0;
};
var jwUndock = func { if (JW.st == 1) { foreach (var e; JW.b) if (e[0].extended) { e[0]._active = 1; e[0].retract(0); } JW.st = 4; } elsif (JW.st == 2) { foreach (var e; JW.b) plDoor(JWD[e[1]][0], 0); JW.st = 3; } };
var jwAll = func(p) { foreach (var e; JW.b) if (math.abs(e[0].door_object.getpos() - p) > 0.001) return 0; return 1; };
var jwTick = func(dt) {
    if (!JW.st) return; JW.t += dt; if (JW.st < 4 and !SY.gnd) JW.st = 3; if (JW.st == 2 and gp_("/velocities/groundspeed-kt") > 1.5) jwUndock();
    if (JW.st == 1) { foreach (var e; JW.b) if (!e[2] and JW.t > 3) { e[2] = 1; if (!e[0].extended) e[0].toggle(0, jwHdg(), jwDoor(e[1]), JWD[e[1]][4]); } if (JW.t > 4) { var l = []; foreach (var e; JW.b) if (e[0].extended) append(l, e); JW.b = l; if (!size(l)) { JW.st = 4; JW.msg = "far"; } elsif (jwAll(1)) { JW.st = 2; foreach (var e; l) plDoor(JWD[e[1]][0], 1); } } }
    elsif (JW.st == 3) { foreach (var e; JW.b) if (gp_(DP ~ JWD[e[1]][0] ~ "]") > 0.01) return; foreach (var e; JW.b) if (e[0].extended) { e[0]._active = 1; e[0].retract(0); } JW.st = 4; }
    elsif (JW.st == 4 and jwAll(0)) { var m = jwMod(); foreach (var j; JW.own) if (j.id < size(m.jetways) and m.jetways[j.id] != nil and m.jetways[j.id].node.getPath() == j.node.getPath()) j.remove(); JW.own = []; JW.b = []; JW.st = 0; }
};
LOADC.jetway = func(a) { if (num(a.a)) jwDock(); else jwUndock(); }; EFBC.jetway = LOADC.jetway;
