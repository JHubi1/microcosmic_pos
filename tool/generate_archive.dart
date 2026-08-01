import 'dart:io';

import 'package:archive/archive.dart';
import 'package:args/args.dart';

void main(List<String> args) async {
  final parser = ArgParser(allowTrailingOptions: false)
    ..addOption(
      "target-os",
      help: "Name of the OS SQlite should be prepared for.",
      allowed: ["windows", "linux"],
      mandatory: true,
    )
    ..addOption(
      "target-arch",
      help: "Name of the architecture SQlite should be prepared for.",
      allowed: ["x64", "arm64"],
      mandatory: true,
    );
  final arguments =
      (parser..addFlag(
            "help",
            abbr: "h",
            help: "Show this help message.",
            negatable: false,
            callback: (shouldShowHelp) {
              if (shouldShowHelp) {
                print(parser.usage);
                exit(0);
              }
            },
          ))
          .parse(args);

  Directory.current =
      "${File(Platform.script.toFilePath()).parent.parent.path}/build";

  late final String targetOS;
  late final String targetArch;
  try {
    targetOS = arguments.option("target-os")!;
    targetArch = arguments.option("target-arch")!;
  } catch (_) {
    print("Error: Missing required arguments.\n");
    print(parser.usage);
    exit(1);
  }

  final doZip = targetOS == "windows";

  final sourceDir = Directory("tmp/${targetOS}_$targetArch/bin");
  final targetFile = File(
    "microcosmic_pos-${targetOS}_$targetArch${doZip ? ".zip" : ".tar.gz"}",
  );

  final archive = Archive();
  final sourceDirDepth = sourceDir.path.split(RegExp(r"\\|\/")).length;
  for (final entity in await Directory(
    "${sourceDir.path}/assets",
  ).list(recursive: true).toList()) {
    if (entity is File) {
      final fileBytes = await entity.readAsBytes();
      archive.addFile(
        ArchiveFile(
          entity.path.split(RegExp(r"\\|\/")).skip(sourceDirDepth).join("/"),
          fileBytes.length,
          fileBytes,
        ),
      );
    }
  }

  final executableFile = File(
    "${sourceDir.parent.path}/build/bundle/bin/microcosmic_pos${Platform.isWindows ? ".exe" : ""}",
  );

  final executableFileBytes = await executableFile.readAsBytes();
  archive.addFile(
    ArchiveFile(
      executableFile.path.split(RegExp(r"\\|\/")).last,
      executableFileBytes.length,
      executableFileBytes,
    ),
  );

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
