# Version at the time of development
set minimum-version := '1.57.0'

# Supported right now:
# - Linux Arm64
# - Linux x64
# - Windows Arm64
# - Windows x64

versionScript := "tool/generate_version.dart"
sqliteScript := "tool/generate_sqlite.dart"
assetScript := "tool/generate_asset_integrity.dart"
archiveScript := "tool/generate_archive.dart"
entrypoint := "bin/microcosmic_pos.dart"
buildDir := "build"

[arg("targetArch", long="target-arch", short="a", pattern="arm64|x64|")]
[arg("targetOs", long="target-os", short="o", pattern="linux|windows|")]
[doc("Prepares the building environment for the specified target OS and architecture.")]
@prepare targetOs="" targetArch="":
    echo "{{ YELLOW }}→ Preparing building environment...{{ NORMAL }}"
    dart pub get
    dart run {{ versionScript }}
    if [ -n "{{ targetOs }}" ] && [ -n "{{ targetArch }}" ]; then dart run {{ sqliteScript }} --target-os {{ targetOs }} --target-arch {{ targetArch }}; fi
    dart run {{ assetScript }}
    echo "{{ GREEN }}✓ Done preparing building environment!{{ NORMAL }}"

[arg("targetArch", long="target-arch", short="a", pattern="arm64|x64")]
[arg("targetOs", long="target-os", short="o", pattern="linux|windows")]
[doc("Compiles the application for the specified target OS and architecture.")]
[script]
compile targetOs targetArch:
    echo "{{ YELLOW }}→ Compiling for {{ titlecase(targetOs) }}/{{ titlecase(targetArch) }}...{{ NORMAL }}"
    TMP_DIR="{{ buildDir }}/tmp/{{ targetOs }}_{{ targetArch }}"

    rm -rf $TMP_DIR
    mkdir -p $TMP_DIR

    cp -r bin $TMP_DIR/bin
    cp -r lib $TMP_DIR/lib
    cp pubspec.yaml $TMP_DIR/pubspec.yaml
    dart run {{ sqliteScript }} --target-os {{ targetOs }} --target-arch {{ targetArch }} --root ../$TMP_DIR

    dart build cli --output $TMP_DIR/build --target {{ entrypoint }}

    dart run {{ archiveScript }} --target-os {{ targetOs }} --target-arch {{ targetArch }}
    rm -rf $TMP_DIR
    if [ -z "$( ls -A '{{ buildDir }}/tmp' )" ]; then rm -rf '{{ buildDir }}/tmp'; fi

    echo "{{ GREEN }}✓ Done compiling for {{ titlecase(targetOs) }}/{{ titlecase(targetArch) }}!{{ NORMAL }}"

[doc("Compiles the application for all supported target OS and architecture combinations.")]
[parallel]
build: (compile "linux" "arm64") (compile "linux" "x64") (compile "windows" "arm64") (compile "windows" "x64")

[doc("Runs the application with assertions enabled and asset integrity checks disabled. This should be the default way of running the application during development.")]
@run:
    dart run --enable-asserts --define=armIntegrityCheck=false {{ entrypoint }}

[doc("Cleans the build directory.")]
@clean:
    rm -rf build
