import 'package:app/app_fonts.dart';
import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';

/// Padding around full-width primary CTAs on host-plan screens.
const EdgeInsets kHostFlowPrimaryButtonPadding =
    EdgeInsets.fromLTRB(24, 12, 24, 16);

final TextStyle _kHostFlowPrimaryButtonTextStyle = TextStyle(
  inherit: false,
  fontFamily: AppFonts.latinSans(),
  fontSize: 16,
  fontWeight: FontWeight.w600,
  color: Colors.white,
);

/// Shared [ElevatedButton] look for host flow steps (Next, Reserve, etc.).
ButtonStyle hostFlowPrimaryElevatedStyle() {
  return ElevatedButton.styleFrom(
    backgroundColor: innGreen,
    disabledBackgroundColor: Color.lerp(innGreen, Colors.black, 0.12),
    foregroundColor: Colors.white,
    disabledForegroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(vertical: 14),
    minimumSize: const Size.fromHeight(52),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(29),
    ),
    elevation: 0,
    textStyle: _kHostFlowPrimaryButtonTextStyle,
  );
}

/// Shared [FilledButton] look (e.g. slot picker confirm).
ButtonStyle hostFlowPrimaryFilledStyle() {
  return FilledButton.styleFrom(
    backgroundColor: innGreen,
    disabledBackgroundColor: Color.lerp(innGreen, Colors.black, 0.12),
    foregroundColor: Colors.white,
    disabledForegroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(vertical: 14),
    minimumSize: const Size.fromHeight(52),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(29),
    ),
    elevation: 0,
    textStyle: _kHostFlowPrimaryButtonTextStyle,
  );
}

Widget hostFlowPrimaryButtonLabel(String text) =>
    Text(text, style: _kHostFlowPrimaryButtonTextStyle);
