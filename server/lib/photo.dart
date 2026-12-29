import 'dart:typed_data';

/// Entfernt aus einem JPEG alle Zusatzdaten (GPS-Ort, Kamera, Zeit, Kommentare).
/// Nur die Drehung bleibt, sonst lägen Hochkant-Fotos quer. null = kein gültiges JPEG.
Uint8List? cleanJpeg(Uint8List data) {
  if (data.length < 4 || data[0] != 0xFF || data[1] != 0xD8) return null;
  final body = BytesBuilder();
  var orientation = 1;
  var i = 2;
  var scanned = false;
  while (i + 1 < data.length) {
    if (data[i] != 0xFF) {
      if (!scanned) return null;
      body.addByte(data[i++]); // Bilddaten
      continue;
    }
    final marker = data[i + 1];
    if (marker == 0xD9) {
      // Ende. Alles danach (z. B. angehängte Videos) fällt weg.
      if (!scanned) return null;
      final out = BytesBuilder()..add([0xFF, 0xD8]);
      if (orientation > 1) out.add(_orientationSegment(orientation));
      out
        ..add(body.takeBytes())
        ..add([0xFF, 0xD9]);
      return out.takeBytes();
    }
    if (marker == 0xFF) {
      i++; // Füllbyte
      continue;
    }
    if (marker == 0x00 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      body.add([0xFF, marker]);
      i += 2;
      continue;
    }
    if (i + 3 >= data.length) return null;
    final end = i + 2 + (data[i + 2] << 8 | data[i + 3]);
    if (end < i + 4 || end > data.length) return null;
    if (marker == 0xE1) {
      orientation = _orientation(Uint8List.sublistView(data, i + 4, end)) ?? orientation;
    }
    final metadata = (marker >= 0xE1 && marker <= 0xEF) || marker == 0xFE;
    if (!metadata) body.add(Uint8List.sublistView(data, i, end));
    if (marker == 0xDA) scanned = true;
    i = end;
  }
  return null;
}

/// Liest die Drehung (1–8) aus einem Exif-Block.
int? _orientation(Uint8List exif) {
  if (exif.length < 14 || String.fromCharCodes(exif, 0, 4) != 'Exif') return null;
  final tiff = ByteData.sublistView(exif, 6);
  final order = tiff.getUint16(0) == 0x4949 ? Endian.little : Endian.big;
  final ifd = tiff.getUint32(4, order);
  if (ifd + 2 > tiff.lengthInBytes) return null;
  final count = tiff.getUint16(ifd, order);
  for (var n = 0; n < count; n++) {
    final at = ifd + 2 + n * 12;
    if (at + 12 > tiff.lengthInBytes) return null;
    if (tiff.getUint16(at, order) != 0x0112) continue;
    final value = tiff.getUint16(at + 8, order);
    return value >= 1 && value <= 8 ? value : null;
  }
  return null;
}

/// Kleinstmöglicher Exif-Block, der nur die Drehung enthält.
List<int> _orientationSegment(int value) => [
      0xFF, 0xE1, 0x00, 0x22, // Länge 34
      0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // "Exif"
      0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08,
      0x00, 0x01,
      0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, value, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00,
    ];
