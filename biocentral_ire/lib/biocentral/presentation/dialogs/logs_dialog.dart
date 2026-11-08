import 'package:biocentral/biocentral/presentation/displays/biocentral_logs_display.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:flutter/material.dart';

class LogsDialog extends StatelessWidget {
  const LogsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return BiocentralDialog(
      size: BiocentralDialogSize.large,
      children: [
        // BiocentralLogContainer uses Expanded, so it needs a bounded height inside the scrollable dialog
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: const BiocentralLogsDisplay(),
        ),
      ],
    );
  }
}
