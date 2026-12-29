import 'package:material_ui/material_ui.dart';

import '../state/app_model.dart';
import 'common.dart';
import 'palette.dart';

Future<void> showPalettePicker(BuildContext context) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Colores'),
          const SizedBox(height: 4),
          const Muted(
            'Elige el que más te guste. Puedes cambiarlo cuando quieras.',
          ),
          const SizedBox(height: 16),
          const PaletteChoices(),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Listo'),
          ),
        ],
      ),
    ),
  ),
);

class PaletteChoices extends StatelessWidget {
  const PaletteChoices({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final selected = Palette.byId(model.settings.palette);
    return LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final p in Palette.all)
            SizedBox(
              width: (box.maxWidth - 24) / 3,
              child: Semantics(
                button: true,
                selected: p == selected,
                child: Material(
                  color: p.background,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: p == selected ? p.deep : p.soft,
                      width: p == selected ? 3 : 1,
                    ),
                  ),
                  child: InkWell(
                    onTap: () => model.updateSettings(
                      model.settings.copyWith(palette: p.id),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Row(
                              children: [
                                for (final c in [p.main, p.soft, p.period])
                                  Expanded(
                                    child: ColoredBox(
                                      color: c,
                                      child: const SizedBox(height: 34),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            p.name,
                            style: TextStyle(
                              color: p.ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The current color, one tap away from the others.
class PaletteButton extends StatelessWidget {
  const PaletteButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return IconButton(
      tooltip: 'Cambiar colores',
      style: IconButton.styleFrom(
        backgroundColor: colors.surface,
        minimumSize: const Size(48, 48),
      ),
      onPressed: () => showPalettePicker(context),
      icon: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: colors.main,
          shape: BoxShape.circle,
          border: Border.all(color: colors.deep, width: 1.5),
        ),
      ),
    );
  }
}
