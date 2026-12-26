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
    pairs.add(a < b ? a * 4 + b : b * 4 + a);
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

// ---------- Kubus 4x4 ----------
St mk4(int f, int i) {
  final r = i ~/ 4, c = i % 4, tc = 2 * c - 3, tr = 2 * r - 3;
  switch (f) {
    case 0:
      return St([tc, 3, tr], [0, 1, 0]);
    case 1:
      return St([3, -tr, -tc], [1, 0, 0]);
    case 2:
      return St([tc, -tr, 3], [0, 0, 1]);
    case 3:
      return St([tc, -3, -tr], [0, -1, 0]);
    case 4:
      return St([-3, -tr, tc], [-1, 0, 0]);
    default:
      return St([-tc, -tr, -3], [0, 0, -1]);
  }
}

final List<St> st4 = [for (var i = 0; i < 96; i++) mk4(i ~/ 16, i % 16)];
final Map<String, int> key4 = {for (var i = 0; i < 96; i++) '${st4[i].p}${st4[i].n}': i};

/// 0 = sudut, 1 = wing (sisi), 2 = pusat
int kind4(int i) {
  final r = (i % 16) ~/ 4, c = i % 4, a = r == 0 || r == 3, b = c == 0 || c == 3;
  return a && b ? 0 : (a || b ? 1 : 2);
}

List<int> comp(List<int> x, List<int> y) => [for (var j = 0; j < x.length; j++) x[y[j]]];
List<int> app4(List<int> s, List<int> pm) => [for (var j = 0; j < s.length; j++) s[pm[j]]];

/// 36 gerakan: indeks = (sumbu*4 + lapisan)*3 + (putaran-1); putaran = kelipatan -90 derajat pada sumbu positif.
final List<List<int>> mv4 = () {
  final out = <List<int>>[];
  for (var a = 0; a < 3; a++) {
    for (var j = 0; j < 4; j++) {
      final q = List<int>.generate(96, (i) => i);
      for (var i = 0; i < 96; i++) {
        if (st4[i].p[a] != 2 * j - 3) continue;
        q[key4['${rot(st4[i].p, a)}${rot(st4[i].n, a)}']!] = i;
      }
      var cur = q;
      out.add(cur);
      cur = comp(cur, q);
      out.add(cur);
      cur = comp(cur, q);
      out.add(cur);
    }
  }
  return out;
}();

int inv4(int m) => m ~/ 3 * 3 + (2 - m % 3);
int mi4(int a, int j, int t) => (a * 4 + j) * 3 + t - 1;

List<int> seqPerm4(List<int> seq) {
  var p = mv4[seq[0]];
  for (var i = 1; i < seq.length; i++) {
    p = comp(p, mv4[seq[i]]);
  }
  return p;
}

String name4(int a, int j, int t) {
  final pos = j >= 2, f = pos ? 'RUF'[a] : 'LDB'[a], depth = pos ? 4 - j : j + 1;
  final suf = t == 2 ? '2' : ((t == 1) == pos ? '' : "'");
  return (depth > 1 ? '$depth' : '') + f + suf;
}

List<int> parseAlg4(String alg) {
  final out = <int>[];
  for (final tok in alg.split(' ')) {
    final lower = tok[0] == tok[0].toLowerCase(), f = 'RLUDFB'.indexOf(tok[0].toUpperCase());
    final a = const [0, 0, 1, 1, 2, 2][f], pos = f % 2 == 0, q0 = pos ? 1 : 3, suf = tok.substring(1);
    final q = suf == "'" ? (4 - q0) % 4 : (suf == '2' ? 2 : q0);
    final layers = lower ? (pos ? [3, 2] : [0, 1]) : [pos ? 3 : 0];
    for (final j in layers) {
      out.add(mi4(a, j, q));
    }
  }
  return out;
}

int outer4(String m) {
  final f = 'RLUDFB'.indexOf(m[0]), a = const [0, 0, 1, 1, 2, 2][f], j = f % 2 == 0 ? 3 : 0, t0 = f % 2 == 0 ? 1 : 3;
  return mi4(a, j, m.length == 1 ? t0 : (m[1] == '2' ? 2 : 4 - t0));
}

final List<int> cs4 = [for (var i = 0; i < 96; i++) if (kind4(i) == 2) i];
final List<int> fix4 = [for (var i = 0; i < 96; i++) if (st4[i].p.every((e) => e == -3)) i];

final List<List<int>> corn4raw = () {
  final g = <String, List<int>>{};
  for (var i = 0; i < 96; i++) {
    if (kind4(i) == 0) g.putIfAbsent('${st4[i].p}', () => <int>[]).add(i);
  }
  return g.values.toList();
}();

final List<List<int>> wing4 = () {
  final g = <String, List<int>>{};
  for (var i = 0; i < 96; i++) {
    if (kind4(i) == 1) g.putIfAbsent('${st4[i].p}', () => <int>[]).add(i);
  }
  return g.values.toList();
}();

/// Lokasi sisi: tiap lokasi berisi dua wing, tiap wing [stiker sisi kecil, stiker sisi besar].
final List<List<int>> wl4 = () {
  final loc = <String, List<int>>{};
  for (final w0 in wing4) {
    final w = List<int>.from(w0)..sort((a, b) => (a ~/ 16).compareTo(b ~/ 16));
    loc.putIfAbsent('${w[0] ~/ 16},${w[1] ~/ 16}', () => <int>[]).addAll(w);
  }
  return loc.values.toList();
}();

int paired4(List<int> s) {
  var n = 0;
  for (final l in wl4) {
    if (s[l[0]] == s[l[2]] && s[l[1]] == s[l[3]]) n++;
  }
  return n;
}

/// Letak stiker 4x4 yang dibaca untuk tiap stiker 3x3 (sudut, satu wing per sisi, satu pusat per sisi).
final List<int> map3idx = () {
  final locW = <String, List<int>>{};
  for (final w0 in wing4) {
    final w = List<int>.from(w0)..sort((a, b) => (a ~/ 16).compareTo(b ~/ 16));
    locW.putIfAbsent('${w[0] ~/ 16},${w[1] ~/ 16}', () => w);
  }
  final out = List.filled(54, 0);
  for (var k = 0; k < 54; k++) {
    final f = k ~/ 9, r = (k % 9) ~/ 3, c = k % 3, s3 = sts[k];
    if ((r == 0 || r == 2) && (c == 0 || c == 2)) {
      out[k] = f * 16 + (r == 0 ? 0 : 3) * 4 + (c == 0 ? 0 : 3);
    } else if (r == 1 && c == 1) {
      out[k] = f * 16 + 5;
    } else {
      final ax = axisOf(s3.n);
      var ax2 = 0;
      for (var a = 0; a < 3; a++) {
        if (a != ax && s3.p[a] != 0) ax2 = a;
      }
      final fb = [for (var q = 0; q < 6; q++) if (st4[q * 16].n[ax2] == s3.p[ax2]) q][0];
      final w = locW['${min(f, fb)},${max(f, fb)}']!;
      out[k] = w.firstWhere((i) => i ~/ 16 == f);
    }
  }
  return out;
}();

final Puz puzN = buildCube4();

final List<List<int>> corn4 = [for (final g in corn4raw) ccwOrder(puzN, g, vcen([for (final i in g) puzN.cen[i]]))];
final List<int> fr4 = [for (var i = 0; i < 16; i++) 4 * (3 - i % 4) + i ~/ 4];

Puz buildCube4() {
  final p = Puz(6, 16);
  p.rad = 2 * sqrt(3.0);
  for (var i = 0; i < 96; i++) {
    final s = st4[i], ax = axisOf(s.n), t1 = (ax + 1) % 3, t2 = (ax + 2) % 3;
    final ctr = [for (var k = 0; k < 3; k++) s.p[k] / 2 + s.n[k] * .5];
    List<double> v(double a, double b) {
      final q = List<double>.from(ctr);
      q[t1] += a;
      q[t2] += b;
      return q;
    }

    p.poly.add([v(-.46, -.46), v(.46, -.46), v(.46, .46), v(-.46, .46)]);
    p.cen.add(ctr);
    p.nor.add([for (final e in s.n) e.toDouble()]);
    p.face.add(i ~/ 16);
    if (i < 16) p.pts.add(Offset((i % 4 + .5) / 4, (i ~/ 4 + .5) / 4));
  }
  for (var f = 0; f < 6; f++) {
    final n0 = st4[f * 16].n, ax = axisOf(n0), t1 = (ax + 1) % 3, t2 = (ax + 2) % 3;
    List<double> vv(double a, double b) {
      final q = [for (final e in n0) e * 2.0];
      q[t1] += a;
      q[t2] += b;
      return q;
    }

    p.outline.add([vv(-2, -2), vv(2, -2), vv(2, 2), vv(-2, 2)]);
  }
  for (var a = 0; a < 3; a++) {
    for (var j = 0; j < 4; j++) {
      for (var t = 1; t <= 3; t++) {
        p.mv.add(name4(a, j, t));
        p.perm.add(mv4[mi4(a, j, t)]);
        p.axis.add([for (var k = 0; k < 3; k++) k == a ? 1.0 : 0.0]);
        p.dir.add(t == 3 ? 1 : -1);
        p.movers.add([for (var i = 0; i < 96; i++) if (st4[i].p[a] == 2 * j - 3) i]);
        p.grp.add(a * 4 + j);
      }
    }
  }
  return p;
}

class Mac {
  final List<int> seq, perm;
  Mac(this.seq, this.perm);
}

