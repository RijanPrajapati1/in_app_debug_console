import 'dart:io';

/// Details about the device and runtime.
Map<String, String> platformDetails() => {
      'Platform': Platform.operatingSystem,
      'OS version': Platform.operatingSystemVersion,
      'Dart version': Platform.version.split(' ').first,
      'CPU cores': '${Platform.numberOfProcessors}',
      'System locale': Platform.localeName,
    };

/// Memory the app uses right now, in bytes.
int? currentMemoryBytes() => ProcessInfo.currentRss;

/// Highest memory use so far, in bytes.
int? peakMemoryBytes() => ProcessInfo.maxRss;
