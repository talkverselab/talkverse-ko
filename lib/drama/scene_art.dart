import 'dart:convert';

import 'package:http/http.dart' as http;

import '../services/content_sync.dart';
import '../services/learner_prefs.dart';

/// 장면 컷 그림 — uk 세션이 R2 로 서빙(2026-11-02). 매니페스트 `GET /art/ko/scene/manifest` →
/// {base, items:[{episode, cut, key_1168, key_584}]}, 그림 = base + key.
/// 줄마다 어느 컷인지는 [cutNo] — 컷을 줄 수에 고르게 나눈다(두 줄에 한 컷씩 넘기면 줄이 많은 편에서 그림이 대사보다 앞선다, 12-26).
class SceneArt {
  SceneArt._();
  static final SceneArt instance = SceneArt._();
  static const _manifest = 'https://auth.talkverse.uk/art/ko/scene/manifest';

  final Map<String, String> _full = {};
  final Map<String, String> _half = {};
  final Map<String, Set<int>> _cuts = {}; // 편id → 매니페스트에 있는 컷 번호
  Future<void>? _loading;

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final r = await http.get(Uri.parse(_manifest)).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return;
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final base = j['base'] as String? ?? 'https://auth.talkverse.uk/art/';
      for (final it in (j['items'] as List? ?? const [])) {
        final m = it as Map<String, dynamic>;
        final k = '${m['episode']}#${m['cut']}';
        if (m['cut'] is num) (_cuts['${m['episode']}'] ??= {}).add((m['cut'] as num).toInt());
        if (m['key_1168'] != null) _full[k] = '$base${m['key_1168']}';
        if (m['key_584'] != null) _half[k] = '$base${m['key_584']}';
      }
    } catch (_) {
      _loading = null; // 오프라인이면 다음에 다시
    }
  }

  /// 턴 [turnNum](1부터)·전체 [total]줄·컷 [count]장 → 컷 번호(1부터). 컷 수가 줄 수의 반이면 두 줄에 한 컷.
  static int cutNo(int turnNum, int total, int count) {
    if (count < 1 || total < 1) return 1;
    return ((turnNum - 1) * count ~/ total + 1).clamp(1, count);
  }

  /// [cuts] 가운데 [n] 에 가장 가까운 컷(거리가 같으면 앞 컷 — 대사보다 앞서지 않게).
  static int nearestCut(Iterable<int> cuts, int n) => cuts.reduce((a, b) {
        final da = (a - n).abs(), db = (b - n).abs();
        return da != db ? (da < db ? a : b) : (a < b ? a : b);
      });

  /// 편·턴 번호(1부터)의 컷 주소. [total] = 그 편의 줄 수. small = 절반 폭(목록 썸네일).
  /// 「나」가 여자면 `<편id>_f` 컷 먼저(컷 수도 그 판의 것으로 센다), 그 컷이 없으면 기본 판, 둘 다 없으면 가장 가까운 컷.
  String? cut(String episode, int turnNum, {required int total, bool small = false}) {
    final sets = {
      for (final id in [if (LearnerPrefs.gender.value == 'female') '${episode}_f', episode])
        id: {...?ContentSync.instance.sceneIndex[id]?.keys, ...?_cuts[id]},
    }..removeWhere((_, c) => c.isEmpty);
    int want(Set<int> c) => cutNo(turnNum, total, c.reduce((a, b) => a > b ? a : b));
    for (final MapEntry(key: id, value: c) in sets.entries) {
      final u = _url(id, want(c), small);
      if (u != null) return u;
    }
    for (final MapEntry(key: id, value: c) in sets.entries) {
      final u = _url(id, nearestCut(c, want(c)), small);
      if (u != null) return u;
    }
    return null;
  }

  /// 기기에 받아 둔 색인(ContentSync)을 먼저 보고, 없으면 네트워크 매니페스트.
  String? _url(String id, int n, bool small) {
    final local = ContentSync.instance.sceneIndex[id]?[n];
    if (local != null && !small) return '${ContentSync.instance.base}/$local';
    final k = '$id#$n';
    final u = small ? (_half[k] ?? _full[k]) : (_full[k] ?? _half[k]);
    return u ?? (local == null ? null : '${ContentSync.instance.base}/$local');
  }
}
