String two(int n) => n.toString().padLeft(2, '0');

String clock(DateTime t) => '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';

String day(DateTime t) => '${two(t.day)}.${two(t.month)}.${t.year} ${two(t.hour)}:${two(t.minute)}';

String size(int bytes) => bytes < 1024
    ? '$bytes B'
    : bytes < 1024 * 1024
        ? '${(bytes / 1024).toStringAsFixed(1)} kB'
        : '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';

String duration(Duration d) =>
    '${d.inDays > 0 ? '${d.inDays} T ' : ''}${two(d.inHours % 24)}:${two(d.inMinutes % 60)}:'
    '${two(d.inSeconds % 60)}';
