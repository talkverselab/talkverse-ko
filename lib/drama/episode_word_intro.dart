import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/embed_env.dart';
import '../core/l10n.dart';
import '../core/platform.dart';
import '../db/database.dart';
import '../services/content_sync.dart';
import '../services/tts_service.dart';
import 'drama_service.dart';
import 'drama_theme.dart';
import 'episode_words.dart';

/// 회화 앞의 「새 단어」 — 이 편에 나오는 새 낱말을 한 칸씩 보여 주고 소리를 자동으로 들려준다(베트남어앱 3050d99·4667a0c 를 옮김).
/// 새 낱말 = [EpisodeWords.newWords](회화 단계 아래 구간의 낱말이 아닌 레마). 그림이 있으면 그림도. 소리 끄기·건너뛰기.
/// 새 낱말이 없으면 바로 [onDone].
class EpisodeWordIntro extends StatefulWidget {
  final DramaEpisode ep;
  final VoidCallback onDone;

  /// 시험용 — 낱말을 직접 넘긴다(없으면 단어장 DB 에서 고른다).
  final Future<List<IntroWord>> Function()? words;
  const EpisodeWordIntro({super.key, required this.ep, required this.onDone, this.words});

  static final _soundKey = pk('word_intro_sound');

  @override
  State<EpisodeWordIntro> createState() => _EpisodeWordIntroState();
}

class _EpisodeWordIntroState extends State<EpisodeWordIntro> {
  List<IntroWord>? _words;
  final _page = PageController();
  int _i = 0;
  bool _sound = true;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<IntroWord> words;
    try {
      words = widget.words != null ? await widget.words!() : await EpisodeWords.newWords(context.read<AppDatabase>(), widget.ep);
    } catch (_) {
      words = const [];
    }
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    if (words.isEmpty) return _finish();
    setState(() {
      _sound = p.getBool(EpisodeWordIntro._soundKey) ?? true;
      _words = words;
    });
    _say(0);
  }

  void _say(int i) {
    final w = _words;
    if (_sound && w != null && i < w.length) TtsService.instance.speak(w[i].word);
  }

  Future<void> _toggleSound() async {
    setState(() => _sound = !_sound);
    (await SharedPreferences.getInstance()).setBool(EpisodeWordIntro._soundKey, _sound);
    if (_sound) {
      _say(_i);
    } else {
      TtsService.instance.stop();
    }
  }

  void _next() {
    if (_i >= _words!.length - 1) {
      _finish();
    } else {
      _page.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  }

  void _finish() {
    if (_done) return;
    _done = true;
    TtsService.instance.stop();
    widget.onDone();
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = _words;
    if (words == null) return const Center(child: CircularProgressIndicator(color: DramaColors.jade));
    final last = _i >= words.length - 1;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 10, 0),
        child: Row(children: [
          Text(trf('새 단어 {0} / {1}', [_i + 1, words.length]),
              key: const ValueKey('word-intro-count'), style: const TextStyle(color: DramaColors.ink, fontSize: 14, fontWeight: FontWeight.w800)),
          const Spacer(),
          IconButton(
            key: const ValueKey('word-intro-sound'),
            tooltip: _sound ? tr('소리 끄기') : tr('소리 켜기'),
            onPressed: _toggleSound,
            icon: Icon(_sound ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: _sound ? DramaColors.jade : DramaColors.muted),
          ),
          TextButton(
            key: const ValueKey('word-intro-skip'),
            onPressed: _finish,
            child: Text(tr('건너뛰기'), style: const TextStyle(color: DramaColors.muted, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 2, 18, 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(value: (_i + 1) / words.length, minHeight: 5, backgroundColor: DramaColors.line, color: DramaColors.jade),
        ),
      ),
      Expanded(
        child: PageView.builder(
          controller: _page,
          itemCount: words.length,
          onPageChanged: (i) {
            setState(() => _i = i);
            _say(i);
          },
          itemBuilder: (context, i) => _WordCard(words[i], onTap: () => TtsService.instance.speak(words[i].word)),
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, 16 + bottomInset(context)),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton(
            key: const ValueKey('word-intro-next'),
            onPressed: _next,
            style: FilledButton.styleFrom(backgroundColor: DramaColors.ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            child: Text(last ? tr('다음') : tr('다음 단어'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    ]);
  }
}

class _WordCard extends StatelessWidget {
  final IntroWord w;
  final VoidCallback onTap;
  const _WordCard(this.w, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final art = w.v.rank == 0 ? null : ContentSync.instance.wordArt(w.word); // 이 문장만의 뜻이면 그림이 다른 뜻의 것
    // 아이패드(넓은 화면)에서는 카드·그림을 키운다 — 420 고정이면 가로 화면 가운데에 작게 떴다(12-11)
    final wide = MediaQuery.sizeOf(context).shortestSide >= 600;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(maxWidth: wide ? 600 : 420),
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
            decoration: BoxDecoration(color: DramaColors.card, border: Border.all(color: DramaColors.line), borderRadius: BorderRadius.circular(20)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (art != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image(image: artProvider(art), height: wide ? 300 : 190, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                ),
                const SizedBox(height: 16),
              ],
              Text(w.word, textAlign: TextAlign.center, style: const TextStyle(color: DramaColors.ink, fontSize: 34, fontWeight: FontWeight.w800, height: 1.2)),
              if (w.rd.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(w.rd, textAlign: TextAlign.center, style: const TextStyle(color: DramaColors.jade, fontSize: 16, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 12),
              Text(gl(w.v.glossEn ?? ''), textAlign: TextAlign.center, style: const TextStyle(color: DramaColors.body, fontSize: 18, fontWeight: FontWeight.w700, height: 1.35)),
              const SizedBox(height: 14),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.touch_app_rounded, size: 14, color: DramaColors.muted),
                const SizedBox(width: 4),
                Text(tr('누르면 다시 들려줘요'), style: const TextStyle(color: DramaColors.muted, fontSize: 11.5)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
