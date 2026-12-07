import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tange_ads/tange_ads.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native plugin is registered without requesting advertising',
      (tester) async {
    final capabilities =
        await TangeAds.channel.invokeMapMethod<String, Object?>('capabilities');
    expect(capabilities?['fullscreenSplash'], true);
  });
}
