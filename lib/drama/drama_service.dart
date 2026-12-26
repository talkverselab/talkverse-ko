import '../core/embed_env.dart';
import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:flutter/widgets.dart' show State, StatefulWidget;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/account.dart';
import '../db/database.dart' show VocabEntry;
import '../services/content_sync.dart';
import '../services/learner_prefs.dart';
import '../services/script_sync.dart';
import '../core/l10n.dart';

/// 드라마 회화(R0~R4 · 주제별 JSON) 로더 — 일본어앱 dialogue_service 를 한국어 필드로 옮김(2026-11-03).
/// 파일 `assets/data/dialogues/R<레벨>/<주제>/<편id>.json`, 구조는 `assets/data/dialogues/README.md`.
/// 턴: ko(한국어) · rd(로마자) · en(영어) · note(영어 메모) · art(장면 컷 키 `scene/ko/<편id>/cut<N>`, A·B 쌍의 첫 턴).
/// 문장 내용어 — [표면형, 기본형, 로마자](tools/add_lemmas.py). 꼴은 같고 뜻이 다른 말(이 회사의 「이」 ≠ 조사 「이」)은 넷째 칸에 이 문장에서의 뜻(영어).
class DramaLemma {
  final String surface, base, rd, gloss;
  const DramaLemma(this.surface, this.base, this.rd, [this.gloss = '']);

  /// 단어장 항목 [v] 를 이 문장의 뜻으로 — 순위·그림은 다른 뜻의 것이라 순위 0(단어창에서 둘 다 안 보임).
  VocabEntry entry(VocabEntry v) => gloss.isEmpty ? v : v.copyWith(glossEn: Value(gloss), rank: 0);
}

class DramaTurn {
  final int num;
  final String speaker;
  final String ko;
  final String rd;
  /// 원문(영어) 뜻·메모. 화면에는 [en]·[note](고른 화면 언어)를 쓴다.
  final String enRaw, noteRaw;
  String get en => gl(enRaw);
  String get note => gl(noteRaw);
  final String? at;
  final bool bubble;
  final String? art;
  final List<DramaLemma> lemmas;
  /// 녹음 음성이 대사와 일부러 다르게 읽는 판(학습자 성별에 따른 누나/형 등) — 이 문장의 녹음도 「맞는 음성」으로 본다.
  final List<String> voiceAlt;
  const DramaTurn({required this.num, required this.speaker, required this.ko, required this.rd, required String en, required String note, this.at, this.bubble = false, this.art, this.lemmas = const [], this.voiceAlt = const []}) : enRaw = en, noteRaw = note;
  /// 본문만 바꾼 사본(생성 음성이 읽은 판). 영어 뜻·메모는 그대로.
  DramaTurn withText({String? ko, String? rd}) => DramaTurn(num: num, speaker: speaker, ko: ko ?? this.ko, rd: rd ?? this.rd, en: enRaw, note: noteRaw, at: at, bubble: bubble, art: art, lemmas: lemmas, voiceAlt: voiceAlt);

  /// 녹음 문장이 이 대사(또는 [voiceAlt])와 맞는가 — 대사가 바뀌어 옛 음성이 남은 턴은 false → 화면은 지금 대사, 소리는 기기 TTS
  /// (사용자 지시 2026-11-22 「음성이 없는건 TTS로」). 새 음성이 올라오면 문장이 맞아 그때부터 녹음이 먼저 나온다.
  bool matchesVoice(String recorded) => sameVoiceText(recorded, ko) || voiceAlt.any((a) => sameVoiceText(recorded, a));