class Libs {
  final cen = <Mac>[], edge = <Mac>[], extra = <Mac>[];
  final cyc = <List<int>>[];
}

void addCand(List<int> seq, List<int> p, Map<String, Mac> cm, Map<String, Mac> em, List<bool> isC) {
  for (final j in fix4) {
    if (p[j] != j) return;
  }
  final sup = <int>[];
  var nChanged = 0, bad = false;
  for (var j = 0; j < 96; j++) {
    if (p[j] == j) continue;
    nChanged++;
    if (isC[j]) {
      sup.add(j);
      if (!isC[p[j]]) bad = true;
    }
  }
  if (sup.length == 3 && !bad) {
    final k = sup.map((j) => '$j>${p[j]}').join(',');
    final old = cm[k];
    if (old == null || old.seq.length > seq.length) cm[k] = Mac(seq, p);
  }
  if (sup.isEmpty && nChanged > 0 && nChanged <= 14) {
    final k = p.join(',');
    final old = em[k];
    if (old == null || old.seq.length > seq.length) em[k] = Mac(seq, p);
  }
}

Libs buildLibs() {
  final lib = Libs(), isC = List.filled(96, false);
  for (final i in cs4) {
    isC[i] = true;
  }
  final all = List<int>.generate(36, (i) => i), cm = <String, Mac>{}, em = <String, Mac>{};
  for (final s in all) {
    for (final y in all) {
      if (y ~/ 3 == s ~/ 3) continue;
      for (final z in all) {
        if (z ~/ 3 == y ~/ 3) continue;
        final seq = [s, y, inv4(s), z, s, inv4(y), inv4(s), inv4(z)];
        addCand(seq, seqPerm4(seq), cm, em, isC);
      }
    }
  }
  for (final b in cm.values.toList()) {
    for (final s in all) {
      addCand([s, ...b.seq, inv4(s)], comp(comp(mv4[s], b.perm), mv4[inv4(s)]), cm, em, isC);
    }
  }
  for (final b in em.values.toList()) {
    for (final s in all) {
      addCand([s, ...b.seq, inv4(s)], comp(comp(mv4[s], b.perm), mv4[inv4(s)]), cm, em, isC);
    }
  }
  lib.cen.addAll(cm.values);
  lib.edge.addAll(em.values);
  for (final m in lib.cen) {
    lib.cyc.add([for (var j = 0; j < 96; j++) if (m.perm[j] != j && isC[j]) ...[j, m.perm[j]]]);
  }
  final ex = <String, Mac>{};
  for (final seq in [pllSeq, ollSeq]) {
    final p = seqPerm4(seq);
    ex[p.join(',')] = Mac(seq, p);
    for (final s in all) {
      final sq = [s, ...seq, inv4(s)], q = seqPerm4(sq);
      var ok = true;
      for (final j in cs4) {
        if (q[j] ~/ 16 != j ~/ 16 || kind4(q[j]) != 2) {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      final k = q.join(','), old = ex[k];
      if (old == null || old.seq.length > sq.length) ex[k] = Mac(sq, q);
    }
  }
  lib.extra.addAll(ex.values);
  lib.extra.sort((a, b) => a.seq.length.compareTo(b.seq.length));
  return lib;
}

final List<int> pllSeq = [mi4(0, 1, 2), mi4(1, 0, 2), mi4(0, 1, 2), mi4(1, 0, 2), mi4(1, 1, 2), mi4(0, 1, 2), mi4(1, 1, 2)];
final List<int> ollSeq = parseAlg4("r2 B2 U2 l U2 r' U2 r U2 F2 r F2 l' B2 r2");
final Libs libs = buildLibs();

(List<int>, List<int>)? solveCenters4(List<int> st0, List<int> goal) {
  var st = st0;
  final out = <int>[];
  for (var it = 0; it < 200; it++) {
    var anyBad = false;
    for (final j in cs4) {
      if (st[j] != goal[j ~/ 16]) {
        anyBad = true;
        break;
      }
    }
    if (!anyBad) return (out, st);
    Mac? best;
    var bg = 0;
    for (var mi = 0; mi < libs.cen.length; mi++) {
      final cy = libs.cyc[mi];
      var gain = 0;
      for (var k = 0; k < 3; k++) {
        final j = cy[2 * k], src = cy[2 * k + 1];
        gain += (st[src] == goal[j ~/ 16] ? 1 : 0) - (st[j] == goal[j ~/ 16] ? 1 : 0);
      }
      if (gain <= 0) continue;
      final m = libs.cen[mi];
      if (best == null || gain > bg || (gain == bg && m.seq.length < best.seq.length)) {
        best = m;
        bg = gain;
      }
    }
    if (best == null) return null;
    out.addAll(best.seq);
    st = app4(st, best.perm);
  }
  return null;
}

(List<int>, List<int>, int) greedyEdges(List<int> st0, List<Mac> items, int maxit) {
  var cur = st0, sc = paired4(cur);
  final out = <int>[];
  for (var it = 0; it < maxit && sc < 12; it++) {
    Mac? best;
    List<int>? bst;
    var bs = 0;
    for (final m in items) {
      final ns = app4(cur, m.perm), s2 = paired4(ns);
      if (s2 <= sc) continue;
      if (best == null || s2 > bs || (s2 == bs && m.seq.length < best.seq.length)) {
        best = m;
        bs = s2;
        bst = ns;
      }
    }
    if (best == null) break;
    out.addAll(best.seq);
    cur = bst!;
    sc = bs;
  }
  return (out, cur, sc);
}

/// Warna tiap sisi pada keadaan selesai, diturunkan dari sudut kiri-bawah-belakang; null jika tidak konsisten.
List<int>? scheme4(List<int> s) {
  final d = <int, int>{for (final i in fix4) i ~/ 16: s[i]};
  final adj = List.generate(6, (_) => <int>{});
  for (final g in corn4) {
    for (final a in g) {
      for (final b in g) {
        if (s[a] != s[b]) adj[s[a]].add(s[b]);
      }
    }
  }
  int opp(int x) {
    final r = [for (var y = 0; y < 6; y++) if (y != x && !adj[x].contains(y)) y];
    return r.length == 1 ? r[0] : -1;
  }

  final g = [opp(d[3]!), opp(d[4]!), opp(d[5]!), d[3]!, d[4]!, d[5]!];
  return g.contains(-1) || g.toSet().length < 6 ? null : g;
}

/// Hasil: [semua langkah (indeks gerakan), jumlah langkah per tahap: pusat, sisi, paritas, 3x3] atau null.
List<Object>? solve4(List<int> s0) {
  final goal = scheme4(s0);
  if (goal == null) return null;
  final c = solveCenters4(s0, goal);
  if (c == null) return null;
  final items = [...libs.edge, ...libs.extra], e = greedyEdges(c.$2, items, 80);
  var st = e.$2;
  final eMoves = <int>[...e.$1];
  if (e.$3 < 12) {
    var done = false;
    for (final x in libs.extra) {
      final r = greedyEdges(app4(e.$2, x.perm), items, 60);
      if (r.$3 == 12) {
        eMoves
          ..addAll(x.seq)
          ..addAll(r.$1);
        st = r.$2;
        done = true;
        break;
      }
    }
    if (!done) return null;
  }
  for (final v in [<int>[], ollSeq, pllSeq, [...ollSeq, ...pllSeq]]) {
    var t = st;
    for (final m in v) {
      t = app4(t, mv4[m]);
    }
    final s3 = [for (var k = 0; k < 54; k++) goal.indexOf(t[map3idx[k]])];
    if (s3.contains(-1)) continue;
    List<String>? sol;
    try {
      sol = solve([for (final x in s3) faces[x]].join());
    } catch (_) {
      sol = null;
    }
    if (sol == null) continue;
    final tail = [for (final m in sol) outer4(m)];
    return <Object>[
      [...c.$1, ...eMoves, ...v, ...tail],
      [c.$1.length, eMoves.length, v.length, tail.length]
    ];
  }
  return null;
}

bool valid4(List<int> s) {
  final cnt = List.filled(6, 0);
  for (final i in cs4) {
    cnt[s[i]]++;
  }
  if (cnt.any((x) => x != 4)) return false;
  final tri = <List<int>>[];
  for (final g in corn4) {
    final t = [for (final i in g) s[i]];
    if (t[0] == t[1] || t[1] == t[2] || t[0] == t[2]) return false;
    tri.add(t);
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
  if (pairs != 12) return false;
  final pc = List<int>.filled(36, 0);
  for (final g in wing4) {
    final int a = s[g[0]], b = s[g[1]];
    if (a == b) return false;
    final int k = a < b ? a * 6 + b : b * 6 + a;
    pc[k] = pc[k] + 1;
  }
  var kinds = 0;
  var allTwo = true;
  for (final v in pc) {
    if (v != 0) {
      kinds++;
      if (v != 2) allTwo = false;
    }
  }
  return kinds == 12 && allTwo;
}

(List<List<double>>, double) scanCube4(Uint8List b) => scanPoly(b, puzN.pts, .03, false);

// ======================= TAMPILAN BARU =======================
const bgDark = Color(0xFF14111A), lav = Color(0xFFD0BCFF), cyan = Color(0xFF22E5FF), cyanA = Color(0xE622E5FF), amber = Color(0xFFFFA000);
const defPal = <Color>[Color(0xFFF4F4F4), Color(0xFFF44336), Color(0xFF43A047), Color(0xFFFFEB3B), Color(0xFFFB8C00), Color(0xFF1E88E5)];
const swatches = <Color>[
  Color(0xFFF4F4F4), Color(0xFFBDBDBD), Color(0xFF212121), Color(0xFFF44336), Color(0xFFD81B60), Color(0xFF8E24AA), Color(0xFF1E88E5),
  Color(0xFF00ACC1), Color(0xFF43A047), Color(0xFFC0CA33), Color(0xFFFFEB3B), Color(0xFFFB8C00), Color(0xFF795548)
];
final List<Color> userPal = List<Color>.from(defPal);
const palOrder = [0, 1, 5, 4, 2, 3];

List<Color?> stateCols(List<int> s) => [for (final v in s) v < 0 ? null : userPal[v]];

// ---------- Model tampilan (poligon, badan kubus kecil, gerakan) ----------
class Geo {
  final int nf, per;
  Geo(this.nf, this.per);
  final poly = <List<List<double>>>[], outline = <List<List<double>>>[], bodyPoly = <List<List<double>>>[];
  final cen = <List<double>>[], nor = <List<double>>[], faceNor = <List<double>>[], bodyNor = <List<double>>[], bodyPos = <List<double>>[];
  final axis = <List<double>>[], layerKey = <List<double>>[];
  final face = <int>[];
  final mv = <String>[];
  final movers = <List<int>>[];
  final ang = <double>[], arrowDir = <double>[];
  double rad = 1.8, arrowLen = .62;
  bool shrink = false;
  int get n => poly.length;
}

Geo geoCube(List<St> g, double e, double cs) {
  final n = g.length, per = n ~/ 6, geo = Geo(6, per);
  geo.rad = e * sqrt(3.0);
  geo.arrowLen = per == 9 ? 1.05 : 1.6;
  final cubies = <String, List<double>>{};
  for (var i = 0; i < n; i++) {
    final s = g[i], a = axisOf(s.n), t1 = (a + 1) % 3, t2 = (a + 2) % 3, h = .46 * cs;
    final ctr = [for (var k = 0; k < 3; k++) s.p[k] + s.n[k] * (e - 1)];
    List<double> q(double u, double w) {
      final r = List<double>.from(ctr);
      r[t1] += u;
      r[t2] += w;
      return r;
    }

    geo.poly.add([q(-h, -h), q(h, -h), q(h, h), q(-h, h)]);
    geo.cen.add(ctr);
    geo.nor.add([for (final x in s.n) x.toDouble()]);
    geo.face.add(i ~/ per);
    cubies['${s.p}'] = [for (final x in s.p) x.toDouble()];
  }
  for (final c in cubies.values) {
    for (var a = 0; a < 3; a++) {
      for (final sg in [-1.0, 1.0]) {
        final t1 = (a + 1) % 3, t2 = (a + 2) % 3, nn = [for (var k = 0; k < 3; k++) k == a ? sg : 0.0], h = cs / 2;
        final ctr = [for (var k = 0; k < 3; k++) c[k] + nn[k] * h];
        List<double> q(double u, double w) {
          final r = List<double>.from(ctr);
          r[t1] += u;
          r[t2] += w;
          return r;
        }

        geo.bodyPoly.add([q(-h, -h), q(h, -h), q(h, h), q(-h, h)]);
        geo.bodyNor.add(nn);
        geo.bodyPos.add(c);
      }
    }
  }
  for (var f = 0; f < 6; f++) {
    final nm = g[f * per].n, a = axisOf(nm), t1 = (a + 1) % 3, t2 = (a + 2) % 3;
    List<double> q(double u, double w) {
      final r = [for (final x in nm) x * e];
      r[t1] += u;
      r[t2] += w;
      return r;
    }

    geo.outline.add([q(-e, -e), q(e, -e), q(e, e), q(-e, e)]);
    geo.faceNor.add([for (final x in nm) x.toDouble()]);
  }
  for (var fi = 0; fi < 6; fi++) {
    final a = const [1, 0, 2, 1, 0, 2][fi], sg = fi < 3 ? 1 : -1, base = (sg == 1 ? -1.0 : 1.0) * pi / 2;
    for (var v = 0; v < 3; v++) {
      geo.mv.add(faces[fi] + const ['', "'", '2'][v]);
      geo.axis.add([for (var k = 0; k < 3; k++) k == a ? 1.0 : 0.0]);
      geo.ang.add(v == 0 ? base : (v == 1 ? -base : 2 * base));
      geo.arrowDir.add(v == 1 ? -base.sign : base.sign);
      geo.movers.add([for (var i = 0; i < n; i++) if (g[i].p[a] == sg) i]);
      geo.layerKey.add([a.toDouble(), sg.toDouble()]);
    }
  }
  return geo;
}

Geo geoFromPuz(Puz p) {
  final g = Geo(p.nf, p.per);
  g.rad = p.rad;
  g.shrink = true;
  g.poly.addAll(p.poly);
  g.cen.addAll(p.cen);
  g.nor.addAll(p.nor);
  g.face.addAll(p.face);
  g.outline.addAll(p.outline);
  for (var f = 0; f < p.nf; f++) {
    g.faceNor.add(p.nor[f * p.per]);
  }
  for (var k = 0; k < p.mv.length; k++) {
    g.mv.add(p.mv[k]);
    g.axis.add(p.axis[k]);
    g.movers.add(p.movers[k]);
    g.ang.add(p.dir[k] * 2 * pi / 3);
    g.arrowDir.add(p.dir[k].toDouble());
    g.layerKey.add(<double>[]);
  }
  return g;
}

/// Balok polos untuk gambar pratinjau di beranda (tanpa gerakan).
(Geo, List<Color?>) geoBox(int nx, int ny, int nz) {
  final geo = Geo(6, 1), cols = <Color?>[], sz = [nx, ny, nz];
  geo.rad = sqrt((nx * nx + ny * ny + nz * nz).toDouble()) / 2;
  const fa = [1, 0, 2, 1, 0, 2], fs = [1.0, 1.0, 1.0, -1.0, -1.0, -1.0];
  for (var f = 0; f < 6; f++) {
    final a = fa[f], t1 = (a + 1) % 3, t2 = (a + 2) % 3, nm = [for (var k = 0; k < 3; k++) k == a ? fs[f] : 0.0];
    List<double> q(double u, double w) {
      final r = [for (var k = 0; k < 3; k++) nm[k] * sz[a] / 2];
      r[t1] += u;
      r[t2] += w;
      return r;
    }

    final hu = sz[t1] / 2, hw = sz[t2] / 2;
    geo.outline.add([q(-hu, -hw), q(hu, -hw), q(hu, hw), q(-hu, hw)]);
    geo.faceNor.add(nm);
    for (var i = 0; i < sz[t1]; i++) {
      for (var j = 0; j < sz[t2]; j++) {
        final u = i - (sz[t1] - 1) / 2, w = j - (sz[t2] - 1) / 2, h = .46;
        geo.poly.add([q(u - h, w - h), q(u + h, w - h), q(u + h, w + h), q(u - h, w + h)]);
        geo.cen.add(q(u, w));
        geo.nor.add(nm);
        geo.face.add(f);
        cols.add(defPal[f]);
      }
    }
  }
  return (geo, cols);
}

/// Kubus 4x4: badan kubus kecil, stiker, dan 36 gerakan lapisan (urutan sama dengan mv4).
Geo geoCubeFromPuz(Puz p) {
  final g = Geo(6, p.per);
  g.rad = p.rad;
  g.arrowLen = 1.6;
  g.poly.addAll(p.poly);
  g.cen.addAll(p.cen);
  g.nor.addAll(p.nor);
  g.face.addAll(p.face);
  g.outline.addAll(p.outline);
  for (var f = 0; f < 6; f++) {
    g.faceNor.add(p.nor[f * p.per]);
  }
  final cubies = <String, List<double>>{};
  for (var i = 0; i < 96; i++) {
    cubies['${st4[i].p}'] = [for (final x in st4[i].p) x / 2];
  }
  for (final c in cubies.values) {
    for (var a = 0; a < 3; a++) {
      for (final sg in [-1.0, 1.0]) {
        final t1 = (a + 1) % 3, t2 = (a + 2) % 3, nn = [for (var k = 0; k < 3; k++) k == a ? sg : 0.0];
        final ctr = [for (var k = 0; k < 3; k++) c[k] + nn[k] * .5];
        List<double> q(double u, double w) {
          final r = List<double>.from(ctr);
          r[t1] += u;
          r[t2] += w;
          return r;
        }

        g.bodyPoly.add([q(-.5, -.5), q(.5, -.5), q(.5, .5), q(-.5, .5)]);
        g.bodyNor.add(nn);
        g.bodyPos.add(c);
      }
    }
  }
  for (var k = 0; k < p.mv.length; k++) {
    final a = k ~/ 12, j = (k % 12) ~/ 3, t = k % 3 + 1;
    g.mv.add(p.mv[k]);
    g.axis.add(p.axis[k]);
    g.movers.add(p.movers[k]);
    g.ang.add(t == 1 ? -pi / 2 : (t == 2 ? -pi : pi / 2));
    g.arrowDir.add(t == 3 ? 1.0 : -1.0);
    g.layerKey.add([a.toDouble(), (2 * j - 3) / 2]);
  }
  return g;
}

final Geo geo3 = geoCube(sts, 1.5, 1.0), geo2 = geoCube(sts2, 2.0, 2.0), geoPyr = geoFromPuz(puzP), geoSk = geoFromPuz(puzS), geo4 = geoCubeFromPuz(puzN);
Geo geoOf(int code) => code == 3 ? geo3 : (code == 2 ? geo2 : (code == 4 ? geoPyr : (code == 6 ? geo4 : geoSk)));

/// Sudut pandang (yaw, pitch) agar sisi f menghadap layar dengan sedikit miring.
Offset faceView(Geo g, int f) {
  final n = g.faceNor[f], r = sqrt(n[0] * n[0] + n[2] * n[2]);
  return Offset(atan2(-n[0], n[2]) - .35, atan2(n[1], r) + .3);
}

/// Sudut pandang yang menghadap lapisan yang sedang diputar, supaya panahnya selalu terlihat.
Offset moveView(Geo g, int mi) {
  final lk = g.layerKey[mi];
  var n = g.axis[mi];
  if (lk.isNotEmpty && lk[1] < 0) n = vmul(n, -1.0);
  final r = sqrt(n[0] * n[0] + n[2] * n[2]);
  return Offset(atan2(-n[0], n[2]) - .35, atan2(n[1], r).clamp(-1.0, 1.0).toDouble() + .3);
}

bool inPoly(List<Offset> p, Offset t) {
  var c = false;
  for (var i = 0, j = p.length - 1; i < p.length; j = i++) {
    if ((p[i].dy > t.dy) != (p[j].dy > t.dy) && t.dx < (p[j].dx - p[i].dx) * (t.dy - p[i].dy) / (p[j].dy - p[i].dy) + p[i].dx) c = !c;
  }
  return c;
}

void arrowPaint(Canvas canvas, Offset a, Offset b, bool twice, [double alpha = 1.0]) {
  final wh = Colors.white.withAlpha((255 * alpha).round()), cy = cyan.withAlpha((255 * alpha).round());
  final d = b - a, len = d.distance;
  if (len < 1) return;
  final u = d / len, w = Offset(-u.dy, u.dx), hs = len * .3;
  final l = b - u * hs + w * (hs * .55), r = b - u * hs - w * (hs * .55), base = b - u * (hs * .6);
  final head = Path()
    ..moveTo(b.dx, b.dy)
    ..lineTo(l.dx, l.dy)
    ..lineTo(r.dx, r.dy)
    ..close();
  final wid = (len / 14).clamp(2.0, 5.0).toDouble();
  canvas.drawLine(
      a,
      base,
      Paint()
        ..color = wh
        ..strokeWidth = wid + 3
        ..strokeCap = StrokeCap.round);
  canvas.drawPath(
      head,
      Paint()
        ..color = wh
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round);
  canvas.drawLine(
      a,
      base,
      Paint()
        ..color = cy
        ..strokeWidth = wid
        ..strokeCap = StrokeCap.round);
  canvas.drawPath(head, Paint()..color = cy);
  if (twice) {
    final tp = TextPainter(
        text: TextSpan(text: '×2', style: TextStyle(color: cy, fontSize: 14, fontWeight: FontWeight.bold, shadows: [Shadow(color: wh, blurRadius: 3)])),
        textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(canvas, (a + b) / 2 - Offset(tp.width / 2, tp.height / 2 + 12));
  }
}

class _V {
  final double sc, ca, sa, cp, sp;
  final Offset off;
  _V(Size size, double rad, double yaw, double pitch, double zoom)
      : sc = size.shortestSide / (rad * 2.3) * zoom,
        off = Offset(size.width / 2, size.height / 2),
        ca = cos(yaw),
        sa = sin(yaw),
        cp = cos(pitch),
        sp = sin(pitch);

  List<double> tr(List<double> v) {
    final z1 = -v[0] * sa + v[2] * ca;
    return [v[0] * ca + v[2] * sa, v[1] * cp - z1 * sp, v[1] * sp + z1 * cp];
  }

  Offset pt(List<double> v) {
    final t = tr(v);
    return off + Offset(t[0] * sc, -t[1] * sc);
  }
}

class _It {
  final List<Offset> pts;
  final double z, lw;
  final Color fill;
  final Color? line;
  _It(this.pts, this.z, this.fill, this.line, this.lw);
}

class PuzPainter extends CustomPainter {
  final Geo g;
  final List<Color?> cols;
  final double yaw, pitch, zoom, prog;
  final int? anim, arrow, sel, faceHi;
  final Color hiColor;
  PuzPainter(this.g, this.cols, this.yaw, this.pitch, {this.zoom = 1.0, this.prog = 0, this.anim, this.arrow, this.sel, this.faceHi, this.hiColor = amber});

  @override
  void paint(Canvas canvas, Size size) {
    final v = _V(size, g.rad, yaw, pitch, zoom), k = anim;
    final movS = List<bool>.filled(g.poly.length, false);
    if (k != null) {
      for (final i in g.movers[k]) {
        movS[i] = true;
      }
    }
    bool movB(int i) {
      if (k == null || g.layerKey[k].isEmpty) return false;
      final lk = g.layerKey[k];
      return (g.bodyPos[i][lk[0].toInt()] - lk[1]).abs() < .01;
    }

    List<double> rv(List<double> x, bool m) => (k != null && m) ? rodr(x, g.axis[k], g.ang[k] * prog) : x;

    final its = <_It>[];
    if (g.bodyPoly.isEmpty) {
      for (var f = 0; f < g.nf; f++) {
        if (v.tr(g.faceNor[f])[2] <= .02) continue;
        its.add(_It([for (final q in g.outline[f]) v.pt(q)], -100, const Color(0xFF0E0D12), null, 0));
      }
    }
    for (var i = 0; i < g.bodyPoly.length; i++) {
      final m = movB(i);
      if (v.tr(rv(g.bodyNor[i], m))[2] <= 0) continue;
      final vs = [for (final q in g.bodyPoly[i]) rv(q, m)];
      its.add(_It([for (final q in vs) v.pt(q)], v.tr(vcen(vs))[2], const Color(0xFF0E0D12), const Color(0xFF2B2833), .6));
    }
    for (var i = 0; i < g.poly.length; i++) {
      final m = movS[i];
      if (v.tr(rv(g.nor[i], m))[2] <= .01) continue;
      var vs = [for (final q in g.poly[i]) rv(q, m)];
      if (g.shrink) {
        final c0 = vcen(vs);
        vs = [for (final q in vs) vadd(c0, vmul(vsub(q, c0), .9))];
      }
      final col = cols[i] ?? const Color(0xFF3B3F4A);
      its.add(_It([for (final q in vs) v.pt(q)], v.tr(vcen(vs))[2] + .03, col, col, 2.2));
    }
    its.sort((a, b) => a.z.compareTo(b.z));
    for (final it in its) {
      final path = Path()..addPolygon(it.pts, true);
      canvas.drawPath(path, Paint()..color = it.fill);
      final ln = it.line;
      if (ln != null) {
        canvas.drawPath(
            path,
            Paint()
              ..color = ln
              ..style = PaintingStyle.stroke
              ..strokeWidth = it.lw
              ..strokeJoin = StrokeJoin.round);
      }
    }
    final fh = faceHi;
    if (fh != null && g.outline.isNotEmpty && v.tr(g.faceNor[fh])[2] > .02) {
      canvas.drawPath(
          Path()..addPolygon([for (final q in g.outline[fh]) v.pt(q)], true),
          Paint()
            ..color = hiColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
    final sl = sel;
    if (sl != null && sl < g.poly.length && v.tr(g.nor[sl])[2] > .01) {
      canvas.drawPath(
          Path()..addPolygon([for (final q in g.poly[sl]) v.pt(q)], true),
          Paint()
            ..color = cyan
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2
            ..strokeJoin = StrokeJoin.round);
    }
    final ak = arrow, al = k == null ? 1.0 : max(0.0, 1 - prog * 2.5);
    if (ak != null && al > .02) {
      for (var f = 0; f < g.nf; f++) {
        if (v.tr(g.faceNor[f])[2] <= .02) continue;
        final idx = [for (final i in g.movers[ak]) if (g.face[i] == f) i];
        if (idx.isEmpty) continue;
        final rep = vcen([for (final i in idx) g.cen[i]]), n = g.faceNor[f];
        var vel = vmul(vcross(vnorm(g.axis[ak]), rep), g.arrowDir[ak]);
        vel = vsub(vel, vmul(n, vdot(vel, n)));
        if (vdot(vel, vel) < 1e-9) continue;
        vel = vnorm(vel);
        final len = idx.length > 1 ? g.arrowLen : .3, base = vadd(rep, vmul(n, .03));
        arrowPaint(canvas, v.pt(vadd(base, vmul(vel, -len))), v.pt(vadd(base, vmul(vel, len))), g.mv[ak].endsWith('2'), al);
      }
    }
  }

  int? hit(Size size, Offset pos) {
    final v = _V(size, g.rad, yaw, pitch, zoom);
    int? best;
    var bz = -1e9;
    for (var i = 0; i < g.poly.length; i++) {
      if (v.tr(g.nor[i])[2] <= .01) continue;
      if (!inPoly([for (final q in g.poly[i]) v.pt(q)], pos)) continue;
      final z = v.tr(g.cen[i])[2];
      if (z > bz) {
        bz = z;
        best = i;
      }
    }
    return best;
  }

  @override
  bool shouldRepaint(PuzPainter o) => true;
}

/// Garis bantu di atas kamera sesuai jenis puzzle.
class GuideP extends CustomPainter {
  final int code;
  GuideP(this.code);

  @override
  void paint(Canvas canvas, Size size) {
    final pa = Paint()
      ..color = cyanA
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    Offset o(double x, double y) => Offset(x * size.width, y * size.height);
    if (code == 2 || code == 3 || code == 6) {
      final g = code == 6 ? 4 : code;
      for (var i = 0; i <= g; i++) {
        canvas.drawLine(o(i / g, 0), o(i / g, 1), pa);
        canvas.drawLine(o(0, i / g), o(1, i / g), pa);
      }
    } else if (code == 4) {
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
  bool shouldRepaint(GuideP o) => false;
}

// ---------- Denah kubus (tab Origami) ----------
const netPos = [[1, 0], [2, 1], [1, 1], [1, 2], [0, 1], [3, 1]];

Rect netCell(Size s, int n, int idx) {
  final cs = min(s.width / (4 * n), s.height / (3 * n)) * .94, ox = (s.width - cs * 4 * n) / 2, oy = (s.height - cs * 3 * n) / 2;
  final f = idx ~/ (n * n), r = (idx % (n * n)) ~/ n, c = idx % n;
  return Rect.fromLTWH(ox + (netPos[f][0] * n + c) * cs, oy + (netPos[f][1] * n + r) * cs, cs, cs);
}

int? netHit(Size s, int n, Offset p) {
  for (var i = 0; i < 6 * n * n; i++) {
    if (netCell(s, n, i).contains(p)) return i;
  }
  return null;
}

class NetPainter extends CustomPainter {
  final int n, sel;
  final List<int> state;
  NetPainter(this.n, this.state, this.sel);

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 6 * n * n; i++) {
      final r = RRect.fromRectAndRadius(netCell(size, n, i).deflate(1.6), const Radius.circular(4));
      canvas.drawRRect(r, Paint()..color = state[i] < 0 ? const Color(0xFF3B3F4A) : userPal[state[i]]);
    }
    final f = sel ~/ (n * n);
    canvas.drawRect(
        Rect.fromPoints(netCell(size, n, f * n * n).topLeft, netCell(size, n, f * n * n + n * n - 1).bottomRight),
        Paint()
          ..color = amber
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.drawRRect(
        RRect.fromRectAndRadius(netCell(size, n, sel).deflate(1.6), const Radius.circular(4)),
        Paint()
          ..color = cyan
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(NetPainter o) => true;
}

// ---------- Pemecah dan pemindaian (dijalankan di isolate) ----------
/// args = [kode puzzle, ...warna 0..5 atau -1]; hasil = (pesan galat, daftar langkah, jumlah langkah per tahap).
(String?, List<String>, List<int>) solveManual(List<int> a) {
  final code = a[0], s = a.sublist(1), none = <String>[], noSt = <int>[];
  if (s.contains(-1)) return ('Masih ada kotak yang belum diwarnai.', none, noSt);
  final need = code == 3 ? 9 : (code == 2 ? 4 : (code == 4 ? 9 : (code == 6 ? 16 : 5))), want = code == 4 ? 4 : 6;
  final cnt = List.filled(6, 0);
  for (final v in s) {
    cnt[v]++;
  }
  final used = [for (var c = 0; c < 6; c++) if (cnt[c] > 0) c];
  if (used.length != want || used.any((c) => cnt[c] != need)) {
    final wrong = [for (final c in used) if (cnt[c] != need) '${names[c]} ${cnt[c]}'];
    final extra = wrong.isEmpty ? 'Jumlah warna yang dipakai belum sesuai.' : 'Yang belum pas: ${wrong.join(', ')}.';
    return ('Setiap warna harus ada $need kotak ($want warna). $extra', none, noSt);
  }
  final map = {for (var i = 0; i < used.length; i++) used[i]: i}, r = [for (final v in s) map[v]!];
  const msgBad = 'Susunan warna ini tidak mungkin ada pada puzzle asli. Periksa lagi warna yang kemungkinan salah.';
  List<String>? m;
  var stages = noSt;
  if (code == 3) {
    final letter = List.filled(6, -1);
    for (var f = 0; f < 6; f++) {
      letter[r[f * 9 + 4]] = f;
    }
    if (letter.contains(-1)) return ('Warna kotak tengah di tiap sisi harus berbeda.', none, noSt);
    try {
      m = solve([for (final v in r) faces[letter[v]]].join());
    } catch (_) {
      m = null;
    }
  } else if (code == 2) {
    m = solve2(r);
  } else if (code == 4) {
    m = pySolve(r);
  } else if (code == 6) {
    List<Object>? res;
    try {
      res = solve4(r);
    } catch (_) {
      res = null;
    }
    if (res != null) {
      m = [for (final x in List<int>.from(res[0] as List)) puzN.mv[x]];
      stages = List<int>.from(res[1] as List);
    }
  } else {
    m = skSolve(r);
  }
  return m == null ? (msgBad, none, noSt) : (null, m, stages);
}

List<List<int>> stepStates(int code, List<int> s0, List<String> mv) {
  final out = <List<int>>[s0];
  for (final m in mv) {
    final c = out.last;
    if (code == 3) {
      out.add(applyMove(c, m));
    } else if (code == 2) {
      out.add(applyMoveG(c, m, sts2, key2));
    } else if (code == 6) {
      out.add(app4(c, mv4[puzN.mv.indexOf(m)]));
    } else {
      final p = code == 4 ? puzP : puzS;
      out.add(p.apply(c, p.mv.indexOf(m)));
    }
  }
  return out;
}

/// args = [kode puzzle, foto mentah]; hasil = daftar susunan warna (indeks palet) yang cocok.
List<List<int>> scanToStates(List<Object> a) {
  final code = a[0] as int, raw = [for (final e in a[1] as List) List<double>.from(e as List)];
  if (code == 3) return [buildState(raw)];
  if (code == 6) {
    final (cl, pal) = classifyK(raw, 6);
    final by = [for (var k = 0; k < 6; k++) cl.sublist(k * 16, k * 16 + 16)], out = <List<int>>[];
    for (final s in polyCands(by, 16, 4, fr4, [...corn4, ...wing4], [0, 2, 1, 4, 5, 3], valid4)) {
      out.add([for (final v in s) pal[v]]);
      if (out.length >= 4) break;
    }
    return out;
  }
  if (code == 2) {
    final r = solveScan2(raw);
    return [for (var i = 0; i + 1 < r.length; i += 2) List<int>.from(r[i] as List)];
  }
  final r = code == 4 ? solveScanP(raw) : solveScanK(raw);
  if (r.length < 3) return [];
  final pal = List<int>.from(r[0] as List);
  return [
    for (var i = 1; i + 1 < r.length; i += 2) [for (final v in List<int>.from(r[i] as List)) pal[v]]
  ];
}

List<int> randomState(int code) {
  final rnd = Random();
  if (code == 3) {
    var s = [for (var i = 0; i < 54; i++) i ~/ 9];
    for (var i = 0; i < 25; i++) {
      s = applyMove(s, faces[rnd.nextInt(6)] + const ['', "'", '2'][rnd.nextInt(3)]);
    }
    return s;
  }
  if (code == 2) {
    var s = [for (var i = 0; i < 24; i++) i ~/ 4];
    for (var i = 0; i < 20; i++) {
      s = applyMoveG(s, 'RUF'[rnd.nextInt(3)] + const ['', "'", '2'][rnd.nextInt(3)], sts2, key2);
    }
    return s;
  }
  if (code == 6) {
    var s = [for (var i = 0; i < 96; i++) i ~/ 16];
    for (var i = 0; i < 30; i++) {
      s = app4(s, mv4[rnd.nextInt(36)]);
    }
    return s;
  }
  final p = code == 4 ? puzP : puzS;
  var s = code == 4 ? [for (var i = 0; i < 36; i++) const [1, 2, 5, 3][i ~/ 9]] : [for (var i = 0; i < 30; i++) i ~/ 5];
  for (var i = 0; i < 20; i++) {
    s = p.apply(s, rnd.nextInt(p.mv.length));
  }
  return s;
}

// ---------- Kamera ----------
class Slot {
  double sh = 0;
  List<List<double>>? d;
  Future<void>? f;
}

void showHelp(BuildContext context, String text) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Cara pakai'),
      content: Text(text),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Mengerti'))],
    ),
  );
}

class HelpBtn extends StatelessWidget {
  final String text;
  const HelpBtn(this.text, {super.key});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => showHelp(context, text),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: lav, borderRadius: BorderRadius.circular(6)),
          alignment: Alignment.center,
          child: const Text('?', style: TextStyle(color: Color(0xFF381E72), fontWeight: FontWeight.bold, fontSize: 18)),
        ),
      );
}

class CameraPane extends StatefulWidget {
  final int code;
  final void Function(List<List<int>> states) onDone;
  const CameraPane({super.key, required this.code, required this.onDone});
  @override
  State<CameraPane> createState() => _CameraPaneState();
}

class _CameraPaneState extends State<CameraPane> {
  CameraController? cam;
  final slots = <Slot>[];
  bool busy = false, torch = false, finishing = false, streaming = false;
  double ev = 0, minEv = 0, maxEv = 0, sharpNow = 0, sharpPeak = 1, lumNow = 128;
  int lastFrameMs = 0, lastAimMs = 0, lastTuneMs = 0;
  String? error, note;
  late final Geo geo = geoOf(widget.code);
  late Offset tgt = faceView(geo, 0);
  int get nf => geo.nf;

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
        maxEv = min(await c.getMaxExposureOffset(), 2.0);
      } catch (_) {}
      if (mounted) setState(() => cam = c);
      await aim();
      await startStream();
    } catch (e) {
      if (mounted) setState(() => error = 'Kamera tidak bisa dibuka. Periksa izin kamera di pengaturan HP.');
    }
  }

  @override
  void dispose() {
    streaming = false;
    cam?.dispose();
    super.dispose();
  }

  Future<void> aim([Offset o = const Offset(.5, .5)]) async {
    try {
      await cam!.setFocusPoint(o);
      await cam!.setExposurePoint(o);
    } catch (_) {}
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

  Future<void> setTorch(bool on) async {
    torch = on;
    try {
      await cam!.setFlashMode(on ? FlashMode.torch : FlashMode.off);
    } catch (_) {}
    if (mounted) setState(() {});
    await aim();
  }

  void toggleFlash() => setTorch(!torch);

  /// Menilai ketajaman dan kecerahan dari kanal Y; fokus ulang dan atur cahaya otomatis.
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
    autoTune(now);
    if (mounted) setState(() {});
  }

  /// Kecerahan diatur otomatis: terlalu gelap dinaikkan, terlalu terang diturunkan. Lampu kilat hanya manual.
  void autoTune(int now) {
    final c = cam;
    if (c == null || busy || finishing || now - lastTuneMs < 900) return;
    if (lumNow > 185 && ev > minEv) {
      lastTuneMs = now;
      ev = max(minEv, ev - .5);
      c.setExposureOffset(ev);
    } else if (lumNow < 90 && ev < maxEv) {
      lastTuneMs = now;
      ev = min(maxEv, ev + .5);
      c.setExposureOffset(ev);
    }
  }

  void say(String t) {
    if (!mounted) return;
    setState(() => note = t);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && note == t) setState(() => note = null);
    });
  }

  void goTo() {
    final v = faceView(geo, min(slots.length, nf - 1));
    tgt = Offset(v.dx + 2 * pi * ((tgt.dx - v.dx) / (2 * pi)).round(), v.dy);
  }

  (List<List<double>>, double) Function(Uint8List) get scanFn {
    switch (widget.code) {
      case 3:
        return scan3;
      case 2:
        return scan2;
      case 4:
        return scanP;
      case 6:
        return scanCube4;
      default:
        return scanK;
    }
  }

  List<Color?> shown() {
    final out = List<Color?>.filled(geo.n, null), per = geo.per;
    for (var f = 0; f < min(slots.length + 1, nf); f++) {
      final d = f < slots.length ? slots[f].d : null;
      if (d == null) {
        for (var j = 0; j < per; j++) {
          out[f * per + j] = const Color(0xFF5A5766);
        }
        continue;
      }
      final mx = d.map((p) => p.reduce((a, b) => a > b ? a : b)).reduce((a, b) => a > b ? a : b), k = 255 / (mx < 1 ? 1 : mx);
      for (var j = 0; j < per; j++) {
        final p = d[j];
        out[f * per + j] = Color.fromARGB(255, (p[0] * k).clamp(0, 255).toInt(), (p[1] * k).clamp(0, 255).toInt(), (p[2] * k).clamp(0, 255).toInt());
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
      final bytes = await File(file.path).readAsBytes(), slot = Slot();
      slot.f = compute(scanFn, bytes).then((r) {
        slot.d = r.$1;
        slot.sh = r.$2;
        final others = [for (final x in slots) if (x != slot && x.sh > 0) x.sh];
        final br = r.$1.map((p) => (p[0] + p[1] + p[2]) / 3).reduce((a, b) => a + b) / r.$1.length;
        if (br > 215) {
          say('Foto sisi ini terlalu terang. Ulangi sisi ini.');
        } else if (br < 35) {
          say('Foto sisi ini terlalu gelap. Ulangi sisi ini.');
        } else if (others.length >= 2 && r.$2 < .55 * (others.reduce((a, b) => a + b) / others.length)) {
          say('Foto sisi ini agak buram. Kalau perlu, ulangi sisi ini.');
        }
        if (mounted) setState(() {});
      });
      slots.add(slot);
      goTo();
    } catch (e) {
      await startStream();
      say('Foto gagal diambil. Coba lagi.');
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
      await stopStream();
      if (torch) await setTorch(false);
      final res = await compute(scanToStates, <Object>[widget.code, raw]);
      slots.clear();
      goTo();
      if (res.isEmpty) {
        say('Warna belum terbaca dengan benar. Coba lagi dengan cahaya yang lebih terang.');
      } else if (mounted) {
        widget.onDone(res);
      }
    } catch (e) {
      slots.clear();
      goTo();
      say('Pemindaian gagal. Coba ulangi dari sisi pertama.');
    }
    if (mounted) await startStream();
    if (mounted) setState(() => finishing = false);
  }

  Widget chip() {
    if (!streaming) return const SizedBox.shrink();
    var t = 'Fokus bagus';
    var c = const Color(0xFF2E7D32);
    if (sharpNow < sharpPeak * .6) {
      t = 'Sedang memfokus, tahan sebentar';
      c = const Color(0xFFEF6C00);
    } else if (lumNow < 55 && ev >= maxEv - .01 && !torch) {
      t = 'Terlalu gelap. Nyalakan lampu kilat.';
      c = const Color(0xFFEF6C00);
    } else if (lumNow > 185 || lumNow < 90) {
      t = 'Menyesuaikan cahaya...';
      c = const Color(0xFF6A5ACD);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(12)),
      child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }

  String get helpText => widget.code == 4
      ? 'Letakkan satu sisi segitiga di garis bantu, ujung segitiga menghadap atas. Urutan sisi bebas. Ambil foto untuk tiap sisi.'
      : 'Arahkan satu sisi ke kotak. Urutan dan putaran sisi bebas, yang penting semua sisi terfoto. Kecerahan diatur otomatis. Kalau terlalu gelap, nyalakan lampu kilat dengan ikon kilat.';

  @override
  Widget build(BuildContext context) {
    final c = cam;
    if (c == null) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error ?? 'Membuka kamera...', textAlign: TextAlign.center)));
    final size = c.value.previewSize!, done = slots.length;
    return LayoutBuilder(builder: (ctx, bc) {
      final side = min(bc.maxWidth, bc.maxHeight * .55);
      return Column(children: [
        Center(
          child: SizedBox(
            width: side,
            height: side,
            child: GestureDetector(
              onTapDown: (d) => aim(Offset(d.localPosition.dx / side, .5 + (d.localPosition.dy / side - .5) * size.height / size.width)),
              child: Stack(fit: StackFit.expand, children: [
                ClipRect(child: FittedBox(fit: BoxFit.cover, child: SizedBox(width: size.height, height: size.width, child: CameraPreview(c)))),
                FractionallySizedBox(
                  widthFactor: .7,
                  heightFactor: .7,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(color: Color(0x22FFFFFF)),
                    child: CustomPaint(size: Size.infinite, painter: GuideP(widget.code)),
                  ),
                ),
                Positioned(top: 8, left: 8, child: HelpBtn(helpText)),
                Positioned(
                  top: 2,
                  right: 2,
                  child: IconButton(
                    onPressed: toggleFlash,
                    icon: Icon(torch ? Icons.flash_on : Icons.flash_off, color: Colors.white),
                  ),
                ),
                Positioned(bottom: 8, left: 8, right: 8, child: Center(child: chip())),
              ]),
            ),
          ),
        ),
        if (note != null) Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 0), child: Text(note!, textAlign: TextAlign.center, style: const TextStyle(color: amber, fontSize: 13))),
        Expanded(
          child: TweenAnimationBuilder<Offset>(
            tween: Tween<Offset>(end: tgt),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeInOutCubic,
            builder: (ctx, o, _) => CustomPaint(
              size: Size.infinite,
              painter: PuzPainter(geo, shown(), o.dx, o.dy, faceHi: min(done, nf - 1), hiColor: cyan),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(children: [
            Expanded(
              child: FilledButton(
                onPressed: busy || finishing || done >= nf ? null : shoot,
                child: Text(finishing ? 'Memproses...' : 'Ambil foto sisi ${min(done + 1, nf)} dari $nf'),
              ),
            ),
            if (done > 0 && !finishing)
              IconButton(
                tooltip: 'Ulangi sisi sebelumnya',
                icon: const Icon(Icons.undo),
                onPressed: () => setState(() {
                  slots.removeLast();
                  goTo();
                }),
              ),
          ]),
        ),
      ]);
    });
  }
}

