extension ConfigGetter on Map<String, Object?> {
  T get<T>(String key, [T? fallback]) {
    if (!containsKey(key)) {
      if (fallback != null) {
        return fallback;
      } else {
        throw StateError("Missing key '$key' in map");
      }
    }

    final value = this[key];
    if (value is T) {
      return value;
    } else {
      return fallback ??
          (throw StateError(
            "Key '$key' is not of type ${T.runtimeType} in map, no fallback provided",
          ));
    }
  }

  T? getOrNull<T>(String key) {
    if (!containsKey(key)) {
      return null;
    }

    final value = this[key];
    if (value is T) {
      return value;
    } else {
      return null;
    }
  }
}
