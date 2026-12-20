import 'dart:io';
import 'dart:math';
import 'package:camera/camera.dart';
import 'package:cuber/cuber.dart' as cb;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

const faces = 'URFDLB';
const names = ['Putih', 'Merah', 'Hijau', 'Kuning', 'Oranye', 'Biru'];
const colors = <Color>[Colors.white, Colors.red, Colors.green, Colors.yellow, Colors.orange, Colors.blue];
// Prototipe warna relatif: [r/jumlah, g/jumlah, kecerahan relatif] untuk U R F D L B.
const proto = [
  [.34, .34, 1.0], [.72, .14, .5], [.18, .60, .6], [.52, .45, .95], [.72, .26, .8], [.12, .27, .4]
];
// Sudut pandang kubus 3D (yaw, pitch) untuk tiap slot sisi saat scan.
const views = [
  Offset(-.5, .9), Offset(-1.2, .45), Offset(-.3, .45), Offset(-.5, -.9), Offset(1.2, .45), Offset(2.8, .45)
];

void main() => runApp(MaterialApp(title: 'Kubus Pintar', theme: ThemeData.dark(useMaterial3: true), home: const Home()));

// ---------- Geometri kubus ----------
class St {
  final List<int> p, n;
  St(this.p, this.n);
}

St mk(int f, int i) {
  final r = i ~/ 3, c = i % 3;
  switch (f) {
    case 0:
      return St([c - 1, 1, r - 1], [0, 1, 0]);
    case 1:
      return St([1, 1 - r, 1 - c], [1, 0, 0]);
    case 2:
      return St([c - 1, 1 - r, 1], [0, 0, 1]);
    case 3:
      return St([c - 1, -1, 1 - r], [0, -1, 0]);
    case 4:
      return St([-1, 1 - r, c - 1], [-1, 0, 0]);
    default:
      return St([1 - c, 1 - r, -1], [0, 0, -1]);
  }
}

final List<St> sts = [for (var i = 0; i < 54; i++) mk(i ~/ 9, i % 9)];
final Map<String, int> keyIdx = {for (var i = 0; i < 54; i++) '${sts[i].p}${sts[i].n}': i};
int axisOf(List<int> n) => n.indexWhere((e) => e != 0);

List<int> rot(List<int> v, int a) {
  final x = v[0], y = v[1], z = v[2];
  if (a == 0) return [x, z, -y];
  if (a == 1) return [-z, y, x];
  return [y, -x, z];
}

const axes = [1, 0, 2, 1, 0, 2];

List<int> applyMove(List<int> s, String m) => applyMoveG(s, m, sts, keyIdx);

List<int> applyMoveG(List<int> s, String m, List<St> g, Map<String, int> key) {
  final fi = faces.indexOf(m[0]), ax = axes[fi], sg = fi < 3 ? 1 : -1;
  final cnt = m.length == 1 ? 1 : (m[1] == '2' ? 2 : 3);
  final times = sg == 1 ? cnt : (4 - cnt) % 4;
  final out = List<int>.from(s);
  for (var i = 0; i < g.length; i++) {
    if (g[i].p[ax] != sg) continue;
    var p = g[i].p, n = g[i].n;
    for (var t = 0; t < times; t++) {
      p = rot(p, ax);
      n = rot(n, ax);
    }
    out[key['$p$n']!] = s[i];
  }
  return out;
}

// ---------- Menentukan arah sisi otomatis ----------
final List<List<int>> groups = () {
  final mp = <String, List<int>>{};
  for (var i = 0; i < 54; i++) {
    mp.putIfAbsent('${sts[i].p}', () => <int>[]).add(i);
  }
  return [
    for (final g in mp.values)
      if (g.length > 1) (g..sort((a, b) => axisOf(sts[a].n).compareTo(axisOf(sts[b].n))))
  ];
}();

String kk(Iterable<int> c) => (c.toList()..sort()).join();
final Map<String, int> homeIdx = {for (var q = 0; q < groups.length; q++) kk(groups[q].map((i) => i ~/ 9)): q};
int sgn(List<int> p) => p[0] * p[1] * p[2];
bool eq3(List<int> a, List<int> b) => a[0] == b[0] && a[1] == b[1] && a[2] == b[2];

int score(List<int> s) {
  final used = <int>{};
  var n = 0;
  for (final g in groups) {
    final c = [for (final i in g) s[i]];
    final q = homeIdx[kk(c)];
    if (q == null || used.contains(q)) continue;
    if (g.length == 3) {
      final h = [for (final i in groups[q]) i ~/ 9];
      final same = sgn(sts[g[0]].p) == sgn(sts[groups[q][0]].p);
      final ok = same
          ? (eq3(c, [h[0], h[1], h[2]]) || eq3(c, [h[1], h[2], h[0]]) || eq3(c, [h[2], h[0], h[1]]))
          : (eq3(c, [h[0], h[2], h[1]]) || eq3(c, [h[2], h[1], h[0]]) || eq3(c, [h[1], h[0], h[2]]));
      if (!ok) continue;
    }
    used.add(q);
    n++;
  }
  return n;
}

List<int> rotG(List<int> g) => [for (var i = 0; i < 9; i++) g[3 * (2 - i % 3) + i ~/ 3]];

(List<int>, List<int>, int) orient(List<List<int>> by, List<List<int>> bi) {
  var best = <int>[], bsrc = <int>[], bs = -1;
  for (var m = 0; m < 4096 && bs < 20; m++) {
    final s = <int>[], src = <int>[];
    for (var f = 0; f < 6; f++) {
      var g = by[f], h = bi[f];
      for (var k = 0; k < ((m >> (2 * f)) & 3); k++) {
        g = rotG(g);
        h = rotG(h);
      }
      s.addAll(g);
      src.addAll(h);
    }
    final sc = score(s);
    if (sc > bs) {
      bs = sc;
      best = s;
      bsrc = src;
    }
  }
  return (best, bsrc, bs);
}

/// Jika susunan belum valid, tukar pasangan stiker yang warnanya paling "mirip" sampai semua sudut dan sisi valid.
List<int> repair(List<int> st, List<int> src, List<List<double>> ft, List<List<double>> rf) {
  final s = List<int>.from(st);
  double cost(int q, int c) => (pow(ft[src[q]][0] - rf[c][0], 2) + pow(ft[src[q]][1] - rf[c][1], 2) + pow(ft[src[q]][2] - rf[c][2], 2)).toDouble();
  for (var it = 0; it < 6; it++) {
    final cur = score(s);
    if (cur == 20) break;
    var bg = 0, ba = -1, bb = -1;
    var bd = double.infinity;
    for (var a = 0; a < 54; a++) {
      if (a % 9 == 4) continue;
      for (var b = a + 1; b < 54; b++) {
        if (b % 9 == 4 || s[a] == s[b]) continue;
        final oa = s[a], ob = s[b];
        s[a] = ob;
        s[b] = oa;
        final gain = score(s) - cur;
        s[a] = oa;
        s[b] = ob;
        if (gain > 0) {
          final d = cost(a, ob) + cost(b, oa) - cost(a, oa) - cost(b, ob);
          if (gain > bg || (gain == bg && d < bd)) {
            bg = gain;
            bd = d;
            ba = a;
            bb = b;
          }
        }
      }
    }
    if (ba < 0) break;
    final t = s[ba];
    s[ba] = s[bb];
    s[bb] = t;
  }
  return s;
}

// ---------- Pengolahan warna ----------
List<List<double>> sample(Uint8List bytes) => sampleN(bytes, 3);
List<List<double>> sample2(Uint8List bytes) => sampleN(bytes, 2);

List<List<double>> sampleN(Uint8List bytes, int n) => sampleIm(img.decodeJpg(bytes)!, n);

/// Ketajaman: jumlah selisih piksel bertetangga di area tengah (makin besar makin tajam).
double sharpness(img.Image im) {
  final side = min(im.width, im.height) * 0.7;
  final x0 = (im.width - side) / 2, y0 = (im.height - side) / 2;
  var e = 0.0;
  for (var a = 0; a < 60; a++) {
    for (var b = 0; b < 60; b++) {
      final x = (x0 + side * a / 60).toInt(), y = (y0 + side * b / 60).toInt();
      final p = im.getPixel(x, y), q = im.getPixel(x + 2, y), r = im.getPixel(x, y + 2);
      final lp = (p.r + p.g + p.b).toDouble(), lq = (q.r + q.g + q.b).toDouble(), lr = (r.r + r.g + r.b).toDouble();
      e += (lp - lq).abs() + (lp - lr).abs();
    }
  }
  return e;
}

/// Dari beberapa foto, pakai yang paling tajam.
List<List<double>> bestOf(List<Uint8List> shots, int n) {
  img.Image? best;
  var bs = -1.0;
  for (final b in shots) {
    final im = img.decodeJpg(b);
    if (im == null) continue;
    final sh = sharpness(im);
    if (sh > bs) {
      bs = sh;
      best = im;
    }
  }
  return sampleIm(best!, n);
}

(List<List<double>>, double) scanN(Uint8List bytes, int n) {
  final im = img.decodeJpg(bytes)!;
  return (sampleIm(im, n), sharpness(im));
}

(List<List<double>>, double) scan3(Uint8List b) => scanN(b, 3);
(List<List<double>>, double) scan2(Uint8List b) => scanN(b, 2);

List<List<double>> bestOf3(List<Uint8List> shots) => bestOf(shots, 3);
List<List<double>> bestOf2(List<Uint8List> shots) => bestOf(shots, 2);

List<List<double>> sampleIm(img.Image im, int n) {
  final side = min(im.width, im.height) * 0.7;
  final x0 = (im.width - side) / 2, y0 = (im.height - side) / 2, c = side / n;
  return List.generate(n * n, (i) {
    final px = <List<double>>[];
    for (var a = 0; a < 15; a++) {
      for (var b = 0; b < 15; b++) {
        final p = im.getPixel((x0 + c * (i % n + .3 + .4 * a / 14)).toInt(), (y0 + c * (i ~/ n + .3 + .4 * b / 14)).toInt());
        px.add([p.r.toDouble(), p.g.toDouble(), p.b.toDouble()]);
      }
    }
    px.sort((p, q) => (p[0] + p[1] + p[2]).compareTo(q[0] + q[1] + q[2]));
    final mid = px.sublist(45, 180);
    return List.generate(3, (k) => mid.fold(0.0, (s, p) => s + p[k]) / mid.length);
  });
}

List<double> feature(List<double> p) {
  final s = p[0] + p[1] + p[2] + 1;
  return [p[0] / s, p[1] / s, (p[0] + p[1] + p[2]) / 765 * .05];
}

