import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:args/args.dart';

const defaultUrlPattern =
    r'https://github.com/simolus3/sqlite3.dart/releases/download/$RELEASE_TAG/$FILENAME';

void main(List<String> args) async {
  final parser = ArgParser(allowTrailingOptions: false)
    ..addOption(
      "target-os",
      help: "Name of the OS SQlite should be prepared for.",
      allowed: ["windows", "linux"],
    )
    ..addOption(
      "target-arch",
      help: "Name of the architecture SQlite should be prepared for.",
      allowed: ["x64", "arm64"],
    )
    ..addOption(
      "root",
      help: "Root directory of the project.",
      defaultsTo: "../",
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
      "${Platform.script.resolve(arguments.option("root") ?? "../").toFilePath()}/bin";
  final assetsDir = Directory("assets");

  final abi = Abi.current().toString().split("_");
  final targetOS = arguments.option("target-os") ?? abi.first;
  final targetArch = arguments.option("target-arch") ?? abi.last;

  final existingFiles = (await assetsDir.list().toList()).where(
    (f) => f is File && f.path.contains("sqlite3"),
  );
  for (final file in existingFiles) {
    print("Deleting existing file: ${file.path}");
    await file.delete();
  }
  print("Downloading sqlite3 for $targetOS/$targetArch...");

  final version = RegExp(r"sqlite3:\s*(\S+)", multiLine: true)
      .firstMatch(await File("../pubspec.yaml").readAsString())
      ?.group(1)
      ?.replaceFirst("^", "");
  await download(
    File(
      "${assetsDir.path}/${_desiredFilename(targetOS, targetArch, "sqlite3")}",
    ),
    _desiredFilename(targetOS, targetArch),
    version ?? "3.5.0",
  );

  print("=> Done downloading sqlite3 for $targetOS/$targetArch!");
}

String _desiredFilename(String targetOS, String targetArch, [String? name]) =>
    "${name ?? "${targetOS == "windows" ? "" : "lib"}sqlite3mc.$targetArch.$targetOS"}.${targetOS == "windows" ? "dll" : "so"}";
Stream<Uint8List> _fetch(String filename, String version) {
  Stream<Uint8List> fetchFromSource(String filename, String version) async* {
    final client = HttpClient()
      ..findProxy = HttpClient.findProxyFromEnvironment;
    Uri downloadUri(String filename) {
      return Uri.parse(
        defaultUrlPattern
            .replaceAll(r'$RELEASE_TAG', version)
            .replaceAll(r'$FILENAME', filename),
      );
    }

    final uri = downloadUri(filename);

    HttpClientResponse response;
    final request = await client.getUrl(uri);
    response = await request.close();

    await for (final chunk in response) {
      if (chunk is Uint8List) {
        yield chunk;
      } else {
        yield Uint8List.fromList(chunk);
      }
    }

    client.close();
  }

  return Stream.multi(
    (listener) => fetchFromSource(filename, version).listen(
      (data) => listener.addSync(data),
      onError: listener.addErrorSync,
      onDone: () => listener.close(),
    ),
  );
}

Future<void> download(
  File downloadedFile,
  String desiredFilename,
  String version,
) async {
  final tmp = File("${downloadedFile.path}.tmp");
  await _fetch(
    desiredFilename,
    "sqlite3-$version",
  ).cast<List<int>>().pipe(tmp.openWrite());
  tmp.renameSync(downloadedFile.path);
}
