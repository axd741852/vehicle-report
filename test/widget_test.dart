import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vehicle_report/main.dart';

void main() {
  testWidgets('form loads with defaults and adds a row', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const VehicleReportApp());
    await tester.pumpAndSettle();

    expect(find.text('車單數'), findsOneWidget);
    expect(find.text('合計'), findsOneWidget);
    expect(find.text('儲存'), findsOneWidget);
    expect(find.text('貨車'), findsOneWidget);

    await tester.tap(find.text('新增一列'));
    await tester.pumpAndSettle();
    // Default 12 rows + 1 new row; 13th row number appears.
    expect(find.text('13'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    await tester.pump(const Duration(milliseconds: 500));
    expect(prefs.getString('vehicle_form.data'), isNotNull);
  });
}