// ---------- Layar puzzle: Kamera, Model, Origami ----------
Future<Color?> pickColor(BuildContext context, Color cur) => showDialog<Color>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pilih warna'),
        content: Wrap(spacing: 10, runSpacing: 10, children: [
          for (final c in swatches)
            InkWell(
              onTap: () => Navigator.pop(ctx, c),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8), border: Border.all(color: c == cur ? cyan : Colors.white24, width: c == cur ? 3 : 1)),
              ),
            ),
        ]),
      ),
    );

class PuzzleScreen extends StatefulWidget {
  final int code;
  const PuzzleScreen({super.key, required this.code});
  @override
  State<PuzzleScreen> createState() => _PuzzleState();
}

class _PuzzleState extends State<PuzzleScreen> with TickerProviderStateMixin {
  bool get cube => widget.code == 2 || widget.code == 3 || widget.code == 6;
  int get gridN => widget.code == 6 ? 4 : widget.code;
  late final Geo geo = geoOf(widget.code);
  late final TabController tab = TabController(length: cube ? 3 : 2, vsync: this);
  late final AnimationController vc = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late List<int> state = List<int>.filled(geo.n, -1);
  int sel = 0, candIdx = 0;
  String? err;
  bool busy = false;
  List<List<int>> cands = [];
  Offset view = const Offset(-.7, .5), vFrom = const Offset(-.7, .5), vTo = const Offset(-.7, .5);

