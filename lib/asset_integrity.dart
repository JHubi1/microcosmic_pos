import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';


Future<Map<String, String>> hashesFromDirectory(Directory directory) async =>
    (await directory.exists())
    ? Map.fromEntries(
        await Future.wait(
          (await directory.list(recursive: true).toList())
              .whereType<File>()
              .toList()
              .map(
                (f) async => MapEntry(
                  f.path.replaceAll(r"\", "/"),
                  await _calculateFileHash(f),
                ),
              ),
        ),
      )
    : {};

Future<Map<String, ({String state})>> checkAssetIntegrity() async {
  const armIntegrityCheck = bool.fromEnvironment(
    "armIntegrityCheck",
    defaultValue: true,
  );
  if (!armIntegrityCheck) return {};

  final hashes = await hashesFromDirectory(Directory("assets"));
  final decodedAssetHashes =
      jsonDecode(utf8.decode(base64Decode(_assetHashes)))
          as Map<String, dynamic>;

  final mismatches = <String, ({String state})>{};
  for (final entry in decodedAssetHashes.entries) {
    final expectedHash = entry.value;
    final gotHash = hashes[entry.key];
    if (gotHash != expectedHash) {
      mismatches[entry.key] = (state: gotHash != null ? "modified" : "missing");
    }
  }

  return mismatches;
}

Future<String> _calculateFileHash(File file) async =>
    (await file.openRead().transform(sha256).single).toString();

// CODE GENERATION
const _assetHashes =
    "eyJhc3NldHMvZm9udHMvQ291cmllclByaW1lLUJvbGQudHRmIjoiMTE3MGNhNDI3OWIzOGRhMj"
    "BkMzkwNTQ0NjM2NDYyZmYxYzc2ZDc0NGIxNWZlNWRiNDM1Njg0MjRkNTY5MGY4ZiIsImFzc2V0"
    "cy9mb250cy9Db3VyaWVyUHJpbWUtQm9sZEl0YWxpYy50dGYiOiI4OGMyZDYwMDg5ZWY2YThjZD"
    "YwYzgxNmE5MGQyYzViODNkYzM4YWRjMjdhYTBiMTllMDI2ODJmMDFjNjk3YTI5IiwiYXNzZXRz"
    "L2ZvbnRzL0NvdXJpZXJQcmltZS1JdGFsaWMudHRmIjoiYTNkOWNkZTI1MmNhYmM5MTAyZDkyZT"
    "BjNTRjNzc0NTYzZmZjNjEzNDAxYjE5MDU4NDAxMmYwZDUyMTJkYWFiNCIsImFzc2V0cy9mb250"
    "cy9Db3VyaWVyUHJpbWUtUmVndWxhci50dGYiOiJiNGRhOTIwZmE1MGQ4NzRiY2UyY2FiMDUxN2"
    "U0NzMyMzg0YTZlZWY4ZmU3ZTFlNjUzZDJiZWZjYjhhYWMxYWE2IiwiYXNzZXRzL2wxMG4vZGUu"
    "anNvbiI6ImRkZjkzOGE2MGJmYTEyNDExZmJlOTNkN2M2MzY0ZmM1M2U4YzYyMjI1YmE2MzM4YW"
    "MxMzE2NjM5ODhjN2I0MjMiLCJhc3NldHMvbDEwbi9lbi5qc29uIjoiYjIxZDY5ZjA4ZGUzYjA5"
    "YTY3YjM0Njg4NjVkMzE1NWVjY2Y3MmQzN2NlYThhYTczZjc3MzQ3OWI1Y2MzNWMyZCIsImFzc2"
    "V0cy9zY2hlbWFzL2NvbmZpZy5zY2hlbWEuanNvbiI6IjMxOTQ0M2UyODAxMzVmOWU2ZDljN2Rk"
    "NmM1NzFmOTk0NjNhOTdiYjA2MThlOTJlYTc2MzM3MDIyZjMxZmY5ZGIiLCJhc3NldHMvc2NoZW"
    "1hcy9wcm9kdWN0cy5zY2hlbWEuanNvbiI6IjVmYWYwM2FlMWE5OTJhMTE5NmFkZGUxZGMzOTYy"
    "YWFhN2Y0YTYwMzBhNTljZmY4OGQwM2E2ODk1NjE5MDk1YzciLCJhc3NldHMvc3FsaXRlMy5kbG"
    "wiOiJiMzkwZjk2YmM1ZTY1MWM1MzE3Yzk4ZDNlNzZiODkwNTQzN2M0NmE0NTVjMDc3NTg5NzFl"
    "MWJjMmZlMGJhZGM0In0=";
// CODE GENERATION END
