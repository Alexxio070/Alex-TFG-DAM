// Barra superior de las pantallas: título y un botón a la izquierda (menú, cerrar o volver).

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'app_icon.dart';

/// Barra con [title] y un botón [icon] que llama a [onIcon]; por defecto, el de abrir el menú.
class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    required this.title,
    required this.onIcon,
    this.icon = AppIcon.menu,
    this.iconLabel = 'Abrir menú',
    this.borderColor,
    this.trailing,
  });

  final String title;
  final VoidCallback onIcon;
  final AppIcon icon;
  final String iconLabel;
  final Color? borderColor;

  /// Botón de la derecha.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final topPadding = MediaQuery.paddingOf(context).top;
    return Container(
      height: 64 + topPadding,
      padding: EdgeInsets.fromLTRB(12, topPadding, 12, 0),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: borderColor ?? t.border)),
      ),
      child: Row(
        children: [
          TopBarButton(icon: icon, label: iconLabel, onTap: onIcon),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.18,
                color: t.ink,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Botón cuadrado con icono de la barra superior.
class TopBarButton extends StatelessWidget {
  const TopBarButton({super.key, required this.icon, required this.label, required this.onTap});

  final AppIcon icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: AppIconView(icon, color: context.tokens.ink, size: 24)),
        ),
      ),
    );
  }
}
