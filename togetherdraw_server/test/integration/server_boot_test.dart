import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  // Scaffold smoke test: verifies the Serverpod test harness can boot the
  // server and hand out an endpoints object. Real endpoint tests are added
  // alongside their endpoints.
  withServerpod('Given a freshly scaffolded server', (
    sessionBuilder,
    endpoints,
  ) {
    test('when the test server starts then endpoints are available', () async {
      expect(endpoints, isNotNull);
    });
  });
}