/// Kelompokkan 54 stiker ke 6 warna: mulai dari 6 kotak tengah, lalu rata-rata warna dihitung ulang.
List<int> classify(List<List<double>> raw) {
  final f = raw.map(feature).toList();

  List<int> assign(List<List<double>> ref) {
    final out = List.filled(54, -1), count = List.filled(6, 1);
    for (var k = 0; k < 6; k++) {
      out[k * 9 + 4] = k;
    }
    final pairs = [
      for (var i = 0; i < 54; i++)
        for (var k = 0; k < 6; k++) (i, k, (pow(f[i][0] - ref[k][0], 2) + pow(f[i][1] - ref[k][1], 2) + pow(f[i][2] - ref[k][2], 2)).toDouble())
    ]..sort((a, b) => a.$3.compareTo(b.$3));
    for (final (i, k, _) in pairs) {
      if (out[i] < 0 && count[k] < 9) {
        out[i] = k;
        count[k]++;
      }
    }
    return out;
  }

  var ref = [for (var k = 0; k < 6; k++) f[k * 9 + 4]];
  var out = assign(ref);
  for (var it = 0; it < 5; it++) {
    final sum = List.generate(6, (_) => [0.0, 0.0, 0.0]);
    for (var i = 0; i < 54; i++) {
      for (var j = 0; j < 3; j++) {
        sum[out[i]][j] += f[i][j];
      }
    }
    ref = [
      for (var k = 0; k < 6; k++) [for (var j = 0; j < 3; j++) sum[k][j] / 9]
    ];
    out = assign(ref);
  }
  return out;
}

List<List<int>> perms(List<int> p) => p.isEmpty
    ? [<int>[]]
    : [
        for (final x in p)
          for (final r in perms(p.where((e) => e != x).toList())) [x, ...r]
      ];

/// Dari 54 warna mentah (6 scan berurutan bebas) menjadi susunan kubus lengkap.
List<int> buildState(List<List<double>> raw) {
  final cl = classify(raw);
  final sum = List.generate(6, (_) => [0.0, 0.0, 0.0]), cnt = List.filled(6, 0);
  for (var i = 0; i < 54; i++) {
    for (var k = 0; k < 3; k++) {
      sum[cl[i]][k] += raw[i][k];
    }
    cnt[cl[i]]++;
  }
  final f = <List<double>>[];
  for (var k = 0; k < 6; k++) {
    final a = sum[k].map((v) => v / cnt[k]).toList(), s = a[0] + a[1] + a[2] + 1;
    f.add([a[0] / s, a[1] / s, s / 765]);
  }
  final mx = f.map((e) => e[2]).reduce((a, b) => a > b ? a : b);
  var best = <int>[], bc = double.infinity;
  for (final p in perms([0, 1, 2, 3, 4, 5])) {
    var c = 0.0;
    for (var k = 0; k < 6; k++) {
      c += (pow(f[k][0] - proto[p[k]][0], 2) + pow(f[k][1] - proto[p[k]][1], 2) + pow((f[k][2] / mx - proto[p[k]][2]) * .5, 2)).toDouble();
    }
    if (c < bc) {
      bc = c;
      best = p;
    }
  }
  final by = List.generate(6, (_) => List.filled(9, 0)), bi = List.generate(6, (_) => List.filled(9, 0));
  for (var k = 0; k < 6; k++) {
    by[best[k]] = [for (var j = 0; j < 9; j++) best[cl[k * 9 + j]]];
    bi[best[k]] = [for (var j = 0; j < 9; j++) k * 9 + j];
  }
  final (st, src, sc) = orient(by, bi);
  if (sc >= 20) return st;
  final ft = raw.map(feature).toList(), rf = List.generate(6, (_) => [0.0, 0.0, 0.0]);
  for (var i = 0; i < 54; i++) {
    for (var j = 0; j < 3; j++) {
      rf[best[cl[i]]][j] += ft[i][j] / 9;
    }
  }
  return repair(st, src, ft, rf);
}

List<String>? solve(String def) {
  final s = cb.Cube.from(def).solve(maxDepth: 25, timeout: const Duration(seconds: 30));
  return s?.algorithm.moves.map((m) => m.toString()).toList();
}

// ---------- Kubus 2x2 ----------

St mk2(int f, int i) {
  final r = i ~/ 2, c = i % 2, x = 2 * c - 1, y = 1 - 2 * r;
  switch (f) {
    case 0:
      return St([x, 1, -y], [0, 1, 0]);
    case 1:
      return St([1, y, -x], [1, 0, 0]);
    case 2:
      return St([x, y, 1], [0, 0, 1]);
    case 3:
      return St([x, -1, y], [0, -1, 0]);
    case 4:
      return St([-1, y, x], [-1, 0, 0]);
    default:
      return St([-x, y, -1], [0, 0, -1]);
  }
}

final List<St> sts2 = [for (var i = 0; i < 24; i++) mk2(i ~/ 4, i % 4)];
final Map<String, int> key2 = {for (var i = 0; i < 24; i++) '${sts2[i].p}${sts2[i].n}': i};
const assign2 = [0, 2, 1, 4, 5, 3];
const mv2 = ['R', "R'", 'R2', 'U', "U'", 'U2', 'F', "F'", 'F2'];
const inv2 = [1, 0, 2, 4, 3, 5, 7, 6, 8];

final List<List<int>> groups2 = () {
  final mp = <String, List<int>>{};
  for (var i = 0; i < 24; i++) {
    mp.putIfAbsent('${sts2[i].p}', () => <int>[]).add(i);
  }
  return [for (final g in mp.values) (g..sort((a, b) => axisOf(sts2[a].n).compareTo(axisOf(sts2[b].n))))];
}();

final List<List<int>> perm2 = [for (final m in mv2) applyMoveG(List<int>.generate(24, (i) => i), m, sts2, key2)];

List<int> rotG2(List<int> g) => [for (var i = 0; i < 4; i++) g[2 * (1 - i % 2) + i ~/ 2]];

/// Pemeriksaan sudut kubus 2x2 yang tidak bergantung pada nama warna.
bool valid2(List<int> s) {
  final tri = <List<int>>[];
  for (final g in groups2) {
    final c = [s[g[0]], s[g[1]], s[g[2]]];
    if (c[0] == c[1] || c[1] == c[2] || c[0] == c[2]) return false;
    tri.add(sgn(sts2[g[0]].p) > 0 ? c : [c[0], c[2], c[1]]);
  }
  var pairs = 0;
  for (var i = 0; i < 8; i++) {
    for (var j = i + 1; j < 8; j++) {
      final com = [for (final x in tri[i]) if (tri[j].contains(x)) x];
      if (com.length == 3) return false;
      if (com.length == 2) {
        pairs++;
        final a = com[0], b = com[1];
        final s1 = tri[i][(tri[i].indexOf(a) + 1) % 3] == b;
        final s2 = tri[j][(tri[j].indexOf(a) + 1) % 3] == b;
        if (s1 == s2) return false;
      }
    }
  }
  return pairs == 12;
}

String ap2(String st, int k) => String.fromCharCodes([for (var j = 0; j < 24; j++) st.codeUnitAt(perm2[k][j])]);

/// Pemecah 2x2: pencarian dua arah dengan gerakan R, U, F (sudut kiri-bawah-belakang tetap).
List<String>? solve2(List<int> s) {
  final byf = <int, int>{};
  for (var i = 0; i < 24; i++) {
    final p = sts2[i].p;
    if (p[0] == -1 && p[1] == -1 && p[2] == -1) byf[i ~/ 4] = i;
  }
  final cd = s[byf[3]!], cl = s[byf[4]!], cbk = s[byf[5]!];
  final adj = List.generate(6, (_) => <int>{});
  for (final g in groups2) {
    for (final a in g) {
      for (final b in g) {
        if (s[a] != s[b]) adj[s[a]].add(s[b]);
      }
    }
  }
  int opp(int c) {
    final r = [for (var x = 0; x < 6; x++) if (x != c && !adj[c].contains(x)) x];
    return r.length == 1 ? r[0] : -1;
  }

  final goalc = [opp(cd), opp(cl), opp(cbk), cd, cl, cbk];
  if (goalc.contains(-1) || goalc.toSet().length < 6) return null;
  final goal = [for (var i = 0; i < 24; i++) goalc[i ~/ 4]].join();
  final start = s.join();
  if (start == goal) return <String>[];
  final fw = <String, int>{start: -1}, bw = <String, int>{goal: -1};
  var ff = <String>[start], fb = <String>[goal];
  String? meet;
  for (var d = 0; d < 14 && meet == null; d++) {
    if (ff.isEmpty || fb.isEmpty) return null;
    final fwd = ff.length <= fb.length;
    final mine = fwd ? fw : bw, other = fwd ? bw : fw, fr = fwd ? ff : fb;
    final nxt = <String>[];
    for (final st in fr) {
      final last = mine[st]!;
      for (var k = 0; k < 9 && meet == null; k++) {
        if (last >= 0 && k ~/ 3 == last ~/ 3) continue;
        final ns = ap2(st, k);
        if (mine.containsKey(ns)) continue;
        mine[ns] = k;
        nxt.add(ns);
        if (other.containsKey(ns)) meet = ns;
      }
      if (meet != null) break;
    }
    if (fwd) {
      ff = nxt;
    } else {
      fb = nxt;
    }
  }
  final m = meet;
  if (m == null) return null;
  final path = <int>[], tail = <int>[];
  var cur = m;
  while (fw[cur]! != -1) {
    final k = fw[cur]!;
    path.add(k);
    cur = ap2(cur, inv2[k]);
  }
  cur = m;
  while (bw[cur]! != -1) {
    final k = bw[cur]!;
    tail.add(inv2[k]);
    cur = ap2(cur, inv2[k]);
  }
  return [for (final k in path.reversed) mv2[k], for (final k in tail) mv2[k]];
}

