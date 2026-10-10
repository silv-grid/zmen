import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/services/firebase_status.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ensureInitialised never throws and stays not ready without a backend',
    () async {
      await FirebaseStatus.ensureInitialised();
      expect(FirebaseStatus.isReady, isFalse);
    },
  );
}
