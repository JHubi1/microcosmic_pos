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
  const armIntegrityCheck = bool.fromEnvironment("armIntegrityCheck");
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
    "anNvbiI6IjE2ZDkwNjU4ZGU0NGQ1YTQwNTkwMGU3Zjc4MmYyNTQ0OTBkZjg5MjY0OTZkYzI5ND"
    "ZmYzUxY2M0OGNlNGM3YWQiLCJhc3NldHMvbDEwbi9lbi5qc29uIjoiNjQxMjJlOTA0NWI5ZDg0"
    "OGM4MDAyOWZmZTQ4ZGY5NWJiYjI5Nzg4ZGRkNDY3YmY3ZjMwMThiMmJjYWUzYWQxMSIsImFzc2"
    "V0cy9zY2hlbWFzL2NvbmZpZy5zY2hlbWEuanNvbiI6IjQ1Yzg2YjkxYmI2N2I0YTA0M2MxY2Q3"
    "ZDgxYWE2NTIyOTgyZDE1MDQzYzcwNmRjYmQ4NjdmM2Q4MjlmMGMyNmMiLCJhc3NldHMvc2NoZW"
    "1hcy9wcm9kdWN0cy5zY2hlbWEuanNvbiI6IjU4NWY5MzQ0MWVjZDBjOWQ0M2NmOGNhODg4NDRk"
    "MzJlZGQ4ZjBiM2E4OTM3YWY0YmVlZjM3NDcwYmY1Y2QzZTQifQ==";
// CODE GENERATION END
