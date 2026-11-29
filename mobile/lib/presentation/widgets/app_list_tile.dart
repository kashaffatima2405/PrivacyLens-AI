import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/installed_app.dart';
import '../../data/repositories/app_repository.dart';

/// One row in the installed-apps list. Shows the real icon when
/// Kotlin could load one, otherwise a letter tile — never a fake
/// or stock icon for a different app.
///
/// Part B: icons load lazily, one visible row at a time, through
/// [AppRepository.iconCache]. The list itself loads with no icons,
/// so 422 apps do not block the UI while images are decoded.
class AppListTile extends StatefulWidget {
  const AppListTile({
    super.key,
    required this.app,
    required this.repository,
    required this.onTap,
  });

  final InstalledApp app;
  final AppRepository repository;
  final VoidCallback onTap;

  @override
  State<AppListTile> createState() => _AppListTileState();
}

class _AppListTileState extends State<AppListTile> {
  String? _iconBase64;
  bool _iconRequested = false;

  @override
  void initState() {
    super.initState();
    _iconBase64 = widget.app.iconBase64;
    if (_iconBase64 == null) {
      final cached = widget.repository.iconCache.getCached(
        widget.app.packageName,
      );
      if (cached != null) {
        _iconBase64 = cached;
      } else {
        _loadIcon();
      }
    }
  }

  Future<void> _loadIcon() async {
    if (_iconRequested) return;
    _iconRequested = true;
    final icon = await widget.repository.loadIcon(widget.app.packageName);
    if (!mounted || icon == null) return;
    setState(() => _iconBase64 = icon);
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: _buildIcon(),
        title: Text(
          app.appName.isEmpty ? app.packageName : app.appName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        subtitle: Text(
          app.isSystemApp ? 'System app · ${app.packageName}' : app.packageName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right, color: AppTheme.textMuted),
        onTap: widget.onTap,
      ),
    );
  }

  Widget _buildIcon() {
    if (_iconBase64 != null && _iconBase64!.isNotEmpty) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            base64Decode(_iconBase64!),
            width: 44,
            height: 44,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _fallbackTile(),
          ),
        );
      } catch (_) {
        return _fallbackTile();
      }
    }
    return _fallbackTile();
  }

  Widget _fallbackTile() {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppTheme.tealPrimary,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        widget.app.fallbackLetter,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
