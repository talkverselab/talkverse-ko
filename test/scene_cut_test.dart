import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/drama/scene_art.dart';
import 'package:k_universe/services/content_sync.dart';

/// 그림이 대사보다 앞서 나오지 않게 컷을 줄 수에 고르게 나눈다(12-26).
void main() {
  List<int> cuts(int total, int count) => [for (var n = 1; n <= total; n++) SceneArt.cutNo(n, total, count)];

  test('컷 나누기 — 8·10·12·14줄, 4컷', () {
    expect(cuts(8, 4), [1, 1, 2, 2, 3, 3, 4, 4]);
    expect(cuts(10, 4), [1, 1, 1, 2, 2, 3, 3, 3, 4, 4]);
    expect(cuts(12, 4), [1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4]);
    expect(cuts(14, 4), [1, 1, 1, 1, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4]);
  });

  test('컷 수가 줄 수의 반이면 두 줄에 한 컷(지금 있는 편은 그대로)', () {
    for (var total = 1; total <= 40; total++) {
      expect(cuts(total, (total + 1) ~/ 2), [for (var n = 1; n <= total; n++) (n + 1) ~/ 2], reason: '$total줄');
    }
  });

  test('빠진 컷은 가장 가까운 컷, 그림이 없는 편은 null', () {
    final s = ContentSync.instance;
    final old = s.sceneIndex;
    addTearDown(() => s.sceneIndex = old);
    s.sceneIndex = {
      'a': {1: 'a1', 2: 'a2', 4: 'a4'},
    };
    String? at(int n) => SceneArt.instance.cut('a', n, total: 12)?.split('/').last;
    expect([at(1), at(4), at(7), at(12)], ['a1', 'a2', 'a2', 'a4']);
    expect(SceneArt.instance.cut('b', 1, total: 12), isNull);
  });
}