/// Mengelompokkan 24 stiker ke 6 warna (masing-masing 4 stiker).
List<int> classify2(List<List<double>> raw) {
  final mxb = raw.map((p) => p[0] + p[1] + p[2]).reduce((a, b) => a > b ? a : b) + 1;
  final f = [
    for (final p in raw) [p[0] / (p[0] + p[1] + p[2] + 1), p[1] / (p[0] + p[1] + p[2] + 1), (p[0] + p[1] + p[2] + 1) / mxb * .5]
  ];
  var ctr = [for (final c in proto) [c[0], c[1], c[2] * .5]];
  var out = List.filled(24, 0);
  for (var it = 0; it < 4; it++) {
    final pairs = [
      for (var i = 0; i < 24; i++)
        for (var k = 0; k < 6; k++) (i, k, (pow(f[i][0] - ctr[k][0], 2) + pow(f[i][1] - ctr[k][1], 2) + pow(f[i][2] - ctr[k][2], 2)).toDouble())
    ]..sort((a, b) => a.$3.compareTo(b.$3));
    final res = List.filled(24, -1), cnt = List.filled(6, 0);
    for (final (i, k, _) in pairs) {
      if (res[i] < 0 && cnt[k] < 4) {
        res[i] = k;
        cnt[k]++;
      }
    }
    out = res;
    final sum = List.generate(6, (_) => [0.0, 0.0, 0.0]);
    for (var i = 0; i < 24; i++) {
      for (var j = 0; j < 3; j++) {
        sum[out[i]][j] += f[i][j];
      }
    }
    ctr = [
      for (var k = 0; k < 6; k++) [for (var j = 0; j < 3; j++) sum[k][j] / 4]
    ];
  }
  return out;
}

final Map<String, List<int>> tri0 = () {
  final m = <String, List<int>>{};
  for (final g in groups2) {
    final c = [for (final i in g) i ~/ 4];
    m[kk(c)] = sgn(sts2[g[0]].p) > 0 ? c : [c[0], c[2], c[1]];
  }
  return m;
}();

/// Berapa sudut yang cocok dengan skema warna standar (0..8); dipakai untuk mengurutkan kandidat.
int stdScore(List<int> s) {
  var n = 0;
  for (final g in groups2) {
    final c = [for (final i in g) s[i]];
    final t = sgn(sts2[g[0]].p) > 0 ? c : [c[0], c[2], c[1]];
    final r = tri0[kk(t)];
    if (r == null) continue;
    if (eq3(t, r) || eq3(t, [r[1], r[2], r[0]]) || eq3(t, [r[2], r[0], r[1]])) n++;
  }
  return n;
}

/// Semua susunan 2x2 yang konsisten dari 6 sisi (urutan dan putaran bebas; scan pertama dikunci di sisi atas).
List<List<int>> cands2(List<List<int>> by) {
  final out = <List<int>>[];
  final used = List.filled(6, false), rots = List.filled(6, 0), asg = List.filled(6, 0);
  List<int> patch(int f) {
    var g = by[asg[f]];
    for (var t = 0; t < rots[f]; t++) {
      g = rotG2(g);
    }
    return g;
  }

  void rec(int idx) {
    if (idx == 6) {
      final s = <int>[];
      for (var q = 0; q < 6; q++) {
        s.addAll(patch(q));
      }
      if (valid2(s)) out.add(s);
      return;
    }
    final f = assign2[idx], done = assign2.sublist(0, idx + 1);
    for (var sc = 0; sc < 6; sc++) {
      if (used[sc]) continue;
      for (var r = 0; r < 4; r++) {
        if (idx == 0 && (sc != 0 || r != 0)) continue;
        asg[f] = sc;
        rots[f] = r;
        var ok = true;
        for (final g in groups2) {
          if (!g.every((i) => done.contains(i ~/ 4)) || !g.any((i) => i ~/ 4 == f)) continue;
          final c = [for (final i in g) patch(i ~/ 4)[i % 4]];
          if (c[0] == c[1] || c[1] == c[2] || c[0] == c[2]) {
            ok = false;
            break;
          }
        }
        if (ok) {
          used[sc] = true;
          rec(idx + 1);
          used[sc] = false;
        }
      }
    }
  }

  rec(0);
  return out;
}

/// Hasil: pasangan [susunan, langkah] berurutan, paling cocok skema standar dulu (maksimal 4).
List<Object> solveScan2(List<List<double>> raw) {
  final cl = classify2(raw);
  final by = [for (var k = 0; k < 6; k++) cl.sublist(k * 4, k * 4 + 4)];
  final res = <List<Object>>[];
  for (final s in cands2(by)) {
    final mv = solve2(s);
    if (mv != null) res.add(<Object>[stdScore(s), s, mv]);
  }
  res.sort((a, b) => (b[0] as int).compareTo(a[0] as int));
  return [
    for (final r in res.take(4)) ...[r[1], r[2]]
  ];
}

