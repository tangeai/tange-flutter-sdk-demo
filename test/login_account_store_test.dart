import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tange_ads_example/app/login_account_store.dart';
import 'package:tange_ads_example/app_configuration.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
      'account hints are isolated by environment and app identity, not EP domain',
      () async {
    final test = DemoAppConfiguration.preset(DemoApiEnvironment.test);
    final production =
        DemoAppConfiguration.preset(DemoApiEnvironment.production);
    await LoginAccountStore.save(
        test,
        const RememberedLoginAccount(
            username: 'test@example.com', areaCode: '86'));
    expect(await LoginAccountStore.read(production), isNull);
    expect(
        await LoginAccountStore.read(DemoAppConfiguration(
            environment: test.environment,
            appId: 'another-app',
            packageName: test.packageName)),
        isNull);
    expect(
        await LoginAccountStore.read(DemoAppConfiguration(
            environment: test.environment,
            appId: test.appId,
            packageName: 'another.package')),
        isNull);
    await LoginAccountStore.save(
        production,
        const RememberedLoginAccount(
            username: 'production@example.com', areaCode: '44'));
    expect(
        (await LoginAccountStore.read(
                test.withOpenApiHost('https://ep.example')))
            ?.username,
        'test@example.com');
    expect((await LoginAccountStore.read(production))?.username,
        'production@example.com');
  });

  test('broken account hints are ignored without blocking the login page',
      () async {
    final config = DemoAppConfiguration.preset(DemoApiEnvironment.test);
    await LoginAccountStore.save(
        config,
        const RememberedLoginAccount(
            username: 'test@example.com', areaCode: '86'));
    final preferences = await SharedPreferences.getInstance();
    final key = preferences.getKeys().single;
    for (final value in [
      'not-json',
      '[]',
      '{"username":"name","areaCode":"bad"}'
    ]) {
      await preferences.setString(key, value);
      expect(await LoginAccountStore.read(config), isNull);
    }
    await preferences.setInt(key, 1);
    expect(await LoginAccountStore.read(config), isNull);
  });
}