  int get need => widget.code == 3 ? 9 : (widget.code == 2 ? 4 : (widget.code == 4 ? 9 : (widget.code == 6 ? 16 : 5)));

  @override
  void initState() {
    super.initState();
    view = faceView(geo, 0);
    vc.addListener(() {
      setState(() => view = Offset.lerp(vFrom, vTo, Curves.easeInOutCubic.transform(vc.value))!);
    });
  }

  @override
  void dispose() {
    tab.dispose();
    vc.dispose();
    super.dispose();
  }

  void goView(Offset t) {
    vFrom = view;
    vTo = Offset(t.dx + 2 * pi * ((view.dx - t.dx) / (2 * pi)).round(), t.dy);
    vc.forward(from: 0);
  }

  void moveTo(int j) {
    final f0 = geo.face[sel];
    setState(() => sel = j);
    if (geo.face[j] != f0) goView(faceView(geo, geo.face[j]));
  }

  int nextSel(int i) {
    for (var d = 1; d <= geo.n; d++) {
      final j = (i + d) % geo.n;
      if (state[j] < 0) return j;
    }
    return (i + 1) % geo.n;
  }

  void paintSel(int c) {
    state[sel] = c;
    err = null;
    moveTo(nextSel(sel));
  }

  void onScanned(List<List<int>> r) {
    setState(() {
      cands = r;
      candIdx = 0;
      state = List<int>.from(r[0]);
      sel = 0;
      err = null;
    });
    goView(faceView(geo, 0));
    tab.animateTo(1);
  }

