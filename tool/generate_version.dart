import 'dart:io';

void main() {
  Directory.current = File(Platform.script.toFilePath()).parent.parent;

  final pubspec = File("pubspec.yaml");
  final versionMatch = RegExp(
    r"^version:\s*(\S+)",
    multiLine: true,
  ).firstMatch(pubspec.readAsStringSync());
  if (versionMatch == null) {
    throw Exception("Could not find version in pubspec.yaml");
  }
  final version = versionMatch.group(1)!;
  print("Current version: $version");

  final output = File("lib/version.dart");
  print("Writing version to file...");
  output.writeAsStringSync(
    "/// GENERATED FILE - DO NOT EDIT MANUALLY!\n"
    "/// To regenerate run: `dart run tool/generate_version.dart`\n"
    "library;\n\n"
    'const appVersion = "$version";\n',
  );

  print("=> Done generating version file!");
}
