import 'package:favourites/core/crypto/key_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Read-only after creation on purpose: the key name is the real app key and
  // deleting it would orphan an existing encrypted database.
  testWidgets('keyring stores one 32-byte hex key and reuses it',
      (tester) async {
    final manager = KeyManager(store: SecureStorageSecretStore());
    final first = await manager.localDbKeyHex();
    expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(await manager.localDbKeyHex(), first);
  });
}
