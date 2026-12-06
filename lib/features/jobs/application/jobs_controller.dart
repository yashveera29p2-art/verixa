import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/api_config.dart';
import '../../auth/application/auth_providers.dart';
import '../../companies/application/company_providers.dart';
import '../../companies/domain/company.dart';
import '../../profile/application/profile_providers.dart';
import '../../profile/domain/profile_data.dart';
import '../../recruiter/application/recruiter_providers.dart';
import '../../resume/domain/match_report.dart' show matchProfileJson;
import '../data/jobs_api.dart';
import '../domain/job_models.dart';

final jobsApiProvider = Provider<JobsApi>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  return JobsApi(
    baseUrl: ApiConfig.baseUrl,
    idToken: () async => auth.currentUser?.getIdToken(),
  );
});

class JobsState {
  const JobsState({
    this.query = '',
    this.filters = const {},
    this.loading = false,
    this.error,
    this.source = '',
    this.jobs = const [],
    this.ranked = false,
    this.ranking = false,
    this.isDefault = false,
  });

  final String query;
  final Set<JobFilter> filters;
  final bool loading;
  final String? error;

  /// "adzuna" or "sample".
  final String source;
  final List<RankedJob> jobs;

  /// False if ranking failed and jobs are shown unranked.
  final bool ranked;

  /// Listings are shown; match % is still being worked out.
  final bool ranking;

  /// Showing the profile-matched list (no search typed).
  final bool isDefault;

  List<RankedJob> get visible =>
      jobs.where((j) => filters.every((f) => f.test(j))).toList();

  JobsState copyWith({
    String? query,
    Set<JobFilter>? filters,
    bool? loading,
    String? error,
    bool clearError = false,
    String? source,
    List<RankedJob>? jobs,
    bool? ranked,
    bool? ranking,
    bool? isDefault,
  }) =>
      JobsState(
        query: query ?? this.query,
        filters: filters ?? this.filters,
        loading: loading ?? this.loading,
        error: clearError ? null : error ?? this.error,
        source: source ?? this.source,
        jobs: jobs ?? this.jobs,
        ranked: ranked ?? this.ranked,
        ranking: ranking ?? this.ranking,
        isDefault: isDefault ?? this.isDefault,
      );
}

final jobsControllerProvider =
    NotifierProvider<JobsController, JobsState>(JobsController.new);

/// Loads listings (Adzuna or samples + jobs posted on Verixa), ranks them
/// for the student with matching v2, and attaches company insights.
class JobsController extends Notifier<JobsState> {
  bool _started = false;

  /// The profile-based search (target role or top skills).
  String _defaultQuery = '';

  /// The finished profile-matched list, kept so clearing the search box
  /// brings it back instantly instead of searching again.
  JobsState? _defaultResults;

  /// Bumped by every search, so a slow earlier search can't overwrite a
  /// newer one.
  int _seq = 0;

  @override
  JobsState build() {
    // Profile edits change the matches: forget the kept list.
    ref.listen(profileDataProvider, (prev, next) {
      if (prev?.value != null) _defaultResults = null;
    });
    return const JobsState();
  }

