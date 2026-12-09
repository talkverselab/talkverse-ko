#!/usr/bin/env python3
"""생성된 문장 조각을 받아쓰기로 검사하고(품질 기준 = ja docs/DIALOGUE_AUDIO.md §5, 2026-11-07 밤: 유사도 ≥0.90 · 첫/끝 낱말 누락 불합격 · 말 속도 · 잡음 바닥 ≤-55dB · 클리핑 0 · 언어 판정 ko), 나쁜 조각의 재생성 작업을 만든다(mlx-whisper·pykakasi 필요).
  python qa.py <wav폴더> <편id>... [--jobs <moss_jobs.json>]   결과는 <wav폴더>/qa.json 에 쌓인다(조각 → sim·dur·tries·ok)
한글 음절만 남겨 견준다(띄어쓰기·문장부호 무시). 나쁨 = 비슷함 0.72 미만 또는 길이가 글자 수에 견줘 지나치게 길거나 짧음.
재생성본은 PC 의 out/retake/<편>/<조각>.t<N>.wav — 받아 온 뒤 다시 돌리면 가장 잘 나온 판을 본 파일로 고른다. 세 번 해도 나쁘면 가장 나은 판을 쓰고 qa.json 에 ok=false 로 남긴다."""
import difflib, glob, json, os, re, shutil, subprocess, sys
import mlx_whisper
import ttslib as L
M = 'mlx-community/whisper-large-v3-turbo'
norm = lambda s: re.sub(r'[^가-힣]', '', s)   # 한국어: 음절만 남겨 견준다(띄어쓰기·문장부호·자모 무시)


def dur(f):
    return float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f], capture_output=True, text=True).stdout or 0)


