#!/usr/bin/env python3
"""새 회화 원고(data/newdlg/src/*.txt) → 편 JSON(data/newdlg/<레벨>/<id>.json).
원고 형식: 편마다
  @ id | 레벨 | 제목 | 장면 | 목적(영어) | 말투 polite/casual | A=역할, B=역할
  A: 한국어 / English          (대사 줄)
  * 표현 / 쉬운 한국어 뜻풀이 / English   (핵심 표현)
  # 받아쓰기 번호,번호
빈 줄로 편을 나눈다."""
import glob, json, os, re
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for src in sorted(glob.glob(os.path.join(ROOT, 'data/newdlg/src/*.txt'))):
    for blk in re.split(r'\n\s*\n', open(src, encoding='utf-8').read().strip()):
        L = [x.strip() for x in blk.strip().split('\n') if x.strip()]
        h = [x.strip() for x in L[0][1:].split('|')]
        e = {'id': h[0], 'level': h[1], 'title': h[2], 'scene': h[3], 'goal': h[4], 'register': h[5],
             'speakers': dict(x.strip().split('=', 1) for x in h[6].split(',')), 'by': 'claude 2026-12-03', 'turns': [], 'key': [], 'dictation': []}
        for x in L[1:]:
            if x.startswith('*'): k = [y.strip() for y in x[1:].split('/')]; e['key'].append({'expr': k[0], 'ko': k[1], 'en': k[2]})
            elif x.startswith('#'): e['dictation'] = [int(n) for n in x[1:].split(',')]
            else:
                m = re.match(r'([AB]):\s*(.+?)\s+/\s+(.+)$', x); assert m, (h[0], x)
                e['turns'].append({'num': len(e['turns']) + 1, 'speaker': m[1], 'ko': m[2], 'en': m[3]})
        os.makedirs(os.path.join(ROOT, 'data/newdlg', e['level']), exist_ok=True)
        json.dump(e, open(os.path.join(ROOT, 'data/newdlg', e['level'], e['id'] + '.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(len(glob.glob(os.path.join(ROOT, 'data/newdlg/L*/*.json'))), '편')
