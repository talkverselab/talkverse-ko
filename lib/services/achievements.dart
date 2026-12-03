import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/embed_env.dart';
import '../core/l10n.dart';
import '../core/level_label.dart';
import '../drama/drama_service.dart';
import '../features/hangul/hangul_phonetics.dart';
import '../features/l0/l0_course_screen.dart';
import '../features/sense/sense_course_screen.dart';
import '../review/review_service.dart';
import 'achievement_service.dart';

/// 한 갈래의 달성률 — 한 것 / 전체.
class AchArea {
  final String key, emoji, title, unit;
  final int done, total;
  const AchArea(this.key, this.emoji, this.title, this.done, this.total, this.unit);
  double get rate => total <= 0 ? 0 : (done / total).clamp(0, 1).toDouble();
  int get pct => (rate * 100).round();
  bool get complete => total > 0 && done >= total;
}

class AchBadge {
  final String id, emoji, title, how;
  final bool earned;
  const AchBadge(this.id, this.emoji, this.title, this.how, this.earned);
}

class AchSnapshot {
  final List<AchArea> areas;
  final List<AchBadge> badges;
  final int streak, studyDays;
  const AchSnapshot(this.areas, this.badges, this.streak, this.studyDays);
  AchArea? area(String key) {
    for (final a in areas) {
      if (a.key == key) return a;
    }
    return null;
  }

  int get earned => badges.where((b) => b.earned).length;

  /// 전체 달성률 — 갈래마다 같은 무게.
  int get overall => areas.isEmpty ? 0 : (areas.fold<double>(0, (s, a) => s + a.rate) / areas.length * 100).round();
}

/// 달성률·배지·연속 일수 — 베트남어앱 `achievements.dart` 를 옮김(vi 체크리스트 2-8, 사용자 2026-12-03).
/// 예전 「성과」(achievement_service.dart)는 스트릭을 세지 않았지만, 12-03 사용자 결정으로 달성률 탭·배지·연속 일수를 더한다.
/// 기록은 저마다의 저장소를 그대로 읽는다 — 언어감각(`sense_course_done`)·L0(`l0_days_v1`·`l0_known_v1`)·
/// 회화(`drama_watched` + 성과 `achievements_v1`)·문장 말하기(`speak_rate_<세트>_<단계>`)·절벽 단어(복습 카드 `word:` 3단계 이상).
/// 저장소가 없던 곳(한글과 발음)은 여기 [mark] 로, 공부한 날은 화면 열람 기록([touch], UsagePages.view 가 부름)으로 적는다.
class Achieve {
  Achieve._();

