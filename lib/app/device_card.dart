import 'package:flutter/material.dart';

import 'device_api.dart';

/// Display-only camera card. A thumbnail is a saved capture, not live video.
class DeviceCard extends StatelessWidget {
  const DeviceCard({super.key, required this.device, this.onTap});
  final DemoDevice device;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = switch (device.online) {
      true => '在线',
      false => '离线',
      null => '状态未知',
    };
    final statusColor = device.online == true
        ? const Color(0xFF16845B)
        : colors.onSurfaceVariant;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side:
              BorderSide(color: colors.outlineVariant.withValues(alpha: .55))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: colors.primaryContainer.withValues(alpha: .55),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.videocam_outlined,
                    color: colors.primary, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(device.name.trim().isEmpty ? '未命名设备' : device.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600)),
                      if (device.product.trim().isNotEmpty)
                        Text(device.product,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: colors.onSurfaceVariant)),
                    ]),
              ),
            ]),
          ),
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              if (device.thumbnail == null)
                const _CoverPlaceholder(label: '暂无抓拍')
              else
                Image.network(device.thumbnail!,
                    key: ValueKey('cover-${device.id}-${device.thumbnail}'),
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    loadingBuilder: (context, child, progress) =>
                        progress == null
                            ? child
                            : const _CoverPlaceholder(label: '正在加载抓拍'),
                    errorBuilder: (_, __, ___) =>
                        const _CoverPlaceholder(label: '抓拍暂不可用', failed: true)),
              if (device.thumbnail != null && device.thumbnailAt != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 20, 12, 10),
                    decoration: const BoxDecoration(
                        gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xAA000000)],
                    )),
                    child: Text('最近抓拍  ${_time(device.thumbnailAt!)}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                _InfoBadge(
                    label: status,
                    icon: Icons.circle,
                    color: statusColor,
                    smallIcon: true),
                if (device.isOwner == false)
                  _InfoBadge(
                      label: '共享设备',
                      icon: Icons.people_outline,
                      color: colors.primary),
                if (device.batteryPercent != null)
                  _InfoBadge(
                      label:
                          '${device.charging ? '充电中 · ' : ''}${device.batteryPercent}%',
                      icon: device.charging
                          ? Icons.battery_charging_full
                          : device.batteryLow
                              ? Icons.battery_alert_outlined
                              : Icons.battery_std,
                      color: device.batteryLow && !device.charging
                          ? colors.error
                          : colors.onSurfaceVariant),
              ]),
              if (device.online == false && device.offlineAt != null) ...[
                const SizedBox(height: 8),
                Text('离线于 ${_time(device.offlineAt!)}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant)),
              ],
              const SizedBox(height: 8),
              Text('设备 ID  ${device.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant)),
            ]),
          ),
        ]),
      ),
    );
  }

  static String _time(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge(
      {required this.label,
      required this.icon,
      required this.color,
      this.smallIcon = false});
  final String label;
  final IconData icon;
  final Color color;
  final bool smallIcon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(7)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: smallIcon ? 7 : 14, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w500)),
        ]),
      );
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({required this.label, this.failed = false});
  final String label;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
            colors.surfaceContainerLow,
            colors.surfaceContainerHighest
          ])),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(
            failed
                ? Icons.image_not_supported_outlined
                : Icons.videocam_outlined,
            size: 36,
            color: colors.onSurfaceVariant.withValues(alpha: .6)),
        const SizedBox(height: 10),
        Text(label,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12)),
      ]),
    );
  }
}
