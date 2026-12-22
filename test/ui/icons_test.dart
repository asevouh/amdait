import 'package:amdait/domain/task.dart';
import 'package:amdait/ui/icons/icon_catalog.dart';
import 'package:amdait/ui/icons/task_icon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the native side receives every icon and the default of each kind', () {
    final codePoints = iconCodePoints();
    for (final kind in TaskKind.values) {
      expect(
        codePoints['default:${kind.name}'],
        taskIcon(kind, null).codePoint,
      );
    }
    for (final entry in iconCatalog.values.expand((icons) => icons)) {
      expect(codePoints[entry.key], entry.icon.codePoint);
    }
  });
}
