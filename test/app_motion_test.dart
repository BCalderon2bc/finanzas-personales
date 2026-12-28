import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lib/core/appearance.dart';
import '../lib/widgets/app_motion.dart';

Widget harness(Widget child, {bool reduced = false}) => MaterialApp(
  builder: (context, route) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
    child: route!,
  ),
  home: Scaffold(body: child),
);

class Probe extends StatefulWidget {
  const Probe({super.key, required this.onMount});
  final VoidCallback onMount;
  @override
  State<Probe> createState() => _ProbeState();
}

class _ProbeState extends State<Probe> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => const Text('Contenido');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    final a = AppearanceController.instance;
    a.motion = true;
    a.theme = 'slate';
    a.font = 'noto';
    a.scale = 1;
    a.compact = false;
  });
  testWidgets('Una entrada no remonta el contenido en cada reconstrucción', (
    tester,
  ) async {
    var mounts = 0;
    final revision = ValueNotifier<int>(0);
    await tester.pumpWidget(
      harness(
        ValueListenableBuilder<int>(
          valueListenable: revision,
          builder: (context, _, child) =>
              AppReveal(child: Probe(onMount: () => mounts++)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      revision.value++;
      await tester.pump();
    }
    expect(mounts, 1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    revision.dispose();
  });
  testWidgets(
    'Reducir movimiento elimina efectos añadidos y conserva la acción',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        harness(
          AppReveal(
            child: AppInteractiveSurface(
              child: TextButton(
                onPressed: () => taps++,
                child: const Text('Abrir'),
              ),
            ),
          ),
          reduced: true,
        ),
      );
      expect(
        find.descendant(
          of: find.byType(AppReveal),
          matching: find.byType(TweenAnimationBuilder<double>),
        ),
        findsNothing,
      );
      await tester.tap(find.text('Abrir'));
      expect(taps, 1);
    },
  );
  test(
    'La preferencia nueva conserva colores, fuente y escala anteriores',
    () async {
      SharedPreferences.setMockInitialValues({
        'appearance.v1': jsonEncode({
          'theme': 'petrol',
          'font': 'open',
          'scale': 1.1,
          'compact': true,
        }),
      });
      final appearance = AppearanceController.instance;
      await appearance.load();
      expect(appearance.motion, isTrue);
      await appearance.update(motion: false);
      expect(appearance.theme, 'petrol');
      expect(appearance.font, 'open');
      expect(appearance.scale, 1.1);
      expect(appearance.compact, isTrue);
      final stored =
          jsonDecode(
                (await SharedPreferences.getInstance()).getString(
                  'appearance.v1',
                )!,
              )
              as Map;
      expect(stored['motion'], isFalse);
      await appearance.reset();
      expect(appearance.motion, isTrue);
      expect(appearance.theme, 'slate');
    },
  );
}
