// Host side of `flutter drive` for integration tests that report data
// (perf/search_scroll_test.dart): writes what the test reports to
// build/integration_response_data.json.
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver();
