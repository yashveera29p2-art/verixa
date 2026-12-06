import '../../profile/domain/profile_data.dart';
import '../../profile/domain/profile_section.dart';
import 'parsed_resume.dart';

/// How an imported resume is combined with what's already in the profile.
enum ImportMode {
  /// Only fills empty fields and adds entries that aren't there yet.
  fillEmpty,

  /// The ticked sections take the resume's details: its lists replace the
  /// old ones, and its values replace the old ones wherever the resume has
  /// a value (fields the resume doesn't mention are kept).
  replace,
}

/// Merge rules for importing a parsed resume into the profile.
abstract final class ProfileImport {
  static String _fill(String current, String incoming) =>
      current.trim().isEmpty ? incoming : current;

  static String _take(String current, String incoming) =>
      incoming.trim().isEmpty ? current : incoming;

  static List<String> _union(List<String> current, List<String> incoming) {
    final seen = current.map((s) => s.toLowerCase()).toSet();
    return [
      ...current,
      for (final s in incoming)
        if (seen.add(s.toLowerCase())) s,
    ];
  }

  static String Function(String, String) _pick(ImportMode mode) =>
      mode == ImportMode.replace ? _take : _fill;

  static ContactInfo contact(
    ContactInfo cur,
    ContactInfo inc, [
    ImportMode mode = ImportMode.fillEmpty,
  ]) {
    final f = _pick(mode);
    return ContactInfo(
      fullName: f(cur.fullName, inc.fullName),
      city: f(cur.city, inc.city),
      state: f(cur.state, inc.state),
      linkedin: f(cur.linkedin, inc.linkedin),
      github: f(cur.github, inc.github),
      portfolio: f(cur.portfolio, inc.portfolio),
      dateOfBirth: cur.dateOfBirth,
    );
  }

  /// Only students and freshers have course details to fill.
  static StatusDetails status(
    StatusDetails cur,
    ParsedDegree deg, [
    ImportMode mode = ImportMode.fillEmpty,
  ]) {
    if (cur.status.asksForCompany) return cur;
    final f = _pick(mode);
    return StatusDetails(
      status: cur.status,
      college: f(cur.college, deg.college),
      degree: f(cur.degree, deg.degree),
      branch: f(cur.branch, deg.branch),
      currentYear: f(cur.currentYear, deg.currentYear),
      graduationYear: f(cur.graduationYear, deg.graduationYear),
      cgpa: f(cur.cgpa, deg.cgpa),
      targetRole: cur.targetRole,
      company: cur.company,
      designation: cur.designation,
      startDate: cur.startDate,
      totalExperienceYears: cur.totalExperienceYears,
    );
  }

  static SchoolRecord _school(
    SchoolRecord cur,
    SchoolRecord inc,
    String Function(String, String) f,
  ) => SchoolRecord(
    board: f(cur.board, inc.board),
    school: f(cur.school, inc.school),
    score: f(cur.score, inc.score),
    year: f(cur.year, inc.year),
  );

  static EducationHistory education(
    EducationHistory cur,
    EducationHistory inc, [
    ImportMode mode = ImportMode.fillEmpty,
  ]) {
    final f = _pick(mode);
    final existing = cur.additional
        .map((q) => q.qualification.toLowerCase())
        .toSet();
    return EducationHistory(
      class10: _school(cur.class10, inc.class10, f),
      class12: _school(cur.class12, inc.class12, f),
      additional: mode == ImportMode.replace
          ? inc.additional
          : [
              ...cur.additional,
              for (final q in inc.additional)
                if (existing.add(q.qualification.toLowerCase())) q,
            ],
    );
  }

  static CareerGoal careerGoal(
    CareerGoal cur,
    CareerGoal inc, [
    ImportMode mode = ImportMode.fillEmpty,
  ]) {
    final f = _pick(mode);
    return CareerGoal(
      targetRole: f(cur.targetRole, inc.targetRole),
      domain: cur.domain,
      objective: f(cur.objective, inc.objective),
    );
  }

  static ExperienceHistory experience(
    ExperienceHistory cur,
    List<ExperienceEntry> inc, [
    ImportMode mode = ImportMode.fillEmpty,
  ]) {
    String key(ExperienceEntry e) =>
        '${e.company.toLowerCase()}|${e.role.toLowerCase()}';
    final seen = cur.entries.map(key).toSet();
    final entries = mode == ImportMode.replace
        ? inc
        : [
            ...cur.entries,
            for (final e in inc)
              if (seen.add(key(e))) e,
          ];
    return ExperienceHistory(
      entries: entries,
      noneYet: entries.isEmpty && cur.noneYet,
    );
  }

  static List<ProjectEntry> projects(
    List<ProjectEntry> cur,
    List<ProjectEntry> inc, [
    ImportMode mode = ImportMode.fillEmpty,
  ]) {
    if (mode == ImportMode.replace) return inc;
    final seen = cur.map((p) => p.title.toLowerCase()).toSet();
    return [
      ...cur,
      for (final p in inc)
        if (seen.add(p.title.toLowerCase())) p,
    ];
  }

  static SkillSet skills(
    SkillSet cur,
    SkillSet inc, [
    ImportMode mode = ImportMode.fillEmpty,
  ]) {
    if (mode == ImportMode.replace) return inc;
    return SkillSet(
      technical: _union(cur.technical, inc.technical),
      tools: _union(cur.tools, inc.tools),
      soft: _union(cur.soft, inc.soft),
      languages: _union(cur.languages, inc.languages),
    );
  }

  static Extras extras(
    Extras cur,
    Extras inc, [
    ImportMode mode = ImportMode.fillEmpty,
  ]) {
    if (mode == ImportMode.replace) return inc;
    return Extras({
      for (final key in Extras.fields.keys) key: _union(cur[key], inc[key]),
    });
  }

  /// Builds the merged value for each selected section, ready to save.
  static ImportPlan plan(
    ProfileData current,
    ParsedResume parsed,
    Set<ProfileSection> sections, {
    ImportMode mode = ImportMode.fillEmpty,
  }) {
    bool pick(ProfileSection s) => sections.contains(s);
    return ImportPlan(
      contact: pick(ProfileSection.contact)
          ? contact(current.contact, parsed.contact, mode)
          : null,
      status: pick(ProfileSection.status)
          ? status(current.statusDetails, parsed.degree, mode)
          : null,
      education: pick(ProfileSection.education)
          ? education(current.education, parsed.education, mode)
          : null,
      careerGoal: pick(ProfileSection.careerGoal)
          ? careerGoal(current.careerGoal, parsed.careerGoal, mode)
          : null,
      experience: pick(ProfileSection.experience)
          ? experience(current.experience, parsed.experience, mode)
          : null,
      projects: pick(ProfileSection.projects)
          ? projects(current.projects, parsed.projects, mode)
          : null,
      skills: pick(ProfileSection.skills)
          ? skills(current.skills, parsed.skills, mode)
          : null,
      extras: pick(ProfileSection.extras)
          ? extras(current.extras, parsed.extras, mode)
          : null,
    );
  }
}

/// Merged section values to write; null means "leave this section alone".
class ImportPlan {
  const ImportPlan({
    this.contact,
    this.status,
    this.education,
    this.careerGoal,
    this.experience,
    this.projects,
    this.skills,
    this.extras,
  });

  final ContactInfo? contact;
  final StatusDetails? status;
  final EducationHistory? education;
  final CareerGoal? careerGoal;
  final ExperienceHistory? experience;
  final List<ProjectEntry>? projects;
  final SkillSet? skills;
  final Extras? extras;
}