  /// 한글·숫자만 견준다. 대사의 {name}·{country} 자리는 녹음판의 어떤 말이든 맞는 것으로, 그 뒤 조사(아/야, 이에요/예요)는 두 글자까지 봐준다.
  /// 녹음 문장이 비어 있으면(옛 목록) 맞는 것으로 둔다.
  static bool sameVoiceText(String recorded, String ko) {
    String n(String s) => s.replaceAll(RegExp(r'[^가-힣0-9]'), '');
    final r = n(recorded);
    if (r.isEmpty) return true;
    final parts = ko.split(RegExp(r'\{[a-z_]+\}')).map(n).toList();
    var at = 0;
    for (var i = 0; i < parts.length; i++) {
      var p = parts[i];
      if (p.isEmpty) continue;
      var j = -1;
      for (var k = 0; k < (i == 0 ? 1 : 3) && k < p.length; k++) {
        j = r.indexOf(p.substring(k), at);
        if (j >= 0) {
          p = p.substring(k);
          break;
        }
      }
      if (j < 0 || (i == 0 && j != 0)) return false;
      at = j + p.length;
    }
    return parts.length > 1 || at == r.length;
  }
  factory DramaTurn.fromJson(Map<String, dynamic> j) => DramaTurn(
        num: j['num'] as int? ?? 0,
        speaker: j['speaker'] as String? ?? 'A',
        ko: j['ko'] as String? ?? '',
        rd: j['rd'] as String? ?? '',
        en: j['en'] as String? ?? '',
        note: j['note'] as String? ?? '',
        at: j['at'] as String?,
        bubble: j['ui'] == 'bubble',
        art: j['art'] as String?,
        lemmas: [
          for (final l in (j['lemmas'] as List? ?? const []))
            if (l is List && l.length >= 2) DramaLemma('${l[0]}', '${l[1]}', l.length > 2 ? '${l[2]}' : '', l.length > 3 ? '${l[3]}' : ''),
        ],
        voiceAlt: [for (final a in (j['voice_alt'] as List? ?? const [])) '$a'],
      );
}

class DramaEpisode {
  final String id, region, island, kind, title, emoji, scene, register;
  final Map<String, String> speakers;
  final int twist;
  final String kdrama;
  final List<String> expressions;
  final List<DramaTurn> turns;

  /// 이용권 없이 열리는 편(편 파일의 `free`, tools/set_free.py) — L1 절반·L2~L4 다섯 편씩. 서버 원고로 바꿀 수 있다(vi 12d7987).
  final bool free;
  /// 묶음 이름(편 파일의 `series`) — 「토크버스 필수 회화」 편은 회화 목록 맨 위 줄에 뱃지와 함께 보인다.
  final String series;
  bool get essential => series.isNotEmpty;
  /// 화면 언어로 옮긴 편 제목(번역이 없으면 한국어 제목 그대로).
  String get titleShown => gl(title);

  const DramaEpisode({required this.id, required this.region, required this.island, required this.kind, required this.title, required this.emoji, required this.scene, required this.register, required this.speakers, required this.twist, required this.kdrama, this.expressions = const [], required this.turns, this.free = false, this.series = ''});
  factory DramaEpisode.fromJson(Map<String, dynamic> j) => DramaEpisode(
        id: j['id'] as String,
        region: j['region'] as String? ?? 'R1',
        island: j['island'] as String? ?? '',
        kind: j['kind'] as String? ?? 'long',
        title: j['title'] as String? ?? '',
        emoji: j['emoji'] as String? ?? '💬',
        scene: j['scene'] as String? ?? '',
        register: j['register'] as String? ?? '',
        speakers: ((j['speakers'] as Map?) ?? const {}).map((k, v) => MapEntry(k.toString(), v.toString())),
        twist: j['twist'] as int? ?? 0,
        kdrama: j['kdrama'] as String? ?? '',
        expressions: (j['expressions'] as List?)?.cast<String>() ?? const [],
        turns: ((j['turns'] as List?) ?? const []).map((t) => DramaTurn.fromJson(t as Map<String, dynamic>)).toList(),
        free: j['free'] == true,
        series: j['series'] as String? ?? '',
      );
  bool get isChat => kind == 'chat';

