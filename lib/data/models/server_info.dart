import 'json_helpers.dart';

/// Metadatos devueltos por `/rest/ping.view` en servidores OpenSubsonic/Navidrome.
class ServerInfo {
  const ServerInfo({
    required this.status,
    required this.apiVersion,
    this.type,
    this.serverVersion,
    this.openSubsonic = false,
  });

  final String status;
  final String apiVersion;
  final String? type;
  final String? serverVersion;
  final bool openSubsonic;

  bool get isOk => status == 'ok';

  factory ServerInfo.fromSubsonicEnvelope(Map<String, dynamic> envelope) {
    return ServerInfo(
      status: JsonHelpers.asString(envelope['status'], 'unknown'),
      apiVersion: JsonHelpers.asString(envelope['version'], '1.16.1'),
      type: JsonHelpers.asNullableString(envelope['type']),
      serverVersion: JsonHelpers.asNullableString(envelope['serverVersion']),
      openSubsonic: JsonHelpers.asBool(envelope['openSubsonic']),
    );
  }

  @override
  String toString() =>
      'ServerInfo(status: $status, type: $type, serverVersion: $serverVersion, '
      'apiVersion: $apiVersion, openSubsonic: $openSubsonic)';
}
