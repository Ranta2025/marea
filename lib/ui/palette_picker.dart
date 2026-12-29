import 'package:material_ui/material_ui.dart';

import '../state/app_model.dart';
import 'palette.dart';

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
