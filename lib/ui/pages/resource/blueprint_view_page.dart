import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/panel/content_panel_module.dart';
import 'package:copper_launcher/ui/components/panel/list_content_panel.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';

class BlueprintViewPage extends StatelessWidget {
  const BlueprintViewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListContentPanel(
      items: [
        StageItem(
          slot: 0,
          transitionBuilder: StageTransitions.depthSlide(
            enterBegin: 0.98,
            exitEnd: 0.985,
          ),
          child: ContentPanelModule(
            title: AppLocalizations.of(context).resourceTabBlueprints,
            child: Text(AppLocalizations.of(context).blueprintComingSoon),
          ),
        ),
        // 竖屏底部浮岛占位：滚到底时最后一块不会被导航岛压住
        const ShellBottomNavSpacer(),
      ],
    );
  }
}
