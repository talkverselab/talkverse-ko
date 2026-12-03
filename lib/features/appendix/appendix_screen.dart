import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/platform.dart';
import '../../data/basic_words.dart';
import '../../drama/drama_theme.dart';
import '../../services/content_sync.dart';
import '../../services/tts_service.dart';
import 'keyboard_practice_screen.dart';

/// 부록 — 정규과정 밖의 자료 모음(베트남어앱 2026-12-03 「부록」 이식, vi 체크리스트 2-13).
/// ① 기초 어휘: 이 앱의 빈도 목록에서 L0·L1 구간(1~215위) 내용어를 20낱말 묶음 → 그림 단어 카드 + 플래시카드.
///    (공인 시험 어휘표는 쓰지 않았다 — 시험 목록을 넣을지는 사용자 결정.)
/// ② 키보드 연습: L0 자주 쓰는 문장을 한글 자판으로 따라 쓰기(문장이 나오면 읽어 줌).
class AppendixScreen extends StatelessWidget {
  const AppendixScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DramaColors.bg,
        appBar: AppBar(backgroundColor: DramaColors.ink, foregroundColor: Colors.white, title: Text(tr('부록'), style: const TextStyle(fontWeight: FontWeight.w900))),
        body: ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)), children: [
          _tile(context, '📝', tr('기초 어휘'), tr('L0·L1 자주 쓰는 낱말 · 20낱말 묶음 · 그림 카드 · 플래시카드'), const ValueKey('appendix-basic'), (_) => const BasicVocabScreen()),
          const SizedBox(height: 10),
          _tile(context, '⌨️', tr('키보드 연습'), tr('한글 자판 · L0 문장 따라 쓰기 · 문장을 읽어 줘요'), const ValueKey('appendix-keyboard'), (_) => const KeyboardPracticeScreen()),
        ]),
      );

  static Widget _tile(BuildContext context, String emoji, String title, String sub, Key key, WidgetBuilder to) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: DramaColors.line)),
        child: ListTile(
          key: key,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: DramaColors.jadeSoft, borderRadius: BorderRadius.circular(12)),
            child: Text(emoji, style: const TextStyle(fontSize: 22)),
          ),
          title: Text(title, style: const TextStyle(color: DramaColors.ink, fontSize: 15.5, fontWeight: FontWeight.w800)),
          subtitle: Text(sub, style: const TextStyle(color: DramaColors.muted, fontSize: 12.5)),
          trailing: const Icon(Icons.chevron_right, color: DramaColors.muted),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: to)),
        ),
      );
}

/// 기초 어휘 — 20낱말 묶음 목록. 묶음을 누르면 그림 단어 카드 + 플래시카드.
class BasicVocabScreen extends StatefulWidget {
  const BasicVocabScreen({super.key});
  @override
  State<BasicVocabScreen> createState() => _BasicVocabScreenState();
}

class _BasicVocabScreenState extends State<BasicVocabScreen> {
  static const unit = 20;
  List<BasicWord>? _words;

  @override
  void initState() {
    super.initState();
    BasicWords.load().then((w) {
      if (mounted) setState(() => _words = BasicWords.l0l1(w));
    });
  }

  @override
  Widget build(BuildContext context) {
    final ws = _words;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(backgroundColor: DramaColors.ink, foregroundColor: Colors.white, title: Text(tr('기초 어휘'), style: const TextStyle(fontWeight: FontWeight.w900))),
      body: ws == null
          ? const Center(child: CircularProgressIndicator(color: DramaColors.jade))
          : ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset(context)), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                child: Text(trf('한국어 말에서 가장 자주 쓰이는 낱말(L0·L1 구간) {0}개입니다. 어미·조사는 빼고, 그림이 있는 낱말은 그림 카드로 보여요.', [ws.length]),
                    style: const TextStyle(fontSize: 12.5, color: DramaColors.muted, height: 1.5)),
              ),
              for (var i = 0; i * unit < ws.length; i++) _unitRow(i + 1, ws.sublist(i * unit, ((i + 1) * unit).clamp(0, ws.length))),
            ]),
    );
  }

  Widget _unitRow(int n, List<BasicWord> words) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: DramaColors.line)),
          child: ListTile(
            key: ValueKey('basic-unit-$n'),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            leading: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: DramaColors.jadeSoft, borderRadius: BorderRadius.circular(12)),
              child: Text('$n', style: const TextStyle(color: DramaColors.ink, fontSize: 15, fontWeight: FontWeight.w800)),
            ),
            title: Text('${words.take(4).map((w) => w.word).join(' · ')} …',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DramaColors.ink, fontSize: 14.5, fontWeight: FontWeight.w800)),
            subtitle: Text(trf('{0}낱말', [words.length]), style: const TextStyle(color: DramaColors.muted, fontSize: 12.5)),
            trailing: const Icon(Icons.chevron_right, color: DramaColors.muted),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WordUnitScreen(title: trf('기초 어휘 {0}묶음', [n]), words: words))),
          ),
        ),
      );
}

/// 낱말 묶음 하나 — 그림 단어 카드(누르면 읽어 줌) + 아래 「플래시카드」 버튼.
class WordUnitScreen extends StatelessWidget {
  final String title;
  final List<BasicWord> words;
  const WordUnitScreen({super.key, required this.title, required this.words});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DramaColors.bg,
        appBar: AppBar(backgroundColor: DramaColors.ink, foregroundColor: Colors.white, title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900))),
        body: LayoutBuilder(
          builder: (context, c) => GridView.count(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
            crossAxisCount: (c.maxWidth ~/ 130).clamp(2, 6),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.82,
            children: [for (final w in words) _WordCard(w)],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: SizedBox(
              height: 50,
              child: FilledButton.icon(
                key: const ValueKey('basic-flash'),
                style: FilledButton.styleFrom(backgroundColor: DramaColors.jade),
                icon: const Icon(Icons.style, size: 18),
                label: Text(trf('플래시카드 {0}낱말', [words.length])),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WordFlashcardScreen(title: title, words: words))),
              ),
            ),
          ),
        ),
      );
}

