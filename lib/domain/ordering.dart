/// Moves [moved] next to its new neighbour inside the full [order].
///
/// Lists on screen may hide or regroup finished tasks, so only the dragged
/// item changes place relative to a neighbour; everything else keeps its
/// order.
List<int> moveInOrder(List<int> order, int moved, {int? after, int? before}) {
  assert(after != null || before != null, 'A neighbour is required');
  final result = [...order]..remove(moved);
  final index = after != null
      ? result.indexOf(after) + 1
      : result.indexOf(before!);
  return result..insert(index < 0 ? result.length : index, moved);
}
