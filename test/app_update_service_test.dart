import 'package:flutter_test/flutter_test.dart';
import 'package:pos_2l/services/app_update_service.dart';

void main() {
  test('compares stable release versions numerically', () {
    expect(compareReleaseVersions('v1.10.0', '1.9.9'), greaterThan(0));
    expect(compareReleaseVersions('v2.0.0', '1.99.99'), greaterThan(0));
    expect(compareReleaseVersions('v1.0.0', '1.0.1'), lessThan(0));
    expect(compareReleaseVersions('v1.0.0', '1.0.0+1'), 0);
  });

  test('rejects unsupported release tags', () {
    expect(
        () => compareReleaseVersions('latest', '1.0.0'), throwsFormatException);
    expect(() => compareReleaseVersions('v1.1.0-beta', '1.0.0'),
        throwsFormatException);
  });
}
