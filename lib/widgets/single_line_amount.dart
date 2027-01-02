import 'package:flutter/material.dart';

/// Keeps a monetary figure together, including its decimal digits. The parent
/// should give it a full row on mobile; scaleDown is only the final safeguard.
class SingleLineAmount extends StatelessWidget {
  const SingleLineAmount({
    super.key,
    required this.text,
    this.style,
    this.alignment = AlignmentDirectional.centerStart,
  });
  final String text;
  final TextStyle? style;
  final AlignmentGeometry alignment;
  @override
  Widget build(BuildContext context) => Align(
    alignment: alignment,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(text, maxLines: 1, softWrap: false, style: style),
    ),
  );
}