// ---------- Pyraminx dan Skewb ----------
List<double> v3(num a, num b, num c) => [a.toDouble(), b.toDouble(), c.toDouble()];
List<double> vadd(List<double> a, List<double> b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
List<double> vsub(List<double> a, List<double> b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
List<double> vmul(List<double> a, double k) => [a[0] * k, a[1] * k, a[2] * k];
double vdot(List<double> a, List<double> b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
List<double> vcross(List<double> a, List<double> b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];

List<double> vnorm(List<double> a) {
  final l = sqrt(vdot(a, a));
  return [a[0] / l, a[1] / l, a[2] / l];
}

List<double> vcen(List<List<double>> p) {
  var r = [0.0, 0.0, 0.0];
  for (final q in p) {
    r = vadd(r, q);
  }
  return vmul(r, 1 / p.length);
}

List<double> rodr(List<double> v, List<double> axis, double ang) {
  final a = vnorm(axis), c = cos(ang), s = sin(ang), d = vdot(a, v) * (1 - c), x = vcross(a, v);
  return [v[0] * c + x[0] * s + a[0] * d, v[1] * c + x[1] * s + a[1] * d, v[2] * c + x[2] * s + a[2] * d];
}

class Puz {
  final int nf, per;
  final poly = <List<List<double>>>[], outline = <List<List<double>>>[];
  final cen = <List<double>>[], nor = <List<double>>[], bary = <List<double>>[], piece = <List<double>>[];
  final verts = <List<double>>[], labPos = <List<double>>[], axis = <List<double>>[];
  final face = <int>[], dir = <int>[], grp = <int>[];
  final pts = <Offset>[];
  final mv = <String>[];
  final perm = <List<int>>[], movers = <List<int>>[];
  final labTxt = ['U', 'L', 'R', 'B'];
  double rad = 1.8;
  Puz(this.nf, this.per);

  int get n => nf * per;

  int nearest(List<double> q) {
    var best = 0, bd = double.infinity;
    for (var i = 0; i < n; i++) {
      final d = vsub(cen[i], q), dd = vdot(d, d);
      if (dd < bd) {
        bd = dd;
        best = i;
      }
    }
    return best;
  }

  void addMove(String name, List<int> mov, List<double> ax, int d, int g) {
    final pm = List<int>.generate(n, (i) => i);
    for (final i in mov) {
      pm[nearest(rodr(cen[i], ax, d * 2 * pi / 3))] = i;
    }
    mv.add(name);
    perm.add(pm);
    axis.add(ax);
    dir.add(d);
    movers.add(mov);
    grp.add(g);
  }

  List<int> apply(List<int> s, int k) => [for (var j = 0; j < n; j++) s[perm[k][j]]];
}

Puz buildPyr() {
  final p = Puz(4, 9);
  final vs = [v3(1, 1, 1), v3(1, -1, -1), v3(-1, 1, -1), v3(-1, -1, 1)];
  p.verts.addAll(vs);
  p.labPos.addAll(vs);
  p.rad = sqrt(3.0);
  const a2 = Offset(.5, .093), b2 = Offset(.03, .907), c2 = Offset(.97, .907);
  for (var f = 0; f < 4; f++) {
    final ids = [for (var i = 0; i < 4; i++) if (i != f) i];
    var a = ids[0], b = ids[1], c = ids[2];
    final nrm = vnorm(vcen([vs[a], vs[b], vs[c]]));
    if (vdot(vcross(vsub(vs[b], vs[a]), vsub(vs[c], vs[a])), nrm) < 0) {
      final t = b;
      b = c;
      c = t;
    }
    p.outline.add([vs[a], vs[b], vs[c]]);
    final va = vs[a], vb = vs[b], vc = vs[c];
    List<double> pt(int i, int j) => vadd(vadd(vmul(va, 1 - i / 3), vmul(vb, (i - j) / 3)), vmul(vc, j / 3));
    Offset pt2(int i, int j) => a2 * (1 - i / 3) + b2 * ((i - j) / 3) + c2 * (j / 3);
    for (var r = 0; r < 3; r++) {
      for (var k = 0; k < 2 * r + 1; k++) {
        final t = k ~/ 2;
        final lat = k % 2 == 0
            ? [[r, t], [r + 1, t], [r + 1, t + 1]]
            : [[r, t], [r, t + 1], [r + 1, t + 1]];
        p.poly.add([for (final l in lat) pt(l[0], l[1])]);
        p.face.add(f);
        p.nor.add(nrm);
        final w = [0.0, 0.0, 0.0, 0.0];
        for (final l in lat) {
          w[a] += (1 - l[0] / 3) / 3;
          w[b] += ((l[0] - l[1]) / 3) / 3;
          w[c] += (l[1] / 3) / 3;
        }
        p.bary.add(w);
        if (f == 0) {
          var o = Offset.zero;
          for (final l in lat) {
            o += pt2(l[0], l[1]);
          }
          p.pts.add(o / 3);
        }
      }
    }
  }
  p.cen.addAll([for (final q in p.poly) vcen(q)]);
  for (var v = 0; v < 4; v++) {
    final nm = 'ULRB'[v];
    for (final layer in [true, false]) {
      final mov = [for (var i = 0; i < 36; i++) if (p.bary[i][v] > (layer ? .4 : .7)) i];
      for (final d in [-1, 1]) {
        p.addMove((layer ? nm : nm.toLowerCase()) + (d == 1 ? "'" : ''), mov, vs[v], d, v);
      }
    }
  }
  return p;
}

Puz buildSkewb() {
  final p = Puz(6, 5);
  p.rad = sqrt(3.0);
  const nrm = [[0, 1, 0], [1, 0, 0], [0, 0, 1], [0, -1, 0], [-1, 0, 0], [0, 0, -1]];
  const up = [[0, 0, -1], [0, 1, 0], [0, 1, 0], [0, 0, 1], [0, 1, 0], [0, 1, 0]];
  const loc = [
    [[-1, 1], [0, 1], [-1, 0]],
    [[1, 1], [1, 0], [0, 1]],
    [[1, -1], [0, -1], [1, 0]],
    [[-1, -1], [-1, 0], [0, -1]],
    [[0, 1], [1, 0], [0, -1], [-1, 0]]
  ];
  const corn = [[-1, 1], [1, 1], [1, -1], [-1, -1]];
  const pts2 = [Offset(1 / 6, 1 / 6), Offset(5 / 6, 1 / 6), Offset(5 / 6, 5 / 6), Offset(1 / 6, 5 / 6), Offset(.5, .5)];
  for (var f = 0; f < 6; f++) {
    final n = [for (final e in nrm[f]) e.toDouble()], v = [for (final e in up[f]) e.toDouble()], u = vcross(v, n);
    List<double> pos(num s, num t) => vadd(vadd(n, vmul(u, s.toDouble())), vmul(v, t.toDouble()));
    p.outline.add([pos(-1, 1), pos(1, 1), pos(1, -1), pos(-1, -1)]);
    for (var k = 0; k < 5; k++) {
      p.poly.add([for (final l in loc[k]) pos(l[0], l[1])]);
      p.face.add(f);
      p.nor.add(n);
      p.piece.add(k < 4 ? pos(corn[k][0], corn[k][1]) : n);
      if (f == 0) p.pts.add(pts2[k]);
    }
  }
  p.cen.addAll([for (final q in p.poly) vcen(q)]);
  final axes = [v3(1, 1, 1), v3(1, -1, -1), v3(-1, 1, -1), v3(-1, -1, 1)];
  p.labPos.addAll(axes);
  for (var v = 0; v < 4; v++) {
    final mov = [for (var i = 0; i < 30; i++) if (vdot(p.piece[i], axes[v]) > 0) i];
    for (final d in [-1, 1]) {
      p.addMove('ULRB'[v] + (d == 1 ? "'" : ''), mov, axes[v], d, v);
    }
  }
  return p;
}

final Puz puzP = buildPyr(), puzS = buildSkewb();

List<int> faceRot(Puz p, double ang) {
  final perm = List.filled(p.per, 0);
  for (var a = 0; a < p.per; a++) {
    final c = rodr(p.cen[a], p.nor[a], ang);
    var best = 0, bd = double.infinity;
    for (var b = 0; b < p.per; b++) {
      final d = vsub(p.cen[b], c), dd = vdot(d, d);
      if (dd < bd) {
        bd = dd;
        best = b;
      }
    }
    perm[best] = a;
  }
  return perm;
}

List<int> rotF(List<int> g, List<int> fr) => [for (var j = 0; j < g.length; j++) g[fr[j]]];

List<int> ccwOrder(Puz p, List<int> g, List<double> ax) {
  final a = vnorm(ax), ref = a[0].abs() < .9 ? [1.0, 0.0, 0.0] : [0.0, 1.0, 0.0];
  final u = vnorm(vcross(a, ref)), w = vcross(a, u), c = vcen([for (final i in g) p.cen[i]]);
  double ang(int i) {
    final d = vsub(p.cen[i], c);
    return atan2(vdot(d, w), vdot(d, u));
  }

  return List<int>.from(g)..sort((x, y) => ang(x).compareTo(ang(y)));
}

String ap(Puz p, String st, int k) => String.fromCharCodes([for (var j = 0; j < p.n; j++) st.codeUnitAt(p.perm[k][j])]);

/// Pencarian dua arah dari susunan awal ke salah satu susunan tujuan; hasilnya daftar indeks gerakan.
List<int>? bidi(Puz p, String start, List<String> goals, List<int> moves) {
  if (goals.contains(start)) return <int>[];
  final fw = <String, int>{start: -1}, bw = <String, int>{for (final g in goals) g: -1};
  var ff = <String>[start], fb = List<String>.from(goals);
  String? meet;
  for (var d = 0; d < 14 && meet == null; d++) {
    if (ff.isEmpty || fb.isEmpty) return null;
    final fwd = ff.length <= fb.length;
    final mine = fwd ? fw : bw, other = fwd ? bw : fw, fr = fwd ? ff : fb;
    final nxt = <String>[];
    for (final st in fr) {
      final last = mine[st]!;
      for (final k in moves) {
        if (meet != null) break;
        if (last >= 0 && p.grp[k] == p.grp[last]) continue;
        final ns = ap(p, st, k);
        if (mine.containsKey(ns)) continue;
        mine[ns] = k;
        nxt.add(ns);
        if (other.containsKey(ns)) meet = ns;
      }
      if (meet != null) break;
    }
    if (fwd) {
      ff = nxt;
    } else {
      fb = nxt;
    }
  }
  final m = meet;
  if (m == null) return null;
  final path = <int>[], tail = <int>[];
  var cur = m;
  while (fw[cur]! != -1) {
    final k = fw[cur]!;
    path.add(k);
    cur = ap(p, cur, k ^ 1);
  }
  cur = m;
  while (bw[cur]! != -1) {
    final k = bw[cur]!;
    tail.add(k ^ 1);
    cur = ap(p, cur, k ^ 1);
  }
  return [...path.reversed, ...tail];
}

/// Susun sisi: urutan dan putaran bebas, sisi pertama dikunci. grp = kelompok stiker yang warnanya harus berbeda.
List<List<int>> polyCands(List<List<int>> by, int per, int nrot, List<int> fr, List<List<int>> grp, List<int> order, bool Function(List<int>) valid) {
  final nf = order.length, out = <List<int>>[];
  final used = List.filled(nf, false), rots = List.filled(nf, 0), asg = List.filled(nf, 0);
  List<int> patch(int f) {
    var g = by[asg[f]];
    for (var t = 0; t < rots[f]; t++) {
      g = rotF(g, fr);
    }
    return g;
  }

  void rec(int idx) {
    if (idx == nf) {
      final s = <int>[];
      for (var q = 0; q < nf; q++) {
        s.addAll(patch(q));
      }
      if (valid(s)) out.add(s);
      return;
    }
    final f = order[idx], done = order.sublist(0, idx + 1);
    for (var sc = 0; sc < nf; sc++) {
      if (used[sc]) continue;
      for (var r = 0; r < nrot; r++) {
        if (idx == 0 && (sc != 0 || r != 0)) continue;
        asg[f] = sc;
        rots[f] = r;
        var ok = true;
        for (final g in grp) {
          if (!g.every((i) => done.contains(i ~/ per)) || !g.any((i) => i ~/ per == f)) continue;
          final c = [for (final i in g) patch(i ~/ per)[i % per]];
          if (c.toSet().length < c.length) {
            ok = false;
            break;
          }
        }
        if (ok) {
          used[sc] = true;
          rec(idx + 1);
          used[sc] = false;
        }
      }
    }
  }

  rec(0);
  return out;
}

// --- Pyraminx ---
final List<List<int>> pyTips = [for (var v = 0; v < 4; v++) [for (var i = 0; i < 36; i++) if (puzP.bary[i][v] > .7) i]];
final List<List<int>> pyAx = [
  for (var v = 0; v < 4; v++) [for (var i = 0; i < 36; i++) if ((puzP.bary[i][v] - 5 / 9).abs() < 1e-6) i]
];
final List<List<int>> pyAxo = [for (var v = 0; v < 4; v++) ccwOrder(puzP, pyAx[v], puzP.verts[v])];
final List<List<int>> pyEdges = () {
  final m = <String, List<int>>{};
  for (var i = 0; i < 36; i++) {
    final nz = [for (var v = 0; v < 4; v++) if ((puzP.bary[i][v] - 4 / 9).abs() < 1e-6) v];
    if (nz.length == 2) m.putIfAbsent(nz.join(), () => <int>[]).add(i);
  }
  return m.values.toList();
}();
final List<int> pyFR = faceRot(puzP, 2 * pi / 3);

/// Susunan tujuan Pyraminx dari warna aksial; null jika tidak konsisten.
List<int>? pyGoal(List<int> s) {
  final miss = <int>[];
  for (var v = 0; v < 4; v++) {
    final c = {for (final i in pyAx[v]) s[i]};
    if (c.length != 3) return null;
    miss.add([for (var x = 0; x < 4; x++) if (!c.contains(x)) x][0]);
  }
  if (miss.toSet().length < 4) return null;
  final g = [for (var i = 0; i < 36; i++) miss[puzP.face[i]]];
  for (var v = 0; v < 4; v++) {
    final ex = [for (final i in pyAxo[v]) g[i]], ac = [for (final i in pyAxo[v]) s[i]];
    var ok = false;
    for (var k = 0; k < 3; k++) {
      if (ac[0] == ex[k % 3] && ac[1] == ex[(k + 1) % 3] && ac[2] == ex[(k + 2) % 3]) ok = true;
    }
    if (!ok) return null;
  }
  return g;
}

bool pyValid(List<int> s) {
  if (pyGoal(s) == null) return false;
  for (var v = 0; v < 4; v++) {
    final a = {for (final i in pyTips[v]) s[i]}, b = {for (final i in pyAx[v]) s[i]};
    if (a.length != 3 || !a.containsAll(b)) return false;
  }
  final pairs = <int>{};
  for (final e in pyEdges) {
    final a = s[e[0]], b = s[e[1]];
    if (a == b) return false;
    pairs.add(min(a, b) * 4 + max(a, b));
  }
  return pairs.length == 6;
}

List<String>? pySolve(List<int> s) {
  final g = pyGoal(s);
  if (g == null) return null;
  final tipSet = {for (final t in pyTips) ...t};
  String mask(List<int> x) => String.fromCharCodes([for (var i = 0; i < 36; i++) tipSet.contains(i) ? 57 : 48 + x[i]]);
  final layer = [for (var v = 0; v < 4; v++) ...[v * 4, v * 4 + 1]];
  final core = bidi(puzP, mask(s), [mask(g)], layer);
  if (core == null) return null;
  var cur = List<int>.from(s);
  for (final k in core) {
    cur = puzP.apply(cur, k);
  }
  final out = [for (final k in core) puzP.mv[k]];
  for (var v = 0; v < 4; v++) {
    final cw = v * 4 + 2;
    var cnt = 0;
    while (cnt < 3 && !pyTips[v].every((i) => cur[i] == g[i])) {
      cur = puzP.apply(cur, cw);
      cnt++;
    }
    if (!pyTips[v].every((i) => cur[i] == g[i])) return null;
    if (cnt == 1) out.add(puzP.mv[cw]);
    if (cnt == 2) out.add(puzP.mv[cw + 1]);
  }
  return out;
}

// --- Skewb ---
final List<List<int>> skCorners = () {
  final m = <String, List<int>>{};
  for (var i = 0; i < 30; i++) {
    if (i % 5 < 4) m.putIfAbsent([for (final e in puzS.piece[i]) e.round()].join(','), () => <int>[]).add(i);
  }
  return [for (final g in m.values) ccwOrder(puzS, g, puzS.piece[g[0]])];
}();
final List<List<int>> skPerms = perms([0, 1, 2, 3, 4, 5]);
final List<int> skFR = faceRot(puzS, pi / 2);

String canon3(List<int> t) {
  final k = t.indexOf(min(t[0], min(t[1], t[2])));
  return '${t[k]}${t[(k + 1) % 3]}${t[(k + 2) % 3]}';
}

/// Semua susunan tujuan (warna per sisi) yang cocok dengan sudut-sudut saat ini.
List<List<int>> skGoals(List<int> s) {
  if ({for (var f = 0; f < 6; f++) s[f * 5 + 4]}.length < 6) return [];
  final sc = ([for (final g in skCorners) canon3([for (final i in g) s[i]])]..sort()).join('|');
  final out = <List<int>>[];
  for (final sch in skPerms) {
    final sv = ([for (final g in skCorners) canon3([for (final i in g) sch[i ~/ 5]])]..sort()).join('|');
    if (sv == sc) out.add([for (var i = 0; i < 30; i++) sch[i ~/ 5]]);
  }
  return out;
}

bool skValid(List<int> s) {
  if ({for (var f = 0; f < 6; f++) s[f * 5 + 4]}.length < 6) return false;
  final tri = <List<int>>[];
  for (final g in skCorners) {
    final c = [for (final i in g) s[i]];
    if (c[0] == c[1] || c[1] == c[2] || c[0] == c[2]) return false;
    tri.add(c);
  }
  var pairs = 0;
  for (var i = 0; i < 8; i++) {
    for (var j = i + 1; j < 8; j++) {
      final com = [for (final x in tri[i]) if (tri[j].contains(x)) x];
      if (com.length == 3) return false;
      if (com.length == 2) {
        pairs++;
        final a = com[0], b = com[1];
        final s1 = tri[i][(tri[i].indexOf(a) + 1) % 3] == b, s2 = tri[j][(tri[j].indexOf(a) + 1) % 3] == b;
        if (s1 == s2) return false;
      }
    }
  }
  return pairs == 12;
}

List<String>? skSolve(List<int> s) {
  final goals = skGoals(s);
  if (goals.isEmpty) return null;
  final r = bidi(puzS, s.join(), [for (final g in goals) g.join()], [0, 1, 2, 3, 4, 5, 6, 7]);
  return r == null ? null : [for (final k in r) puzS.mv[k]];
}

// --- Pengelompokan warna dan pemrosesan scan ---
List<List<int>> combos(int k, [int start = 0]) =>
    k == 0 ? [<int>[]] : [for (var i = start; i < 6; i++) for (final r in combos(k - 1, i + 1)) [i, ...r]];

/// Kelompokkan stiker ke k warna (sama banyak), dimulai dari k warna palet yang paling cocok.
/// Hasil: nomor kelompok tiap stiker dan nomor warna palet tiap kelompok.
(List<int>, List<int>) classifyK(List<List<double>> raw, int k) {
  final n = raw.length, cap = n ~/ k;
  final mxb = raw.map((p) => p[0] + p[1] + p[2]).reduce((a, b) => a > b ? a : b) + 1;
  final f = [
    for (final p in raw) [p[0] / (p[0] + p[1] + p[2] + 1), p[1] / (p[0] + p[1] + p[2] + 1), (p[0] + p[1] + p[2] + 1) / mxb * .1]
  ];
  final pr = [for (final c in proto) [c[0], c[1], c[2] * .1]];
  double d2(List<double> a, List<double> b) => (pow(a[0] - b[0], 2) + pow(a[1] - b[1], 2) + pow(a[2] - b[2], 2)).toDouble();
  var best = <int>[], bc = double.infinity;
  for (final sub in combos(k)) {
    var c = 0.0;
    for (final x in f) {
      var m = double.infinity;
      for (final q in sub) {
        m = min(m, d2(x, pr[q]));
      }
      c += m;
    }
    if (c < bc) {
      bc = c;
      best = sub;
    }
  }
  var ctr = [for (final q in best) pr[q]];
  var out = List.filled(n, 0);
  for (var it = 0; it < 5; it++) {
    final pairs = [
      for (var i = 0; i < n; i++)
        for (var c = 0; c < k; c++) (i, c, d2(f[i], ctr[c]))
    ]..sort((a, b) => a.$3.compareTo(b.$3));
    final res = List.filled(n, -1), cnt = List.filled(k, 0);
    for (final (i, c, _) in pairs) {
      if (res[i] < 0 && cnt[c] < cap) {
        res[i] = c;
        cnt[c]++;
      }
    }
    out = res;
    final sum = List.generate(k, (_) => [0.0, 0.0, 0.0]);
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < 3; j++) {
        sum[out[i]][j] += f[i][j];
      }
    }
    ctr = [
      for (var c = 0; c < k; c++) [for (var j = 0; j < 3; j++) sum[c][j] / cap]
    ];
  }
  return (out, best);
}

/// Hasil: [palet, susunan1, langkah1, susunan2, langkah2, ...] (maksimal 4 susunan).
List<Object> solveScanP(List<List<double>> raw) {
  final (cl, pal) = classifyK(raw, 4);
  final by = [for (var k = 0; k < 4; k++) cl.sublist(k * 9, k * 9 + 9)];
  final res = <List<Object>>[];
  for (final s in polyCands(by, 9, 3, pyFR, [...pyTips, ...pyAx, ...pyEdges], [0, 1, 2, 3], pyValid)) {
    final mv = pySolve(s);
    if (mv != null) res.add(<Object>[s, mv]);
  }
  return [pal, for (final r in res.take(4)) ...r];
}

List<Object> solveScanK(List<List<double>> raw) {
  final (cl, pal) = classifyK(raw, 6);
  final by = [for (var k = 0; k < 6; k++) cl.sublist(k * 5, k * 5 + 5)];
  final res = <List<Object>>[];
  for (final s in polyCands(by, 5, 4, skFR, skCorners, [0, 2, 1, 4, 5, 3], skValid)) {
    final mv = skSolve(s);
    if (mv != null) res.add(<Object>[s, mv]);
  }
  return [pal, for (final r in res.take(4)) ...r];
}

List<double> cellColor(img.Image im, double cx, double cy, double h) {
  final px = <List<double>>[];
  for (var a = 0; a < 15; a++) {
    for (var b = 0; b < 15; b++) {
      final p = im.getPixel((cx - h + 2 * h * a / 14).toInt(), (cy - h + 2 * h * b / 14).toInt());
      px.add([p.r.toDouble(), p.g.toDouble(), p.b.toDouble()]);
    }
  }
  px.sort((p, q) => (p[0] + p[1] + p[2]).compareTo(q[0] + q[1] + q[2]));
  final mid = px.sublist(45, 180);
  return List.generate(3, (k) => mid.fold(0.0, (s, p) => s + p[k]) / mid.length);
}

(List<List<double>>, double) scanPoly(Uint8List bytes, List<Offset> pts, double rel, bool bake) {
  var im = img.decodeJpg(bytes)!;
  if (bake) im = img.bakeOrientation(im);
  final side = min(im.width, im.height) * 0.7, x0 = (im.width - side) / 2, y0 = (im.height - side) / 2;
  return ([for (final q in pts) cellColor(im, x0 + q.dx * side, y0 + q.dy * side, rel * side)], sharpness(im));
}

(List<List<double>>, double) scanP(Uint8List b) => scanPoly(b, puzP.pts, .035, true);
(List<List<double>>, double) scanK(Uint8List b) => scanPoly(b, puzS.pts, .05, false);

/// Sudut pandang (yaw, pitch) agar sisi f menghadap layar dengan sedikit miring.
Offset polyView(Puz p, int f) {
  final n = p.nor[f * p.per], r = sqrt(n[0] * n[0] + n[2] * n[2]);
  return Offset(atan2(-n[0], n[2]) - .35, atan2(n[1], r) + .3);
}

List<Color?> palCols(List<int> s, List<int> pal) => [for (final v in s) colors[pal[v]]];

void paintArrow(Canvas canvas, Offset a, Offset b) {
  final d = b - a, len = d.distance;
  if (len < 1) return;
  final u = d / len, w = Offset(-u.dy, u.dx), hs = len * .3;
  final l = b - u * hs + w * (hs * .55), r = b - u * hs - w * (hs * .55), base = b - u * (hs * .6);
  final head = Path()
    ..moveTo(b.dx, b.dy)
    ..lineTo(l.dx, l.dy)
    ..lineTo(r.dx, r.dy)
    ..close();
  for (var pass = 0; pass < 2; pass++) {
    final col = pass == 0 ? Colors.white : Colors.black;
    canvas.drawLine(
        a,
        base,
        Paint()
          ..color = col
          ..strokeWidth = pass == 0 ? 6.0 : 3.0
          ..strokeCap = StrokeCap.round);
    canvas.drawPath(
        head,
        Paint()
          ..color = col
          ..style = pass == 0 ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round);
  }
}

class PolyPainter extends CustomPainter {
  final Puz p;
  final List<Color?> c;
  final double yaw, pitch, zoom;
  final int? mv;
  PolyPainter(this.p, this.c, this.yaw, this.pitch, [this.mv, this.zoom = 1.0]);

  @override
  void paint(Canvas canvas, Size size) {
    final sc = size.shortestSide / (p.rad * 2.3) * zoom, off = Offset(size.width / 2, size.height / 2);
    final ca = cos(yaw), sa = sin(yaw), cp = cos(pitch), sp = sin(pitch);
    List<double> tr(List<double> v) {
      final z1 = -v[0] * sa + v[2] * ca;
      return [v[0] * ca + v[2] * sa, v[1] * cp - z1 * sp, v[1] * sp + z1 * cp];
    }

    Offset pt(List<double> v) {
      final t = tr(v);
      return off + Offset(t[0] * sc, -t[1] * sc);
    }

    Path path(List<List<double>> vs, double k) {
      final c0 = vcen(vs), out = Path();
      for (var i = 0; i < vs.length; i++) {
        final o = pt(vadd(c0, vmul(vsub(vs[i], c0), k)));
        if (i == 0) {
          out.moveTo(o.dx, o.dy);
        } else {
          out.lineTo(o.dx, o.dy);
        }
      }
      out.close();
      return out;
    }

    final seen = <int>[];
    for (var f = 0; f < p.nf; f++) {
      if (tr(p.nor[f * p.per])[2] <= .02) continue;
      seen.add(f);
      canvas.drawPath(path(p.outline[f], 1.02), Paint()..color = const Color(0xFF111111));
      for (var i = f * p.per; i < f * p.per + p.per; i++) {
        canvas.drawPath(path(p.poly[i], .9), Paint()..color = c[i] ?? const Color(0xFF3A3A3A));
      }
    }
    final k = mv;
    if (k != null) {
      for (final f in seen) {
        final idx = [for (final i in p.movers[k]) if (p.face[i] == f) i];
        if (idx.isEmpty) continue;
        final rep = vcen([for (final i in idx) p.cen[i]]), n = p.nor[f * p.per];
        var vel = vmul(vcross(vnorm(p.axis[k]), rep), p.dir[k].toDouble());
        vel = vsub(vel, vmul(n, vdot(vel, n)));
        if (vdot(vel, vel) < 1e-9) continue;
        vel = vnorm(vel);
        final len = idx.length > 1 ? .62 : .3, base = vadd(rep, vmul(n, .03));
        paintArrow(canvas, pt(vadd(base, vmul(vel, -len))), pt(vadd(base, vmul(vel, len))));
      }
    }
    for (var i = 0; i < p.labPos.length; i++) {
      final q = vmul(p.labPos[i], 1.18);
      if (tr(q)[2] < 0) continue;
      final tp = TextPainter(
          text: TextSpan(text: p.labTxt[i], style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
          textDirection: TextDirection.ltr)
        ..layout();
      final o = pt(q);
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(PolyPainter o) => true;
}

/// Garis bantu di atas kamera: segitiga Pyraminx (kind 4) atau muka Skewb (kind 5).
class GuidePainter extends CustomPainter {
  final int kind;
  GuidePainter(this.kind);

  @override
  void paint(Canvas canvas, Size size) {
    final pa = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    Offset o(double x, double y) => Offset(x * size.width, y * size.height);
    if (kind == 4) {
      final a = o(.5, .093), b = o(.03, .907), c = o(.97, .907);
      Offset at(int i, int j) => a * (1 - i / 3) + b * ((i - j) / 3) + c * (j / 3);
      canvas.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..lineTo(b.dx, b.dy)
            ..lineTo(c.dx, c.dy)
            ..close(),
          pa);
      for (var m = 1; m < 3; m++) {
        canvas.drawLine(at(m, 0), at(m, m), pa);
        canvas.drawLine(at(m, m), at(3, m), pa);
        canvas.drawLine(at(m, 0), at(3, 3 - m), pa);
      }
    } else {
      canvas.drawRect(Rect.fromPoints(o(0, 0), o(1, 1)), pa);
      final q = [o(.5, 0), o(1, .5), o(.5, 1), o(0, .5)];
      for (var i = 0; i < 4; i++) {
        canvas.drawLine(q[i], q[(i + 1) % 4], pa);
      }
    }
  }

  @override
  bool shouldRepaint(GuidePainter o) => false;
}

// ---------- Gambar kubus 3D ----------
class CubePainter extends CustomPainter {
  final List<Color?> c;
  final double yaw, pitch;
  final String? mv;
  final int kind;
  final double zoom;
  CubePainter(this.c, this.yaw, this.pitch, [this.mv, this.kind = 3, this.zoom = 1.0]);

  void arrow(Canvas canvas, Offset a, Offset b, bool twice) {
    final d = b - a, len = d.distance;
    if (len < 1) return;
    final u = d / len, w = Offset(-u.dy, u.dx), hs = len * .3;
    final l = b - u * hs + w * (hs * .55), r = b - u * hs - w * (hs * .55), base = b - u * (hs * .6);
    final head = Path()
      ..moveTo(b.dx, b.dy)
      ..lineTo(l.dx, l.dy)
      ..lineTo(r.dx, r.dy)
      ..close();
    for (var pass = 0; pass < 2; pass++) {
      final col = pass == 0 ? Colors.white : Colors.black;
      canvas.drawLine(
          a,
          base,
          Paint()
            ..color = col
            ..strokeWidth = pass == 0 ? 6.0 : 3.0
            ..strokeCap = StrokeCap.round);
      canvas.drawPath(
          head,
          Paint()
            ..color = col
            ..style = pass == 0 ? PaintingStyle.stroke : PaintingStyle.fill
            ..strokeWidth = 4
            ..strokeJoin = StrokeJoin.round);
    }
    if (twice) {
      final tp = TextPainter(
          text: const TextSpan(
              text: '×2', style: TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold, shadows: [Shadow(color: Colors.white, blurRadius: 5)])),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, (a + b) / 2 - Offset(tp.width / 2, tp.height / 2 + 12));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final g = kind == 3 ? sts : sts2, per = kind * kind, ex = kind == 3 ? 1.5 : 2.0, hs = kind == 3 ? .46 : .9;
    final sc = size.shortestSide / (ex * 3.6) * zoom, off = Offset(size.width / 2, size.height / 2);
    final ca = cos(yaw), sa = sin(yaw), cp = cos(pitch), sp = sin(pitch);
    List<double> tr(List<double> v) {
      final z1 = -v[0] * sa + v[2] * ca;
      return [v[0] * ca + v[2] * sa, v[1] * cp - z1 * sp, v[1] * sp + z1 * cp];
    }

    Offset pt(List<double> v) {
      final t = tr(v);
      return off + Offset(t[0] * sc, -t[1] * sc);
    }

    Path quad(List<double> ctr, int a, double h) {
      final t1 = (a + 1) % 3, t2 = (a + 2) % 3;
      const sg = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
      final path = Path();
      for (var k = 0; k < 4; k++) {
        final v = List<double>.from(ctr);
        v[t1] += sg[k][0] * h;
        v[t2] += sg[k][1] * h;
        final o = pt(v);
        if (k == 0) {
          path.moveTo(o.dx, o.dy);
        } else {
          path.lineTo(o.dx, o.dy);
        }
      }
      path.close();
      return path;
    }

    for (var f = 0; f < 6; f++) {
      final n = g[f * per].n, a = axisOf(n);
      if (tr([n[0].toDouble(), n[1].toDouble(), n[2].toDouble()])[2] <= .01) continue;
      canvas.drawPath(quad([for (final v in n) v * ex], a, ex), Paint()..color = const Color(0xFF111111));
      for (var i = f * per; i < f * per + per; i++) {
        final p = g[i].p;
        final ctr = [for (var j = 0; j < 3; j++) p[j] + n[j] * (ex - 1)];
        final path = quad(ctr, a, hs);
        canvas.drawPath(path, Paint()..color = c[i] ?? const Color(0xFF3A3A3A));
      }
    }
    final m = mv;
    if (m != null) {
      final fi = faces.indexOf(m[0]), ax = axes[fi], sg = fi < 3 ? 1 : -1;
      final cnt = m.length == 1 ? 1 : (m[1] == '2' ? 2 : 3);
      for (var f = 0; f < 6; f++) {
        final n = g[f * per].n, a = axisOf(n);
        if (a == ax || tr([n[0].toDouble(), n[1].toDouble(), n[2].toDouble()])[2] <= .01) continue;
        final t = 3 - ax - a;
        var q = [0, 0, 0];
        q[a] = 3 * n[a];
        q[ax] = 2 * sg;
        q = rot(q, ax);
        if (fi >= 3) {
          q = rot(rot(q, ax), ax);
        }
        var dir = q[t] > 0 ? 1 : -1;
        if (cnt == 3) dir = -dir;
        List<double> pnt(double tv) {
          final v = <double>[0, 0, 0];
          v[a] = n[a] * (ex + .05);
          v[ax] = sg * 1.0;
          v[t] = tv;
          return v;
        }

        arrow(canvas, pt(pnt(-dir * ex * .633)), pt(pnt(dir * ex * .633)), cnt == 2);
      }
    }
  }

  @override
  bool shouldRepaint(CubePainter o) => true;
}

List<Color?> toCols(List<int> s) => [for (final v in s) colors[v]];

// ---------- Layar scan ----------
class Scan extends StatefulWidget {
  final int n;
  const Scan({super.key, this.n = 3});
  @override
  State<Scan> createState() => _ScanState();
}

class Slot {
  double sh = 0;
  List<List<double>>? d;
  Future<void>? f;
}

class _ScanState extends State<Scan> {
  CameraController? cam;
  final slots = <Slot>[];
  bool busy = false, torch = false, finishing = false;
  double ev = 0, minEv = 0, maxEv = 0;
  bool streaming = false;
  double sharpNow = 0, sharpPeak = 1, lumNow = 128;
  int lastFrameMs = 0, lastAimMs = 0;
  Offset tgt = views[0];
  Puz? get puz => widget.n == 4 ? puzP : (widget.n == 5 ? puzS : null);
  int get nf => puz?.nf ?? 6;
  String? error;

  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      final all = await availableCameras();
      final c = CameraController(
          all.firstWhere((d) => d.lensDirection == CameraLensDirection.back, orElse: () => all.first), ResolutionPreset.high,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
      await c.initialize();
      await c.setFlashMode(FlashMode.off);
      try {
        await c.setExposureMode(ExposureMode.auto);
        await c.setExposureOffset(0);
        await c.setFocusMode(FocusMode.auto);
        minEv = max(await c.getMinExposureOffset(), -3.0);
        maxEv = min(await c.getMaxExposureOffset(), 1.0);
      } catch (_) {}
      if (mounted) setState(() => cam = c);
      await aim();
      await startStream();
    } catch (e) {
      if (mounted) setState(() => error = 'Kamera tidak bisa dibuka: $e');
    }
  }

  @override
  void dispose() {
    streaming = false;
    cam?.dispose();
    super.dispose();
  }

  Future<void> startStream() async {
    if (streaming || cam == null) return;
    try {
      await cam!.startImageStream(onFrame);
      streaming = true;
    } catch (_) {
      streaming = false;
    }
  }

  Future<void> stopStream() async {
    if (!streaming || cam == null) return;
    streaming = false;
    try {
      await cam!.stopImageStream();
    } catch (_) {}
  }

  /// Menilai ketajaman dan kecerahan dari kanal luminans (Y) tiap 0,25 detik; fokus ulang otomatis jika buram.
  void onFrame(CameraImage im) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!streaming || now - lastFrameMs < 250) return;
    lastFrameMs = now;
    final w = im.width, h = im.height, bpr = im.planes[0].bytesPerRow, y = im.planes[0].bytes;
    final side = min(w, h) * .6, x0 = (w - side) / 2, y0 = (h - side) / 2;
    const n = 48;
    var g = 0.0, sum = 0.0;
    for (var a = 0; a < n; a++) {
      for (var b = 0; b < n; b++) {
        final i = (y0 + side * b / n).toInt() * bpr + (x0 + side * a / n).toInt();
        final v = y[i].toDouble();
        g += (v - y[i + 2]).abs() + (v - y[i + 2 * bpr]).abs();
        sum += v;
      }
    }
    lumNow = sum / (n * n);
    sharpNow = g;
    sharpPeak = max(g, sharpPeak * .95);
    if (g < sharpPeak * .6 && now - lastAimMs > 2500) {
      lastAimMs = now;
      aim();
    }
    if (mounted) setState(() {});
  }

  String instruksi() {
    final base = widget.n == 4
        ? 'Letakkan satu sisi segitiga di garis bantu dengan ujungnya menghadap atas (urutan sisi bebas).'
        : (widget.n == 5 ? 'Letakkan satu sisi di garis bantu (urutan dan putaran sisi bebas).' : 'Arahkan sisi mana saja ke kotak (urutan dan putaran bebas).');
    return '$base Ketuk layar untuk fokus. Jarak 15-20 cm, tahan diam; senter hanya jika gelap.';
  }

  Widget statusChip() {
    if (!streaming) return const SizedBox.shrink();
    var t = 'Tajam';
    var c = Colors.green;
    if (lumNow > 205) {
      t = 'Terlalu terang: geser kecerahan ke kiri';
      c = Colors.red;
    } else if (lumNow < 55) {
      t = 'Terlalu gelap: geser ke kanan atau nyalakan senter';
      c = Colors.red;
    } else if (sharpNow < sharpPeak * .6) {
      t = 'Memfokus... tahan diam';
      c = Colors.orange;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withOpacity(.85), borderRadius: BorderRadius.circular(12)),
      child: Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }

  Future<void> aim([Offset o = const Offset(.5, .5)]) async {
    try {
      await cam!.setFocusPoint(o);
      await cam!.setExposurePoint(o);
    } catch (_) {}
  }

  /// Kunci fokus dan cahaya selama memotret agar tidak bergeser antar foto.
  Future<void> lockCam(bool on) async {
    try {
      await cam!.setFocusMode(on ? FocusMode.locked : FocusMode.auto);
      await cam!.setExposureMode(on ? ExposureMode.locked : ExposureMode.auto);
    } catch (_) {}
  }

  /// Putar kubus 3D ke sisi berikutnya lewat jalur terpendek.
  int faceOf(int slot) => slot;

  void goTo() {
    final pz = puz;
    final v = pz != null ? polyView(pz, min(slots.length, nf - 1)) : views[faceOf(min(slots.length, 5))];
    tgt = Offset(v.dx + 2 * pi * ((tgt.dx - v.dx) / (2 * pi)).round(), v.dy);
  }

  List<Color?> shown() {
    final pz = puz, per = pz?.per ?? widget.n * widget.n, out = List<Color?>.filled(pz?.n ?? per * 6, null);
    for (var f = 0; f < min(slots.length + 1, nf); f++) {
      final d = f < slots.length ? slots[f].d : null, base = faceOf(f) * per;
      if (d == null) {
        for (var j = 0; j < per; j++) {
          out[base + j] = const Color(0xFF8A8A8A);
        }
        continue;
      }
      final mx = d.map((p) => p.reduce((a, b) => a > b ? a : b)).reduce((a, b) => a > b ? a : b);
      final k = 255 / (mx < 1 ? 1 : mx);
      for (var j = 0; j < per; j++) {
        final p = d[j];
        out[base + j] = Color.fromARGB(255, (p[0] * k).clamp(0, 255).toInt(), (p[1] * k).clamp(0, 255).toInt(), (p[2] * k).clamp(0, 255).toInt());
      }
    }
    return out;
  }

  Future<void> shoot() async {
    if (busy || finishing || slots.length >= nf) return;
    setState(() => busy = true);
    try {
      var waited = 0;
      while (streaming && sharpNow < sharpPeak * .75 && waited < 1200) {
        await Future.delayed(const Duration(milliseconds: 100));
        waited += 100;
      }
      await stopStream();
      final file = await cam!.takePicture();
      await startStream();
      final bytes = await File(file.path).readAsBytes();
      final slot = Slot();
      slot.f = compute(widget.n == 3 ? scan3 : (widget.n == 2 ? scan2 : (widget.n == 4 ? scanP : scanK)), bytes).then((r) {
        slot.d = r.$1;
        slot.sh = r.$2;
        final others = [for (final x in slots) if (x != slot && x.sh > 0) x.sh];
        final br = r.$1.map((p) => (p[0] + p[1] + p[2]) / 3).reduce((a, b) => a + b) / r.$1.length;
        String? warn;
        if (br > 215) {
          warn = 'Foto sisi ini terlalu terang (warna bisa pucat). Turunkan kecerahan lalu ulangi sisi ini.';
        } else if (br < 35) {
          warn = 'Foto sisi ini terlalu gelap. Naikkan kecerahan atau nyalakan senter lalu ulangi sisi ini.';
        } else if (others.length >= 2 && r.$2 < .55 * (others.reduce((a, b) => a + b) / others.length)) {
          warn = 'Sisi ini tampak kurang tajam. Jika perlu, ulangi sisi ini.';
        }
        if (mounted && warn != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(warn)));
        }
        if (mounted) setState(() {});
      });
      slots.add(slot);
      goTo();
    } catch (e) {
      await startStream();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memotret: $e')));
    }
    busy = false;
    if (mounted) setState(() {});
    if (slots.length == nf) await finish();
  }

  Future<void> finish() async {
    setState(() => finishing = true);
    try {
      await Future.wait(slots.map((x) => x.f!));
      final raw = <List<double>>[for (final x in slots) ...x.d!];
      if (torch) {
        await cam!.setFlashMode(FlashMode.off);
        torch = false;
      }
      await stopStream();
      if (widget.n == 3) {
        final state = await compute(buildState, raw);
        if (!mounted) return;
        slots.clear();
        goTo();
        await Navigator.push(context, MaterialPageRoute(builder: (_) => Review(state)));
      } else if (widget.n == 2) {
        final res = await compute(solveScan2, raw);
        if (!mounted) return;
        slots.clear();
        goTo();
        await Navigator.push(context, MaterialPageRoute(builder: (_) => Result2(res)));
      } else {
        final res = await compute(widget.n == 4 ? solveScanP : solveScanK, raw);
        final pz = puz!;
        if (!mounted) return;
        slots.clear();
        goTo();
        await Navigator.push(context, MaterialPageRoute(builder: (_) => ResultP(pz, res)));
      }
      if (mounted) await startStream();
    } catch (e) {
      slots.clear();
      goTo();
      if (mounted) await startStream();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memproses: $e')));
    }
    if (mounted) setState(() => finishing = false);
  }

  @override
  Widget build(BuildContext context) {
    if (cam == null) {
      return Scaffold(appBar: AppBar(title: const Text('Scan')), body: Center(child: Text(error ?? 'Membuka kamera...')));
    }
    final done = slots.length, size = cam!.value.previewSize!, pz = puz;
    return Scaffold(
      appBar: AppBar(title: Text('Sisi ${min(done + 1, nf)}/$nf'), actions: [
        IconButton(
            icon: Icon(torch ? Icons.flash_on : Icons.flash_off),
            onPressed: () async {
              torch = !torch;
              await cam!.setFlashMode(torch ? FlashMode.torch : FlashMode.off);
              setState(() {});
              await aim();
            })
      ]),
      body: SafeArea(
        child: LayoutBuilder(builder: (ctx, bc) {
          final camSide = min(bc.maxWidth, bc.maxHeight * .36);
          final cubeH = (bc.maxHeight - camSide - 270).clamp(120.0, 400.0).toDouble();
          return SingleChildScrollView(
            child: Column(children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Text(instruksi(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13))),
              SizedBox(
                width: camSide,
                height: camSide,
                child: LayoutBuilder(
                  builder: (c2, b2) => GestureDetector(
                    onTapDown: (d) => aim(Offset(d.localPosition.dx / b2.maxWidth, .5 + (d.localPosition.dy / b2.maxHeight - .5) * size.height / size.width)),
                    child: Stack(fit: StackFit.expand, children: [
                      ClipRect(child: FittedBox(fit: BoxFit.cover, child: SizedBox(width: size.height, height: size.width, child: CameraPreview(cam!)))),
                      FractionallySizedBox(
                        widthFactor: .7,
                        heightFactor: .7,
                        child: pz != null
                            ? CustomPaint(size: Size.infinite, painter: GuidePainter(widget.n))
                            : GridView.count(
                                crossAxisCount: widget.n,
                                padding: EdgeInsets.zero,
                                physics: const NeverScrollableScrollPhysics(),
                                children: List.generate(widget.n * widget.n, (_) => Container(decoration: BoxDecoration(border: Border.all(color: Colors.white))))),
                      ),
                      Positioned(top: 6, left: 6, right: 6, child: Center(child: statusChip())),
                    ]),
                  ),
                ),
              ),
              SizedBox(
                height: cubeH,
                width: double.infinity,
                child: TweenAnimationBuilder<Offset>(
                  tween: Tween<Offset>(end: tgt),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeInOutCubic,
                  builder: (ctx, o, _) => CustomPaint(size: Size.infinite, painter: pz != null ? PolyPainter(pz, shown(), o.dx, o.dy) : CubePainter(shown(), o.dx, o.dy, null, widget.n)),
                ),
              ),
              if (maxEv > minEv)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('Kecerahan kamera (${ev.toStringAsFixed(1)})', style: const TextStyle(fontWeight: FontWeight.bold))),
                      TextButton(
                          onPressed: () {
                            setState(() => ev = 0);
                            cam!.setExposureOffset(0);
                          },
                          child: const Text('Otomatis')),
                    ]),
                    const Text('Geser ke kanan jika gambar gelap, ke kiri jika terlalu terang atau putih (misalnya saat senter menyala).',
                        style: TextStyle(fontSize: 12, color: Colors.white70)),
                    Slider(value: ev.clamp(minEv, maxEv).toDouble(), min: minEv, max: maxEv, onChanged: (x) => setState(() => ev = x), onChangeEnd: (x) => cam!.setExposureOffset(x)),
                  ]),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Row(children: [
                  Expanded(
                    child: FilledButton(
                        onPressed: busy || finishing || done >= nf ? null : shoot,
                        child: Text(finishing ? 'Memproses...' : 'Ambil foto sisi ${min(done + 1, nf)}')),
                  ),
                  if (done > 0 && !finishing)
                    IconButton(
                        tooltip: 'Ulangi sisi sebelumnya',
                        icon: const Icon(Icons.undo),
                        onPressed: () => setState(() {
                              slots.removeLast();
                              goTo();
                            })),
                ]),
              ),
            ]),
          );
        }),
      ),
    );
  }
}