  Future<void> solveNow() async {
    if (busy) return;
    setState(() {
      busy = true;
      err = null;
    });
    final r = await compute(solveManual, <int>[widget.code, ...state]);
    if (!mounted) return;
    setState(() {
      busy = false;
      err = r.$1;
    });
    if (r.$1 == null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => SolutionScreen(code: widget.code, start: List<int>.from(state), moves: r.$2, stages: r.$3)));
    }
  }

  Future<void> editPalette() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Atur warna'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(shrinkWrap: true, children: [
              for (var i = 0; i < 6; i++)
                ListTile(
                  leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: userPal[i], borderRadius: BorderRadius.circular(8))),
                  title: Text(names[i]),
                  subtitle: const Text('Ketuk untuk mengganti'),
                  onTap: () async {
                    final c = await pickColor(ctx, userPal[i]);
                    if (c != null) {
                      userPal[i] = c;
                      set(() {});
                      if (mounted) setState(() {});
                    }
                  },
                ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () {
                userPal
                  ..clear()
                  ..addAll(defPal);
                set(() {});
                setState(() {});
              },
              child: const Text('Kembalikan'),
            ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Selesai')),
          ],
        ),
      ),
    );
  }

  Widget palette() {
    final cnt = List.filled(6, 0);
    for (final v in state) {
      if (v >= 0) cnt[v]++;
    }
    return GridView.count(
      crossAxisCount: 2,
      childAspectRatio: 2.8,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        for (final c in palOrder)
          Material(
            color: userPal[c],
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => paintSel(c),
              child: Center(
                child: Text('${cnt[c]}/$need', style: TextStyle(color: userPal[c].computeLuminance() > .5 ? Colors.black54 : Colors.white70, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
      ],
    );
  }

  Widget controls() => Column(mainAxisSize: MainAxisSize.min, children: [
        if (cands.length > 1)
          TextButton(
            onPressed: () => setState(() {
              candIdx = (candIdx + 1) % cands.length;
              state = List<int>.from(cands[candIdx]);
            }),
            child: Text('Warna tidak sama? Coba susunan lain (${candIdx + 1}/${cands.length})'),
          ),
        if (err != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFF3A1F1F), borderRadius: BorderRadius.circular(8)),
            child: Text(err!, style: const TextStyle(color: Color(0xFFFFB4AB), fontSize: 13)),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : solveNow, child: Text(busy ? 'Mencari solusi...' : 'Cari solusi'))),
        ),
        palette(),
        TextButton.icon(onPressed: editPalette, icon: const Icon(Icons.palette_outlined), label: const Text('Atur warna')),
      ]);

  static const helpModel = 'Ketuk kotak untuk memilih, lalu ketuk warna di bawah. Pilihan otomatis pindah ke kotak berikutnya. Geser layar untuk memutar model. Setelah semua kotak terisi, tekan "Cari solusi".';

  Widget modelTab() => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(children: [
            const HelpBtn(helpModel),
            const Spacer(),
            IconButton(
              tooltip: 'Acak warna',
              icon: const Icon(Icons.shuffle, color: lav),
              onPressed: () => setState(() {
                state = randomState(widget.code);
                err = null;
                cands = [];
              }),
            ),
          ]),
        ),
        Expanded(
          flex: 5,
          child: LayoutBuilder(builder: (ctx, bc) {
            final size = Size(bc.maxWidth, bc.maxHeight);
            PuzPainter mk() => PuzPainter(geo, stateCols(state), view.dx, view.dy, sel: sel, faceHi: geo.face[sel]);
            return GestureDetector(
              onPanUpdate: (d) {
                vc.stop();
                setState(() => view = Offset(view.dx + d.delta.dx * .01, (view.dy + d.delta.dy * .01).clamp(-1.45, 1.45).toDouble()));
              },
              onTapUp: (d) {
                final i = mk().hit(size, d.localPosition);
                if (i != null) setState(() => sel = i);
              },
              child: CustomPaint(size: size, painter: mk()),
            );
          }),
        ),
        Flexible(flex: 5, child: SingleChildScrollView(child: controls())),
      ]);

  Widget origamiTab() {
    final n = gridN;
    return Column(children: [
      const Padding(padding: EdgeInsets.fromLTRB(16, 8, 8, 0), child: Align(alignment: Alignment.centerLeft, child: HelpBtn('Ini denah kubus yang dibuka datar. Ketuk kotak untuk memilih, lalu ketuk warna di bawah.'))),
      Expanded(
        flex: 5,
        child: LayoutBuilder(builder: (ctx, bc) {
          final size = Size(bc.maxWidth, bc.maxHeight);
          return GestureDetector(
            onTapUp: (d) {
              final i = netHit(size, n, d.localPosition);
              if (i != null) setState(() => sel = i);
            },
            child: CustomPaint(size: size, painter: NetPainter(n, state, sel)),
          );
        }),
      ),
      Flexible(flex: 5, child: SingleChildScrollView(child: controls())),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    Tab t(IconData i, String s) => Tab(child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 20), const SizedBox(width: 6), Text(s)]));
    return Scaffold(
      appBar: AppBar(
        title: TabBar(
          controller: tab,
          isScrollable: true,
          tabs: [t(Icons.photo_camera_outlined, 'Kamera'), t(Icons.view_in_ar_outlined, 'Model'), if (cube) t(Icons.grid_view, 'Origami')],
        ),
      ),
      body: TabBarView(
        controller: tab,
        physics: const NeverScrollableScrollPhysics(),
        children: [CameraPane(code: widget.code, onDone: onScanned), modelTab(), if (cube) origamiTab()],
      ),
    );
  }
}