  /// 화면에 보일 턴: 생성 음성이 있으면 그 음성이 읽는 본문(학습자 성별판) — 듣는 말과 글이 같아야 한다.
  DramaTurn view(DramaTurn t) {
    final l = ContentSync.instance.audioIndex[id]?[t.num]?[LearnerPrefs.isFemale ? 'f' : 'm'];
    if (l == null || l.text.isEmpty || !t.matchesVoice(l.text)) return t;
    return t.withText(ko: l.text, rd: l.rd.isEmpty ? null : l.rd);
  }

  bool get cliche => kdrama.isNotEmpty;
  int get cutCount => (turns.length + 1) ~/ 2;

  /// `{name}` 자리가 있는 편인지(있으면 이름이 빈 학습자에게 이름·성별을 묻는다).
  bool get needsName => speakers.values.any((v) => v.contains('{name}')) || turns.any((t) => t.ko.contains('{name}'));

  /// 학습자 자리(`{name}`)에 들어갈 이름 — 「나」 설정 이름 → 로그인 계정 이름 → 알렉스(남)·스텔라(여).
  /// 기본 이름은 전 언어 Alex·Stella(uk 공지 2026-12-02, 사용자 확정) — 한국어앱은 학습자가 외국인이라 한글 표기.
  static String get defaultLearnerName => LearnerPrefs.isFemale ? '스텔라' : '알렉스';

  static String learnerName() {
    if (LearnerPrefs.name.value.isNotEmpty) return LearnerPrefs.name.value;
    final n = Account.user.value?['display_name'] as String?;
    return (n != null && n.trim().isNotEmpty) ? n.trim() : defaultLearnerName;
  }

  String speakerName(String sp) {
    final raw = speakers[sp] ?? sp;
    return raw.contains('{name}') ? learnerName() : raw.replaceAll(RegExp(r'[{}]'), '');
  }

  /// 화면에 보일 이름표 — 화면 언어 글자로(사용자 지시 2026-12-25: 다른 언어 화면에 한글 이름표가 남지 않게).
  /// 번역은 뜻풀이 묶음의 「한국어 이름: 화면 언어 이름」(data/i18n/content_chunks/21), 없으면 한글 그대로.
  String speakerShown(String sp) {
    if (AppLangPrefs.lang.value == AppLang.ko) return speakerName(sp);
    final raw = speakers[sp] ?? sp;
    return raw.contains('{name}') ? fillLatin('{name}') : gl(speakerName(sp));
  }

  /// 화면에 보일 장면 설명 — 화면 언어 번역이 있으면 그것(원문 그대로 찾는다), 없으면 한국어.
  /// 번역에서는 학습자를 「당신」으로 옮겨 두어 이름을 끼우지 않는다 — 옮긴 글의 「A」는 관사·전치사라 바꾸면 안 된다.
  /// 한국어 원문의 「A」(학습자)만 이름(없으면 알렉스·스텔라)으로 바꾼다. 뒤가 조사일 때만 띄어쓰기를 붙인다.
  String get sceneShown {
    final t = gl(scene);
    if (t != scene) return t;
    return scene.replaceAllMapped(RegExp(r'(?<![A-Za-z])A(?![A-Za-z])(?: (?=(?:는|가|의|를|와|도|에게)(?:\s|$))|(?=\s*[가-힣]))'), (_) => speakerName('A'));
  }

  /// 화면에 보일 문장 — 변수 채우기.
  static String fill(String s) => s.replaceAll('{name}', learnerName()).replaceAll(RegExp(r'\{[a-z_]+\}'), '…');

  /// 뜻 줄·로마자 줄용 — 이름을 정하지 않았으면 한글 「알렉스」가 아니라 Alex·Stella(uk 공지 12-09 05:50 「배우는 말 줄만 그 글자로」).
  static String fillLatin(String s) {
    String name = learnerName();
    if (name == defaultLearnerName) name = LearnerPrefs.isFemale ? 'Stella' : 'Alex';
    return s.replaceAll('{name}', name).replaceAll(RegExp(r'\{[a-z_]+\}'), '…');
  }

