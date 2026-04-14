import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configure the Discord App Reporter
class DiscordReporterConfig {
  static String? webhookUrl;
  static String botName = 'App Monitor Bot';
  /// Provide custom metadata (e.g. user ID, role) to include in the crash report 
  static Future<Map<String, String>> Function()? getCustomMetadata;

  /// Initialize the reporter with the required Webhook URL
  static void init(String url, {String? name, Future<Map<String, String>> Function()? metadataCallback}) {
    webhookUrl = url;
    if (name != null) botName = name;
    getCustomMetadata = metadataCallback;
  }
}

/// A lightweight, robust Discord Webhook reporter for App Events and Crashes
class DiscordReporter {
  static const String _prefKeyInstalled = 'dc_install_reported';
  static const String _prefKeyVersion = 'dc_reported_version';
  
  static bool get _isEnabled => DiscordReporterConfig.webhookUrl != null && !kReleaseMode;

  static final _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 10),
    sendTimeout: const Duration(seconds: 10),
  ));

  /// Call this when the app starts to track Installs and Version Updates
  static Future<void> reportAppStart() async {
    if (!_isEnabled) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final pkgInfo = await PackageInfo.fromPlatform();
      final appVer = '${pkgInfo.version}+${pkgInfo.buildNumber}';
      final reported = prefs.getBool(_prefKeyInstalled) ?? false;
      final lastVer = prefs.getString(_prefKeyVersion) ?? '';

      final String eventTitle;
      final String eventDesc;
      final int color;

      if (!reported) {
        eventTitle = '🆕 New Installation';
        eventDesc = 'Device installed the app for the first time';
        color = 0x57F287; // Green
        await prefs.setBool(_prefKeyInstalled, true);
        await prefs.setString(_prefKeyVersion, appVer);
      } else if (lastVer != appVer) {
        eventTitle = '🔄 App Update';
        eventDesc = 'App updated from `$lastVer` → `$appVer`';
        color = 0x5865F2; // Blurple
        await prefs.setString(_prefKeyVersion, appVer);
      } else {
        return; // Nothing to report
      }

      final deviceInfo = await _getDeviceInfo();
      await _sendEmbed(
        username: DiscordReporterConfig.botName,
        embeds: [
          {
            'title': eventTitle,
            'description': eventDesc,
            'color': color,
            'fields': <Map<String, dynamic>>[
              _field('📱 Device', deviceInfo['model']!),
              _field('🖥 OS', deviceInfo['os']!),
              _field('📦 Version', appVer),
            ],
            'footer': {'text': 'Powered by DiscordReporter'},
            'timestamp': DateTime.now().toUtc().toIso8601String(),
          }
        ],
      );
    } catch (e) {
      debugPrint('❌ [DiscordReporter] reportAppStart error: $e');
    }
  }

  /// Hook this to runZonedGuarded or FlutterError.onError to report exceptions
  static Future<void> reportCrash(
    dynamic error,
    dynamic stackTrace, {
    String context = 'Global Exception',
  }) async {
    if (!_isEnabled) return;
    try {
      final pkgInfo = await PackageInfo.fromPlatform();
      final deviceInfo = await _getDeviceInfo();

      final stack = stackTrace.toString();
      final stackShort =
          stack.length > 900 ? '${stack.substring(0, 900)}…' : stack;

      final fields = <Map<String, dynamic>>[
        _field('📍 Context', context),
        _field('📱 Device', deviceInfo['model']!),
        _field('🖥 OS', deviceInfo['os']!),
        _field('📦 Version', '${pkgInfo.version}+${pkgInfo.buildNumber}'),
        _field('💡 Reason',
            '**Error Type:** `${error.runtimeType}`\n**Details:**\n```\n${error.toString().truncate(512)}\n```'),
        _field('📋 Stack Trace', '```\n$stackShort\n```'),
      ];

      if (DiscordReporterConfig.getCustomMetadata != null) {
        final metadata = await DiscordReporterConfig.getCustomMetadata!();
        for (final entry in metadata.entries) {
          fields.insert(1, _field('🏷️ ${entry.key}', entry.value));
        }
      }

      await _sendEmbed(
        username: '${DiscordReporterConfig.botName} CrashBot',
        embeds: [
          {
            'title': '🔴  CRASH REPORT',
            'color': 0xED4245,
            'fields': fields,
            'footer': {'text': 'Powered by DiscordReporter'},
            'timestamp': DateTime.now().toUtc().toIso8601String(),
          }
        ],
      );
    } catch (e) {
      debugPrint('❌ [DiscordReporter] reportCrash error: $e');
    }
  }

  static Future<void> _sendEmbed({
    required String username,
    required List<Map<String, dynamic>> embeds,
  }) async {
    if (!_isEnabled) return;
    try {
      await _dio.post(
        DiscordReporterConfig.webhookUrl!,
        data: jsonEncode({'username': username, 'embeds': embeds}),
        options: Options(headers: {'Content-Type': 'application/json'}),
      );
      debugPrint('📨 [DiscordReporter] Sent OK');
    } on DioException catch (e) {
      debugPrint('❌ [DiscordReporter] HTTP error: ${e.message}');
    }
  }

  static Map<String, dynamic> _field(String name, String value) => {
        'name': name,
        'value': value.truncate(1024),
        'inline': false,
      };

  static Future<Map<String, String>> _getDeviceInfo() async {
    final plugin = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final info = await plugin.androidInfo;
        return {
          'model': '${info.manufacturer} ${info.model}',
          'os': 'Android ${info.version.release} (SDK ${info.version.sdkInt})',
        };
      } else if (Platform.isIOS) {
        final info = await plugin.iosInfo;
        return {
          'model': info.utsname.machine,
          'os': '${info.systemName} ${info.systemVersion}',
        };
      }
    } catch (_) {}
    return {'model': 'Unknown', 'os': Platform.operatingSystemVersion};
  }
}

extension _StringTruncate on String {
  String truncate(int max) => length > max ? '${substring(0, max)}…' : this;
}
