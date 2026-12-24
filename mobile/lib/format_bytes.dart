const _units = ['B', 'KB', 'MB', 'GB', 'TB'];

/// Writes a size like "1.5 GB".
String formatBytes(num bytes) {
  var unit = 0;
  while (bytes >= 1024 && unit < _units.length - 1) {
    bytes /= 1024;
    unit++;
  }
  return '${bytes.toStringAsFixed(unit == 0 || bytes >= 100 ? 0 : 1)} '
      '${_units[unit]}';
}
