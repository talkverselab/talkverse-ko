#!/usr/bin/env python3
"""L0 「자주 쓰는 문장」 — data/l0/l0_ko.tsv(문장<TAB>영어 뜻, 하루 20문장 순서) → assets/data/sentences/ko_l0_sentences.json.
  python3 tools/l0/build_l0_ko.py                     # JSON 만들기(로마자는 tools/rd_ko.py)
  <kiwi python> tools/l0/build_l0_ko.py --cover ~/corpus_ko/kr/morph_counts.csv   # L0 학습 낱말(1~84위) 가운데 문장에 나온 낱말 수도 잰다
"""
import csv, json, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
from rd_ko import to_rd
rows = [l.rstrip('\n').split('\t') for l in open(os.path.join(ROOT, 'data/l0/l0_ko.tsv'), encoding='utf-8') if l.strip()]
assert all(len(r) == 2 for r in rows), [r for r in rows if len(r) != 2]
assert len({r[0] for r in rows}) == len(rows), '같은 문장이 두 번'
sents = [{'id': f's{i:03d}', 'ko': k, 'rd': to_rd(k), 'en': e} for i, (k, e) in enumerate(rows, 1)]
out = {'_meta': 'L0 자주 쓰는 문장(한국어) — 화자가 정말 많이 쓰는 문장, 하루 20문장·누적 복습. Claude 초안을 스스로 한 번 훑은 판(2026-12-02, 사용자 「리뷰없이 바로 게시」). 원고 data/l0/l0_ko.tsv, 만들기 tools/l0/build_l0_ko.py.',
       'perDay': 20, 'sets': [{'id': 'l0', 'title': '자주 쓰는 문장', 'sentences': sents}]}
os.makedirs(os.path.join(ROOT, 'assets/data/sentences'), exist_ok=True)
json.dump(out, open(os.path.join(ROOT, 'assets/data/sentences/ko_l0_sentences.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(len(sents), '문장')
if '--cover' in sys.argv:
    from kiwipiepy import Kiwi
    VERB = ('VV', 'VA', 'VX', 'VCP', 'VCN', 'XSV', 'XSA')
    keep = [r for r in csv.DictReader(open(sys.argv[sys.argv.index('--cover') + 1], encoding='utf-8')) if r['pos'] != 'NNP' and int(r['works']) >= 5][:84]
    kiwi = Kiwi(); seen = set()
    for s in sents:
        for k in kiwi.tokenize(s['ko']):
            tag = k.tag.split('-')[0]
            if re.search(r'[가-힣ㄱ-ㅎㅏ-ㅣ]', k.form): seen.add(k.form + '다' if tag in VERB else k.form)
    miss = [r['word'] for r in keep if r['word'] not in seen]
    print(f'L0 낱말 {len(keep) - len(miss)}/{len(keep)}', '빠진 것:', miss)