  /// 편 순서: survival(s) → 짧은(a) → 긴(b) → 채팅(c), 번호 순.
  String get orderKey {
    final m = RegExp(r'_([abcs])(\d+)$').firstMatch(id);
    if (m == null) return id;
    const o = {'s': 0, 'a': 1, 'b': 2, 'c': 3};
    return '${o[m.group(1)]}${m.group(2)!.padLeft(2, '0')}';
  }
}

class DramaService {
  DramaService._();
  static final DramaService instance = DramaService._();

  static const islands = ['survival', 'love', 'friends', 'life', 'travel', 'culture', 'work', 'study'];
  static const islandKo = {'survival': '서바이벌', 'love': '사랑', 'friends': '친구', 'life': '생활', 'travel': '여행', 'culture': '문화', 'work': '일', 'study': '학업'};
  static const islandEmoji = {'survival': '🆘', 'love': '💘', 'friends': '🤝', 'life': '🏠', 'travel': '✈️', 'culture': '🎬', 'work': '💼', 'study': '🎓'};
  static const levels = ['R0', 'R1', 'R2', 'R3', 'R4'];
  static const levelKo = {'R0': '왕초보', 'R1': '초보', 'R2': '중급', 'R3': '고급', 'R4': '최상급'};

  final Map<String, DramaEpisode> _byId = {};
  bool _loaded = false;
  String? lastOpened;
  final Set<String> watched = {};

