import 'package:flutter/material.dart';

import '../models/quran_models.dart';
import '../theme/quran_theme.dart';

class SettingsBottomSheet extends StatefulWidget {
  final double currentFontSize;
  final Function(double) onFontSizeChanged;
  final String currentThemeMode;
  final Function(String) onThemeModeChanged;
  final bool useUthmanicScript;
  final ValueChanged<bool>? onUthmanicScriptChanged;
  final double currentSpeed;
  final ValueChanged<double> onSpeedChanged;
  final RepeatModeOption currentRepeatMode;
  final ValueChanged<RepeatModeOption> onRepeatModeChanged;

  const SettingsBottomSheet({
    super.key,
    required this.currentFontSize,
    required this.onFontSizeChanged,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    this.useUthmanicScript = true,
    this.onUthmanicScriptChanged,
    required this.currentSpeed,
    required this.onSpeedChanged,
    required this.currentRepeatMode,
    required this.onRepeatModeChanged,
  });

  @override
  State<SettingsBottomSheet> createState() => _SettingsBottomSheetState();
}

class _SettingsBottomSheetState extends State<SettingsBottomSheet> {
  late double _fontSize;
  late String _themeMode;
  late bool _useUthmanic;
  late double _speed;
  late RepeatModeOption _repeatMode;

  @override
  void initState() {
    super.initState();
    _fontSize = widget.currentFontSize;
    _themeMode = widget.currentThemeMode;
    _useUthmanic = widget.useUthmanicScript;
    _speed = widget.currentSpeed;
    _repeatMode = widget.currentRepeatMode;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSepia = !isDark && theme.scaffoldBackgroundColor == QuranTheme.sepiaBackground;

    final sheetBg = isDark
        ? QuranTheme.darkSurface
        : isSepia
            ? QuranTheme.sepiaSurface
            : QuranTheme.mushafPaperBackground;

    final textColor = theme.colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
      decoration: BoxDecoration(
        color: sheetBg,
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
                "إعدادات القراءة والتلاوة",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, color: textColor),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(),
          const SizedBox(height: 12),

          // --- SECTION 1: Recitation Speed Control ---
          Text(
            "سرعة التلاوة: ${_speed}x",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textColor),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildSpeedChoiceChip(0.75, "0.75x", theme),
              _buildSpeedChoiceChip(1.0, "1.0x (عادي)", theme),
              _buildSpeedChoiceChip(1.25, "1.25x", theme),
              _buildSpeedChoiceChip(1.5, "1.5x", theme),
              _buildSpeedChoiceChip(1.75, "1.75x", theme),
              _buildSpeedChoiceChip(2.0, "2.0x", theme),
            ],
          ),
          Row(
            children: [
              Text("0.5x", style: TextStyle(fontSize: 12, color: textColor.withValues(alpha: 0.7))),
              Expanded(
                child: Slider(
                  value: _speed.clamp(0.5, 2.5),
                  min: 0.5,
                  max: 2.5,
                  divisions: 20,
                  activeColor: theme.colorScheme.primary,
                  onChanged: (value) {
                    setState(() => _speed = double.parse(value.toStringAsFixed(2)));
                    widget.onSpeedChanged(_speed);
                  },
                ),
              ),
              Text("2.5x", style: TextStyle(fontSize: 12, color: textColor.withValues(alpha: 0.7))),
            ],
          ),

          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),

          // --- SECTION 2: Verse & Surah Repeat Control ---
          Text(
            "تكرار الآية أو السورة (للحفظ والمراجعة)",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textColor),
          ),
          const SizedBox(height: 8),
          Column(
            children: [
              RadioListTile<RepeatModeOption>(
                contentPadding: EdgeInsets.zero,
                title: Text("بدون تكرار", style: TextStyle(fontSize: 13, color: textColor)),
                value: RepeatModeOption.off,
                groupValue: _repeatMode,
                activeColor: theme.colorScheme.primary,
                onChanged: (mode) {
                  if (mode != null) {
                    setState(() => _repeatMode = mode);
                    widget.onRepeatModeChanged(mode);
                  }
                },
              ),
              RadioListTile<RepeatModeOption>(
                contentPadding: EdgeInsets.zero,
                title: Text("تكرار الآية الحالية (تكرار مستمر للآية)", style: TextStyle(fontSize: 13, color: textColor)),
                subtitle: Text("تعيد الآية تلقائياً عند نهايتها (تفيد في الحفظ)", style: TextStyle(fontSize: 11, color: textColor.withValues(alpha: 0.65))),
                value: RepeatModeOption.repeatVerse,
                groupValue: _repeatMode,
                activeColor: theme.colorScheme.primary,
                onChanged: (mode) {
                  if (mode != null) {
                    setState(() => _repeatMode = mode);
                    widget.onRepeatModeChanged(mode);
                  }
                },
              ),
              RadioListTile<RepeatModeOption>(
                contentPadding: EdgeInsets.zero,
                title: Text("تكرار السورة كاملة", style: TextStyle(fontSize: 13, color: textColor)),
                subtitle: Text("تعيد تشغيل السورة من البداية عند انتهائها", style: TextStyle(fontSize: 11, color: textColor.withValues(alpha: 0.65))),
                value: RepeatModeOption.repeatSurah,
                groupValue: _repeatMode,
                activeColor: theme.colorScheme.primary,
                onChanged: (mode) {
                  if (mode != null) {
                    setState(() => _repeatMode = mode);
                    widget.onRepeatModeChanged(mode);
                  }
                },
              ),
            ],
          ),

          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),

          // --- SECTION 3: Reading Appearance Settings ---
          Text(
            "حجم الخط: ${_fontSize.toInt()}",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textColor),
          ),
          Row(
            children: [
              Text("A-", style: TextStyle(fontSize: 14, color: textColor)),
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
              Text("A+", style: TextStyle(fontSize: 22, color: textColor)),
            ],
          ),

          const SizedBox(height: 12),

          if (widget.onUthmanicScriptChanged != null) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                "الرسم العثماني",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textColor),
              ),
              subtitle: Text(
                _useUthmanic ? "عرض النص بالرسم العثماني" : "عرض النص بالإملاء الميسر",
                style: TextStyle(
                  fontSize: 12,
                  color: textColor.withValues(alpha: 0.65),
                ),
              ),
              value: _useUthmanic,
              activeColor: theme.colorScheme.primary,
              onChanged: (value) {
                setState(() => _useUthmanic = value);
                widget.onUthmanicScriptChanged?.call(value);
              },
            ),
            const SizedBox(height: 8),
          ],

          Text(
            "وضع المظهر",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textColor),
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
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSpeedChoiceChip(double speed, String label, ThemeData theme) {
    final isSelected = (_speed - speed).abs() < 0.01;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: theme.colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : theme.colorScheme.onSurface,
        fontSize: 12,
      ),
      onSelected: (selected) {
        if (selected) {
          setState(() => _speed = speed);
          widget.onSpeedChanged(speed);
        }
      },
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
