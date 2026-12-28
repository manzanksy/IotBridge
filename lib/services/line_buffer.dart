/// Buffer baris untuk stream teks Bluetooth.
///
/// Chunk dari Bluetooth bisa datang terpotong di tengah baris. Buffer ini
/// mengakumulasi chunk lewat [StringBuffer] sampai menemukan newline (`\n`),
/// lalu mengembalikan baris-baris lengkap yang siap diproses.
class LineBuffer {
  final StringBuffer _buffer = StringBuffer();

  /// Batas aman supaya sampah tanpa newline tidak membuat buffer membengkak.
  static const int maxPendingLength = 4096;

  /// Tambahkan chunk teks, kembalikan daftar baris lengkap yang terbentuk.
  ///
  /// Baris kosong diabaikan. Karakter `\r` dan spasi di ujung baris dihapus.
  List<String> addChunk(String chunk) {
    final lines = <String>[];
    if (chunk.isEmpty) return lines;

    _buffer.write(chunk);
    var content = _buffer.toString();

    var newlineIndex = content.indexOf('\n');
    while (newlineIndex != -1) {
      final line = content.substring(0, newlineIndex).trim();
      if (line.isNotEmpty) {
        lines.add(line);
      }
      content = content.substring(newlineIndex + 1);
      newlineIndex = content.indexOf('\n');
    }

    _buffer.clear();
    if (content.isNotEmpty && content.length <= maxPendingLength) {
      _buffer.write(content);
    }

    return lines;
  }

  /// Buang sisa buffer (misalnya saat koneksi terputus).
  void clear() {
    _buffer.clear();
  }
}
