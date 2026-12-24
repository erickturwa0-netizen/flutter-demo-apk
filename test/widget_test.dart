import 'package:flutter_test/flutter_test.dart';
import 'package:etuza_network_scanner/main.dart';

void main() {
  testWidgets('shows scanner tabs', (tester) async {
    await tester.pumpWidget(const EtuzaScannerApp());
    expect(find.text('ETUZA NETWORK SCANNER'), findsOneWidget);
    expect(find.text('Scanner'), findsOneWidget);
    expect(find.text('Profiles'), findsOneWidget);
  });
}
