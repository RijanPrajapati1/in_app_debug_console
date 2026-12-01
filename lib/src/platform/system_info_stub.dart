/// Details about the device and runtime. Empty on the web.
Map<String, String> platformDetails() => const {'Platform': 'Web'};

/// Memory the app uses right now, in bytes. Null when unknown.
int? currentMemoryBytes() => null;

/// Highest memory use so far, in bytes. Null when unknown.
int? peakMemoryBytes() => null;
