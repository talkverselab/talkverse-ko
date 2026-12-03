/// 화면 표기 — 단계·구간 이름은 Level 약자 L(사용자 2026-11-29·12-01, ~/talkverse/VI_STANDARD.md §1·§2).
/// 내부 키(`R1`, 편 id `r1_…`, 경로 `dialogues/R1/`, 열람 기록 page id)는 그대로 두고 화면 글자만 바꾼다.
library;

final _r = RegExp(r'^R(\d)$');

/// 절벽 구간: R1~R5 → L0·L0·L1·L2·L3. 옛 L0A·L0B 는 L0 하나로 합침(사용자 12-03, uk 공지 4ce197d8) — 내부 키 R1·R2 는 그대로.
const kCliffNames = ['L0', 'L0', 'L1', 'L2', 'L3'];
String cliffLabel(String region) {
  final m = _r.firstMatch(region);
  if (m == null) return region;
  final i = int.parse(m.group(1)!) - 1;
  return i >= 0 && i < kCliffNames.length ? kCliffNames[i] : region;
}

/// 회화 단계: L1~L4 네 단계뿐 — R1~R4 → L1~L4. 왕초보(R0)는 초보(R1)와 같은 커리큘럼 1단계라 L1 로 보인다.
String dialogueLevelLabel(String region) {
  final m = _r.firstMatch(region);
  return m == null ? region : 'L${int.parse(m.group(1)!).clamp(1, 4)}';
}

/// 언어감각 급: 화면 이름은 S1~S10(세션). 내부 id·page id·영상 주소는 `L<n>` 그대로.
String senseLabel(String id) => id.replaceFirst(RegExp(r'^L(?=\d)'), 'S');
