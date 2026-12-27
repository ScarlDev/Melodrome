import 'dart:io';

import 'package:melodrome/core/config/app_constants.dart';
import 'package:melodrome/core/network/dio_provider.dart';
import 'package:melodrome/data/datasources/subsonic_api_client.dart';

Future<void> main() async {
  final dio = createSubsonicDio();
  final client = SubsonicApiClient(dio: dio);

  stdout.writeln(
    'Verificando conexión HTTPS OpenSubsonic contra ${AppConstants.defaultServerUrl}/rest/ping.view ...',
  );

  try {
    final info = await client.probeServer(AppConstants.defaultServerUrl);
    stdout.writeln('Respuesta OpenSubsonic recibida correctamente:');
    stdout.writeln('  • Servidor:      ${info.type ?? "desconocido"}');
    stdout.writeln('  • Versión srv:   ${info.serverVersion ?? "N/D"}');
    stdout.writeln('  • API Subsonic:  ${info.apiVersion}');
    stdout.writeln('  • OpenSubsonic:  ${info.openSubsonic}');
  } finally {
    dio.close();
  }
}
