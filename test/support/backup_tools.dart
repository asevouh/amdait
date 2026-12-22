import 'dart:convert';

/// Table-driven CRC-32 (IEEE), written independently of the app code.
int crc32(List<int> bytes) {
  final table = List<int>.generate(256, (index) {
    var value = index;
    for (var bit = 0; bit < 8; bit++) {
      value = value & 1 == 1 ? 0xEDB88320 ^ (value >>> 1) : value >>> 1;
    }
    return value;
  });
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc = table[(crc ^ byte) & 0xFF] ^ (crc >>> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

/// Edits the data of a backup and signs it again, so that only the data rules
/// can reject it.
String tamper(
  String source,
  void Function(Map<String, dynamic> data) edit, {
  Map<String, Object?> header = const {},
}) {
  final root = jsonDecode(source) as Map<String, dynamic>;
  final data = root['data'] as Map<String, dynamic>;
  edit(data);
  root['checksum'] = crc32(utf8.encode(jsonEncode(data)));
  root.addAll(header);
  return jsonEncode(root);
}
