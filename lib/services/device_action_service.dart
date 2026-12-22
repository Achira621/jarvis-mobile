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

/// Executes real mobile device actions from direct user commands OR LLM [[ACTION:...]] tags.
class DeviceActionService {
  /// Executes an [[ACTION:...]] tag emitted by the LLM brain.
  Future<ActionResult> executeLlmActionTag(String llmReply) async {
    final match = RegExp(r'\[\[ACTION:([^\]]+)\]\]').firstMatch(llmReply);
    if (match == null) return const ActionResult(handled: false);

    final parts = match.group(1)!.split('|');
    final type = parts[0].trim().toUpperCase();

    switch (type) {
      case 'CALL':
        if (parts.length > 1) {
          return _launchUri(
            Uri(scheme: 'tel', path: parts[1].trim()),
            'ACTION: CALL',
            'Dialing ${parts[1].trim()}, sir.',
          );
        }
        break;
      case 'SMS':
        if (parts.length >= 2) {
          final number = parts[1].trim();
          final body = parts.length > 2 ? parts[2].trim() : '';
          return _launchUri(
            Uri(scheme: 'sms', path: number, queryParameters: {'body': body}),
            'ACTION: SMS',
            'Opening messages to $number, sir.',
          );
        }
        break;
      case 'EMAIL':
        if (parts.length >= 2) {
          final to = parts[1].trim();
          final subject = parts.length > 2 ? parts[2].trim() : 'From JARVIS';
          return _launchUri(
            Uri(
              scheme: 'mailto',
              path: to,
              queryParameters: {'subject': subject},
            ),
            'ACTION: EMAIL',
            'Composing email to $to, sir.',
          );
        }
        break;
      case 'SEARCH':
        if (parts.length > 1) {
          final q = Uri.encodeComponent(parts[1].trim());
          return _launchUri(
            Uri.parse('https://www.google.com/search?q=$q'),
            'ACTION: WEB_SEARCH',
            'Searching Google for "${parts[1].trim()}", sir.',
          );
        }
        break;
      case 'YOUTUBE':
        if (parts.length > 1) {
          final q = Uri.encodeComponent(parts[1].trim());
          return _launchUri(
            Uri.parse('https://www.youtube.com/results?search_query=$q'),
            'ACTION: YOUTUBE',
            'Searching YouTube for "${parts[1].trim()}", sir.',
          );
        }
        break;
      case 'MAPS':
        if (parts.length > 1) {
          final q = Uri.encodeComponent(parts[1].trim());
          return _launchUri(
            Uri.parse('https://www.google.com/maps/search/?api=1&query=$q'),
            'ACTION: MAPS',
            'Navigating to ${parts[1].trim()}, sir.',
          );
        }
        break;
      case 'SETTINGS':
        await openAppSettings();
        return const ActionResult(
          handled: true,
          actionTag: 'ACTION: OPEN_SETTINGS',
          response: 'Opening device settings, sir.',
        );
    }
    return const ActionResult(handled: false);
  }

  /// Direct fast-path intent matching for instant device actions.
  Future<ActionResult> tryExecute(String input) async {
    final lower = input.toLowerCase().trim();

    if (lower.startsWith('open settings') || lower.contains('app settings')) {
      await openAppSettings();
      return const ActionResult(
        handled: true,
        actionTag: 'ACTION: OPEN_SETTINGS',
        response: 'Opening device application settings, sir.',
      );
    }

    // Call <number>
    final callMatch = RegExp(r'^call\s+([+\d\-\s]{5,})$', caseSensitive: false)
        .firstMatch(lower);
    if (callMatch != null) {
      final num = callMatch.group(1)!.replaceAll(' ', '');
      return _launchUri(
        Uri(scheme: 'tel', path: num),
        'ACTION: CALL',
        'Dialing $num, sir.',
      );
    }

    // Search Google / YouTube / Maps
    if (lower.startsWith('search ') || lower.startsWith('google ')) {
      final query = input.replaceFirst(RegExp(r'^(search|google)\s+', caseSensitive: false), '').trim();
      return _launchUri(
        Uri.parse('https://www.google.com/search?q=${Uri.encodeComponent(query)}'),
        'ACTION: WEB_SEARCH',
        'Searching Google for "$query", sir.',
      );
    }

    if (lower.startsWith('play ') || lower.contains('youtube')) {
      final query = input
          .replaceFirst(RegExp(r'^(play|open youtube|youtube)\s*', caseSensitive: false), '')
          .trim();
      final uri = query.isEmpty
          ? Uri.parse('https://www.youtube.com')
          : Uri.parse('https://www.youtube.com/results?search_query=${Uri.encodeComponent(query)}');
      return _launchUri(
        uri,
        'ACTION: YOUTUBE',
        query.isEmpty ? 'Launching YouTube, sir.' : 'Searching YouTube for "$query", sir.',
      );
    }

    if (lower.startsWith('navigate to ') || lower.startsWith('directions to ') || lower.contains('open maps')) {
      final place = input
          .replaceFirst(RegExp(r'^(navigate to|directions to|open maps)\s*', caseSensitive: false), '')
          .trim();
      final uri = place.isEmpty
          ? Uri.parse('https://maps.google.com')
          : Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(place)}');
      return _launchUri(
        uri,
        'ACTION: MAPS',
        place.isEmpty ? 'Opening Maps, sir.' : 'Opening Maps for $place, sir.',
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
    } catch (_) {}
    return ActionResult(
      handled: true,
      actionTag: tag,
      response: 'Attempted to execute $tag.',
    );
  }
}