// ---------- Layar periksa + solusi ----------
class Review extends StatefulWidget {
  final List<int> s;
  const Review(this.s, {super.key});
  @override
  State<Review> createState() => _ReviewState();
}

class _ReviewState extends State<Review> {
  bool busy = false;
  String message = 'Periksa kubus 3D di atas, lalu tekan Selesaikan.';
  List<String>? moves;
  final steps = <List<int>>[];

  Future<void> run() async {
    final s = widget.s;
    if (List.generate(6, (k) => s.where((v) => v == k).length).any((n) => n != 9)) {
      setState(() => message = 'Warna tidak terbaca dengan benar. Tekan kembali lalu scan ulang.');
      return;
    }
    setState(() {
      busy = true;
      moves = null;
      message = 'Mencari solusi...';
    });
    List<String>? m;
    try {
      m = await compute(solve, s.map((v) => faces[v]).join());
    } catch (_) {}
    if (!mounted) return;
    steps
      ..clear()
      ..add(List<int>.from(s));
    for (final x in m ?? <String>[]) {
      steps.add(applyMove(steps.last, x));
    }
    final res = m;
    setState(() {
      busy = false;
      moves = res;
      message = res == null
          ? 'Susunan tidak valid. Tekan kembali lalu scan ulang dengan cahaya lebih terang atau senter.'
          : res.isEmpty
              ? 'Kubus sudah tersusun.'
              : 'Solusi ${res.length} langkah. Pegang kubus seperti gambar pertama (putih di atas, hijau di depan) dan jangan ubah posisinya; panah di gambar menunjukkan lapisan dan arah putarannya.\n'
                  '${res.join('  ')}\n'
                  'Tanpa tanda = searah jarum jam (dilihat dari sisi itu), \' = berlawanan, 2 = dua kali.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = moves;
    return Scaffold(
      appBar: AppBar(title: const Text('Hasil scan')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.of(context).padding.bottom), children: [
        SizedBox(height: 240, child: CustomPaint(size: Size.infinite, painter: CubePainter(toCols(widget.s), -.7, .5))),
        const SizedBox(height: 8),
        FilledButton(onPressed: busy ? null : run, child: const Text('Selesaikan')),
        const SizedBox(height: 16),
        Text(message, style: const TextStyle(fontSize: 16)),
        if (m != null && m.isNotEmpty)
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i <= m.length; i++)
                Stack(children: [
                  Positioned.fill(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: i < m.length
                          ? CubePainter(toCols(steps[i]), -.7, .5, m[i], 3, .86)
                          : CubePainter(toCols(steps[i]), -.7, .5, null, 3, .86),
                    ),
                  ),
                  if (i < m.length) Positioned(left: 6, top: 2, child: Text(m[i], style: const TextStyle(color: Colors.white60, fontSize: 15, fontWeight: FontWeight.bold))),
                ]),
            ],
          ),
      ]),
    );
  }
}

