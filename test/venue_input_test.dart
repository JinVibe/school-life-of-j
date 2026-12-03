import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:school_life/features/projects/data/venue_search_repository.dart';
import 'package:school_life/features/projects/ui/venue_input.dart';

void main() {
  testWidgets('후보를 누르면 입력칸에 약어가 채워지고 목록이 닫힌다', (tester) async {
    final controller = TextEditingController();
    // OpenAlex 대신 빈 결과를 돌려주는 가짜 서버.
    final fake = MockClient((_) async => http.Response('{"results": []}', 200));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          venueSearchRepositoryProvider.overrideWithValue(
            VenueSearchRepository(fake),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ListView(children: [VenueInput(controller: controller)]),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'ui');
    await tester.pump();
    expect(find.text('UIST'), findsOneWidget);

    // 웹 터치/마우스는 입력칸 바깥을 누르면 포커스를 푼다 → 그래도 선택돼야 한다.
    // 실제 기기처럼 누름과 뗌 사이에 프레임이 지나가게 한다.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('UIST')),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.text, 'UIST');
    expect(find.text('IUI'), findsNothing);
  });
}