  /// Loads the profile-matched jobs once per app session. Called when Home
  /// opens (so the list is usually ready before the Jobs tab is) and again,
  /// harmlessly, when the Jobs tab opens.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    await showDefault();
  }

  /// Back to the profile-matched list, e.g. after the search box is cleared.
  Future<void> showDefault() async {
    final kept = _defaultResults;
    final internship = state.filters.contains(JobFilter.internship);
    if (kept != null && kept.filters.contains(JobFilter.internship) == internship) {
      _seq++; // any search still running is now stale
      state = kept.copyWith(filters: state.filters);
      return;
    }
    final profile = await loadCurrentProfile(ref);
    if (!ref.mounted) return;
    _defaultQuery = _defaultQueryFor(profile);
    await search(_defaultQuery);
  }

  /// Runs the current search again (pull to refresh, internship filter).
  Future<void> refresh() => search(state.query);

  String _defaultQueryFor(ProfileData? p) {
    if (p == null) return 'software developer';
    final role = p.careerGoal.targetRole.isNotEmpty
        ? p.careerGoal.targetRole
        : p.statusDetails.targetRole;
    if (role.trim().isNotEmpty) return role.trim();
    final skills = p.skills.technical.take(2).join(' ');
    return skills.isNotEmpty ? skills : 'software developer';
  }

  void toggleFilter(JobFilter f) {
    final next = {...state.filters};
    next.contains(f) ? next.remove(f) : next.add(f);
    // "Internships" and "Full-time" exclude each other.
    if (f == JobFilter.internship) next.remove(JobFilter.fullTime);
    if (f == JobFilter.fullTime) next.remove(JobFilter.internship);
    state = state.copyWith(filters: next);
  }

  /// Searches for [query]; an empty query shows the profile-matched list.
  Future<void> search(String query) async {
    query = query.trim();
    if (query.isEmpty) return showDefault();
    final seq = ++_seq;
    final isDefault = query == _defaultQuery;
    state = state.copyWith(
        query: query, loading: true, clearError: true, isDefault: isDefault);
    try {
      final api = ref.read(jobsApiProvider);
      final internshipOnly = state.filters.contains(JobFilter.internship);
      final results = await Future.wait([
        api.search(query: query, internship: internshipOnly),
        ref.read(recruiterRepositoryProvider).fetchOpenJobs().catchError((_) => <Never>[]),
        ref.read(allCompaniesProvider.future),
        loadCurrentProfile(ref),
      ]);
      final (source, listed) = results[0] as (String, List<JobListing>);
      final posted = [
        for (final p in results[1] as List) JobListing.fromPosted(p),
      ];
      final companies = results[2] as List<Company>;
      final profile = results[3] as ProfileData?;
      final all = [...posted, ...listed];
      List<RankedJob> build(Map<String, JobFit> fits) => [
            for (final j in all)
              RankedJob(job: j, fit: fits[j.id], company: matchCompany(j.company, companies)),
          ]..sort((a, b) => (b.fit?.score ?? -1).compareTo(a.fit?.score ?? -1));

      // Show the listings at once; the match % fills in when ranking ends.
      if (!ref.mounted || seq != _seq) return;
      state = state.copyWith(
          loading: false, ranking: profile != null, source: source,
          jobs: build(const {}), ranked: false);
      if (profile == null || all.isEmpty) {
        if (isDefault) _defaultResults = state;
        return;
      }
      try {
        final fits = await api.rankJobs(profile: matchProfileJson(profile), jobs: all);
        if (!ref.mounted || seq != _seq) return;
        state = state.copyWith(ranking: false, jobs: build(fits), ranked: true);
        if (isDefault) _defaultResults = state;
      } catch (_) {
        if (!ref.mounted || seq != _seq) return;
        state = state.copyWith(ranking: false); // stays unranked
      }
    } catch (e) {
      if (!ref.mounted || seq != _seq) return;
      state = state.copyWith(loading: false, error: e.toString());
    }
  }
}

/// Finds which of Verixa's researched companies a listing's company name
/// refers to ("Infosys Limited" → Infosys), or null.
Company? matchCompany(String name, List<Company> companies) {
  String norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'\b(india|ltd|limited|pvt|private|technologies|'
          r'systems|software|services|solutions|inc|llp|the)\b'), '')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
  final n = norm(name);
  if (n.length < 3) return null;
  for (final c in companies) {
    final cn = norm(c.name);
    final id = c.id.replaceAll('-', '');
    if (cn.isEmpty) continue;
    if (n == cn || n.startsWith(cn) || cn.startsWith(n) || n == id || n.startsWith(id)) {
      return c;
    }
  }
  return null;
}