// ---------- Layar solusi: Model (animasi 3D) dan Daftar ----------
class SolutionScreen extends StatefulWidget {
  final int code;
  final List<int> start;
  final List<String> moves;
  final List<int> stages;
  const SolutionScreen({super.key, required this.code, required this.start, required this.moves, this.stages = const []});
  @override
  State<SolutionScreen> createState() => _SolState();
}

class _SolState extends State<SolutionScreen> with TickerProviderStateMixin {
  late final Geo geo = geoOf(widget.code);
  late final List<List<int>> states = stepStates(widget.code, widget.start, widget.moves);
  late final List<int> mvIdx = [for (final m in widget.moves) geo.mv.indexOf(m)];
  late final TabController tab = TabController(length: 2, vsync: this);
  late final AnimationController ctl = AnimationController(vsync: this);
  late final AnimationController vc = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  Offset vFrom = const Offset(-.7, .5), vTo = const Offset(-.7, .5);
  final strip = ScrollController();
  int step = 0, cols = 4;
  bool playing = false, animating = false;
  double speed = 1.0;
  late Offset view = viewForStep(0);

  int get total => widget.moves.length;
  Offset get defView => widget.code == 4 ? const Offset(-.785, .62) : const Offset(-.7, .5);

  Offset viewForStep(int i) => i < total && mvIdx[i] >= 0 ? moveView(geo, mvIdx[i]) : defView;

