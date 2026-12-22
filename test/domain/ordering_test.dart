import 'package:amdait/domain/ordering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('places the item after its new neighbour', () {
    expect(moveInOrder([1, 2, 3, 4], 1, after: 3), [2, 3, 1, 4]);
  });

  test('places the item before its new neighbour', () {
    expect(moveInOrder([1, 2, 3, 4], 4, before: 1), [4, 1, 2, 3]);
  });

  test('leaves items that are not on screen where they were', () {
    // 1 is finished and shown elsewhere; 3 is dragged above 2.
    expect(moveInOrder([1, 2, 3], 3, before: 2), [1, 3, 2]);
  });
}
