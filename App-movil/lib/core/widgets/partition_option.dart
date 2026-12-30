// Partición que se puede elegir en una lista.

import 'package:flutter/material.dart';

import '../../data/models/metrics.dart';
import '../../data/models/settings.dart';
import '../theme/app_tokens.dart';
import 'app_icon.dart';

/// Una partición con su uso; lleva una marca si está elegida.
class PartitionOption extends StatelessWidget {
  const PartitionOption({
    super.key,
    required this.partition,
    required this.selected,
    required this.unit,
    required this.onTap,
  });

  final Partition partition;
  final bool selected;
  final StorageUnit unit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = selected ? t.accent : t.ink;
    final size =
        '${unit.format(partition.usedGb)} / '
        '${unit.format(partition.totalGb, decimals: 0)} ${unit.label}';
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? t.accent.withValues(alpha: 0x14 / 255) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          partition.mount,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: kMonoFont,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                        Text(
                          '${partition.device} · $size',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: t.muted),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    AppIconView(AppIcon.check, color: color, size: 20, strokeWidth: 2.2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
