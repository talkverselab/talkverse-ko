import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/script_sync.dart';
import 'l10n_dict.dart';

/// 화면 언어(설명 언어) — 출시 43개국에서 쓰는 말 21개(uk 공지 c9ea6be2, vi d0b2495 와 같은 목록)
/// + 사용자 12-13 추가 8개(간체 중국어·러시아어·튀르키예어·폴란드어·헝가리어·그리스어·아랍어·페르시아어) = 29개.
/// 화면 문구(메뉴·버튼·안내)만 바뀐다. 회화·단어 콘텐츠(한국어)는 그대로.
/// 한국어앱은 가르치는 말이 원문 언어라 「한국어」는 목록 맨 끝(사용자 12-03).
class AppLang {
  final String code, label;
  const AppLang(this.code, this.label);

  static const ko = AppLang('ko', '한국어');
  static const en = AppLang('en', 'English');

  /// (코드, 그 언어로 쓴 이름) — 고르기 화면의 차례.
  static const all = <AppLang>[
    en,
    AppLang('ja', '日本語'),
    AppLang('zh-Hant', '繁體中文'),
    AppLang('vi', 'Tiếng Việt'),
    AppLang('th', 'ไทย'),
    AppLang('id', 'Bahasa Indonesia'),
    AppLang('ms', 'Bahasa Melayu'),
    AppLang('fil', 'Filipino'),
    AppLang('my', 'မြန်မာ'),
    AppLang('km', 'ខ្មែរ'),
    AppLang('lo', 'ລາວ'),
    AppLang('hi', 'हिन्दी'),
    AppLang('uz', 'Oʻzbekcha'),
    AppLang('kk', 'Қазақша'),
    AppLang('mn', 'Монгол'),
    AppLang('es', 'Español'),
    AppLang('pt', 'Português'),
    AppLang('de', 'Deutsch'),
    AppLang('fr', 'Français'),
    AppLang('it', 'Italiano'),
    AppLang('nl', 'Nederlands'),
    AppLang('zh-Hans', '简体中文'),
    AppLang('ru', 'Русский'),
    AppLang('tr', 'Türkçe'),
    AppLang('pl', 'Polski'),
    AppLang('hu', 'Magyar'),
    AppLang('el', 'Ελληνικά'),
    AppLang('ar', 'العربية'),
    AppLang('fa', 'فارسی'),
    ko,
  ];

  /// 오른쪽에서 왼쪽으로 쓰는 말(아랍어·페르시아어) — 앱 틀이 화면 전체를 RTL 로 그린다.
  bool get rtl => code == 'ar' || code == 'fa';

  static AppLang of(String code) => all.firstWhere((l) => l.code == code, orElse: () => en);

  @override
  bool operator ==(Object o) => o is AppLang && o.code == code;
  @override
  int get hashCode => code.hashCode;
}

/// 표시 언어 전역 설정. 바꾸면 앱 루트가 통째로 다시 그려진다.
class AppLangPrefs {
  AppLangPrefs._();

  static const _key = 'app_lang';
  static final ValueNotifier<AppLang> lang = ValueNotifier<AppLang>(AppLang.ko);

  /// 사용자가 화면 언어를 고른 적이 있는지 — 없으면 처음 켤 때 고르기 화면을 띄운다.
  static bool chosen = true;

  static bool get isKo => lang.value == AppLang.ko;
  static bool get isEn => lang.value == AppLang.en;

