import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';

/// Yedek dosyası (zip): tus_data.json + tus_images/ klasörü + kısa bir bilgi dosyası.
/// Zip işleri ayrı bir iş parçacığında yapılır, büyük fotoğraf arşivlerinde arayüz donmaz.
class Backup {
  static const dataName = 'tus_data.json';
  static const imagesDir = 'tus_images';
  static const infoName = 'yedek_bilgisi.json';

  /// [dataFile] ve [images] klasöründen [outPath] yoluna zip yazar.
  /// Yedeğe giren fotoğraf sayısını döner.
  static Future<int> create({
    required String dataFile,
    required String images,
    required String outPath,
    required Map<String, dynamic> info,
  }) {
    return Isolate.run(() async {
      final out = File(outPath);
      if (await out.exists()) await out.delete();
      final enc = ZipFileEncoder();
      enc.create(outPath);
      var photos = 0;
      try {
        final infoFile = File('$outPath.bilgi');
        await infoFile.writeAsString(jsonEncode(info));
        await enc.addFile(infoFile, infoName);
        await enc.addFile(File(dataFile), dataName);
        final dir = Directory(images);
        if (await dir.exists()) {
          await for (final f in dir.list()) {
            if (f is! File) continue;
            final name = f.uri.pathSegments.last;
            // Fotoğraflar zaten sıkıştırılmış; yeniden sıkıştırmak sadece zaman kaybı.
            await enc.addFile(f, '$imagesDir/$name', DeflateLevel.none);
            photos++;
          }
        }
        await infoFile.delete();
      } finally {
        await enc.close();
      }
      return photos;
    });
  }

  /// Zip'i [workDir] içine açar. Sadece veri dosyasını ve fotoğrafları alır,
  /// başka yollara (../ vb.) hiçbir şey yazmaz. Veri dosyasının içeriğini döner.
  static Future<String> extract({required String zipPath, required String workDir}) {
    return Isolate.run(() async {
      final input = InputFileStream(zipPath);
      try {
        final archive = ZipDecoder().decodeStream(input);
        String? data;
        await Directory('$workDir/$imagesDir').create(recursive: true);
        for (final f in archive) {
          if (!f.isFile) continue;
          final name = f.name.replaceAll('\\', '/');
          final parts = name.split('/').where((x) => x.isNotEmpty).toList();
          if (parts.isEmpty) continue;
          // Yedek bir klasörün içinde sıkıştırılmış olabilir: son iki parçaya bak.
          if (parts.last == dataName) {
            data = utf8.decode(f.readBytes() ?? const []);
          } else if (parts.length >= 2 && parts[parts.length - 2] == imagesDir) {
            final base = parts.last;
            if (base.startsWith('.') || base.contains('..')) continue;
            final out = OutputFileStream('$workDir/$imagesDir/$base');
            try {
              f.writeContent(out);
            } finally {
              await out.close();
            }
          }
        }
        if (data == null) throw const FormatException('Bu dosya bir TUS Defterim yedeği değil.');
        return data;
      } finally {
        await input.close();
      }
    });
  }
}
