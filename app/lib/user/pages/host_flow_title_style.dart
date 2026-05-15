import 'package:app/app_fonts.dart';
import 'package:flutter/material.dart';

/// Vertical gap between the step title and the subtitle (logical px).
const double hostFlowTitleToSubtitleGap = 6;

/// Shared title style for host-plan flows (choice, public, private, checklists).
TextStyle hostFlowStepTitleStyle(Color textColor) {
  return TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: textColor,
    fontFamily: AppFonts.latinSans(),
  );
}
