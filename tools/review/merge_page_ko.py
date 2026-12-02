#!/usr/bin/env python3
"""「한국어 절벽구간과 진행률」 한 페이지로 합친다(uk 공지 12-02 「아티팩트는 언어마다 한 개」).
  python3 tools/review/merge_page_ko.py <progress.html> <ko-cliff.html> <출력.html>
차례: ① 레벨의 뜻과 회화 목표 ② 레벨별 낱말 목표 ③ 절벽구간 표·끊는 법(제외 낱말 표 포함) ④ 그래프 ⑤ 낱말 목록. words.json 은 절벽구간 페이지 것을 같이 올린다."""
import re, sys
P = open(sys.argv[1], encoding='utf-8').read(); C = open(sys.argv[2], encoding='utf-8').read()
secs = lambda h: re.findall(r'<section>.*?</section>', h, re.S)
ps, cs = [x for x in secs(P) if '회화별 절벽구간 낱말 커버율</h2>' not in x], secs(C)   # 편별 커버율은 페이지에서 뺀다(사용자 12-02, 분류표 data/review/cliff_classify_ko.csv 는 남김)
pick = lambda key: next(x for x in cs if key in x.split('</h2>')[0])
cstyle = re.search(r'<style>(.*?)</style>', C, re.S).group(1); pstyle = re.search(r'<style>(.*?)</style>', P, re.S).group(1)
extra = pstyle[pstyle.index('.mt{'):]
intro = re.search(r'<header>.*?<p class="mut">(.*?)</p></header>', P, re.S).group(1)
cintro = re.search(r'<header>.*?<p class="mut">(.*?)</p></header>', C, re.S).group(1)
script = re.search(r'<script>.*?</script>', C, re.S).group(0)
body = ps + [pick('확정안').replace('확정안 — ', '절벽구간 — '), f'<section><h2>빈도표를 만든 방법</h2><p class="mut">{cintro}</p></section>', pick('가르치지 않을 낱말'),
             pick('L0 포함'), pick('L0 제외'), pick('L0 · L1 제외'), pick('L2 뒤'), pick('구간별 낱말')]
page = ('<title>한국어 절벽구간과 진행률</title>\n<meta name="claude:viewport-fit-sides" content="cover">\n'
        '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Noto+Sans+KR:wght@400;500;700;900&display=swap">\n'
        f'<style>{cstyle}{extra}</style>\n<main>\n<header><h1>한국어 절벽구간과 진행률</h1>\n<p class="mut">{intro}</p></header>\n' + '\n'.join(body) + '\n</main>\n' + script)
open(sys.argv[3], 'w', encoding='utf-8').write(page); print(len(page), len(body))
