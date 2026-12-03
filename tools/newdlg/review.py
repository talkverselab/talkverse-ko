#!/usr/bin/env python3
"""젬마 변형 검토(uk 공지 12-03 ③). 기계 거르기 + Claude 손 검토 결과를 합쳐 data/newdlg/reviewed/<id>.json 에 저장.
  python3 tools/newdlg/review.py show <id…>   — 기계 거르기 뒤 남은 변형을 번호와 함께 보여 줌(손 검토용)
  python3 tools/newdlg/review.py save         — para/*.json 전부 + data/newdlg/manual*.tsv(손 검토: id<TAB>줄<TAB>변형번호(1|2)<TAB>drop|fix<TAB>이유 또는 고친 문장)로 reviewed/ 를 다시 만듦
본문(ko) = 통과한 젬마 변형 첫째. 레벨 밖 낱말·핵심 표현/구간 낱말이 빠진 변형은 버리지 않고 Claude 가 고쳐 확정(manual 변형번호 0 fix, 다시 젬마에 보내지 않음 — uk 0428ae1a B). 출처 from = 젬마 그대로 / 젬마를 Claude 가 고침 / 밑글(uk 정정 12-03 「문장은 젬마모델에서 나온걸 쓸걸(조금 수정 괜찮아)」), 통과 변형이 없으면 Claude 밑글을 두고 from=draft. en 은 밑글 영어(뜻이 같은 변형만 통과시키므로).
기계 거르기: 한글 아닌 글자(한자·영문·가나), 원문과 같음, 두 변형이 같음, 길이 0.4~2배 밖, 높임(요/니다)과 반말이 원문과 다름."""
import csv, glob, json, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, 'data/newdlg'); RV = os.path.join(D, 'reviewed'); os.makedirs(RV, exist_ok=True)
# 절벽구간 낱말(L1~L3 학습 낱말, uk 공지 3f9a82f5 ②): 본문을 고를 때 밑글의 구간 낱말을 더 많이 남긴 변형을 앞에 둔다. kiwi 가 있는 python 으로 돌릴 것.
try:
    from kiwipiepy import Kiwi; _k = Kiwi()
    _nw = json.load(open(os.path.join(ROOT, 'data/newdlg/band_base.json'), encoding='utf-8'))
    BAND = {w.split('/')[0] for l in ('L1', 'L2', 'L3') for w in _nw[l]['need']}
    VERB = ('VV', 'VA', 'VX', 'VCP', 'VCN', 'XSV', 'XSA')
    def btoks(t): return {k.form + '다' if k.tag.split('-')[0] in VERB else k.form for k in _k.tokenize(t.replace('{name}', ' '))} & BAND
except ImportError:
    btoks = lambda t: set()
norm = lambda s: re.sub(r'[\s.,!?~…·"\']', '', s)
def polite(s):
    s = re.sub(r'[\s.,!?~…"\']+$', '', s.replace('{name}', ''))
    return bool(re.search(r'(요|니다|니까|세요|십시오|죠)$', s))
def auto(src, alts):
    if isinstance(alts, str): alts = [alts]
    out = []; seen = {norm(src)}
    for a in alts[:2]:
        a = (a or '').strip(); why = ''
        if re.search(r'[A-Za-z぀-ヿ一-鿿]', a.replace('{name}', '')): why = '다른 글자'
        elif norm(a) in seen: why = '원문·다른 변형과 같음'
        elif not 0.4 <= len(norm(a)) / max(len(norm(src)), 1) <= 2: why = '길이'
        elif polite(a) != polite(src): why = '높임 바뀜'
        seen.add(norm(a)); out.append((a, why))
    return out
def manual():
    m = {}
    for p in sorted(glob.glob(os.path.join(D, 'manual*.tsv'))):
        for r in csv.reader(open(p, encoding='utf-8'), delimiter='\t'):
            if r and not r[0].startswith('#'): m[(r[0], int(r[1]), int(r[2]))] = (r[3], r[4] if len(r) > 4 else '')
    return m
if sys.argv[1] == 'show':
    for i in sys.argv[2:]:
        p = json.load(open(os.path.join(D, 'para', i + '.json'), encoding='utf-8')); print('##', i)
        for l in p['lines']:
            r = auto(l['src'], l.get('alt', []))
            print(f"{l['num']} {l['src']}")
            for k, (a, why) in enumerate(r, 1): print(f"   {k}{'✗' + why if why else ' '} {a}")
