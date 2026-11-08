import 'package:biocentral/plugins/proteins/model/analyze_example_dataset_tutorial.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tutorial_system/tutorial_system.dart';
import 'package:url_launcher/url_launcher_string.dart';

// TODO Hacky solution to determine correct tutorial, could be replaced by proper skipping in tutorial
int __numOpenings = 0;

class WelcomeDialog extends StatefulWidget {
  const WelcomeDialog({super.key});

  @override
  State<WelcomeDialog> createState() => _WelcomeDialogState();
}

class _WelcomeDialogState extends State<WelcomeDialog> with BiocentralDialogCloseMixin {
  @override
  void initState() {
    super.initState();
  }

  void startTutorial(Tutorial tutorial) {
    final TutorialRepository tutorialRepository = context.read<TutorialRepository>();
    final TutorialRunner tutorialRunner = TutorialRunner(tutorial, tutorialRepository);
    final TutorialHandler tutorialHandler = TutorialHandler(tutorialRunner, tutorialRepository);
    closeDialog(callback: tutorialHandler.startTutorial);
  }

  @override
  Widget build(BuildContext context) {
    __numOpenings += 1;
    final textTheme = Theme.of(context).textTheme;
    return BiocentralDialog(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Welcome to Biocentral!',
                    style: textTheme.headlineMedium,
                  ),
                ),
                IconButton(
                  onPressed: closeDialog,
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snapshot) {
                if (snapshot.hasData && snapshot.data != null) {
                  return Text('Version: ${snapshot.data?.version}', style: BiocentralTypography.helper(context));
                }
                return const CircularProgressIndicator();
              },
            ),
            const SizedBox(height: BiocentralSpacing.l),
            RichText(
              text: TextSpan(
                children: const [
                  TextSpan(
                    text: 'Thank you for using biocentral!\n'
                        'The biocentral IRE is currently under constant development.',
                  ),
                ],
                style: textTheme.bodyLarge,
              ),
            ),
            const SizedBox(height: BiocentralSpacing.l),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Experiencing any bugs or issues?', style: textTheme.bodyMedium),
                TextButton(
                  onPressed: () {
                    launchUrlString('https://github.com/biocentral/biocentral/issues');
                  },
                  child: const Text('Report a bug on GitHub'),
                ),
                Text('·', style: textTheme.bodyMedium),
                TextButton(
                  onPressed: () {
                    launchUrlString('mailto:info@biocentral.cloud');
                  },
                  child: const Text('Email us'),
                ),
              ],
            ),
            const SizedBox(height: BiocentralSpacing.xl),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: BiocentralSpacing.s,
              overflowSpacing: BiocentralSpacing.s,
              children: [
                TextButton.icon(
                  onPressed: () {
                    launchUrlString('https://biocentral.cloud/docs/biocentral/getting_started');
                  },
                  icon: const Icon(Icons.book),
                  label: const Text('Read getting started guide'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    startTutorial(
                      __numOpenings <= 1
                          ? AnalyzeExampleDatasetTutorialFromWelcomeScreen()
                          : AnalyzeExampleDatasetTutorial(),
                    );
                  },
                  icon: const Icon(Icons.not_started),
                  label: const Text('Start interactive tutorial'),
                ),
                FilledButton(
                  onPressed: closeDialog,
                  child: const Text('Get started'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  @override
  void dispose() {
    super.dispose();
  }
}
