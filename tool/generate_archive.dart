import 'dart:io';

import 'package:archive/archive.dart';

void main() async {
  Directory.current =
      "${File(Platform.script.toFilePath()).parent.parent.path}/build";

  final targetOS = Platform.environment["TARGET_OS"]?.trim();
  final targetArch = Platform.environment["TARGET_ARCH"]?.trim();
  if (targetOS == null || targetArch == null) {
    print("TARGET_OS and TARGET_ARCH must be set.");
    exit(1);
  }

  final doZip = targetOS == "windows";

  final sourceDir = Directory("tmp");
  final targetFile = File(
    "microcosmic_pos-$targetOS-$targetArch${doZip ? ".zip" : ".tar.gz"}",
  );

  final archive = Archive();
  for (final entity in await sourceDir.list(recursive: true).toList()) {
    if (entity is File) {
      final fileBytes = await entity.readAsBytes();
      archive.addFile(
        ArchiveFile(
          (entity.path.split(
            Platform.pathSeparator,
          )..removeAt(0)).join(Platform.pathSeparator),
          fileBytes.length,
          fileBytes,
        ),
      );
    }
  }

  if (doZip) {
    final zipEncoder = ZipEncoder();
    final zipData = zipEncoder.encode(archive);
    await targetFile.writeAsBytes(zipData);
  } else {
    final tarEncoder = TarEncoder();
    final tarData = tarEncoder.encode(archive);
    final gzipData = GZipEncoder().encode(tarData);
    await targetFile.writeAsBytes(gzipData);
  }
}
