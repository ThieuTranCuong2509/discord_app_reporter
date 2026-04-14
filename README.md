# Discord App Reporter

A lightweight, robust Discord Webhook reporter for your Flutter applications. Easily track new app installations, app updates, and unhandled global exceptions right into your private Discord channels.

## Features
- **App Startup Reporting**: Automatically detects new installs vs updates and sends a dedicated embed message to Discord.
- **Global Crash Monitor**: Hook `DiscordReporter.reportCrash` into `FlutterError.onError` or `PlatformDispatcher.instance.onError` to instantly receive detailed crash stacks.
- **Device & System Analytics**: Extracts current app version, build number, and hardware configuration.
- **Custom Metadata**: Inject user ID, role, or feature context directly into active crash reports!

## Setup

1. Add it to your `pubspec.yaml`
```yaml
dependencies:
  discord_app_reporter: ^1.0.3
```

2. Initialize with your secret Webhook in `main.dart`:
```dart
import 'package:discord_app_reporter/discord_app_reporter.dart';

void main() async {
  DiscordReporterConfig.init(
    'https://discord.com/api/webhooks/YOUR_WEBHOOK',
    name: 'My Custom Prod Bot',
    metadataCallback: () async {
      return {'User ID': '123456', 'Environment': 'Production'};
    }
  );
  
  await DiscordReporter.reportAppStart(); // Tracks install drops
  
  // Custom RunZoned wrapper
  runApp(const MyApp());
}
```
