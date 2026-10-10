import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'primary_button.dart';

/// Our time picker (no design yet; not the stock Material dialog): two
/// wheels in Unbounded on a `surface` sheet, the chosen row framed in
/// `signal`. Returns minutes after midnight, or null when dismissed.
Future<int?> showClockPicker(
  BuildContext context, {
  required String title,
  required String doneLabel,
  int? initialMinutes,
}) {
  return showModalBottomSheet<int>(
    context: context,
    // Above the tab bar, which would otherwise cover its bottom.
    useRootNavigator: true,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ClockPicker(
      title: title,
      doneLabel: doneLabel,
      initial: initialMinutes ?? 8 * 60,
    ),
  );
}

class _ClockPicker extends StatefulWidget {
  const _ClockPicker({
    required this.title,
    required this.doneLabel,
    required this.initial,
  });

  final String title;
  final String doneLabel;
  final int initial;

  @override
  State<_ClockPicker> createState() => _ClockPickerState();
}

class _ClockPickerState extends State<_ClockPicker> {
  late int _hour = widget.initial ~/ 60;
  late int _minute = widget.initial % 60;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: AppText.cardTitle),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.signal, width: 1.5),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _Wheel(
                          key: const ValueKey('hours'),
                          count: 24,
                          initial: _hour,
                          onChanged: (v) => _hour = v,
                        ),
                      ),
                      Text(':', style: AppText.timeBig),
                      Expanded(
                        child: _Wheel(
                          key: const ValueKey('minutes'),
                          count: 60,
                          initial: _minute,
                          onChanged: (v) => _minute = v,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: widget.doneLabel,
              onPressed: () => Navigator.of(context).pop(_hour * 60 + _minute),
            ),
          ],
        ),
      ),
    );
  }
}

class _Wheel extends StatefulWidget {
  const _Wheel({
    super.key,
    required this.count,
    required this.initial,
    required this.onChanged,
  });

  final int count;
  final int initial;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final _controller = FixedExtentScrollController(
    initialItem: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.count;
    return ListWheelScrollView.useDelegate(
      controller: _controller,
      itemExtent: 56,
      diameterRatio: 1.6,
      physics: const FixedExtentScrollPhysics(),
      overAndUnderCenterOpacity: 0.35,
      onSelectedItemChanged: (i) {
        HapticFeedback.selectionClick();
        widget.onChanged(i % count);
      },
      childDelegate: ListWheelChildLoopingListDelegate(
        children: [
          for (var i = 0; i < count; i++)
            Center(
              child: Text(
                i.toString().padLeft(2, '0'),
                style: AppText.timeBig.copyWith(fontSize: 36),
              ),
            ),
        ],
      ),
    );
  }
}
