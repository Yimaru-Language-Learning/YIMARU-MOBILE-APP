import 'dart:io';

import 'package:flutter/material.dart';
import 'package:yimaru_app/app/app.locator.dart';
import 'package:yimaru_app/models/course_catalog.dart';
import 'package:yimaru_app/services/authentication_service.dart';
import 'package:yimaru_app/services/daily_lesson_service.dart';
import 'package:yimaru_app/ui/common/app_colors.dart';
import 'package:yimaru_app/ui/common/app_constants.dart';
import 'package:yimaru_app/ui/common/enmus.dart';
import 'package:yimaru_app/ui/views/course_unit/course_unit_view.dart';
import 'package:yimaru_app/ui/views/daily_lesson/daily_lesson_view.dart';
import 'package:yimaru_app/ui/views/daily_lesson/src/content.dart';
import 'package:yimaru_app/ui/views/daily_lesson/src/progress.dart';
import 'package:yimaru_app/ui/views/daily_lesson/src/screens/mountain_view.dart';
import 'package:yimaru_app/ui/views/daily_lesson/src/screens/today_card.dart';

class HomeDashboardPreviewView extends StatefulWidget {
  const HomeDashboardPreviewView({
    super.key,
    required this.onTapLearn,
    required this.onTapCourse,
  });

  final VoidCallback onTapLearn;
  final VoidCallback onTapCourse;

  @override
  State<HomeDashboardPreviewView> createState() =>
      _HomeDashboardPreviewViewState();
}

class _HomeDashboardPreviewViewState extends State<HomeDashboardPreviewView> {
  final _dailyLessonSvc = locator<DailyLessonService>();
  final _authService = locator<AuthenticationService>();
  DailyLessonProgress _progress =
      const DailyLessonProgress(lastDay: 0, streakCount: 0);
  Map<String, dynamic>? _todayLesson;

  @override
  void initState() {
    super.initState();
    _loadToday();
  }

  Future<void> _loadToday() async {
    try {
      final local = await DailyProgress.load();
      if (!mounted) return;
      setState(() {
        _progress = DailyLessonProgress(
          lastDay: local.lastDay,
          lastDoneDate: local.lastDoneDate,
          streakCount: local.lastDay,
        );
      });
    } catch (_) {
      // Keep defaults if offline
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            const SizedBox(height: 16),
            TodayLessonCard(onProgressChanged: _loadToday),
            const SizedBox(height: 14),
            _buildBeginnerCard(),
            const SizedBox(height: 14),
            _buildExamPrepCard(context),
            const SizedBox(height: 14),
            _buildCareerCard(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final user = _authService.user;
    final firstName = (user?.firstName ?? '').trim();
    final greeting = firstName.isNotEmpty ? 'Hello $firstName,' : 'Hello,';
    final profileImage = user?.profilePicture;
    final hasImage = profileImage != null &&
        profileImage.contains('.') &&
        profileImage != kEmptyImagePath;

    Widget fallbackIcon() => const Center(
          child: Icon(
            Icons.person_rounded,
            color: AppColors.neutral14,
            size: 30,
          ),
        );

    return Row(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: AppColors.yellow62,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.yellow62.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: hasImage
              ? (profileImage.startsWith('http')
                  ? Image.network(
                      profileImage,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => fallbackIcon(),
                    )
                  : Image.file(
                      File(profileImage),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => fallbackIcon(),
                    ))
              : fallbackIcon(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.neutral14,
                ),
              ),
              Text(
                'Ready to keep learning English today',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.neutral14.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        GestureDetector(
          onTap: () async {
            final c = await Content.course();
            if (!mounted) return;
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MountainPage(
                  course: c,
                  day: _progress.lastDay,
                ),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFFAD269),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.terrain_rounded,
                  color: Color(0xFF2B1228),
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  '${_progress.lastDay == 0 ? 0 : ((_progress.lastDay - 1) % 30 + 1)}/30',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2B1228),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTodaysPracticeCard(BuildContext context) {
    final title = (_todayLesson?['title'] ??
            _todayLesson?['title_en'] ??
            'Daily Speaking')
        .toString();
    final titleAm = (_todayLesson?['title_am'] ?? '').toString();
    final minutes = (_todayLesson?['minutes'] ?? 7).toString();
    final doneToday = _progress.isDoneToday;
    final dayToOpen = doneToday ? _progress.lastDay : _progress.nextDay;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7B196D), Color(0xFF9A288D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: kcWhite.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  "Today's lesson • የዛሬው ትምህርት",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: kcWhite,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.schedule_rounded,
                size: 14,
                color: Color(0xFFFAD269),
              ),
              const SizedBox(width: 4),
              Text(
                doneToday ? 'Done' : '$minutes min',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFFAD269),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doneToday ? 'Done for today!' : title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: kcWhite,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      titleAm.isNotEmpty
                          ? '$titleAm • Day $dayToOpen'
                          : 'Day $dayToOpen • Learn • Practice • Talk',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: kcWhite.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFF5D1353),
                  shape: BoxShape.circle,
                  border: Border.all(color: kcWhite, width: 2),
                ),
                child: const Icon(
                  Icons.face_retouching_natural_rounded,
                  color: Color(0xFFFAD269),
                  size: 30,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                final completed = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => DailyLessonView(
                      day: dayToOpen,
                      currentStreak: _progress.streakCount,
                      isReplay: doneToday,
                    ),
                  ),
                );
                if (completed == true) {
                  await _loadToday();
                }
              },
              icon: Icon(
                doneToday ? Icons.replay_rounded : Icons.play_arrow_rounded,
                size: 20,
              ),
              label: Text(
                doneToday ? 'Repeat today' : 'Start practice',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFAD269),
                foregroundColor: const Color(0xFF2B1228),
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBeginnerCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3CC),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Beginner',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.neutral14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Start your journey with the basics of English.',
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.neutral14.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: widget.onTapLearn,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.magenta38,
                foregroundColor: kcWhite,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Continue learning  →',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExamPrepCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF56C900),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Duolingo English Test',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: kcWhite,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Practice every question type and reach your target score.',
            style: TextStyle(
              fontSize: 12.5,
              color: kcWhite.withValues(alpha: 0.92),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CourseUnitView(
                      type: SubscriptionType.duolingo,
                      catalog: CourseCatalog(
                        id: 2,
                        name: 'Duolingo English Test',
                        category: 'DUOLINGO',
                      ),
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: kcWhite,
                foregroundColor: const Color(0xFF2B7A00),
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'START PREP',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCareerCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kcWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.neutral14.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'English for jobs',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.neutral14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Interviews, CVs, emails and phone calls. The English employers ask for.',
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.neutral14.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CourseUnitView(
                      type: SubscriptionType.learn,
                      catalog: CourseCatalog(
                        name: 'English For Professionals',
                        category: 'LEARN_ENGLISH',
                      ),
                    ),
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.magenta38,
                side: const BorderSide(color: AppColors.magenta38),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'See the course  →',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
