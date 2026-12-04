import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/shared/widgets/stepper_animated.dart';

const _steps = [
  StepData(title: 'Chờ xác nhận', icon: Icons.receipt_long, description: 'Mô tả 1'),
  StepData(title: 'Đã xác nhận', icon: Icons.thumb_up, description: 'Mô tả 2'),
  StepData(title: 'Sẵn sàng giao', icon: Icons.inventory, description: 'Mô tả 3'),
  StepData(title: 'Đang giao', icon: Icons.local_shipping, description: 'Mô tả 4'),
  StepData(title: 'Đã giao', icon: Icons.home, description: 'Mô tả 5'),
];

const _pulse = ValueKey('stepper-pulse');
const _marker = ValueKey('stepper-marker');

Widget _app(int index, {bool reduceMotion = false}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Scaffold(body: StepperAnimated(steps: _steps, activeIndex: index)),
    ),
  ),
);

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.views.first;
    view.physicalSize = const Size(320, 640);
    view.devicePixelRatio = 1;
  });

  testWidgets('animates to the new step when the index changes', (tester) async {
    await tester.pumpWidget(_app(0));
    final from = tester.getCenter(find.byKey(_marker)).dx;
    expect(find.byKey(_pulse), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);

    await tester.pumpWidget(_app(2));
    await tester.pump(const Duration(milliseconds: 100));
    final midway = tester.getCenter(find.byKey(_marker)).dx;
    await tester.pump(const Duration(seconds: 1));
    final to = tester.getCenter(find.byKey(_marker)).dx;

    expect(midway, greaterThan(from));
    expect(midway, isNot(to));
    expect(find.byIcon(Icons.check), findsNWidgets(2));
    expect(find.text('Mô tả 3'), findsOneWidget);
    expect(find.text('Mô tả 1'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all done: no pulse, every step ticked', (tester) async {
    await tester.pumpWidget(_app(_steps.length));
    await tester.pumpAndSettle();

    expect(find.byKey(_pulse), findsNothing);
    expect(find.byIcon(Icons.check), findsNWidgets(_steps.length));
  });

  testWidgets('reduce motion: instant and nothing keeps animating', (tester) async {
    await tester.pumpWidget(_app(0, reduceMotion: true));
    await tester.pumpWidget(_app(3, reduceMotion: true));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(_pulse), findsNothing);
    expect(find.text('Mô tả 4'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