// ---------- Layar hasil 2x2 ----------
class Result2 extends StatefulWidget {
  final List<Object> res;
  const Result2(this.res, {super.key});
  @override
  State<Result2> createState() => _Result2State();
}

class _Result2State extends State<Result2> {
  int idx = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.res.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hasil scan 2x2')),
        body: const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Susunan tidak valid. Tekan kembali lalu scan ulang dengan cahaya yang cukup atau senter, dan pastikan 6 sisi berbeda.',
                style: TextStyle(fontSize: 16))),
      );
    }
    final total = widget.res.length ~/ 2;
    final s = List<int>.from(widget.res[idx * 2] as List), m = List<String>.from(widget.res[idx * 2 + 1] as List);
    final steps = <List<int>>[s];
    for (final x in m) {
      steps.add(applyMoveG(steps.last, x, sts2, key2));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Hasil scan 2x2')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.of(context).padding.bottom), children: [
        SizedBox(height: 240, child: CustomPaint(size: Size.infinite, painter: CubePainter(toCols(s), -.7, .5, null, 2))),
        const Text('Putar kubus Anda sampai sama persis dengan gambar di atas (warna sisi atas, depan, dan kanan), lalu ikuti langkah di bawah tanpa mengubah posisinya.',
            style: TextStyle(fontSize: 16)),
        if (total > 1)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: OutlinedButton(
                onPressed: () => setState(() => idx = (idx + 1) % total),
                child: Text('Warna tidak sama? Susunan lain (${idx + 1}/$total)')),
          ),
        Text(
            m.isEmpty
                ? 'Kubus sudah tersusun.'
                : 'Solusi ${m.length} langkah:\n'
                    '${m.join('  ')}\n'
                    'Tanpa tanda = searah jarum jam (dilihat dari sisi itu), \' = berlawanan, 2 = dua kali.',
            style: const TextStyle(fontSize: 16)),
        if (m.isNotEmpty)
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i <= m.length; i++)
                Stack(children: [
                  Positioned.fill(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: i < m.length ? CubePainter(toCols(steps[i]), -.7, .5, m[i], 2, .86) : CubePainter(toCols(steps[i]), -.7, .5, null, 2, .86),
                    ),
                  ),
                  if (i < m.length) Positioned(left: 6, top: 2, child: Text(m[i], style: const TextStyle(color: Colors.white60, fontSize: 15, fontWeight: FontWeight.bold))),
                ]),
            ],
          ),
      ]),
    );
  }
}

