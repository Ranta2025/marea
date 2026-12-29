import 'cycle_status.dart';
import 'day.dart';
import 'journal.dart';

/// Something short that may help today, and who says so.
class Tip {
  const Tip(this.text, this.source);

  final String text;
  final TipSource source;
}

/// Every tip restates one of these pages, read on 2026-12-29. None of them says
/// which medicine to take: that is for her doctor.
enum TipSource {
  pain(
    'MedlinePlus',
    'https://medlineplus.gov/spanish/ency/article/003150.htm',
  ),
  pms('MedlinePlus', 'https://medlineplus.gov/spanish/ency/article/001505.htm'),
  nhsPain('NHS', 'https://www.nhs.uk/conditions/period-pain/'),
  nhsPeriods('NHS', 'https://www.nhs.uk/conditions/periods/'),
  nhsPms('NHS', 'https://www.nhs.uk/conditions/pre-menstrual-syndrome/'),
  nhsHeavy('NHS', 'https://www.nhs.uk/conditions/heavy-periods/'),
  fda(
    'FDA',
    'https://www.fda.gov/consumers/consumer-updates/'
        'facts-tampons-and-how-use-them-safely',
  );

  const TipSource(this.publisher, this.url);
  final String publisher;
  final String url;
}

const _comfort = [
  Tip(
    'Una almohadilla tibia en el bajo vientre alivia los cólicos. No te '
    'duermas con ella encendida.',
    TipSource.pain,
  ),
  Tip('Una ducha o un baño caliente puede aflojar el dolor.', TipSource.pain),
  Tip(
    'Masajea el bajo vientre en círculos suaves, con la punta de los dedos.',
    TipSource.pain,
  ),
  Tip('Beber algo caliente también puede aliviar.', TipSource.pain),
  Tip(
    'Caminar, nadar o hacer yoga suave puede aliviar los cólicos.',
    TipSource.nhsPain,
  ),
];

const _drink = Tip(
  'Bebe bastante agua y evita el café, los refrescos y el alcohol: ayuda a '
  'reducir la hinchazón.',
  TipSource.pms,
);
const _sleep = Tip(
  'Procura dormir bastante: ayuda con las molestias de antes del período.',
  TipSource.nhsPms,
);

const _period = [
  ..._comfort,
  Tip(
    'El sangrado suele ser más fuerte los dos primeros días.',
    TipSource.nhsPeriods,
  ),
  Tip(
    'Si usas tampones, cámbialos cada 4 a 8 horas, nunca más de 8.',
    TipSource.fda,
  ),
  Tip(
    'Si tienes que cambiarte cada una o dos horas, o dura más de 7 días, '
    'coméntalo con tu médico.',
    TipSource.nhsHeavy,
  ),
];

const _before = [
  _drink,
  _sleep,
  Tip(
    'Come poco y más seguido, sin pasar más de 3 horas entre comidas.',
    TipSource.pms,
  ),
  Tip('Estos días conviene limitar la sal y el azúcar.', TipSource.pms),
  Tip(
    'Un poco de ejercicio estos días hace más leves las molestias.',
    TipSource.pms,
  ),
];

const _rest = [
  Tip(
    'Es común que un ciclo dure entre 21 y 35 días. No todos son de 28.',
    TipSource.nhsPeriods,
  ),
  Tip(
    'Un período suele durar entre 2 y 7 días. Lo más habitual son 5.',
    TipSource.nhsPeriods,
  ),
  Tip(
    'Anotar tus síntomas durante al menos dos ciclos le sirve mucho a tu '
    'médico.',
    TipSource.nhsPms,
  ),
  Tip(
    'Hacer ejercicio todo el mes, y no solo esos días, hace más leves los '
    'síntomas.',
    TipSource.pms,
  ),
  Tip(
    'Si sangras entre un período y otro, conviene que te vea un médico.',
    TipSource.nhsPeriods,
  ),
];

const _late = Tip(
  'Es común que un ciclo llegue a durar hasta 35 días.',
  TipSource.nhsPeriods,
);
const _test = Tip(
  'Si tuviste relaciones y se atrasa, una prueba de embarazo te saca la duda.',
  TipSource.nhsPeriods,
);

/// The tip of [status.today]: about what she noted, or else about the moment
/// of the cycle. The same one all day.
Tip tipOf(Journal journal, CycleStatus status) {
  final today = status.today;
  final noted = journal.entries[today]?.symptoms ?? const {};
  final turn = daysBetween(DateTime.utc(2026), today);
  Tip pick(List<Tip> tips) => tips[turn % tips.length];

  if (noted.contains(Symptom.cramps)) return pick(_comfort);
  if (noted.contains(Symptom.bloating)) return _drink;
  if (noted.contains(Symptom.tiredness) || noted.contains(Symptom.insomnia)) {
    return _sleep;
  }
  switch (status.stage) {
    case Stage.empty:
      return pick(_rest);
    case Stage.period:
      return pick(_period);
    case Stage.late:
      final start = journal.periods.last.start;
      final had =
          journal.settings.intimacy &&
          journal.entries.keys.any(
            (day) =>
                !day.isBefore(start) && journal.entries[day]!.intimacy != null,
          );
      return had ? _test : _late;
    case Stage.waiting || Stage.due:
      return status.daysLeft <= 10 ? pick(_before) : pick(_rest);
  }
}
