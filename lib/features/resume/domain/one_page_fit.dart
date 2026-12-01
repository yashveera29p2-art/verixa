import 'resume_builder.dart';
import 'resume_version.dart';

/// Every resume is one page at most. When the content is longer, these
/// cuts are made in order, lowest priority first, until it fits. Each cut
/// keeps the earlier ones (level 3 = cuts 1, 2 and 3).
///
/// Nothing is reworded; whole lines, bullets or entries are left out. The
/// most relevant projects come first already (see buildResume), so cutting
/// from the end keeps the best ones.
class OnePageFit {
  const OnePageFit._();

  static final List<(String, ResumeContent Function(ResumeContent))> _cuts = [
    (
      'Class X details',
      (c) => _dropItems(c, ResumeSectionKind.education, _isClassX),
    ),
    (
      'some positions & activities',
      (c) => _limit(c, ResumeSectionKind.activities, 2),
    ),
    (
      'soft skills and spoken languages',
      (c) => _dropItems(
        c,
        ResumeSectionKind.skills,
        (i) => i.heading == 'Soft skills' || i.heading == 'Languages',
      ),
    ),
    ('extra bullet points', (c) => _bullets(c, 3)),
    (
      'older achievements and certifications',
      (c) => _limit(
        _limit(c, ResumeSectionKind.achievements, 3),
        ResumeSectionKind.certifications,
        3,
      ),
    ),
    (
      'positions & activities',
      (c) => _dropBlock(c, ResumeSectionKind.activities),
    ),
    (
      'Class XII details',
      (c) => _dropItems(c, ResumeSectionKind.education, _isClassXII),
    ),
    ('less relevant projects', (c) => _limit(c, ResumeSectionKind.projects, 3)),
    ('more bullet points', (c) => _bullets(c, 2)),
    (
      'some achievements and certifications',
      (c) => _limit(
        _limit(c, ResumeSectionKind.achievements, 2),
        ResumeSectionKind.certifications,
        2,
      ),
    ),
    (
      'older experience and projects',
      (c) => _limit(
        _limit(c, ResumeSectionKind.experience, 2),
        ResumeSectionKind.projects,
        2,
      ),
    ),
    ('the summary', (c) => _dropBlock(c, ResumeSectionKind.summary)),
    ('most bullet points', (c) => _bullets(c, 1)),
    (
      'achievements and certifications',
      (c) => _dropBlock(
        _dropBlock(c, ResumeSectionKind.achievements),
        ResumeSectionKind.certifications,
      ),
    ),
  ];

  /// The highest level there is.
  static int get maxLevel => _cuts.length;

  /// [c] with the first [level] cuts made.
  static ResumeContent apply(ResumeContent c, int level) {
    var out = c;
    for (final (_, cut) in _cuts.take(level)) {
      out = cut(out);
    }
    return out;
  }

  /// What was left out at [level], only the cuts that changed something,
  /// e.g. ["Class X details", "extra bullet points"].
  static List<String> removed(ResumeContent c, int level) {
    final notes = <String>[];
    var out = c;
    for (final (note, cut) in _cuts.take(level)) {
      final next = cut(out);
      if (_size(next) != _size(out)) notes.add(note);
      out = next;
    }
    return notes;
  }

  /// Last resort when even the highest level is too long: drop the last
  /// entry of the last section.
  static ResumeContent dropLast(ResumeContent c) {
    final blocks = [...c.blocks];
    while (blocks.isNotEmpty && blocks.last.items.isEmpty) {
      blocks.removeLast();
    }
    if (blocks.isEmpty) return c;
    final last = blocks.removeLast();
    if (last.items.length > 1) {
      blocks.add(
        ResumeBlock(last.kind, last.items.sublist(0, last.items.length - 1)),
      );
    }
    return _with(c, blocks);
  }

  static bool _isClassXII(ResumeItem i) => i.heading.startsWith('Class XII');
  static bool _isClassX(ResumeItem i) =>
      i.heading.startsWith('Class X') && !_isClassXII(i);

  /// A rough size used only to tell whether a cut changed anything.
  static int _size(ResumeContent c) => c.blocks.fold(
    0,
    (n, b) => n + 1 + b.items.fold(0, (m, i) => m + 1 + i.bullets.length),
  );

  static ResumeContent _with(ResumeContent c, List<ResumeBlock> blocks) =>
      ResumeContent(
        name: c.name,
        headline: c.headline,
        contact: c.contact,
        blocks: blocks.where((b) => b.items.isNotEmpty).toList(),
      );

  static ResumeContent _map(
    ResumeContent c,
    ResumeSectionKind kind,
    List<ResumeItem> Function(List<ResumeItem>) f,
  ) => _with(c, [
    for (final b in c.blocks)
      b.kind == kind ? ResumeBlock(kind, f(b.items)) : b,
  ]);

  static ResumeContent _limit(ResumeContent c, ResumeSectionKind kind, int n) =>
      _map(c, kind, (items) => items.take(n).toList());

  static ResumeContent _dropBlock(ResumeContent c, ResumeSectionKind kind) =>
      _with(c, c.blocks.where((b) => b.kind != kind).toList());

  static ResumeContent _dropItems(
    ResumeContent c,
    ResumeSectionKind kind,
    bool Function(ResumeItem) drop,
  ) => _map(c, kind, (items) => items.where((i) => !drop(i)).toList());

  static ResumeContent _bullets(ResumeContent c, int n) => _with(c, [
    for (final b in c.blocks)
      ResumeBlock(b.kind, [
        for (final i in b.items)
          i.bullets.length > n
              ? ResumeItem(
                  heading: i.heading,
                  subheading: i.subheading,
                  meta: i.meta,
                  bullets: i.bullets.take(n).toList(),
                  line: i.line,
                  bullet: i.bullet,
                )
              : i,
      ]),
  ]);
}
