import 'dart:convert';
import 'dart:io';

import 'package:microcosmic_pos/asset_integrity.dart';

void main() async {
  Directory.current = File(Platform.script.toFilePath()).parent.parent;

  final output = File("lib/asset_integrity.dart");
  print("Generating file hashes for assets...");

  final hashes = await hashesFromDirectory(Directory("bin/assets"));
  print("Writing hash store to file...");

  final indentation = " " * 4;
  const marker = "CODE GENERATION";
  final outputContents = (await output.readAsString()).replaceAllMapped(
    RegExp("// $marker\\r?\\n[\\s\\S]*?// $marker END"),
    (match) {
      final chunks =
          base64Encode(
            utf8.encode(
              jsonEncode(
                hashes.map(
                  (key, value) =>
                      MapEntry((key.split("/")..removeAt(0)).join("/"), value),
                ),
              ),
            ),
          ).replaceAllMapped(
            RegExp(".{1,74}"),
            (match) => '$indentation"${match.group(0)!}"\n',
          );
      return "// $marker\nconst _assetHashes =\n$indentation${chunks.trim()};\n// $marker END";
    },
  );
  await output.writeAsString(outputContents);

  print("=> Done generating integrity integration!");
}
