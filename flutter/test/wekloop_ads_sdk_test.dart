import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wekloop_ads_sdk/wekloop_ads_sdk.dart';

void main() {
  setUp(() {
    WekLoopAdsSdk.resetForTesting();
  });

  tearDown(() {
    WekLoopAdsSdk.resetForTesting();
  });

  test('isInitialized tracks state and initialize rejects blank apiKey', () {
    expect(WekLoopAdsSdk.isInitialized, isFalse);

    expect(
      () => WekLoopAdsSdk.initialize(apiKey: '   '),
      throwsArgumentError,
    );
    expect(WekLoopAdsSdk.isInitialized, isFalse);

    WekLoopAdsSdk.initialize(apiKey: 'wk_pub_test_123');
    expect(WekLoopAdsSdk.isInitialized, isTrue);
  });

  testWidgets(
    'WekLoopAdSlot waits when mounted before initialize() and falls back after 5s if never initialized',
    (tester) async {
      var noFillCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WekLoopAdSlot(
              adUnitId: 'wk_unit_test_banner',
              onNoFill: () => noFillCount += 1,
            ),
          ),
        ),
      );

      // Frame 1: still waiting for initialize(), must not fire onNoFill yet.
      await tester.pump();
      expect(noFillCount, 0);

      // If never initialized, falls back cleanly after 5 seconds.
      await tester.pump(const Duration(seconds: 6));
      expect(noFillCount, 1);
    },
  );

  testWidgets(
    'WekLoopAdSlot triggers load cleanly when initialize() completes after mount',
    (tester) async {
      var noFillCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WekLoopAdSlot(
              adUnitId: 'wk_unit_test_banner',
              onNoFill: () => noFillCount += 1,
            ),
          ),
        ),
      );

      await tester.pump();
      expect(noFillCount, 0);

      // Initialize after widget mount — slot cancels wait timer and attempts load.
      await tester.runAsync(() async {
        WekLoopAdsSdk.initialize(apiKey: 'wk_pub_test_123');
      });
      await tester.pump();

      // In test environment HTTP returns 400/no-fill immediately without waiting 5s.
      await tester.pump(const Duration(milliseconds: 200));
      expect(WekLoopAdsSdk.isInitialized, isTrue);
    },
  );
}