  /// 기기 언어에서 짐작한 첫 제안 — 목록에 없으면 English(사용자 12-03 「폰 언어, 없으면 영어」).
  static AppLang guess() {
    final l = PlatformDispatcher.instance.locale;
    final c = switch (l.languageCode) {
      // 중국어: 간체(본토·싱가포르, 또는 글자 표시 Hans) / 번체(대만·홍콩·마카오)
      'zh' => (l.scriptCode == 'Hans' || (l.scriptCode == null && const {'CN', 'SG', 'MY'}.contains(l.countryCode))) ? 'zh-Hans' : 'zh-Hant',
      'tl' => 'fil',
      final x => x,
    };
    return AppLang.all.firstWhere((x) => x.code == c, orElse: () => AppLang.en);
  }

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    var v = p.getString(_key);
    if (v == 'zh') v = 'zh-Hans'; // 옛 「中文」(간체) → 간체(12-13 간체가 다시 생김)
    chosen = v != null;
    final l = v == null ? guess() : AppLang.of(v);
    await _loadBundle(l.code);
    lang.value = l;
  }

  static Future<void> set(AppLang l) async {
    chosen = true;
    await _loadBundle(l.code);
    lang.value = l;
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, l.code);
  }

  /// 번역 묶음 `i18n/<코드>.json` = {"s": {한국어: 번역}} — 앱 안 + 서버 원고(빌드 없이 고침).
  static Map<String, String> _bundle = const {};
  static Future<void> _loadBundle(String code) async {
    _bundle = const {};
    _gloss = const {};
    if (code == 'ko') return;
    {
      // 영어도 받는다 — 회화 편 제목은 한국어가 원문이라 영어 화면용 번역이 이 묶음에 들어 있다(12-08)
      try {
        final g = json.decode(await ScriptSync.instance.load('i18n_content/$code.json')) as Map<String, dynamic>; // 서버 원고 — 끝난 언어부터 빌드 없이 올린다
        _gloss = (g['s'] as Map<String, dynamic>).cast<String, String>();
      } catch (_) {/* 뜻풀이 묶음이 없는 언어는 영어 */}
    }
    try {
      final j = json.decode(await ScriptSync.instance.load('i18n/$code.json')) as Map<String, dynamic>;
      _bundle = {
        for (final e in (j['s'] as Map<String, dynamic>? ?? const {}).entries)
          if (e.value is String && (e.value as String).isNotEmpty) e.key: e.value as String,
      };
    } catch (_) {/* 묶음이 없으면 앱 안 사전 → 영어 */}
  }

  /// 뜻풀이 묶음 `i18n_content/<코드>.json` = {"s": {영어: 번역}} — 회화 뜻·메모, 낱말 뜻.
  static Map<String, String> _gloss = const {};

  @visibleForTesting
  static void setGlossForTest(Map<String, String> g) => _gloss = g;

  @visibleForTesting
  static void setBundleForTest(Map<String, String> b) => _bundle = b;
}

/// 「A → B」 화살표 — 오른쪽에서 왼쪽으로 쓰는 화면(아랍어·페르시아어)에서는 차례가 거꾸로 그려지므로 ←(12-13).
String get arrowFwd => AppLangPrefs.lang.value.rtl ? '←' : '→';

/// 학습 자료의 영어 뜻풀이 → 고른 화면 언어(없으면 영어 그대로).
String gl(String en) => AppLangPrefs._gloss[en] ?? en;

String? _lookup(String ko) {
  final l = AppLangPrefs.lang.value;
  if (l == AppLang.ko) return null;
  return AppLangPrefs._bundle[ko] ??
      switch (l.code) {
        'ja' => kDictJa[ko],
        'zh-Hant' => null, // 앱 안 中文 사전은 간체라 번체 묶음이 없으면 영어로
        'zh-Hans' => kDictZh[ko], // 앱 안 中文 사전 = 간체
        _ => null,
      } ??
      kDictEn[ko]; // 번역이 없으면 영어(한국어보다 학습자가 읽기 쉽다)
}

/// UI 문구 — 현재 언어 묶음 → 앱 안 사전 → 영어 → 한국어 그대로.
String tr(String ko) => _lookup(ko) ?? ko;

/// 보간 문구 — 템플릿의 `{0}`, `{1}`… 자리에 값을 채운다.
/// 예) trf('{0}단계 · 문장당 {1}초', [stage, sec])
String trf(String template, List<Object?> args) {
  var s = _lookup(template) ?? template;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i]}');
  }
  if (AppLangPrefs.lang.value.code == 'en' && s.contains('1 ')) s = _enSingular(s);
  return s;
}

/// 영어 화면 「1 episodes」→「1 episode」(숫자 1 바로 뒤 복수 낱말만, 11·1/1 등은 그대로).
final _enOne = RegExp(r'(?<![\d/.,])1 (episodes|lessons|days|sessions|words|items|families|characters|stems|stages|points|sentences|times|minutes)\b');
String _enSingular(String s) => s.replaceAllMapped(_enOne, (m) {
      final w = m[1]!;
      final one = w == 'families' ? 'family' : w.substring(0, w.length - 1);
      return '1 $one';
    });