  Future<void> ensureLoaded() => _loaded ? Future.value() : (_loading ??= _load().whenComplete(() => _loading = null));
  Future<void>? _loading;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    lastOpened = prefs.getString(pk('drama_last'));
    watched.addAll(prefs.getStringList(pk('drama_watched')) ?? const []);
    await ScriptSync.instance.init();
    unawaited(_loadReadings()); // 원고 읽기보다 훨씬 짧다 — 늦으면 다 읽은 뒤 읽기 표를 다시 만든다
    final read = ScriptSync.instance.rev;
    await _readAll();
    _loaded = true;
    // 서버에 더 새 원고가 있으면 뒤에서 받아 다시 읽는다(없거나 실패하면 그대로) — 일본어앱 빌드 113. 읽는 사이에 받기가 끝난 때는 판 번호로 안다.
    ScriptSync.instance.refresh().then((changed) async {
      if (!changed && ScriptSync.instance.rev == read) return;
      await AppLangPrefs.reload();
      await _readAll();
      _romanOf = null;
      revision.value++;
    });
  }

  /// 원고가 서버 판으로 바뀌어 다시 읽힐 때마다 오른다.
  final ValueNotifier<int> revision = ValueNotifier(0);

  /// 앱 안 편 + 서버에서 받은 새 편을 읽는다. 각 파일은 덮어쓴 판이 있으면 그것([ScriptSync]).
  Future<void> _readAll() async {
    final sync = ScriptSync.instance;
    await sync.init();
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final pat = RegExp(r'^assets/data/dialogues/R[0-4]/[^/]+/[^/]+\.json$');
    final rels = <String>{
      for (final p in manifest.listAssets().map(unpackAsset).whereType<String>().where(pat.hasMatch)) p.substring('assets/data/'.length),
      ...sync.added.where((p) => pat.hasMatch('assets/data/$p')),
    }..removeAll(sync.removed);
    final next = <String, DramaEpisode>{};
    for (final rel in rels) {
      try {
        final j = json.decode(await sync.load(rel)) as Map<String, dynamic>;
        // 「hidden」: 장면 그림이 다 붙기 전 편은 목록에서 숨긴다(첫 심사 그림 빈칸 금지 12-11) — 서버 원고로 풀면 나타난다
        if (j['hidden'] == true) continue;
        final e = DramaEpisode.fromJson(j);
        if (e.turns.isNotEmpty) next[e.id] = e;
      } catch (_) {}
    }
    _byId
      ..clear()
      ..addAll(next);
  }

  Future<void> markOpened(String id) async {
    lastOpened = id;
    (await SharedPreferences.getInstance()).setString(pk('drama_last'), id);
  }

  Future<bool> markWatched(String id) async {
    final first = watched.add(id);
    if (first) (await SharedPreferences.getInstance()).setStringList(pk('drama_watched'), watched.toList());
    return first;
  }

  DramaEpisode? byId(String id) => _byId[id];
  List<DramaEpisode> get all => _byId.values.toList();

  /// 회화에 안 나오는 낱말의 읽기(assets/seed/readings.json).
  Map<String, String> _readings = const {};
  Future<void> _loadReadings() async {
    try {
      _readings = (json.decode(await rootBundle.loadString(assetPath('assets/seed/readings.json'))) as Map).cast<String, String>();
      _romanOf = null;
    } catch (_) {}
  }

  /// 단어(기본형) → 로마자. 회화 레마에서 모으고, 회화에 없는 낱말은 [_readings] — 복습 카드·단어 시트의 읽기.
  Map<String, String>? _romanOf;
  Map<String, String> get romanOf => _romanOf ??= () {
    final m = <String, String>{};
    for (final e in _byId.values) {
      for (final t in e.turns) {
        for (final l in t.lemmas) {
          if (l.rd.isNotEmpty) m.putIfAbsent(l.base, () => l.rd);
        }
      }
    }
    _readings.forEach((w, rd) => m.putIfAbsent(w, () => rd));
    return m;
  }();
  int get total => _byId.length;

  List<DramaEpisode> list(String region, {String? island}) {
    final out = _byId.values.where((e) => e.region == region && (island == null || e.island == island)).toList()
      ..sort((a, b) => a.orderKey.compareTo(b.orderKey));
    return out;
  }

  /// 「토크버스 필수 회화」 편 — 레벨 안에서 편 번호 순.
  List<DramaEpisode> essentials(Iterable<String> regions) => _byId.values.where((e) => e.essential && regions.contains(e.region)).toList()..sort((a, b) => a.id.compareTo(b.id));

  List<String> islandsOf(String region) {
    final has = _byId.values.where((e) => e.region == region).map((e) => e.island).toSet();
    return islands.where(has.contains).toList();
  }

  int count(String region) => _byId.values.where((e) => e.region == region).length;

  /// 같은 레벨·주제의 다음 편(「다음 회 예고」). 없으면 같은 주제의 다음 레벨 첫 편.
  DramaEpisode? next(DramaEpisode e) {
    final same = list(e.region, island: e.island);
    final i = same.indexWhere((x) => x.id == e.id);
    if (i >= 0 && i + 1 < same.length) return same[i + 1];
    final li = levels.indexOf(e.region);
    for (var k = li + 1; k < levels.length; k++) {
      final up = list(levels[k], island: e.island);
      if (up.isNotEmpty) return up.first;
    }
    return null;
  }

  /// 편 안에서의 회차 번호(EP.n) — 같은 레벨·주제 안의 순서.
  int epNumber(DramaEpisode e) => list(e.region, island: e.island).indexWhere((x) => x.id == e.id) + 1;
}

/// 회화 목록을 보이는 화면에 붙인다 — 서버 원고가 뒤늦게 와도 열려 있는 목록을 다시 그린다([DramaService.revision]).
mixin DramaRefresh<T extends StatefulWidget> on State<T> {
  void _onScripts() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    DramaService.instance.revision.addListener(_onScripts);
  }

  @override
  void dispose() {
    DramaService.instance.revision.removeListener(_onScripts);
    super.dispose();
  }
}
