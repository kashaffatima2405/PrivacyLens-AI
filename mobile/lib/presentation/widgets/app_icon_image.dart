import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Reusable app-icon image: lazy load through the shared cache,
/// letter fallback when no icon exists. Used by Home recent scans,
/// Radar nodes, the Passport, and the X-Ray.
class AppIconImage extends StatefulWidget {
  const AppIconImage({
    super.key,
    required this.packageName,
    required this.appName,
    this.size = 40,
    this.iconBase64,
  });

  final String packageName;
  final String appName;
  final double size;
  final String? iconBase64;

  @override
  State<AppIconImage> createState() => _AppIconImageState();
}

class _AppIconImageState extends State<AppIconImage> {
  String? _iconBase64;

  @override
  void initState() {
    super.initState();
    _iconBase64 = widget.iconBase64;
  }

  @override
  Widget build(BuildContext context) {
    if (_iconBase64 != null && _iconBase64!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(widget.size * 0.22),
        child: Image.memory(
          base64Decode(_iconBase64!),
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          errorBuilder:
              (_, _, _) => _LetterAvatar(
                appName: widget.appName,
                size: widget.size,
              ),
        ),
      );
    }
    return _LetterAvatar(appName: widget.appName, size: widget.size);
  }
}

class _LetterAvatar extends StatelessWidget {
  const _LetterAvatar({required this.appName, required this.size});

  final String appName;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = appName.isEmpty ? '?' : appName[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppTheme.brandGradient,
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: size * 0.45,
        ),
      ),
    );
  }
}