  @override
  void initState() {
    super.initState();
    vc.addListener(() {
      setState(() => view = Offset.lerp(vFrom, vTo, Curves.easeInOutCubic.transform(vc.value))!);
    });
  }

  void goView(Offset t) {
    vFrom = view;
    vTo = Offset(t.dx + 2 * pi * ((view.dx - t.dx) / (2 * pi)).round(), t.dy);
    vc.forward(from: 0);
  }

  String stageOf(int i) {
    if (widget.stages.length != 4) return '';
    const nm = ['Menyusun pusat', 'Menyatukan sisi', 'Mengatasi paritas', 'Menyelesaikan seperti kubus 3×3'];
    var acc = 0;
    for (var s = 0; s < 4; s++) {
      acc += widget.stages[s];
      if (i < acc) return nm[s];
    }
    return '';
  }

  @override
  void dispose() {
    tab.dispose();
    ctl.dispose();
    vc.dispose();
    strip.dispose();
    super.dispose();
  }

  void scrollStrip() {
    if (!strip.hasClients) return;
    strip.animateTo(min(max(0.0, (step - 1) * 118.0), strip.position.maxScrollExtent), duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void runStep() {
    if (step >= total) {
      setState(() {
        playing = false;
        animating = false;
      });
      return;
    }
    setState(() => animating = true);
    goView(viewForStep(step));
    ctl.duration = Duration(milliseconds: (900 / speed).round());
    ctl.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        step++;
        animating = false;
      });
      scrollStrip();
      if (playing && step < total) {
        Future.delayed(const Duration(milliseconds: 120), () {
          if (mounted && playing && !animating) runStep();
        });
      } else {
        setState(() => playing = false);
      }
    });
  }

  void togglePlay() {
    if (playing) {
      setState(() => playing = false);
      return;
    }
    if (step >= total) setState(() => step = 0);
    setState(() => playing = true);
    if (!animating) runStep();
  }

  void next() {
    setState(() => playing = false);
    runStep();
  }

  void prev() {
    setState(() {
      playing = false;
      step--;
    });
    goView(viewForStep(step));
    scrollStrip();
  }

  void jump(int i) {
    if (animating) return;
    tab.animateTo(0);
    setState(() {
      step = i;
      playing = false;
    });
    goView(viewForStep(step));
    scrollStrip();
  }

  Widget thumb(int i, {bool hi = false}) {
    final mi = i < total ? mvIdx[i] : -1;
    return GestureDetector(
      onTap: () => jump(i),
      child: Container(
        width: 112,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(border: Border.all(color: hi ? const Color(0xFF26A69A) : Colors.transparent, width: 2)),
        child: CustomPaint(size: Size.infinite, painter: PuzPainter(geo, stateCols(states[i]), viewForStep(i).dx, viewForStep(i).dy, zoom: .95, arrow: mi >= 0 ? mi : null)),
      ),
    );
  }

  Widget modelView() {
    final label = total == 0 ? 'Sudah tersusun!' : (step >= total ? 'Selesai!' : widget.moves[step]);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(children: [
          Text(label, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
          if (total > 0) Text('Langkah ${min(step + 1, total)} dari $total', style: const TextStyle(color: Colors.white60)),
          if (stageOf(step).isNotEmpty) Text(stageOf(step), style: const TextStyle(color: lav, fontSize: 13)),
        ]),
      ),
      Expanded(
        child: GestureDetector(
          onPanUpdate: (d) => setState(() => view = Offset(view.dx + d.delta.dx * .01, (view.dy + d.delta.dy * .01).clamp(-1.45, 1.45).toDouble())),
          child: AnimatedBuilder(
            animation: ctl,
            builder: (_, __) {
              final mi = step < total ? mvIdx[step] : -1;
              return CustomPaint(
                size: Size.infinite,
                painter: PuzPainter(geo, stateCols(states[step]), view.dx, view.dy,
                    anim: animating && mi >= 0 ? mi : null, prog: Curves.easeInOut.transform(ctl.value), arrow: mi >= 0 ? mi : null),
              );
            },
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Row(children: [
          InkWell(
            onTap: togglePlay,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: lav, borderRadius: BorderRadius.circular(8)),
              child: Icon(playing ? Icons.pause : Icons.play_arrow, color: const Color(0xFF381E72)),
            ),
          ),
          const SizedBox(width: 12),
          const Text('kecepatan:'),
          const SizedBox(width: 6),
          DropdownButton<double>(
            value: speed,
            underline: const SizedBox.shrink(),
            items: [for (final s in const [.5, 1.0, 2.0, 4.0]) DropdownMenuItem<double>(value: s, child: Text('×$s'))],
            onChanged: (v) {
              if (v != null) setState(() => speed = v);
            },
          ),
          const Spacer(),
          IconButton(onPressed: animating || step == 0 ? null : prev, icon: const Icon(Icons.chevron_left)),
          FilledButton.tonal(
            onPressed: animating || step >= total ? null : next,
            style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
            child: const Icon(Icons.chevron_right, size: 30),
          ),
        ]),
      ),
      SizedBox(
        height: 120,
        child: ListView.builder(
          controller: strip,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          itemCount: total + 1,
          itemBuilder: (ctx, i) => thumb(i, hi: i == step),
        ),
      ),
      const SizedBox(height: 8),
    ]);
  }

  Widget listView() => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Row(children: [
            const Spacer(),
            DropdownButton<int>(
              value: cols,
              underline: const SizedBox.shrink(),
              items: [for (final c in const [2, 3, 4, 5]) DropdownMenuItem<int>(value: c, child: Text('$c×'))],
              onChanged: (v) {
                if (v != null) setState(() => cols = v);
              },
            ),
          ]),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(8),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols),
            itemCount: total + 1,
            itemBuilder: (ctx, i) => Stack(children: [
              Positioned.fill(child: thumb(i)),
              Positioned(left: 6, top: 2, child: Text(i < total ? '${i + 1}. ${widget.moves[i]}' : 'Selesai', style: const TextStyle(color: Colors.white60, fontSize: 12))),
            ]),
          ),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    Tab t(IconData i, String s) => Tab(child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 20), const SizedBox(width: 6), Text(s)]));
    return Scaffold(
      appBar: AppBar(title: TabBar(controller: tab, tabs: [t(Icons.play_arrow, 'Model'), t(Icons.list, 'Daftar')])),
      body: TabBarView(controller: tab, physics: const NeverScrollableScrollPhysics(), children: [modelView(), listView()]),
    );
  }
}

