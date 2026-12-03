import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/embed_env.dart';
import '../../core/l10n.dart';
import '../../core/platform.dart';
import '../../drama/drama_audio.dart';
import '../../drama/drama_theme.dart';
import '../hangul/hangul_lessons.dart' show splitSyllable;
import '../l0/l0_course_screen.dart' show L0Data, L0Item;

/// 키보드 연습 — 베트남어앱 키보드 연습(2026-11-25, 12-03 「L0 문장만 · 나오면 읽어 줌」) 이식, vi 체크리스트 2-13.
/// 첫 화면 = 한글 자판(두벌식) 넣는 법 한 장 + L0 자주 쓰는 문장 20개 묶음 줄.
/// 따라 쓰기 = 보이는 문장을 그대로 친다. 어절마다 맞으면 초록, 다 맞으면 다음으로. 틀렸다는 표시는 하지 않는다.
/// 문장이 나오면 바로 읽어 준다(녹음이 있으면 녹음, 없으면 기기 음성 — speakL0).
class TypeSet {
  final String id, title;
  final List<L0Item> items;
  const TypeSet(this.id, this.title, this.items);
}

class KeyboardData {
  KeyboardData._();
  static const chunk = 20;

  static List<TypeSet> sets(List<L0Item> all) => [
        for (var i = 0; i < all.length; i += chunk)
          TypeSet('l0_${i ~/ chunk + 1}', trf('자주 쓰는 문장 · {0}', [i ~/ chunk + 1]), all.sublist(i, i + chunk > all.length ? all.length : i + chunk)),
      ];

  static Future<List<TypeSet>> load() async => sets(await L0Data.load());
}

/// 한글 맞춤 비교 — 문장 부호와 띄어쓰기 차이는 보지 않는다.
String koCanon(String s) => s.replaceAll(RegExp(r'''[.,!?~…·'"“”‘’()\-]'''), '').replaceAll(RegExp(r'\s+'), ' ').trim();
bool koSame(String a, String b) => koCanon(a) == koCanon(b);

const _jungKeys = {'ㅘ': 'ㅗㅏ', 'ㅙ': 'ㅗㅐ', 'ㅚ': 'ㅗㅣ', 'ㅝ': 'ㅜㅓ', 'ㅞ': 'ㅜㅔ', 'ㅟ': 'ㅜㅣ', 'ㅢ': 'ㅡㅣ'};
const _jongKeys = {'ㄳ': 'ㄱㅅ', 'ㄵ': 'ㄴㅈ', 'ㄶ': 'ㄴㅎ', 'ㄺ': 'ㄹㄱ', 'ㄻ': 'ㄹㅁ', 'ㄼ': 'ㄹㅂ', 'ㄽ': 'ㄹㅅ', 'ㄾ': 'ㄹㅌ', 'ㄿ': 'ㄹㅍ', 'ㅀ': 'ㄹㅎ', 'ㅄ': 'ㅂㅅ'};

/// 치는 순서 — 음절을 자판에서 누르는 자모로 푼다(겹모음·겹받침은 두 번). 어절 사이는 띄운다. 예: 안녕 → ㅇㅏㄴㄴㅕㅇ
String jamoKeys(String text) => koCanon(text).split(' ').map((w) {
      final b = StringBuffer();
      for (final ch in w.split('')) {
        final s = splitSyllable(ch);
        if (s == null) {
          b.write(ch);
          continue;
        }
        b
          ..write(s.$1)
          ..write(_jungKeys[s.$2] ?? s.$2)
          ..write(_jongKeys[s.$3] ?? s.$3);
      }
      return b.toString();
    }).join('  ');

/// 두벌식 자판(영문 자판 위치) — 실물 키보드로 칠 때.
const qwertyOf = {
  'ㅂ': 'q', 'ㅈ': 'w', 'ㄷ': 'e', 'ㄱ': 'r', 'ㅅ': 't', 'ㅛ': 'y', 'ㅕ': 'u', 'ㅑ': 'i', 'ㅐ': 'o', 'ㅔ': 'p',
  'ㅁ': 'a', 'ㄴ': 's', 'ㅇ': 'd', 'ㄹ': 'f', 'ㅎ': 'g', 'ㅗ': 'h', 'ㅓ': 'j', 'ㅏ': 'k', 'ㅣ': 'l',
  'ㅋ': 'z', 'ㅌ': 'x', 'ㅊ': 'c', 'ㅍ': 'v', 'ㅠ': 'b', 'ㅜ': 'n', 'ㅡ': 'm',
  'ㅃ': 'Q', 'ㅉ': 'W', 'ㄸ': 'E', 'ㄲ': 'R', 'ㅆ': 'T', 'ㅒ': 'O', 'ㅖ': 'P',
};

