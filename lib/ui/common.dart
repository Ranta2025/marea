import 'package:material_ui/material_ui.dart';

import '../domain/journal.dart';
import '../state/app_model.dart';
import 'palette.dart';

/// Applies a change and offers to undo it. False when it was not valid; the
/// reason is shown.
bool applyChange(
  BuildContext context,
  Journal Function(Journal) change,
  String message,
) {
  final model = AppScope.of(context);
  final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  final before = model.journal;
  try {
    model.update(change(before));
  } on JournalException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      persist: false,
      action: SnackBarAction(
        label: 'Deshacer',
        onPressed: () => model.update(before),
      ),
    ),
  );
  return true;
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
    ),
  );
}

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(fontSize: 16, height: 1.4, color: context.colors.muted),
  );
}

/// A surface that groups what belongs together.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// A number with buttons to lower and raise it.
class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget button(IconData icon, String tip, int next) => IconButton.filled(
      style: IconButton.styleFrom(
        backgroundColor: colors.soft,
        foregroundColor: colors.ink,
        minimumSize: const Size(48, 48),
      ),
      tooltip: tip,
      onPressed: next < min || next > max ? null : () => onChanged(next),
      icon: Icon(icon),
    );
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
        button(Icons.remove, 'Menos: $label', value - 1),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48),
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
        button(Icons.add, 'Más: $label', value + 1),
      ],
    );
  }
}

class ChoicePill extends StatelessWidget {
  const ChoicePill(
    this.label, {
    super.key,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.main : colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? colors.deep : colors.soft,
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                color: selected ? colors.onMain : colors.ink,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A label and its value, which goes below when both do not fit.
class ValueRow extends StatelessWidget {
  const ValueRow(this.label, this.value, this.onTap, {super.key});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 56),
      width: double.infinity,
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text(label, style: const TextStyle(fontSize: 16)),
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: context.colors.deep,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
