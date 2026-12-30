// Buscador de las listas.

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'app_icon.dart';

/// Campo de una línea con lupa; llama a [onChanged] con cada cambio.
class AppSearchField extends StatelessWidget {
  const AppSearchField({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      height: 36,
      child: TextField(
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: TextStyle(fontSize: 14, color: t.ink),
        decoration: InputDecoration(
          isCollapsed: true,
          filled: true,
          fillColor: t.surface,
          hintText: hint,
          hintStyle: TextStyle(color: t.muted),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          prefixIcon: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: AppIconView(AppIcon.search, color: t.muted, size: 16),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 36),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: t.borderStrong),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: t.accent, width: 2),
          ),
        ),
      ),
    );
  }
}