String qwertyKeys(String text) => jamoKeys(text).split('').map((c) => qwertyOf[c] ?? c).join();

/// 다 쳐 본 묶음(묶음 id).
class KeyboardProgress {
  KeyboardProgress._();
  static String get _key => pk('keyboard_done_v1');
  static Future<Set<String>> done() async => ((await SharedPreferences.getInstance()).getStringList(_key) ?? const []).toSet();
  static Future<void> mark(String id) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_key, ({...?p.getStringList(_key), id}).toList());
  }
}

class KeyboardPracticeScreen extends StatefulWidget {
  const KeyboardPracticeScreen({super.key});

  /// 테스트에서 소리를 끈다.
  @visibleForTesting
  static bool muted = false;

  @override
  State<KeyboardPracticeScreen> createState() => _KeyboardPracticeScreenState();
}

class _KeyboardPracticeScreenState extends State<KeyboardPracticeScreen> {
  List<TypeSet>? _sets;
  Set<String> _done = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await KeyboardData.load();
    final d = await KeyboardProgress.done();
    if (mounted) {
      setState(() {
        _sets = s;
        _done = d;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sets = _sets;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(backgroundColor: DramaColors.ink, foregroundColor: Colors.white, title: Text(tr('키보드 연습'), style: const TextStyle(fontWeight: FontWeight.w900))),
      body: sets == null
          ? const Center(child: CircularProgressIndicator(color: DramaColors.jade))
          : ListView(padding: EdgeInsets.fromLTRB(16, 10, 16, 24 + bottomInset(context)), children: [
              const _LayoutCard(),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
                child: Text(tr('문장 따라 쓰기'), style: const TextStyle(color: DramaColors.ink, fontSize: 14, fontWeight: FontWeight.w800)),
              ),
              for (final s in sets) _tile(s),
            ]),
    );
  }

  Widget _tile(TypeSet s) {
    final done = _done.contains(s.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: DramaColors.line)),
        child: ListTile(
          key: ValueKey('kbd-${s.id}'),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => TypingScreen(set: s)));
            _load();
          },
          title: Text(trf('{0} · {1}개', [s.title, s.items.length]), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: DramaColors.ink)),
          subtitle: Text(s.items.first.ko, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: DramaColors.muted)),
          trailing: Icon(done ? Icons.check_circle_rounded : Icons.chevron_right_rounded, color: done ? DramaColors.jade : DramaColors.muted),
        ),
      ),
    );
  }
}

/// 한글 자판 넣는 법 — 두벌식 한 장. 설명은 이것뿐.
class _LayoutCard extends StatelessWidget {
  const _LayoutCard();

  static const rows = ['ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ', 'ㅁㄴㅇㄹㅎㅗㅓㅏㅣ', 'ㅋㅌㅊㅍㅠㅜㅡ'];
  static const vowelSet = 'ㅛㅕㅑㅐㅔㅗㅓㅏㅣㅠㅜㅡ';