const pyrCols = <Color>[Colors.red, Colors.green, Colors.blue, Colors.yellow];

// ---------- Layar hasil Pyraminx dan Skewb ----------
class ResultP extends StatefulWidget {
  final Puz p;
  final List<Object> res;
  const ResultP(this.p, this.res, {super.key});
  @override
  State<ResultP> createState() => _ResultPState();
}

class _ResultPState extends State<ResultP> {
  int idx = 0;

  @override
  Widget build(BuildContext context) {
    final p = widget.p, isPyr = identical(p, puzP), title = isPyr ? 'Hasil scan Pyraminx' : 'Hasil scan Skewb';
    if (widget.res.length < 3) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Susunan tidak valid. Tekan kembali lalu scan ulang dengan cahaya yang cukup atau senter, dan pastikan semua sisi berbeda.',
                style: TextStyle(fontSize: 16))),
      );
    }
    final pal = List<int>.from(widget.res[0] as List), total = (widget.res.length - 1) ~/ 2;
    final s = List<int>.from(widget.res[1 + idx * 2] as List), m = List<String>.from(widget.res[2 + idx * 2] as List);
    final steps = <List<int>>[s];
    for (final x in m) {
      steps.add(p.apply(steps.last, p.mv.indexOf(x)));
    }
    final yaw = isPyr ? -.785 : -.7, pitch = isPyr ? .62 : .5;
    final legend = isPyr
        ? "Huruf besar (U, L, R, B) = putar dua lapisan di sudut itu searah jarum jam (dilihat dari sudut tersebut), tanda petik = berlawanan, huruf kecil = hanya ujungnya."
        : "Huruf (U, L, R, B) = putar separuh puzzle di sudut itu 120 derajat searah jarum jam (dilihat dari sudut tersebut), tanda petik = berlawanan.";
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.of(context).padding.bottom), children: [
        SizedBox(height: 240, child: CustomPaint(size: Size.infinite, painter: PolyPainter(p, palCols(s, pal), yaw, pitch))),
        const Text('Putar puzzle Anda sampai sama dengan gambar di atas (warna dan huruf sudut), lalu ikuti langkah di bawah tanpa mengubah posisinya.',
            style: TextStyle(fontSize: 16)),
        if (total > 1)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: OutlinedButton(
                onPressed: () => setState(() => idx = (idx + 1) % total),
                child: Text('Warna tidak sama? Susunan lain (${idx + 1}/$total)')),
          ),
        Text(
            m.isEmpty ? 'Puzzle sudah tersusun.' : 'Solusi ${m.length} langkah:\n${m.join('  ')}\n$legend',
            style: const TextStyle(fontSize: 16)),
        if (m.isNotEmpty)
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i <= m.length; i++)
                Stack(children: [
                  Positioned.fill(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: i < m.length
                          ? PolyPainter(p, palCols(steps[i], pal), yaw, pitch, p.mv.indexOf(m[i]), .86)
                          : PolyPainter(p, palCols(steps[i], pal), yaw, pitch, null, .86),
                    ),
                  ),
                  if (i < m.length) Positioned(left: 6, top: 2, child: Text(m[i], style: const TextStyle(color: Colors.white60, fontSize: 15, fontWeight: FontWeight.bold))),
                ]),
            ],
          ),
      ]),
    );
  }
}

