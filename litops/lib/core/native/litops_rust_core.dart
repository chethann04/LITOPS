import 'litops_rust_core_stub.dart'
    if (dart.library.ffi) 'litops_rust_core_io.dart';

/// High-performance native Rust core (`liblitops_core.so`) with seamless
/// pure-Dart fallback on Web or platforms where the shared library isn't loaded.
class LitOpsRustCore {
  const LitOpsRustCore._();

  /// True when the native Rust library is loaded and active.
  static bool get isNativeLoaded => isNativeRustLoaded;

  /// Zero-allocation VTU USN validator (`1 digit + 2 letters + 2 digits + 2-3 letters + 2-3 digits`).
  static bool isValidUsn(String input) => nativeIsValidUsn(input);

  /// Fast scanner barcode/QR USN extractor (strips `]C1`, null bytes, URLs, `*...*`).
  static String extractUsn(String raw) => nativeExtractUsn(raw);

  /// Fast fuzzy search score (0 = no match, higher = stronger match).
  static int fuzzyScore(String query, String candidate) =>
      nativeFuzzyScore(query, candidate);
}
