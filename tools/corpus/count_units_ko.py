#!/usr/bin/env python3
"""한국어 대사 빈도를 두 단위로 센다(2026-12-01). 말뭉치 읽기 규칙은 cliff_ko.py 와 같다.

  <kiwi python> tools/corpus/count_units_ko.py <말뭉치.zip> <출력 폴더> --only <작품 번호 목록>

- morph_counts.csv : 형태소 단위(지금 앱 방식) — 조사·어미도 한 토큰, 용언은 기본형.
- word_counts.csv  : 낱말 단위 — 띄어 쓴 어절에서 조사·어미·접미사·「이다」를 떼고 남는 낱말의 기본형만 센다.
                     명사·어근 + 하다/되다/스럽다… 는 한 낱말(공부하다·깨끗하다)로 묶는다.
열: word,pos,freq,works(그 낱말이 나온 작품 수 — 한 작품에만 몰린 이름·오타를 가려내는 데 쓴다).
"""
import csv, gzip, re, sys, time, zipfile
from collections import Counter, defaultdict
from kiwipiepy import Kiwi

src, out = sys.argv[1], sys.argv[2]
only = set(open(sys.argv[sys.argv.index('--only') + 1]).read().split())
VERB = ('VV', 'VA', 'VX', 'VCP', 'VCN', 'XSV', 'XSA')
DROP = ('SF', 'SP', 'SS', 'SSO', 'SSC', 'SE', 'SO', 'SW', 'SN', 'SL', 'SH', 'SB', 'W_URL', 'W_EMAIL', 'W_HASHTAG', 'W_MENTION', 'W_SERIAL', 'W_EMOJI', 'UN')
CONTENT = ('NNG', 'NNB', 'NP', 'NR', 'NNP', 'VV', 'VA', 'VX', 'VCN', 'MM', 'MAG', 'MAJ', 'IC', 'XR')
TAG_RE = re.compile(r'<[^>]+>')
SDH = re.compile(r'^(음악|숨소리|웃음|웃음소리|신음|비명|한숨|박수|노크|초인종|벨소리|전화벨|발소리|문소리|흐느낌|울음|기침|탄성|함성|환호|효과음|노래|노랫소리)+[\s.…!]*$')
HAN = re.compile(r'[가-힣ㄱ-ㅎㅏ-ㅣ]')


def docs(zf):
    seen = set()
    for name in zf.namelist():
        if not name.endswith('.xml'): continue
        key = name.rsplit('/', 1)[0]
        work = re.match(r'\d+', key.rsplit('/', 1)[1]).group(0).lstrip('0')
        if work not in only or key in seen: continue
        seen.add(key)
        text = zf.read(name).decode('utf-8', 'ignore')
        lines = [TAG_RE.sub(' ', l) for l in re.findall(r'<s\b[^>]*>(.*?)</s>', text, re.S)] or [TAG_RE.sub(' ', text)]
        lines = [re.sub(r'\([^)]*\)|\[[^\]]*\]|（[^）]*）|♪[^♪]*♪?|^\s*-\s*', ' ', l) for l in lines]
        yield work, [l for l in (re.sub(r'\s+', ' ', x).strip() for x in lines) if l and not SDH.match(l)]


def words_of(toks):
    """한 줄의 형태소 → 낱말 단위 (낱말, 품사) 목록."""
    o = []; i = 0
    while i < len(toks):
        t = toks[i]; tag = t.tag.split('-')[0]
        if tag in DROP or not HAN.search(t.form) or tag not in CONTENT:
            i += 1; continue
        nx = toks[i + 1] if i + 1 < len(toks) else None
        if tag in ('NNG', 'XR') and nx is not None and nx.tag.split('-')[0] in ('XSV', 'XSA') and nx.start == t.start + t.len:
            o.append((t.form + nx.form + '다', 'VV' if nx.tag.startswith('XSV') else 'VA')); i += 2; continue
        o.append((t.form + '다' if tag in VERB else t.form, tag)); i += 1
    return o


kiwi = Kiwi(num_workers=6)
M, W = Counter(), Counter(); mp, wp = {}, {}; mw, ww = defaultdict(set), defaultdict(set); n = 0; t0 = time.time()
with zipfile.ZipFile(src) as zf:
    for work, lines in docs(zf):
        n += 1
        for toks in kiwi.tokenize(lines):
            for t in toks:
                tag = t.tag.split('-')[0]
                if tag in DROP or not HAN.search(t.form): continue
                w = t.form + '다' if tag in VERB else t.form
                M[w] += 1; mp.setdefault(w, tag); mw[w].add(work)
            for w, tag in words_of(toks):
                W[w] += 1; wp.setdefault(w, tag); ww[w].add(work)
        if n % 500 == 0: print(n, f'{time.time()-t0:.0f}s', flush=True)
for name, C, P, K in (('morph', M, mp, mw), ('word', W, wp, ww)):
    with open(f'{out}/{name}_counts.csv', 'w', encoding='utf-8', newline='') as fo:
        wr = csv.writer(fo); wr.writerow(['word', 'pos', 'freq', 'works'])
        wr.writerows((w, P[w], c, len(K[w])) for w, c in C.most_common())
    print(name, sum(C.values()), len(C))
print('works', len({x for s in mw.values() for x in s}), 'docs', n)
