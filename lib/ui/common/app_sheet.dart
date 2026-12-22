import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Opens a bottom sheet that grows with its content, stays above the keyboard
/// and leaves the top of the screen visible.
///
/// Set [guarded] when the content wraps itself in a [PopScope] that may veto
/// closing: dragging the sheet down would bypass it.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool guarded = false,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  enableDrag: !guarded,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(top: false, child: builder(context)),
  ),
);

/// Small bar hinting that a sheet can be dragged.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 36,
      height: 4,
      margin: const EdgeInsets.only(top: 10, bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.divider,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}
