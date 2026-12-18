import 'package:chewie/chewie.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:yimaru_app/models/learn_lesson.dart';
import 'package:yimaru_app/ui/widgets/vimeo_webview_player.dart';
import 'package:yimaru_app/models/learn_module.dart';
import 'package:yimaru_app/ui/common/translations/locale_keys.g.dart';

import '../../common/app_colors.dart';
import '../../common/enmus.dart';
import '../../common/ui_helpers.dart';
import '../../widgets/custom_elevated_button.dart';
import '../../widgets/empty_video_player.dart';
import '../../widgets/small_app_bar.dart';
import 'learn_lesson_detail_viewmodel.dart';

class LearnLessonDetailView extends StackedView<LearnLessonDetailViewModel> {
  final int index;
  final bool hasPractice;
  final LearnModule module;
  final LearnLesson lesson;

  const LearnLessonDetailView(
      {Key? key,
      required this.index,
      required this.lesson,
      required this.module,
      required this.hasPractice})
      : super(key: key);

  Future<void> _onPractice(
      {required LearnLesson lesson,
      required LearnLessonDetailViewModel viewModel}) async {
    await viewModel.pause();
    await viewModel.replaceWithLearnPractice(lesson.id ?? 0);
  }

  @override
  void onViewModelReady(LearnLessonDetailViewModel viewModel) async {
    await viewModel.initializePlayer(
      lessonId: lesson.id ?? 0,
      url: lesson.videoUrl ?? '',
    );
    super.onViewModelReady(viewModel);
  }

  @override
  void onDispose(LearnLessonDetailViewModel viewModel) {
    viewModel.close();
    super.onDispose(viewModel);
  }

  @override
  LearnLessonDetailViewModel viewModelBuilder(BuildContext context) =>
      LearnLessonDetailViewModel();

  @override
  Widget builder(
    BuildContext context,
    LearnLessonDetailViewModel viewModel,
    Widget? child,
  ) =>
      _buildScaffoldWrapper(viewModel);

  Widget _buildScaffoldWrapper(LearnLessonDetailViewModel viewModel) =>
      Scaffold(
        backgroundColor: kcBackgroundColor,
        body: _buildScaffoldContainer(viewModel),
      );

  Widget _buildScaffoldContainer(LearnLessonDetailViewModel viewModel) =>
      Container(
        decoration: bgDecoration,
        child: _buildScaffold(viewModel),
      );

  Widget _buildScaffold(LearnLessonDetailViewModel viewModel) =>
      SafeArea(child: _buildColumn(viewModel));

  Widget _buildColumn(LearnLessonDetailViewModel viewModel) => Column(
        children: [
          verticalSpaceMedium,
          _buildAppBarWrapper(viewModel),
          _buildBodyColumnWrapper(viewModel),
        ],
      );

  Widget _buildAppBarWrapper(LearnLessonDetailViewModel viewModel) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: _buildAppBar(viewModel));

  Widget _buildAppBar(LearnLessonDetailViewModel viewModel) => SmallAppBar(
        onPop: viewModel.pop,
        showBackButton: true,
      );

  Widget _buildBodyColumnWrapper(LearnLessonDetailViewModel viewModel) =>
      Expanded(
        child: _buildBodyColumn(viewModel),
      );

  Widget _buildBodyColumn(LearnLessonDetailViewModel viewModel) => Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: _buildBodyColumnChildren(viewModel),
      );

  List<Widget> _buildBodyColumnChildren(LearnLessonDetailViewModel viewModel) =>
      [
        _buildLevelsColumnWrapper(viewModel),
        if (hasPractice) _buildPracticeButtonWrapper(viewModel)
      ];

  Widget _buildLevelsColumnWrapper(LearnLessonDetailViewModel viewModel) =>
      Expanded(child: _buildLevelsColumnScrollView(viewModel));

  Widget _buildLevelsColumnScrollView(LearnLessonDetailViewModel viewModel) =>
      SingleChildScrollView(
        child: _buildLevelsColumn(viewModel),
      );

  Widget _buildLevelsColumn(LearnLessonDetailViewModel viewModel) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _buildLevelsColumnChildren(viewModel),
      );

  List<Widget> _buildLevelsColumnChildren(
          LearnLessonDetailViewModel viewModel) =>
      [
        const SizedBox(height: 16),
        _buildTitleWrapper(),
        const SizedBox(height: 18),
        _buildVideoPlayerWrapper(viewModel),
        const SizedBox(height: 18),
        _buildDescriptionWrapper(),
        const SizedBox(height: 24),
      ];

  Widget _buildTitleWrapper() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _buildTitle(),
      );

  Widget _buildTitle() => Text(
        lesson.title ?? '',
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.neutral14,
          height: 1.3,
        ),
      );

  Widget _buildVideoPlayerWrapper(LearnLessonDetailViewModel viewModel) =>
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: kcBlack,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.neutral14.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: _buildVideoPlayerState(viewModel),
      );

  Widget _buildVideoPlayerState(LearnLessonDetailViewModel viewModel) =>
      (lesson.videoUrl ?? '').trim().isNotEmpty
          ? VimeoWebViewPlayer(videoUrl: lesson.videoUrl!)
          : _buildEmptyVideoPlayer();

  Widget _buildVideoPlayer(LearnLessonDetailViewModel viewModel) =>
      _buildChewiePlayer(viewModel);

  Widget _buildChewiePlayer(LearnLessonDetailViewModel viewModel) => Chewie(
        controller: viewModel.chewieController!,
      );

  Widget _buildEmptyVideoPlayer() => const EmptyVideoPlayer();

  Widget _buildDescriptionWrapper() {
    final desc = (lesson.description ?? '').trim();
    if (desc.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kcWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.neutral14.withValues(alpha: 0.08),
        ),
      ),
      child: _buildDescription(),
    );
  }

  Widget _buildDescription() => Text(
        lesson.description ?? '',
        style: TextStyle(
          fontSize: 14.5,
          height: 1.6,
          color: AppColors.neutral14.withValues(alpha: 0.85),
        ),
      );

  Widget _buildPracticeButtonWrapper(LearnLessonDetailViewModel viewModel) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: _buildPracticeButton(viewModel),
      );

  Widget _buildPracticeButton(LearnLessonDetailViewModel viewModel) =>
      CustomElevatedButton(
        height: 55,
        borderRadius: 12,
        foregroundColor: kcWhite,
        backgroundColor: kcPrimaryColor,
        text: LocaleKeys.take_practice.tr(),
        onTap: () async =>
            await _onPractice(lesson: lesson, viewModel: viewModel),
      );
}
