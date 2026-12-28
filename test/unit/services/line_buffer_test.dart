import 'package:flutter_test/flutter_test.dart';
import 'package:iotbridge/services/line_buffer.dart';

void main() {
  test('chunk tanpa newline ditahan sampai newline datang', () {
    final buffer = LineBuffer();

    expect(buffer.addChunk('{"suhu":30'), isEmpty);
    expect(buffer.addChunk('.5,"kelembapan":60}\n'), [
      '{"suhu":30.5,"kelembapan":60}',
    ]);
  });

  test('beberapa baris dalam satu chunk dikembalikan semua', () {
    final buffer = LineBuffer();

    expect(buffer.addChunk('line1\nline2\r\n\nline3\n'), [
      'line1',
      'line2',
      'line3',
    ]);
  });

  test('sisa tanpa newline di ujung diproses setelah chunk berikutnya', () {
    final buffer = LineBuffer();

    expect(buffer.addChunk('a\nb'), ['a']);
    expect(buffer.addChunk('c\n'), ['bc']);
  });

  test('buffer dibatasi maxPendingLength lalu dibuang', () {
    final buffer = LineBuffer();
    final junk = 'x' * (LineBuffer.maxPendingLength + 10);

    expect(buffer.addChunk(junk), isEmpty);
    expect(buffer.addChunk('{"a":1}\n'), ['{"a":1}']);
  });

  test('clear membuang sisa buffer', () {
    final buffer = LineBuffer();
    buffer.addChunk('setengah');
    buffer.clear();
    expect(buffer.addChunk('baru\n'), ['baru']);
  });
}
