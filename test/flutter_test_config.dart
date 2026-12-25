import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/services/script_sync.dart';

/// 원고 상태(ScriptSync.init)는 한 번만 읽어 모두가 함께 기다린다 — 화면 시험의 가짜 시간 안에서 처음 읽기 시작하면
/// 그 시험이 끝난 뒤 다음 시험이 끝나지 않는 읽기를 기다리므로, 시험 전에 미리 읽어 둔다.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await ScriptSync.instance.init();
  });
  await testMain();
}