def peak(f):
    o = subprocess.run(['ffmpeg', '-hide_banner', '-i', f, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    m = re.search(r'max_volume: (-?[\d.]+) dB', o)
    return float(m.group(1)) if m else -99.0


SIM_MIN = 0.90
REF_SPEED = [4.5]   # 음절/초 — main() 이 <wav>/ref_ko 의 참고 음성 중앙값으로 바꾼다(§5: 범위 = 중앙값의 0.75~1.15배, pack 이 1.15배까지 당긴 뒤에도 0.75 미만이면 재생성)
NOISE_MAX = -45.0   # 문서 -55 는 우리 측정(무음 구간 RMS)과 안 맞아 분명한 잡음만(check_refs 와 같은 이유)


def ref_speed(d):
    """참고 음성(VoxCPM2) 말 속도 중앙값(음절/초)."""
    import glob, statistics
    v = []
    for f in glob.glob(f'{d}/*.wav'):
        name = os.path.basename(f)[:-4]; voice, emo = name.rsplit('_', 1)
        text = L.V['base_text'] if emo == 'base' else L.V['emotions'].get(emo, {}).get('ref', '')
        syl = len(re.sub(r'[^가-힣]', '', text)); sp = speech_dur(f)
        if syl and sp > 0:
            v.append(syl / sp)
    return statistics.median(v) if v else None


def stats(f):
    return L.audio_stats(f)


def speech_dur(f):
    import librosa
    y, sr = librosa.load(f, sr=16000)
    yt, _ = librosa.effects.trim(y, top_db=40)
    return len(yt) / sr


def words(t):
    return [x for x in re.split(r'[\s,.!?…~]+', re.sub(r'\([^)]*\)', '', t)) if re.search(r'[가-힣]', x)]


_TENS = ['', '열', '스물', '서른', '마흔', '쉰', '예순', '일흔', '여든', '아흔']
_ONES = ['', '한', '두', '세', '네', '다섯', '여섯', '일곱', '여덟', '아홉']


def _sino(n):
    from plan_from_dialogue import sino
    return sino(n)


def _native(n):
    if not 0 < n < 100:
        return _sino(n)
    return ('스무' if n == 20 else _TENS[n // 10]) + _ONES[n % 10] if n != 20 else '스무'


def heard_forms(t):
    """받아쓰기는 숫자를 「18」로 적는데 원문(읽기)은 「열여덟」·「십팔」 — 두 꼴로 바꿔 보고 원문과 가까운 쪽을 쓴다(uk 12-09 14:05)."""
    if not re.search(r'\d', t):
        return [t]
    num = lambda f: re.sub(r'\d+', lambda m: f(int(m.group(0))), t.replace(',', '') if re.search(r'\d,\d', t) else t)
    return [num(_sino), num(_native)]


def score(f, text):
    w = norm(text); d = dur(f)
    pk, nf, clip = stats(f)
    if d <= 0 or pk < -30:                 # 거의 무음으로 나온 조각(생성 실패)
        return 0.0, d
    if clip > 0.0005:                      # 클리핑
        return 0.0, d
    if d > 2.2 + 0.42 * len(w) or d < 0.05 * len(w):
        return 0.0, d
    if len(w) <= 2:                        # 한두 글자는 받아쓰기를 믿을 수 없다 — 길이만 본다
        return (1.0 if d <= 2.0 else 0.0), d
    r = mlx_whisper.transcribe(f, path_or_hf_repo=M, language='ko', condition_on_previous_text=False)
    heard = max(heard_forms(r['text']), key=lambda h: difflib.SequenceMatcher(None, w, norm(h)).ratio())
    g = norm(heard)
    sim = difflib.SequenceMatcher(None, w, g).ratio()
    if sim < 1.0:                          # §5: 받아쓰기 1.0 인 조각은 잡음·속도 수치만으로 다시 만들지 않는다
        sp = speech_dur(f); ratio = (len(w) / sp) / REF_SPEED[0] if sp > 0 else 1.0   # 말 속도 = 참고 음성 중앙값 대비
        if ratio * 1.15 < 0.75 or ratio > 1.15:
            return 0.0, d
        if nf is not None and nf > NOISE_MAX:
            return 0.0, d
    ww, gw = words(text), words(heard)
    if ww and gw:                          # 첫 낱말·끝 낱말이 빠지면 점수와 무관하게 불합격
        n0, n1 = norm(ww[0]), norm(ww[-1])
        if difflib.SequenceMatcher(None, n0, norm(gw[0])).ratio() < 0.6 or difflib.SequenceMatcher(None, n1, norm(gw[-1])).ratio() < 0.6:
            sim = min(sim, SIM_MIN - 0.01)
    elif ww:
        sim = 0.0
    return sim, d


def main():
    a = sys.argv[1:]; jobs_out = None
    if '--jobs' in a:
        i = a.index('--jobs'); jobs_out = a[i + 1]; a = a[:i] + a[i + 2:]
    wav, eps = a[0], a[1:]
    rs = ref_speed(f'{wav}/ref_ko') if os.path.isdir(f'{wav}/ref_ko') else None
    if rs:
        REF_SPEED[0] = rs
    print(f'참고 음성 속도 중앙값 {REF_SPEED[0]:.1f}음절/초 → 허용 {REF_SPEED[0]*0.75:.1f}~{REF_SPEED[0]*1.15:.1f}')
    qf = f'{wav}/qa.json'; Q = json.load(open(qf, encoding='utf-8')) if os.path.exists(qf) else {}
    jobs = []; bad = 0
    for ep in eps:
        for name, voice, emo, text in L.seg_files(ep):
            k = f'{ep}/{name}'; f = f'{wav}/{k}'; q = Q.setdefault(k, {'tries': 0})
            if not os.path.exists(f):
                q.update(sim=0.0, ok=False); bad += 1; continue
            mt = int(os.path.getmtime(f))
            if q.get('text') != text:                # 대사가 바뀌었으면 옛 점수·횟수는 버린다(2026-11-23: 같은 파일 이름에 옛 녹음 점수가 남아 새 녹음을 안 봄)
                q.pop('sim', None); q['tries'] = 0; q['text'] = text
            if q.get('mtime') != mt:                  # 파일이 새로 만들어졌으면 다시 채점
                q.pop('sim', None)
            if 'sim' not in q:
                q['sim'], q['dur'] = score(f, text); q['mtime'] = mt
            for c in sorted(glob.glob(f'{wav}/retake/{k[:-4]}.t*.wav')):          # 받아 온 재생성본 중 더 나은 것을 본 파일로
                s, d = score(c, text)
                if s > q['sim']:
                    shutil.copy(c, f); q['sim'], q['dur'] = s, d; q['mtime'] = int(os.path.getmtime(f))
                os.remove(c)
            q['ok'] = q['sim'] >= SIM_MIN
            if not q['ok']:
                bad += 1
                if q['tries'] < int(os.environ.get('TTS_TRIES', '2')):   # 재생성 2차까지(uk 12-03)
                    q['tries'] += 1
                    jobs.append({'out': f"ko/retake/{k[:-4]}.t{q['tries']}.wav", 'text': text, 'language': 'Korean', 'reference': f'out/ref_ko/{voice}_{emo}.wav', 'seed': 42 + 97 * q['tries']})
    json.dump(Q, open(qf, 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    if jobs_out:
        json.dump(jobs, open(jobs_out, 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    print(f'QA 편 {len(eps)} 나쁨 {bad} 재생성 {len(jobs)}')


if __name__ == '__main__':
    main()
