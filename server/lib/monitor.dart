/// Was der Server gerade tut. Nur im Arbeitsspeicher, ohne Inhalte, Passwörter oder Tokens.
library;

class RequestEntry {
  RequestEntry(this.at, this.method, this.path, this.status, this.millis, this.bytesIn,
      this.bytesOut, this.client);

  final DateTime at;
  final String method, path, client;
  final int status, millis, bytesIn, bytesOut;
}

class LogEntry {
  LogEntry(this.at, this.level, this.component, this.message);

  final DateTime at;

  /// 'info', 'warnung' oder 'fehler'.
  final String level;
  final String component, message;

  @override
  String toString() => '${at.toIso8601String()}  $level  $component  $message';
}

class Monitor {
  static const _keep = 500;

  DateTime started = DateTime.now();
  int requestCount = 0, errorCount = 0, bytesIn = 0, bytesOut = 0;

  /// Älteste zuerst.
  final List<RequestEntry> requests = [];
  final List<LogEntry> events = [];

  void request(RequestEntry entry) {
    requestCount++;
    if (entry.status >= 400) errorCount++;
    bytesIn += entry.bytesIn;
    bytesOut += entry.bytesOut;
    _add(requests, entry);
  }

  void log(String level, String component, String message) =>
      _add(events, LogEntry(DateTime.now(), level, component, message));

  void _add<T>(List<T> list, T item) {
    list.add(item);
    if (list.length > _keep) list.removeAt(0);
  }

  /// Verschiedene Gegenstellen der letzten [window].
  Set<String> clients([Duration window = const Duration(minutes: 5)]) {
    final since = DateTime.now().subtract(window);
    return {
      for (final r in requests)
        if (r.at.isAfter(since)) r.client
    };
  }
}
