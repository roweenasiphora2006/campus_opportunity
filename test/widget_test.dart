import 'package:flutter_test/flutter_test.dart';
import 'package:campus_opportunities/app/app.dart';

void main() {
  testWidgets('Campus Opportunities app builds', (WidgetTester tester) async {
    await tester.pumpWidget(const CampusOpportunitiesApp());

    expect(find.byType(CampusOpportunitiesApp), findsOneWidget);
  });
}
