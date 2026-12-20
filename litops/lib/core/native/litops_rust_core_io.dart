import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/foundation.dart';

typedef _ValidateUsnNative = Int32 Function(Pointer<Utf8Like>);
typedef _ValidateUsnDart = int Function(Pointer<Utf8Like>);

typedef _ExtractUsnNative = Pointer<Utf8Like> Function(Pointer<Utf8Like>);
typedef _ExtractUsnDart = Pointer<Utf8Like> Function(Pointer<Utf8Like>);

typedef _FuzzyScoreNative = Int32 Function(Pointer<Utf8Like>, Pointer<Utf8Like>);
typedef _FuzzyScoreDart = int Function(Pointer<Utf8Like>, Pointer<Utf8Like>);

typedef _FreeStringNative = Void Function(Pointer<Utf8Like>);
typedef _FreeStringDart = void Function(Pointer<Utf8Like>);

final class Utf8Like extends Opaque {}

// Minimal malloc/free bindings from libc so we don't need an extra pubspec dependency.
final DynamicLibrary? _libc = _openLibc();

typedef _MallocNative = Pointer<Void> Function(IntPtr);
typedef _MallocDart = Pointer<Void> Function(int);
typedef _FreeNative = Void Function(Pointer<Void>);
typedef _FreeDart = void Function(Pointer<Void>);

final _MallocDart? _malloc = _libc?.lookupFunction<_MallocNative, _MallocDart>('malloc');
final _FreeDart? _free = _libc?.lookupFunction<_FreeNative, _FreeDart>('free');

DynamicLibrary? _openLibc() {
  try {
    if (Platform.isAndroid || Platform.isLinux) {
      return DynamicLibrary.open('libc.so');
    }
    if (Platform.isWindows) {
      return DynamicLibrary.open('msvcrt.dll');
    }
    return DynamicLibrary.process();
  } catch (_) {
    return null;
  }
}

class _RustBindings {
  final _ValidateUsnDart validateUsn;
  final _ExtractUsnDart extractUsn;
  final _FuzzyScoreDart fuzzyScore;
  final _FreeStringDart freeString;

  _RustBindings(DynamicLibrary lib)
      : validateUsn = lib.lookupFunction<_ValidateUsnNative, _ValidateUsnDart>('litops_validate_usn'),
        extractUsn = lib.lookupFunction<_ExtractUsnNative, _ExtractUsnDart>('litops_extract_usn'),
        fuzzyScore = lib.lookupFunction<_FuzzyScoreNative, _FuzzyScoreDart>('litops_fuzzy_score'),
        freeString = lib.lookupFunction<_FreeStringNative, _FreeStringDart>('litops_free_string');
}

_RustBindings? _tryLoad() {
  try {
    if (Platform.isAndroid) {
      return _RustBindings(DynamicLibrary.open('liblitops_core.so'));
    }
    if (Platform.isWindows) {
      return _RustBindings(DynamicLibrary.open('litops_core.dll'));
    }
    if (Platform.isLinux) {
      return _RustBindings(DynamicLibrary.open('liblitops_core.so'));
    }
  } catch (e) {
    debugPrint('[LitOpsRustCore] Native library unavailable, using Dart fallback: $e');
  }
  return null;
}

final _RustBindings? _bindings = _tryLoad();

bool get isNativeRustLoaded => _bindings != null && _malloc != null && _free != null;

Pointer<Utf8Like> _toNativeUtf8(String value) {
  final bytes = utf8.encode(value);
  final ptr = _malloc!(bytes.length + 1).cast<Uint8>();
  final list = ptr.asTypedList(bytes.length + 1);
  list.setAll(0, bytes);
  list[bytes.length] = 0;
  return ptr.cast<Utf8Like>();
}

String _fromNativeUtf8(Pointer<Utf8Like> ptr) {
  if (ptr == nullptr) return '';
  final bytePtr = ptr.cast<Uint8>();
  int len = 0;
  while (bytePtr[len] != 0) {
    len++;
  }
  return utf8.decode(bytePtr.asTypedList(len), allowMalformed: true);
}

final _usnRegex = RegExp(r'^\d[A-Z]{2}\d{2}[A-Z]{2,3}\d{2,3}$');
final _usnTokenRegex = RegExp(r'[A-Z0-9]+');

bool nativeIsValidUsn(String input) {
  if (!isNativeRustLoaded) {
    return _usnRegex.hasMatch(input.trim().toUpperCase());
  }
  final ptr = _toNativeUtf8(input);
  try {
    return _bindings!.validateUsn(ptr) == 1;
  } finally {
    _free!(ptr.cast<Void>());
  }
}

String nativeExtractUsn(String raw) {
  if (!isNativeRustLoaded) {
    var cleaned = raw.replaceAll('\x00', '').trim();
    if (cleaned.length >= 3 && cleaned.substring(0, 3).toUpperCase() == ']C1') {
      cleaned = cleaned.substring(3).trim();
    }
    cleaned = cleaned.replaceAll(RegExp(r'^\*+|\*+$'), '').trim();
    final upper = cleaned.toUpperCase();
    if (_usnRegex.hasMatch(upper)) return upper;
    for (final match in _usnTokenRegex.allMatches(upper)) {
      final token = match.group(0)!;
      if (_usnRegex.hasMatch(token)) return token;
    }
    return upper;
  }
  final inPtr = _toNativeUtf8(raw);
  try {
    final outPtr = _bindings!.extractUsn(inPtr);
    try {
      return _fromNativeUtf8(outPtr);
    } finally {
      _bindings!.freeString(outPtr);
    }
  } finally {
    _free!(inPtr.cast<Void>());
  }
}

int nativeFuzzyScore(String query, String candidate) {
  if (!isNativeRustLoaded) {
    final q = query.trim().toLowerCase();
    final c = candidate.trim().toLowerCase();
    if (q.isEmpty) return 1;
    if (c.isEmpty) return 0;
    if (c == q) return 1000;
    if (c.startsWith(q)) return 800 - (c.length - q.length).clamp(0, 200);
    final pos = c.indexOf(q);
    if (pos >= 0) return 500 - pos.clamp(0, 200);
    return 0;
  }
  final qPtr = _toNativeUtf8(query);
  final cPtr = _toNativeUtf8(candidate);
  try {
    return _bindings!.fuzzyScore(qPtr, cPtr);
  } finally {
    _free!(qPtr.cast<Void>());
    _free!(cPtr.cast<Void>());
  }
}