  /// 기록이 바뀔 때마다 오른다 — 화면이 이걸 듣고 다시 그린다.
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);

  /// 절벽 단어 전체 수 — 절벽 단어 화면의 상한(빈도 2,000위)과 같다.
  static const cliffWords = 2000;

  /// 「익힌 낱말」 = 복습 카드 3단계 이상(4일 이상 기억) — 성과의 빈도 커버율과 같은 기준.
  static const knownLevel = 3;

  static String _k(String area) => pk('ach_$area');
  static String get _kDays => pk('ach_days');

  /// 한글 자모 칸 id — 자음 `c:ㄱ` · 모음 `v:ㅏ` · 받침 `b:ㄱ`(받침은 자음과 글자가 같아 따로 센다).
  static String jamoId(Jamo j) => '${j.kind == 'batchim' ? 'b' : (j.kind == 'vowel' || j.kind == 'compound') ? 'v' : 'c'}:${j.ch}';

  static Future<Set<String>> marks(String area) async => {...?(await SharedPreferences.getInstance()).getStringList(_k(area))};

  /// 저장에 실패해도 앱 동작에는 영향이 없다(예외를 밖으로 던지지 않는다 — 부르는 쪽이 기다리지 않음).
  static Future<void> mark(String area, String id) async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = {...?p.getStringList(_k(area))};
      if (s.add(id)) await p.setStringList(_k(area), s.toList());
    } catch (_) {}
    await touch();
  }

  static String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 오늘 공부했음을 적는다 — 학습 화면을 열 때마다(UsagePages.view) 부른다.
  static Future<void> touch({DateTime? now}) async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = {...?p.getStringList(_kDays)};
      if (s.add(_day(now ?? DateTime.now()))) await p.setStringList(_kDays, s.toList());
    } catch (_) {}
    tick.value++;
  }

  /// 화면에 다시 읽으라고 알린다(탭을 옮길 때·당겨서 새로 고칠 때).
  static void refresh() => tick.value++;

  /// 오늘(또는 어제)까지 이어진 날 수.
  static int streakOf(Set<String> days, DateTime now) {
    var d = DateTime(now.year, now.month, now.day);
    if (!days.contains(_day(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(_day(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  static Future<T> _safe<T>(Future<T> Function() f, T fallback) async {
    try {
      return await f();
    } catch (_) {
      return fallback;
    }
  }

  static ({int tick, DateTime at, Future<AchSnapshot> f})? _cache;

  /// 같은 기록 상태에서는 한 번만 계산한다(줄마다 동그라미가 같은 것을 읽는다).
  /// 신호 없이 바뀌는 기록(언어감각·L0·말하기)도 있어 2초가 지나면 다시 읽는다.
  static Future<AchSnapshot> cached() {
    final c = _cache, now = DateTime.now();
    if (c != null && c.tick == tick.value && now.difference(c.at) < const Duration(seconds: 2)) return c.f;
    final f = snapshot();
    _cache = (tick: tick.value, at: now, f: f);
    return f;
  }

  @visibleForTesting
  static void resetCache() => _cache = null;

  static Future<AchSnapshot> snapshot({DateTime? now}) async {
    final p = await SharedPreferences.getInstance();

    // 성과 저장(편 완주·그림 카드·하루 기록) — 원본 JSON 을 읽기만 한다.
    var ach = const <String, dynamic>{};
    try {
      ach = json.decode(p.getString(pk('achievements_v1')) ?? '{}') as Map<String, dynamic>;
    } catch (_) {}
    final achDaily = (ach['daily'] as Map?)?.cast<String, dynamic>() ?? const {};

    // 한글과 발음 — 들어 본 자모 칸
    final hangulAll = {for (final j in [...consonants, ...vowels, ...batchim]) jamoId(j)};
    final hangulSeen = (await marks('hangul')).intersection(hangulAll);
    final consSeen = consonants.every((j) => hangulSeen.contains(jamoId(j)));
    final vowSeen = vowels.every((j) => hangulSeen.contains(jamoId(j)));

    // 언어감각 — 마친 암기 회차(참고 회차는 세지 않는다)
    final senseIds = await _safe(
      () async => [for (final x in SenseCourse.flat(await SenseCourse.load())) if (x.$2['kind'] != 'ref' && x.$2['open'] == null) x.$2['id'] as String],
      const <String>[],
    );
    final senseDoneSet = await _safe(() => SenseCourse.done(), <String>{});
    final senseDone = senseIds.where(senseDoneSet.contains).length;

    // L0 — 새 문장을 본 날, 말할 수 있는 문장
    final l0 = await _safe(() => L0Data.load(), const <L0Item>[]);
    final l0Days = l0.isEmpty ? 10 : L0Data.dayCount(l0);
    final l0Done = (await L0Progress.days()).length.clamp(0, l0Days);
    final l0Known = (await L0Progress.known()).length;

    // 회화 — 끝까지 본 편(레벨별 L1~L4). 성과 기록 전에 본 편(drama_watched)도 친다.
    final ds = DramaService.instance;
    await _safe(() => ds.ensureLoaded(), null);
    final done = {...ds.watched, ...((ach['episodes'] as Map?)?.keys.map((k) => '$k') ?? const <String>[])};
    final byLv = <String, List<bool>>{};
    for (final e in ds.all) {
      byLv.putIfAbsent(dialogueLevelLabel(e.region), () => []).add(done.contains(e.id));
    }
    int dn(String lv) => byLv[lv]?.where((x) => x).length ?? 0;
    int tt(String lv) => byLv[lv]?.length ?? 0;
    final dlgDone = byLv.values.fold<int>(0, (s, l) => s + l.where((x) => x).length);
    final dlgAll = byLv.values.fold<int>(0, (s, l) => s + l.length);

    // 문장 말하기 — 세트(본 편 + 예시 10문장) × 단계 3 중 80% 이상으로 받은 메달
    final pre = pk('speak_rate_');
    final rates = <String, Map<int, int>>{};
    for (final k in p.getKeys()) {
      if (!k.startsWith(pre)) continue;
      final m = RegExp(r'^(.+)_(\d)$').firstMatch(k.substring(pre.length));
      final v = p.get(k);
      if (m == null || v is! int) continue;
      rates.putIfAbsent(m.group(1)!, () => {})[int.parse(m.group(2)!)] = v;
    }
    final speakSets = {'sample', ...ds.watched.where((id) => ds.byId(id) != null), ...rates.keys};
    final medals = rates.values.fold<int>(0, (s, r) => s + r.values.where((v) => v >= 80).length);
    final speakMaster = rates.values.any((r) => [1, 2, 3].every((st) => (r[st] ?? -1) >= 100));

    // 절벽 단어 — 복습 카드 3단계 이상인 낱말, 졸업(8단계) 카드
    final rs = ReviewService.instance;
    await _safe(() => rs.load(), null);
    final words = rs.items.values.where((it) => it.id.startsWith('word:') && it.level >= knownLevel).length;
    final graduated = rs.items.values.where((it) => it.level >= 8).length;

    // 그림 카드 — 맞힌 수(하루 기록 합)
    final cards = achDaily.values.fold<int>(0, (s, d) => s + (((d as Map?)?['cards'] as num?)?.toInt() ?? 0));

    // 공부한 날 — 화면 열람 기록 + 성과의 하루 기록(이 기능 전에 공부한 날)
    final days = {...?p.getStringList(_kDays), ...achDaily.keys};
    final streak = streakOf(days, now ?? DateTime.now());

    final areas = [
      AchArea('hangul', '🔤', tr('한글과 발음'), hangulSeen.length, hangulAll.length, tr('자모')),
      AchArea('sense', '🧠', tr('언어감각 익히기'), senseDone, senseIds.length, tr('회')),
      AchArea('l0', '🗣️', tr('L0 자주 쓰는 문장'), l0Done, l0Days, tr('묶음')), // L0 는 이제 상황 묶음(12문장) 단위
      for (final lv in ['L1', 'L2', 'L3', 'L4'])
        if (tt(lv) > 0) AchArea('dlg_$lv', '💬', trf('{0} 회화', [lv]), dn(lv), tt(lv), tr('편')),
      AchArea('speak', '🎤', tr('문장 말하기'), medals.clamp(0, speakSets.length * 3), speakSets.length * 3, tr('메달')),
      AchArea('cliff', '⛰️', tr('절벽 단어'), words.clamp(0, cliffWords), cliffWords, tr('낱말')),
    ];
    bool has(String k) => areas.any((a) => a.key == k && a.complete);
    final badges = [
      AchBadge('hangulC', '🔡', tr('자음 19개'), tr('자음 19개를 모두 듣기'), consSeen),
      AchBadge('hangulV', '🔠', tr('모음 21개'), tr('모음 21개를 모두 듣기'), vowSeen),
      AchBadge('hangul', '🔤', tr('한글 박사'), tr('한글과 발음을 모두 듣기'), has('hangul')),
      AchBadge('sense1', '🧠', tr('감각의 시작'), tr('언어감각 한 회 마치기'), senseDone >= 1),
      AchBadge('senseHalf', '📖', tr('언어감각 절반'), tr('언어감각을 절반 마치기'), senseIds.isNotEmpty && senseDone * 2 >= senseIds.length),
      AchBadge('sense', '🎓', tr('언어감각 완주'), tr('언어감각을 모두 마치기'), has('sense')),
      AchBadge('l0d1', '🌱', tr('L0 첫날'), tr('L0 첫날 문장 보기'), l0Done >= 1),
      AchBadge('l0half', '🌿', tr('L0 절반'), tr('L0 문장을 절반까지 보기'), l0Done * 2 >= l0Days),
      AchBadge('l0', '🌳', tr('L0 완주'), tr('L0 문장을 끝까지 보기'), has('l0')),
      AchBadge('l0k100', '💯', tr('문장 100개'), tr('말할 수 있는 L0 문장 100개'), l0Known >= 100),
      AchBadge('l0k200', '🗣️', tr('문장 200개'), tr('말할 수 있는 L0 문장 200개'), l0Known >= 200),
      AchBadge('dlg1', '💬', tr('첫 회화'), tr('회화 한 편 끝까지 보기'), dlgDone >= 1),
      AchBadge('dlg10', '🗨️', tr('회화 10편'), tr('회화 10편 끝까지 보기'), dlgDone >= 10),
      AchBadge('dlg50', '📚', tr('회화 50편'), tr('회화 50편 끝까지 보기'), dlgDone >= 50),
      AchBadge('dlgL1', '🥉', tr('L1 정복'), tr('L1 회화를 모두 보기'), has('dlg_L1')),
      AchBadge('dlgL2', '🥈', tr('L2 정복'), tr('L2 회화를 모두 보기'), has('dlg_L2')),
      AchBadge('dlgAll', '🏆', tr('회화 정복'), tr('회화를 모두 보기'), dlgAll > 0 && dlgDone >= dlgAll),
      AchBadge('speak1', '🎉', tr('첫 말하기 메달'), tr('문장 말하기에서 80% 넘기기'), medals >= 1),
      AchBadge('speak10', '🏅', tr('말하기 메달 10개'), tr('문장 말하기 메달 10개 모으기'), medals >= 10),
      AchBadge('speak30', '🎖️', tr('말하기 메달 30개'), tr('문장 말하기 메달 30개 모으기'), medals >= 30),
      AchBadge('speakMaster', '🎤', tr('말하기 마스터'), tr('한 세트를 세 단계 모두 100%로 말하기'), speakMaster),
      AchBadge('word20', '⛰️', tr('첫 낱말 20개'), tr('절벽 단어 20개 익히기(복습 카드 3단계 이상)'), words >= 20),
      AchBadge('word104', '🏔️', tr('L0 낱말 정복'), tr('절벽 단어 104개 익히기(L0 분량)'), words >= AchievementService.cliffs[1]),
      AchBadge('word215', '🗻', tr('L1 낱말 정복'), tr('절벽 단어 215개 익히기(L1까지 분량)'), words >= AchievementService.cliffs[2]),
      AchBadge('grad10', '🃏', tr('복습 졸업 10장'), tr('복습 카드 10장 졸업시키기'), graduated >= 10),
      AchBadge('cards100', '🖼️', tr('그림 카드 100번'), tr('그림 카드 100번 맞히기'), cards >= 100),
      AchBadge('streak3', '✨', tr('3일 연속'), tr('3일 이어서 공부하기'), streak >= 3),
      AchBadge('streak7', '🔥', tr('7일 연속'), tr('7일 이어서 공부하기'), streak >= 7),
      AchBadge('streak30', '🌟', tr('30일 연속'), tr('30일 이어서 공부하기'), streak >= 30),
      AchBadge('all', '👑', tr('코리안 유니버스'), tr('모든 갈래를 100% 채우기'), areas.every((a) => a.complete)),
    ];
    return AchSnapshot(areas, badges, streak, days.length);
  }
}

