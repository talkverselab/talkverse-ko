#!/usr/bin/env python3
"""젬마 변형 검토(uk 공지 12-03 ③). 기계 거르기 + Claude 손 검토 결과를 합쳐 data/newdlg/reviewed/<id>.json 에 저장.
  python3 tools/newdlg/review.py show <id…>   — 기계 거르기 뒤 남은 변형을 번호와 함께 보여 줌(손 검토용)
  python3 tools/newdlg/review.py save         — para/*.json 전부 + data/newdlg/manual.tsv(손 검토: id<TAB>줄<TAB>변형번호(1|2)<TAB>drop|fix<TAB>이유 또는 고친 문장)로 reviewed/ 를 다시 만듦
기계 거르기: 한글 아닌 글자(한자·영문·가나), 원문과 같음, 두 변형이 같음, 길이 0.4~2배 밖, 높임(요/니다)과 반말이 원문과 다름."""
import csv, glob, json, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, 'data/newdlg'); RV = os.path.join(D, 'reviewed'); os.makedirs(RV, exist_ok=True)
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
    p = os.path.join(D, 'manual.tsv')
    if os.path.exists(p):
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
    M = manual(); tot = dict(ok=0, auto=0, man=0, fix=0)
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
            lines.append({'num': t['num'], 'speaker': t['speaker'], 'ko': t['ko'], 'en': t['en'], 'alt': ok, 'dropped': bad})
        json.dump({'id': p['id'], 'level': e['level'], 'title': e['title'], 'para_model': p['model'], 'reviewed_by': 'claude', 'lines': lines},
                  open(os.path.join(RV, p['id'] + '.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(f"편 {len(glob.glob(os.path.join(RV, '*.json')))} · 통과 {tot['ok']} · 고쳐서 통과 {tot['fix']} · 버림 기계 {tot['auto']} + 손 {tot['man']}")
