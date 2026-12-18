import 'package:flutter_test/flutter_test.dart';
import 'package:ghosst/services/distribution.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('download store is disabled in direct builds', () {
    Distribution.setPlayForTesting(false);
    expect(Distribution.showsDownloadStore, isFalse);
    Distribution.setPlayForTesting(true);
  });

  test('download store is disabled in Play builds', () {
    Distribution.setPlayForTesting(true);
    expect(Distribution.showsDownloadStore, isFalse);
  });
}