/// 낱말 그림(내려받은 단어 그림이 있으면) — 없으면 null.
Widget? _art(String word, {BoxFit fit = BoxFit.cover}) {
  final a = ContentSync.instance.wordArt(word);
  if (a == null) return null;
  return Image(image: artProvider(a), fit: fit, width: double.infinity, errorBuilder: (_, _, _) => const SizedBox.shrink());
}

class _WordCard extends StatelessWidget {
  final BasicWord w;
  const _WordCard(this.w);

  @override
  Widget build(BuildContext context) {
    final art = _art(w.word);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: DramaColors.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('basic-card-${w.word}'),
        onTap: () => TtsService.instance.speak(w.word),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Center(
                child: art == null
                    ? Text(w.word, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: DramaColors.jade))
                    : ClipRRect(borderRadius: BorderRadius.circular(8), child: art),
              ),
            ),
            const SizedBox(height: 4),
            if (art != null) Text(w.word, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: DramaColors.ink)),
            Text(w.en, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: DramaColors.body)),
          ]),
        ),
      ),
    );
  }
}

/// 플래시카드 — 앞 = 그림 + 한국어 낱말(나오면 읽어 줌), 누르면 뒤 = 영어 뜻. 「알아요/모르겠어요」로 넘기고, 모르는 것만 다시.
class WordFlashcardScreen extends StatefulWidget {
  final String title;
  final List<BasicWord> words;
  const WordFlashcardScreen({super.key, required this.title, required this.words});

  /// 테스트에서 소리를 끈다.
  @visibleForTesting
  static bool muted = false;

  @override
  State<WordFlashcardScreen> createState() => _WordFlashcardScreenState();
}

class _WordFlashcardScreenState extends State<WordFlashcardScreen> {
  late List<BasicWord> _deck = [...widget.words];
  final _again = <BasicWord>[];
  int _i = 0;
  bool _back = false;
  int _known = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _say());
  }

  void _say() {
    if (!mounted || WordFlashcardScreen.muted || _i >= _deck.length) return;
    TtsService.instance.speak(_deck[_i].word);
  }

  void _answer(bool known) {
    setState(() {
      if (known) {
        _known++;
      } else {
        _again.add(_deck[_i]);
      }
      _i++;
      _back = false;
    });
    _say();
  }

  void _restart({bool onlyAgain = false}) {
    setState(() {
      _deck = onlyAgain ? [..._again] : [...widget.words];
      _again.clear();
      _i = 0;
      _back = false;
      _known = 0;
    });
    _say();
  }

  @override
  Widget build(BuildContext context) {
    final done = _i >= _deck.length;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(
        backgroundColor: DramaColors.ink,
        foregroundColor: Colors.white,
        title: Text('${widget.title} · ${done ? _deck.length : _i + 1}/${_deck.length}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
      ),
      body: SafeArea(top: false, child: done ? _doneView() : _cardView(_deck[_i])),
    );
  }

  Widget _cardView(BasicWord w) {
    final art = _art(w.word, fit: BoxFit.contain);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottomInset(context)),
      child: Column(children: [
        LinearProgressIndicator(value: _i / _deck.length, color: DramaColors.jade, backgroundColor: DramaColors.line, minHeight: 4),
        const SizedBox(height: 16),
        Expanded(
          child: GestureDetector(
            key: const ValueKey('flash-card'),
            onTap: () => setState(() => _back = !_back),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: DramaColors.line), boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4))]),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (art != null) Flexible(child: ClipRRect(borderRadius: BorderRadius.circular(12), child: art)),
                if (art != null) const SizedBox(height: 14),
                FittedBox(child: Text(w.word, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: DramaColors.ink))),
                const SizedBox(height: 10),
                if (_back)
                  Text(w.en, key: const ValueKey('flash-back'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: DramaColors.jade))
                else
                  Text(tr('탭해서 뜻 보기'), style: const TextStyle(fontSize: 13, color: DramaColors.muted)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          IconButton(tooltip: tr('다시 듣기'), color: DramaColors.jade, icon: const Icon(Icons.volume_up_rounded), onPressed: () => TtsService.instance.speak(w.word)),
          const SizedBox(width: 6),
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('flash-again'),
              onPressed: () => _answer(false),
              child: Text(tr('모르겠어요')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              key: const ValueKey('flash-known'),
              style: FilledButton.styleFrom(backgroundColor: DramaColors.jade),
              onPressed: () => _answer(true),
              child: Text(tr('알아요')),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _doneView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_rounded, size: 46, color: DramaColors.jade),
            const SizedBox(height: 12),
            Text(trf('{0}낱말 중 {1}개를 알아요', [_deck.length, _known]), style: const TextStyle(color: DramaColors.ink, fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            if (_again.isNotEmpty)
              FilledButton(
                key: const ValueKey('flash-retry'),
                style: FilledButton.styleFrom(backgroundColor: DramaColors.jade),
                onPressed: () => _restart(onlyAgain: true),
                child: Text(trf('모르는 {0}개만 다시', [_again.length])),
              ),
            TextButton(onPressed: _restart, child: Text(tr('처음부터 다시'))),
            TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(tr('목록으로'))),
          ]),
        ),
      );
}
