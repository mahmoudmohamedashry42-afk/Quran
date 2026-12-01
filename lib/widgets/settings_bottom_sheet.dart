import 'package:flutter/material.dart';

import '../services/remote_config_service.dart';

class SettingsBottomSheet extends StatefulWidget {
  final double currentFontSize;
  final Function(double) onFontSizeChanged;
  final String currentThemeMode;
  final Function(String) onThemeModeChanged;
  final bool useUthmanicScript;
  final ValueChanged<bool>? onUthmanicScriptChanged;

  const SettingsBottomSheet({
    super.key,
    required this.currentFontSize,
    required this.onFontSizeChanged,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    this.useUthmanicScript = true,
    this.onUthmanicScriptChanged,
  });

  @override
  State<SettingsBottomSheet> createState() => _SettingsBottomSheetState();
}

class _SettingsBottomSheetState extends State<SettingsBottomSheet> {
  late double _fontSize;
  late String _themeMode;
  late bool _useUthmanic;

  @override
  void initState() {
    super.initState();
    _fontSize = widget.currentFontSize;
    _themeMode = widget.currentThemeMode;
    _useUthmanic = widget.useUthmanicScript;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "إعدادات القراءة والمظهر",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(),
          const SizedBox(height: 12),

          // Font Size Slider
          Text(
            "حجم الخط: ${_fontSize.toInt()}",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          Row(
            children: [
              const Text("A-", style: TextStyle(fontSize: 14)),
              Expanded(
                child: Slider(
                  value: _fontSize,
                  min: 16.0,
                  max: 36.0,
                  divisions: 10,
                  activeColor: theme.colorScheme.primary,
                  onChanged: (value) {
                    setState(() => _fontSize = value);
                    widget.onFontSizeChanged(value);
                  },
                ),
              ),
              const Text("A+", style: TextStyle(fontSize: 22)),
            ],
          ),

          const SizedBox(height: 12),

          // Uthmanic vs Plain Arabic script toggle
          if (widget.onUthmanicScriptChanged != null) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                "الرسم العثماني",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: Text(
                _useUthmanic ? "عرض النص بالرسم العثماني" : "عرض النص بالإملاء الميسر",
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
              value: _useUthmanic,
              activeThumbColor: theme.colorScheme.primary,
              onChanged: (value) {
                setState(() => _useUthmanic = value);
                widget.onUthmanicScriptChanged?.call(value);
              },
            ),
            const SizedBox(height: 8),
          ],

          // Theme Mode Selector
          const Text(
            "وضع المظهر",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildThemeChoiceChip("تلقائي", "system", theme),
              _buildThemeChoiceChip("فاتح", "light", theme),
              _buildThemeChoiceChip("داكن", "dark", theme),
              _buildThemeChoiceChip("سيبيا (ورقي)", "sepia", theme),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),

          // Remote Content Sync Section
          const Text(
            "تحديث المحتوى عن بُعد",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: RemoteConfigService.instance,
            builder: (context, _) {
              final syncService = RemoteConfigService.instance;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (syncService.syncStatusMessage != null) ...[
                    Text(
                      syncService.syncStatusMessage!,
                      style: TextStyle(
                        fontSize: 12,
                        color: syncService.syncStatusMessage!.contains('نجاح')
                            ? Colors.green.shade700
                            : Colors.orange.shade800,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: syncService.isSyncing
                          ? null
                          : () async {
                              await syncService.syncContent();
                            },
                      icon: syncService.isSyncing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.sync, size: 18),
                      label: Text(
                        syncService.isSyncing ? 'جاري التحديث...' : 'تحديث المحتوى',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildThemeChoiceChip(String label, String value, ThemeData theme) {
    final isSelected = _themeMode == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: theme.colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : theme.colorScheme.onSurface,
      ),
      onSelected: (selected) {
        if (selected) {
          setState(() => _themeMode = value);
          widget.onThemeModeChanged(value);
        }
      },
    );
  }
}