else:
    M = manual(); tot = dict(ok=0, auto=0, man=0, fix=0, draft=0)
    for pp in sorted(glob.glob(os.path.join(D, 'para', '*.json'))):
        p = json.load(open(pp, encoding='utf-8')); e = json.load(open(glob.glob(os.path.join(D, 'L*', p['id'] + '.json'))[0], encoding='utf-8'))
        lines = []
        for l, t in zip(p['lines'], e['turns']):
            ok, bad = [], []
            for k, (a, why) in enumerate(auto(t['ko'], l.get('alt', [])), 1):
                act = M.get((p['id'], t['num'], k))
                if why: bad.append({'alt': a, 'why': why}); tot['auto'] += 1
                elif act and act[0] == 'drop': bad.append({'alt': a, 'why': act[1]}); tot['man'] += 1
                elif act and act[0] == 'fix': ok.append(act[1]); bad.append({'alt': a, 'why': '고침'}); tot['fix'] += 1
                else: ok.append(a); tot['ok'] += 1
            fin = M.get((p['id'], t['num'], 0))   # 변형번호 0 + fix = 본문 문장을 직접 고침
            keys = [norm(k['expr']) for k in e.get('key', []) if norm(k['expr']) in norm(t['ko'])]
            bw = btoks(t['ko'])
            if ok: ok.sort(key=lambda a: (-sum(k in norm(a) for k in keys), -len(btoks(a) & bw)))   # 핵심 표현 → 구간 낱말을 많이 지킨 변형을 본문으로
            final = fin[1] if fin and fin[0] == 'fix' else (ok[0] if ok else t['ko'])
            lines.append({'num': t['num'], 'speaker': t['speaker'], 'ko': final, 'from': '젬마를 Claude 가 고침' if fin and fin[0] == 'fix' else ('젬마 그대로' if ok else '밑글'), 'en': t['en'],
                          'draft': t['ko'], 'alt': ok[1:], 'dropped': bad})
            tot['draft'] += 0 if ok else 1
        body = norm(' '.join(x['ko'] for x in lines)); key = [dict(k, in_text=norm(k['expr']) in body) for k in e.get('key', [])]
        lost = [k['expr'] for k in key if not k['in_text'] and norm(k['expr']) in norm(' '.join(t['ko'] for t in e['turns']))]
        if lost: print('핵심 표현 빠짐', p['id'], lost)
        json.dump({'id': p['id'], 'level': e['level'], 'title': e['title'], 'scene': e['scene'], 'register': e['register'], 'speakers': e['speakers'],
                   'key': key, 'dictation': e.get('dictation', []), 'para_model': p['model'], 'reviewed_by': 'claude', 'lines': lines},
                  open(os.path.join(RV, p['id'] + '.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    # 젬마를 거치지 않은 편(사용자 12-03 「젬마를 돌리지 말고 우리걸로 그냥 써」, uk 04695661): Claude 밑글이 곧 본문.
    # 한 번 더 읽어 어색한 줄만 manual*.tsv 에 `id 줄 0 fix 고친 문장` 으로 고친다. 변형 받기·고르기 없음.
    done = {os.path.basename(x)[:-5] for x in glob.glob(os.path.join(D, 'para', '*.json'))}
    for ep in sorted(glob.glob(os.path.join(D, 'L*', '*.json'))):
        e = json.load(open(ep, encoding='utf-8'))
        if e['id'] in done: continue
        lines = []
        for t in e['turns']:
            fin = M.get((e['id'], t['num'], 0)); fx = fin and fin[0] == 'fix'
            lines.append({'num': t['num'], 'speaker': t['speaker'], 'ko': fin[1] if fx else t['ko'], 'from': '밑글을 Claude 가 고침' if fx else '밑글',
                          'en': t['en'], 'draft': t['ko'], 'alt': [], 'dropped': []})
            tot['fix' if fx else 'draft'] += 1
        body = norm(' '.join(x['ko'] for x in lines)); key = [dict(k, in_text=norm(k['expr']) in body) for k in e.get('key', [])]
        lost = [k['expr'] for k in key if not k['in_text'] and norm(k['expr']) in norm(' '.join(t['ko'] for t in e['turns']))]
        if lost: print('핵심 표현 빠짐', e['id'], lost)
        json.dump({'id': e['id'], 'level': e['level'], 'title': e['title'], 'scene': e['scene'], 'register': e['register'], 'speakers': e['speakers'],
                   'key': key, 'dictation': e.get('dictation', []), 'para_model': None, 'reviewed_by': 'claude', 'lines': lines},
                  open(os.path.join(RV, e['id'] + '.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(f"밑글 그대로 둔 줄 {tot['draft']}"); print(f"편 {len(glob.glob(os.path.join(RV, '*.json')))} · 통과 {tot['ok']} · 고쳐서 통과 {tot['fix']} · 버림 기계 {tot['auto']} + 손 {tot['man']}")
