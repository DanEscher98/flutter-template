import 'package:flutter_template/core/constants.dart';
import 'package:flutter_template/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App renders home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const App());

    expect(find.text(AppConstants.appName), findsWidgets);
  });
}