  @override
  Widget build(BuildContext context) {
    Widget key(String k) => Container(
          width: 27,
          height: 32,
          margin: const EdgeInsets.all(1.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: vowelSet.contains(k) ? DramaColors.jadeSoft : Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: DramaColors.ink.withValues(alpha: 0.2)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(k, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: DramaColors.ink, height: 1.05)),
            Text(qwertyOf[k] ?? '', style: const TextStyle(fontSize: 8.5, color: DramaColors.muted, height: 1.0)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: DramaColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('한글 자판 넣는 법 (두벌식)'), style: const TextStyle(color: DramaColors.ink, fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(tr('휴대폰 키보드에 「한국어」를 추가하세요. 왼쪽은 자음, 오른쪽은 모음 — 소리 나는 차례대로 치면 글자가 저절로 모여요.'),
            style: const TextStyle(color: DramaColors.body, fontSize: 12.5, height: 1.5)),
        const SizedBox(height: 10),
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(children: [
              for (var r = 0; r < rows.length; r++)
                Padding(
                  padding: EdgeInsets.only(left: r * 12.0),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [for (final k in rows[r].split('')) key(k)]),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Text(tr('Shift + ㅂㅈㄷㄱㅅ = ㅃㅉㄸㄲㅆ · Shift + ㅐㅔ = ㅒㅖ'), style: const TextStyle(color: DramaColors.ink, fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(trf('예: 안녕하세요 = {0}', [jamoKeys('안녕하세요')]), style: const TextStyle(color: DramaColors.jade, fontSize: 13, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

/// 따라 쓰기 — 보이는 문장을 그대로 친다. 어절마다 맞으면 초록. 다 맞으면 다음 문장으로.
class TypingScreen extends StatefulWidget {
  final TypeSet set;
  const TypingScreen({super.key, required this.set});

  @override
  State<TypingScreen> createState() => _TypingScreenState();
}

class _TypingScreenState extends State<TypingScreen> {
  final _c = TextEditingController();
  final _focus = FocusNode();
  int _i = 0;
  bool _hint = true;
  bool _ok = false;
  bool _finished = false;

  L0Item get _it => widget.set.items[_i];

  @override
  void initState() {
    super.initState();
    _c.addListener(_check);
    // 문장이 나오면 바로 들려준다 — 첫 문장은 화면이 뜬 뒤에.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _speak();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _speak() {
    if (KeyboardPracticeScreen.muted) return;
    speakL0(_it.ko);
  }

  void _check() {
    final ok = koSame(_c.text, _it.ko);
    if (ok != _ok) {
      setState(() => _ok = ok);
      if (ok) _speak();
    } else {
      setState(() {});
    }
  }

  Future<void> _next() async {
    if (_i + 1 >= widget.set.items.length) {
      await KeyboardProgress.mark(widget.set.id);
      if (mounted) setState(() => _finished = true);
      return;
    }
    setState(() {
      _i++;
      _ok = false;
    });
    _c.clear();
    _focus.requestFocus();
    _speak();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.set.items.length;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(
        backgroundColor: DramaColors.ink,
        foregroundColor: Colors.white,
        title: Text('${widget.set.title} · ${_finished ? n : _i + 1}/$n', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(top: false, child: _finished ? _doneView() : _typeView()),
    );
  }

  Widget _doneView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_rounded, size: 46, color: DramaColors.jade),
            const SizedBox(height: 12),
            Text(trf('{0}문장을 다 쳐 봤어요', [widget.set.items.length]), style: const TextStyle(color: DramaColors.ink, fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: DramaColors.jade), onPressed: () => Navigator.of(context).maybePop(), child: Text(tr('목록으로'))),
          ]),
        ),
      );

  Widget _typeView() {
    final it = _it;
    final target = koCanon(it.ko).split(' ');
    final shown = it.ko.trim().split(RegExp(r'\s+'));
    final typed = koCanon(_c.text).split(' ');
    return ListView(padding: const EdgeInsets.all(16), children: [
      LinearProgressIndicator(value: _i / widget.set.items.length, backgroundColor: DramaColors.line, color: DramaColors.jade, minHeight: 4),
      const SizedBox(height: 18),
      Center(
        child: Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 4, children: [
          for (var k = 0; k < shown.length; k++)
            Text(shown[k],
                key: ValueKey('kbd-word-$k'),
                style: TextStyle(
                  fontSize: shown.length <= 2 ? 38 : 28,
                  fontWeight: FontWeight.w900,
                  color: k < typed.length && k < target.length && typed[k] == target[k] ? DramaColors.jade : DramaColors.ink,
                )),
        ]),
      ),
      if (it.rd.isNotEmpty) Center(child: Text(it.rd, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: DramaColors.jade))),
      if (it.en.isNotEmpty) Center(child: Text(it.en, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: DramaColors.body))),
      const SizedBox(height: 14),
      if (_hint) ...[
        Center(child: Text(trf('치는 순서  {0}', [jamoKeys(it.ko)]), key: const ValueKey('kbd-hint'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: DramaColors.muted, letterSpacing: 1))),
        Center(child: Text(trf('영문 자판  {0}', [qwertyKeys(it.ko)]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: DramaColors.muted, fontFamily: 'monospace'))),
      ],
      const SizedBox(height: 14),
      TextField(
        key: const ValueKey('kbd-input'),
        controller: _c,
        focusNode: _focus,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) {
          if (_ok) {
            _next();
          } else {
            _focus.requestFocus();
          }
        },
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: DramaColors.ink),
        decoration: InputDecoration(
          hintText: tr('여기에 따라 쓰세요'),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: DramaColors.line)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _ok ? DramaColors.jade : DramaColors.line, width: _ok ? 2 : 1)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: DramaColors.jade, width: 2)),
          suffixIcon: _ok ? const Icon(Icons.check_circle_rounded, color: DramaColors.jade) : null,
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        TextButton.icon(onPressed: () => speakL0(it.ko), icon: const Icon(Icons.volume_up, size: 18), label: Text(tr('듣기'))),
        Flexible(child: TextButton(onPressed: () => setState(() => _hint = !_hint), child: Text(_hint ? tr('치는 순서 숨기기') : tr('치는 순서 보기')))),
        const Spacer(),
        FilledButton(
          key: const ValueKey('kbd-next'),
          style: FilledButton.styleFrom(backgroundColor: _ok ? DramaColors.jade : DramaColors.ink),
          onPressed: _next,
          child: Text(_ok ? tr('다음') : tr('건너뛰기')),
        ),
      ]),
    ]);
  }
}