// ---------- Beranda ----------
class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  late final AnimationController ctl = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();
  final c3 = toCols([for (var i = 0; i < 54; i++) i ~/ 9]);
  final c2 = toCols([for (var i = 0; i < 24; i++) i ~/ 4]);
  final cp = <Color?>[for (var i = 0; i < 36; i++) pyrCols[i ~/ 9]];
  final ck = <Color?>[for (var i = 0; i < 30; i++) colors[i ~/ 5]];

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Widget cube(CustomPainter Function(double yaw) make, double h) => SizedBox(
        width: h,
        height: h,
        child: AnimatedBuilder(
          animation: ctl,
          builder: (_, __) => CustomPaint(size: Size.infinite, painter: make(-.7 + ctl.value * 2 * pi)),
        ),
      );

  Widget option(String title, String sub, CustomPainter Function(double yaw) make, int n) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scan(n: n))),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              cube(make, 90),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(sub),
                ]),
              ),
              const Icon(Icons.chevron_right),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const SizedBox(height: 8),
            Center(child: cube((y) => CubePainter(c3, y, .5, null, 3), 200)),
            const SizedBox(height: 8),
            const Text('Kubus Pintar', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('Scan puzzle dengan kamera, lihat langkah penyelesaiannya.', textAlign: TextAlign.center),
            const SizedBox(height: 20),
            option('Kubus 3x3', 'Scan 6 sisi', (y) => CubePainter(c3, y, .5, null, 3), 3),
            option('Kubus 2x2', 'Scan 6 sisi', (y) => CubePainter(c2, y, .5, null, 2), 2),
            option('Pyraminx', 'Scan 4 sisi', (y) => PolyPainter(puzP, cp, y, .5), 4),
            option('Skewb', 'Scan 6 sisi', (y) => PolyPainter(puzS, ck, y, .5), 5),
          ]),
        ),
      );
}
