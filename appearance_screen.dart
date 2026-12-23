import 'package:flutter/material.dart';
import 'package:nebula/core/app_state.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/widgets/settings_widgets.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SettingsPage(
      title: 'Apparence',
      children: [
        const SettingsLabel('Mode de couleur'),
        _themeSelector(p),
        const SettingsLabel('Style de police'),
        _fontSelector(context, p),
      ],
    );
  }

  Widget _themeSelector(AppPalette p) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppState.themeMode,
      builder: (context, mode, _) {
        Widget option(String label, ThemeMode value, Widget preview) {
          final selected = mode == value;
          return Expanded(
            child: GestureDetector(
              onTap: () => AppState.setThemeMode(value),
              child: Column(
                children: [
                  Container(
                    height: 78,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected ? p.accent : p.border,
                        width: selected ? 2.2 : 1,
                      ),
                    ),
                    child: preview,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color: selected ? p.text : p.muted,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            option('Clair', ThemeMode.light, _mini(AppPalette.light)),
            const SizedBox(width: 10),
            option('Sombre', ThemeMode.dark, _mini(AppPalette.dark)),
            const SizedBox(width: 10),
            option(
              'Système',
              ThemeMode.system,
              Row(children: [
                Expanded(child: _mini(AppPalette.light)),
                Expanded(child: _mini(AppPalette.dark)),
              ]),
            ),
          ],
        );
      },
    );
  }

  Widget _mini(AppPalette c) {
    return Container(
      color: c.bg,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 34, height: 4, color: c.muted),
          const SizedBox(height: 4),
          Container(width: 22, height: 4, color: c.muted),
          const Spacer(),
          Align(
            alignment: Alignment.bottomRight,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fontSelector(BuildContext context, AppPalette p) {
    const options = [
      ('serif', 'Par défaut (serif)'),
      ('sans', 'Sans-serif'),
      ('system', 'Système'),
    ];
    return ValueListenableBuilder<String>(
      valueListenable: AppState.fontStyle,
      builder: (context, current, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SettingsGroup(children: [
              for (final o in options)
                SettingsRow(
                  title: o.$2,
                  trailing: o.$1 == current
                      ? Icon(Icons.check_rounded, color: p.text)
                      : null,
                  onTap: () => AppState.setFontStyle(o.$1),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Text(
                'Ulysse écrit avec la police que tu choisis.',
                style: AppFonts.content(context, size: 16, color: p.muted),
              ),
            ),
          ],
        );
      },
    );
  }
}
