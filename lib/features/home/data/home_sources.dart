import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deadlines/data/deadline_repository.dart';
import '../../deadlines/domain/deadline.dart';
import '../../meetings/data/meeting_repository.dart';
import '../../meetings/domain/meeting.dart';
import '../../projects/data/project_repository.dart';
import '../../projects/domain/project.dart';
import '../../requirements/data/requirement_repository.dart';
import '../../requirements/domain/requirement.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task.dart';

/// 홈/캘린더가 집계에 쓰는 데이터 묶음.
class HomeSources {
  const HomeSources({
    required this.tasks,
    required this.meetings,
    required this.series,
    required this.deadlines,
    required this.requirements,
    required this.links,
    required this.projects,
  });

  final List<Task> tasks;
  final List<Meeting> meetings;
  final List<MeetingSeries> series;
  final List<Deadline> deadlines;
  final List<Requirement> requirements;
  final List<RequirementLink> links;
  final List<Project> projects;

  Map<String, int> get linkedAcceptedCountsByRequirement =>
      linkedAcceptedCounts(links: links, projects: projects);
}

/// 모든 스트림이 값을 받아야 데이터로 본다. 하나라도 처음부터 실패하면 에러.
final homeSourcesProvider = Provider<AsyncValue<HomeSources>>((ref) {
  final tasks = ref.watch(tasksProvider);
  final meetings = ref.watch(allMeetingsProvider);
  final series = ref.watch(allSeriesProvider);
  final deadlines = ref.watch(allDeadlinesProvider);
  final requirements = ref.watch(allRequirementsProvider);
  final links = ref.watch(requirementLinksProvider);
  final projects = ref.watch(allProjectsProvider);

  final all = <AsyncValue<Object?>>[
    tasks,
    meetings,
    series,
    deadlines,
    requirements,
    links,
    projects,
  ];
  for (final v in all) {
    if (!v.hasValue && v.hasError) return AsyncError(v.error!, v.stackTrace!);
  }
  if (all.any((v) => !v.hasValue)) return const AsyncLoading();

  return AsyncData(
    HomeSources(
      tasks: tasks.requireValue,
      meetings: meetings.requireValue,
      series: series.requireValue,
      deadlines: deadlines.requireValue,
      requirements: requirements.requireValue,
      links: links.requireValue,
      projects: projects.requireValue,
    ),
  );
});
