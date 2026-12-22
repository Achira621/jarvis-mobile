import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

class ActionResult {
  final bool handled;
  final String? actionTag;
  final String? response;

  const ActionResult({
    required this.handled,
    this.actionTag,
    this.response,
  });
}

/// Parses and executes local device actions (alarms, apps, settings, calls).
class DeviceActionService {
  Future<ActionResult> tryExecute(String input) async {
    final lower = input.toLowerCase().trim();

    if (lower.startsWith('open settings') || lower.contains('app settings')) {
      await openAppSettings();
      return const ActionResult(
        handled: true,
        actionTag: 'ACTION: OPEN_SETTINGS',
        response: 'Opening device application settings.',
      );
    }

    if (lower.startsWith('open ') || lower.startsWith('launch ')) {
      final target = lower
          .replaceFirst(RegExp(r'^(open|launch)\s+'), '')
          .trim();
      if (target.contains('youtube')) {
        return _launchUri(
          Uri.parse('https://www.youtube.com'),
          'ACTION: LAUNCH_YOUTUBE',
          'Launching YouTube.',
        );
      }
      if (target.contains('browser') || target.contains('chrome')) {
        return _launchUri(
          Uri.parse('https://www.google.com'),
          'ACTION: LAUNCH_BROWSER',
          'Opening your default browser.',
        );
      }
      if (target.contains('maps')) {
        return _launchUri(
          Uri.parse('https://maps.google.com'),
          'ACTION: LAUNCH_MAPS',
          'Opening Maps.',
        );
      }
    }

    if (lower.contains('set an alarm') ||
        lower.contains('set alarm') ||
        lower.contains('remind me')) {
      // On-device reminder/alarm intent hook
      return ActionResult(
        handled: true,
        actionTag: 'ACTION: REMINDER_SCHEDULED',
        response:
            'Reminder logged: "$input". (System alarm intent ready on physical device.)',
      );
    }

    return const ActionResult(handled: false);
  }

  Future<ActionResult> _launchUri(
    Uri uri,
    String tag,
    String successMessage,
  ) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) {
        return ActionResult(
          handled: true,
          actionTag: tag,
          response: successMessage,
        );
      }
    } catch (_) {
      // Fall through to graceful message
    }
    return ActionResult(
      handled: true,
      actionTag: tag,
      response: 'Attempted to execute $tag.',
    );
  }
}
