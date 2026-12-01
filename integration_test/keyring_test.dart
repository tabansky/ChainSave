import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('keyring stores, reads and deletes a 32-byte key', (tester) async {
    const storage = FlutterSecureStorage();
    const key = 'phase0.local_db_key';
    final value = List.generate(
      32,
      (i) => i.toRadixString(16).padLeft(2, '0'),
    ).join();

    await storage.write(key: key, value: value);
    expect(await storage.read(key: key), value);

    await storage.delete(key: key);
    expect(await storage.read(key: key), isNull);
  });
}
