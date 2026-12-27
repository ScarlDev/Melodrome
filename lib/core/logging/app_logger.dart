import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../errors/subsonic_exception.dart';

/// Registro de diagnóstico ligero en disco (rotación a 512 KB, sin datos sensibles).
///
/// Ubicación:
/// - Fedora Linux: `~/.local/share/dev.houseoconnection.melodrome/melodrome.log`
/// - Android: directorio privado de soporte de la app.
abstract final class AppLogger {
  static const int _maxBytes = 512 * 1024;
  static File? _file;
  static IOSink? _sink;
  static final List<String> _pending = [];

  static String? get logFilePath => _file?.path;

  static Future<void> init() async {
    try {
      final dir = await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      final file = File('${dir.path}/melodrome.log');
      if (await file.exists() && await file.length() > _maxBytes) {
        final old = File('${dir.path}/melodrome.old.log');
        if (await old.exists()) await old.delete();
        await file.rename(old.path);
      }
      _file = File('${dir.path}/melodrome.log');
      _sink = _file!.openWrite(mode: FileMode.append);
      for (final line in _pending) {
        _sink!.writeln(line);
      }
      _pending.clear();
      info('Melodrome iniciado (${Platform.operatingSystem})');
    } catch (_) {
      // Sin registro en disco si el directorio no está disponible.
    }
  }

  static void info(String message) => _write('INFO', message);

  static void warn(String message) => _write('WARN', message);

  static void error(String message, [Object? error, StackTrace? stack]) {
    final buffer = StringBuffer(message);
    if (error != null) buffer.write(' | $error');
    if (stack != null) {
      final frames = stack.toString().split('\n').take(8).join('\n    ');
      buffer.write('\n    $frames');
    }
    _write('ERROR', buffer.toString());
  }

  static void _write(String level, String message) {
    final safe = SubsonicException.sanitizeSensitiveParams(message);
    final line = '${DateTime.now().toIso8601String()} [$level] $safe';
    if (kDebugMode) debugPrint(line);
    final sink = _sink;
    if (sink == null) {
      if (_pending.length < 200) _pending.add(line);
      return;
    }
    sink.writeln(line);
  }

  static Future<void> flush() async {
    try {
      await _sink?.flush();
    } catch (_) {}
  }
}
