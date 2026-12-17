import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tange_ads/tange_ads.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native plugin is registered without requesting advertising',
      (tester) async {
    // Reading the capability goes through the registered plugin without starting ads.
    expect(await TangeAds.supportsEmbeddedSplash(), isA<bool>());
  });
}
