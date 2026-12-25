import 'package:flutter_test/flutter_test.dart';
import 'package:lg_magic_remote/controllers/remote_controller.dart';
import 'package:lg_magic_remote/main.dart';
import 'package:lg_magic_remote/widgets/lg_brand_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Redesigned obsidian-violet LG remote renders with LG logo, animations, trackpad trail, and zero overflow on 360px',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final RemoteController controller = RemoteController();
    addTearDown(controller.dispose);
    controller.enableDemoMode(silent: true);

    await tester.pumpWidget(
      LgMagicRemoteApp(controller: controller, autoInit: false),
    );
    // Advance entry choreography past 650ms (aurora repeats continuously)
    await tester.pump(const Duration(milliseconds: 700));

    // Vector LG logo, status bar & core LG remote elements
    expect(find.byType(LgLogoMark), findsWidgets);
    expect(find.text('وضع التجربة (معاينة)'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);
    expect(find.text('VOL'), findsOneWidget);
    expect(find.text('CH'), findsOneWidget);
    expect(find.text('NETFLIX'), findsOneWidget);
    expect(find.text('SHAHID'), findsOneWidget);

    // Switch to trackpad (mouse pad)
    await tester.tap(find.text('ماوس باد'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('ماوس باد LG'), findsOneWidget);

    // Drag inside trackpad to move demo cursor & emit comet trail without errors
    await tester.drag(find.text('ماوس باد LG'), const Offset(40, -25));
    await tester.pump(const Duration(milliseconds: 120));
    expect(controller.demoCursorX, greaterThan(0.5));

    // Switch to number pad
    await tester.tap(find.text('123'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('5'), findsOneWidget);
    expect(find.text('LIST'), findsOneWidget);

    // Volume & mute state updates immediately in demo mode
    expect(find.text('18'), findsOneWidget);
    await tester.ensureVisible(find.byIcon(Icons.add_rounded));
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('19'), findsOneWidget);

    await tester.ensureVisible(find.byIcon(Icons.volume_up_rounded));
    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('MUTE'), findsOneWidget);

    // Flush delayed timers cleanly
    await tester.pump(const Duration(seconds: 3));
  });
}
