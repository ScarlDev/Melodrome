import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_constants.dart';
import '../../core/config/streaming_quality.dart';
import '../../core/logging/app_logger.dart';
import '../../core/performance/memory_tuning.dart';
import '../providers/core_providers.dart';
import '../theme/melodrome_theme.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final qualityConfig = ref.watch(streamingQualityProvider);
    final imageCache = PaintingBinding.instance.imageCache;
    final usedMb = (imageCache.currentSizeBytes / (1024 * 1024))
        .toStringAsFixed(1);
    final limitMb = (AppConstants.maxImageCacheBytes / (1024 * 1024))
        .toStringAsFixed(0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
      children: [
        const Text(
          'Ajustes y Calidad',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 18),
        _SettingsSectionCard(
          title: 'Servidor Navidrome conectado',
          icon: Icons.dns_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoRow(
                label: 'URL',
                value: authState.credentials?.serverUrl ?? 'N/D',
              ),
              const SizedBox(height: 8),
              _InfoRow(
                label: 'Usuario',
                value: authState.credentials?.username ?? 'N/D',
              ),
              const SizedBox(height: 8),
              _InfoRow(
                label: 'Protocolo',
                value:
                    'OpenSubsonic ${AppConstants.subsonicApiVersion} (Sal + MD5)',
              ),
              if (authState.serverInfo?.serverVersion != null) ...[
                const SizedBox(height: 8),
                _InfoRow(
                  label: 'Versión Navidrome',
                  value: authState.serverInfo!.serverVersion!,
                ),
              ],
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent),
                ),
                onPressed: () {
                  ref.read(authControllerProvider.notifier).logout();
                },
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Cerrar sesión'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SettingsSectionCard(
          title: 'Calidad de streaming y Transcoding',
          icon: Icons.tune_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Calidad en Wi-Fi / Escritorio',
                style: TextStyle(
                  color: MelodromeColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<StreamingQuality>(
                initialValue: qualityConfig.wifiOrDesktopQuality,
                items: [
                  for (final q in StreamingQuality.values)
                    DropdownMenuItem(value: q, child: Text(q.label)),
                ],
                onChanged: (next) {
                  if (next != null) {
                    ref
                        .read(streamingQualityProvider.notifier)
                        .updateConfig(
                          qualityConfig.copyWith(wifiOrDesktopQuality: next),
                        );
                  }
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'Calidad en Datos móviles / Ahorro',
                style: TextStyle(
                  color: MelodromeColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<StreamingQuality>(
                initialValue: qualityConfig.mobileDataQuality,
                items: [
                  for (final q in StreamingQuality.values)
                    DropdownMenuItem(value: q, child: Text(q.label)),
                ],
                onChanged: (next) {
                  if (next != null) {
                    ref
                        .read(streamingQualityProvider.notifier)
                        .updateConfig(
                          qualityConfig.copyWith(mobileDataQuality: next),
                        );
                  }
                },
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: MelodromeColors.accent,
                title: const Text(
                  'Activar perfil de ahorro / datos móviles',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  'Activo ahora: ${qualityConfig.activeQuality.label}',
                  style: const TextStyle(
                    color: MelodromeColors.accentBright,
                    fontSize: 12.5,
                  ),
                ),
                value: qualityConfig.useMobileProfile,
                onChanged: (enabled) {
                  ref
                      .read(streamingQualityProvider.notifier)
                      .updateConfig(
                        qualityConfig.copyWith(useMobileProfile: enabled),
                      );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SettingsSectionCard(
          title: 'Presupuesto de memoria (RAM)',
          icon: Icons.memory_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoRow(
                label: 'Caché de carátulas en RAM',
                value:
                    '$usedMb MB / $limitMb MB (${imageCache.currentSize} bitmaps)',
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  MemoryTuning.clearImageCache();
                  setState(() {});
                },
                icon: const Icon(Icons.cleaning_services_rounded, size: 18),
                label: const Text('Liberar caché de imágenes en RAM'),
              ),
              if (AppLogger.logFilePath != null) ...[
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                _InfoRow(
                  label: 'Registro de diagnóstico',
                  value: AppLogger.logFilePath!,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    await AppLogger.flush();
                    await Clipboard.setData(
                      ClipboardData(text: AppLogger.logFilePath!),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Ruta del registro copiada.'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Copiar ruta del log'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  const _SettingsSectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: MelodromeColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MelodromeColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: MelodromeColors.accent, size: 20),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 140,
          child: Text(
            label,
            style: const TextStyle(
              color: MelodromeColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
            ),
          ),
        ),
      ],
    );
  }
}