// ---------- Beranda ----------
class LogoMark extends StatelessWidget {
  final double size;
  const LogoMark(this.size, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: PuzPainter(geo3, [for (var i = 0; i < 54; i++) defPal[i ~/ 9]], -.7, .5)),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  int tab = 0;
  final b223 = geoBox(2, 2, 3), b321 = geoBox(3, 2, 1), b332 = geoBox(3, 3, 2), b666 = geoBox(6, 6, 6), b555 = geoBox(5, 5, 5);
  final c4 = <Color?>[for (var i = 0; i < 96; i++) defPal[i ~/ 16]];
  final c3 = <Color?>[for (var i = 0; i < 54; i++) defPal[i ~/ 9]];
  final c2 = <Color?>[for (var i = 0; i < 24; i++) defPal[i ~/ 4]];
  final cp = <Color?>[for (var i = 0; i < 36; i++) defPal[const [1, 2, 5, 3][i ~/ 9]]];
  final ck = <Color?>[for (var i = 0; i < 30; i++) defPal[i ~/ 5]];

  void open(int code) => Navigator.push(context, MaterialPageRoute(builder: (_) => PuzzleScreen(code: code)));

  Widget card(String label, Geo g, List<Color?> cols, {bool on = true, String? sub, Offset v = const Offset(-.7, .5), int code = 0, double zoom = 1.0}) {
    final body = Column(children: [
      Expanded(child: CustomPaint(size: Size.infinite, painter: PuzPainter(g, cols, v.dx, v.dy, zoom: zoom))),
      Text(label, style: TextStyle(fontSize: 16, color: on ? Colors.white70 : Colors.white38)),
      if (sub != null) Text(sub, style: const TextStyle(fontSize: 13, color: Colors.white38)),
      const SizedBox(height: 6),
    ]);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: on ? () => open(code) : () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Jenis ini belum tersedia. Segera hadir.'))),
      child: Opacity(opacity: on ? 1 : .45, child: body),
    );
  }

  Widget kubusTab() => Column(children: [
        SizedBox(
          height: 140,
          child: Row(children: [
            Expanded(child: card('2×2×3', b223.$1, b223.$2, on: false)),
            Expanded(child: card('3×2×1', b321.$1, b321.$2, on: false)),
            Expanded(child: card('3×3×2', b332.$1, b332.$2, on: false)),
          ]),
        ),
        SizedBox(
          height: 300,
          child: Row(children: [
            Expanded(flex: 3, child: card('Kubus Rubik', geo3, c3, sub: '3×3×3', code: 3, zoom: 1.15)),
            Expanded(flex: 2, child: card('6×6×6', b666.$1, b666.$2, on: false)),
          ]),
        ),
        SizedBox(
          height: 150,
          child: Row(children: [
            Expanded(child: card('2×2×2', geo2, c2, code: 2)),
            Expanded(child: card('4×4×4', geo4, c4, code: 6)),
            Expanded(child: card('5×5×5', b555.$1, b555.$2, on: false)),
          ]),
        ),
      ]);

  Widget lainTab() => Column(children: [
        SizedBox(height: 340, child: card('Pyraminx', geoPyr, cp, code: 4, v: const Offset(-.785, .62), zoom: 1.1)),
        SizedBox(
          height: 170,
          child: Row(children: [
            Expanded(child: card('Skewb', geoSk, ck, code: 5)),
            const Expanded(child: SizedBox()),
            const Expanded(child: SizedBox()),
          ]),
        ),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(children: [
                const LogoMark(44),
                const SizedBox(width: 12),
                const Text('Kubus Pintar', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: .5)),
              ]),
            ),
            Expanded(child: SingleChildScrollView(padding: const EdgeInsets.symmetric(horizontal: 12), child: tab == 0 ? kubusTab() : lainTab())),
          ]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.view_in_ar_outlined), selectedIcon: Icon(Icons.view_in_ar), label: 'Kubus'),
            NavigationDestination(icon: Icon(Icons.change_history_outlined), selectedIcon: Icon(Icons.change_history), label: 'Teka-teki lainnya'),
          ],
        ),
      );
}

void main() => runApp(const KubusApp());

class KubusApp extends StatelessWidget {
  const KubusApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Kubus Pintar',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(seedColor: lav, brightness: Brightness.dark),
          scaffoldBackgroundColor: bgDark,
          appBarTheme: const AppBarTheme(backgroundColor: bgDark, surfaceTintColor: Colors.transparent),
        ),
        home: const HomeScreen(),
      );
}
