// ignore_for_file: prefer_const_constructors
import 'dart:io';
import 'dart:math' as math;

import 'package:easy_refresh/easy_refresh.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:ycd/my_widget/baccarat_big_road_widget.dart';
import 'package:ycd/utils/day_night_theme.dart';
import 'package:ycd/utils/network/get_store.dart';

import '../../my_widget/daily_goal_progress_bar.dart';
import 'ji_shu_qi_controller.dart';
import 'ji_shu_qi_state.dart';

double? jiShuQiBetInputFontSize(double keyboardInset) => keyboardInset > 0 ? 31 : null;

double? jiShuQiBetInputCursorHeight(double keyboardInset) => jiShuQiBetInputFontSize(keyboardInset);

/// 首次页面数据仍在 loading 时不抢先展示空态；加载结束后才显示“暂无记录”。
class JiShuQiBettingListEmptyState extends StatelessWidget {
  const JiShuQiBettingListEmptyState({
    super.key,
    required this.isInitialDataLoading,
  });

  final bool isInitialDataLoading;

  @override
  Widget build(BuildContext context) {
    if (isInitialDataLoading) return const SizedBox.shrink();
    return Align(
      alignment: const Alignment(0, -0.42),
      child: Image.asset(
        JiShuQiState.emptyBettingListAsset,
        width: 80,
        fit: BoxFit.contain,
      ),
    );
  }
}

/// 监听统计区 [EasyRefresh] header 位移，供顶栏增高、列表随之下移（列表滚动仍独立）。
class JiShuQiPullLinkedBettingList extends StatefulWidget {
  const JiShuQiPullLinkedBettingList({
    super.key,
    required this.controller,
    required this.child,
  });

  final JiShuQiController controller;
  final Widget child;

  @override
  State<JiShuQiPullLinkedBettingList> createState() => _JiShuQiPullLinkedBettingListState();
}

class _JiShuQiPullLinkedBettingListState extends State<JiShuQiPullLinkedBettingList> {
  IndicatorNotifier? _headerNotifier;
  VoidCallback? _offsetListener;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bindHeaderNotifier());
  }

  @override
  void didUpdateWidget(covariant JiShuQiPullLinkedBettingList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _unbindHeaderNotifier();
      WidgetsBinding.instance.addPostFrameCallback((_) => _bindHeaderNotifier());
    }
  }

  void _bindHeaderNotifier() {
    if (!mounted) return;
    final notifier = widget.controller.statsRefreshController.headerState?.notifier;
    if (notifier == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bindHeaderNotifier());
      return;
    }
    if (_headerNotifier == notifier) return;
    _unbindHeaderNotifier();
    _headerNotifier = notifier;
    _offsetListener = () {
      final offset = notifier.offset;
      if (widget.controller.statsPullOffset.value != offset) {
        widget.controller.statsPullOffset.value = offset;
      }
    };
    notifier.addListener(_offsetListener!);
    _offsetListener!();
  }

  void _unbindHeaderNotifier() {
    if (_headerNotifier != null && _offsetListener != null) {
      _headerNotifier!.removeListener(_offsetListener!);
    }
    _headerNotifier = null;
    _offsetListener = null;
  }

  @override
  void dispose() {
    _unbindHeaderNotifier();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 键盘弹起时把骰子按钮布局到输入栏上方；键盘收起时沿用 Scaffold 原本的位置。
/// 现已改为可拖动悬浮钮，此类仍保留供输入栏高度常量与既有单测使用。
class JiShuQiKeyboardAwareFabLocation extends FloatingActionButtonLocation {
  const JiShuQiKeyboardAwareFabLocation({
    required this.keyboardInset,
    required this.viewPaddingBottom,
  });

  static const double inputBarHeight = JiShuQiState.inputBarHeight;
  static const double expandedInputBarHeight = JiShuQiState.expandedInputBarHeight;
  static const double randomFabScale = JiShuQiState.randomFabScale;

  static double inputBarHeightForKeyboardInset(double keyboardInset) =>
      JiShuQiState.inputBarHeightForKeyboardInset(keyboardInset);

  final double keyboardInset;
  final double viewPaddingBottom;

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final base = FloatingActionButtonLocation.endDocked.getOffset(scaffoldGeometry);
    if (keyboardInset <= 0) return base;

    final fabHeight = scaffoldGeometry.floatingActionButtonSize.height;
    final bottomObstruction = keyboardInset > viewPaddingBottom ? keyboardInset : viewPaddingBottom;
    final effectiveInputBarHeight = inputBarHeightForKeyboardInset(keyboardInset);
    final inputBarTop = scaffoldGeometry.scaffoldSize.height - bottomObstruction - effectiveInputBarHeight;
    final targetY = inputBarTop + (effectiveInputBarHeight - fabHeight) / 2;
    return Offset(base.dx, targetY);
  }

  @override
  bool operator ==(Object other) =>
      other is JiShuQiKeyboardAwareFabLocation &&
      keyboardInset == other.keyboardInset &&
      viewPaddingBottom == other.viewPaddingBottom;

  @override
  int get hashCode => Object.hash(keyboardInset, viewPaddingBottom);
}

/// 吸收输入栏最右侧五分之一的触摸，避免点击骰子时误聚焦输入框。
class JiShuQiInputTouchGuard extends StatelessWidget {
  const JiShuQiInputTouchGuard({super.key, required this.child});

  static const double disabledFraction = 2 / 7;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        const Align(
          alignment: Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: disabledFraction,
            heightFactor: 1,
            child: AbsorbPointer(child: SizedBox.expand()),
          ),
        ),
      ],
    );
  }
}

class JiShuQiView extends GetView<JiShuQiController> {
  const JiShuQiView({super.key});

  /// 「今日目标」、Y 轴刻度与屏幕左缘的统一留白
  static const double _contentLeftInset = 5;

  /// 「今日目标」与进度条间距
  static const double _topBarLabelProgressGap = 2;

  /// Y 轴刻度列与折线绘图区间隙（SideTitleWidget.space）
  static const double _chartAxisToPlotGap = 3;

  double _measureAxisTextWidth(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return painter.width;
  }

  /// 无折线上下文时的列宽兜底（大路图昵称等）
  double _yAxisLabelColumnWidth(TextStyle axisStyle) => _measureAxisTextWidth('888.8k', axisStyle);

  /// 与 SideTitles（min/maxIncluded: false + interval）一致，遍历会绘制的刻度取最宽
  double _yAxisLabelColumnWidthForChart(
    TextStyle axisStyle, {
    required double chartMinY,
    required double chartMaxY,
    required double yAxisInterval,
  }) {
    if (!yAxisInterval.isFinite || yAxisInterval <= 0) {
      return _yAxisLabelColumnWidth(axisStyle);
    }
    var maxW = 0.0;
    for (var y = chartMinY + yAxisInterval; y < chartMaxY; y += yAxisInterval) {
      maxW = math.max(maxW, _measureAxisTextWidth(_formatValue(y), axisStyle));
    }
    if (maxW <= 0) return _yAxisLabelColumnWidth(axisStyle);
    return maxW + 2; // 避免末位字符（如 -200）贴边被裁
  }

  double _yAxisTitlesReservedWidth(TextStyle axisStyle, {double? labelColumnWidth}) =>
      (labelColumnWidth ?? _yAxisLabelColumnWidth(axisStyle)) + _chartAxisToPlotGap;

  double _plotAreaLeftFromScreen(TextStyle axisStyle) => _contentLeftInset + _yAxisTitlesReservedWidth(axisStyle);

  static const double _actionButtonsHeight = 35;

  /// Android / iOS 增加操作按钮的触摸高度，桌面端保持原尺寸。
  double get _platformActionButtonsHeight {
    final isMobilePlatform = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
    return isMobilePlatform ? _actionButtonsHeight + 10 : _actionButtonsHeight;
  }

  static const double _topToolBarHeight = 24;

  /// macOS 透明标题栏下红黄绿窗口按钮右缘约 68pt，顶栏从按钮右侧开始
  static const double _macWindowButtonsInset = 76;

  double get _topBarLeftInset => !kIsWeb && Platform.isMacOS ? _macWindowButtonsInset : _contentLeftInset;

  /// 电脑端把下注输入放到列表最后一行；手机仍固定在屏幕底部。
  bool get _isComputer {
    if (kIsWeb) return false;
    return Platform.isMacOS || Platform.isWindows || Platform.isLinux;
  }

  /// 今日目标/进度条区域与右侧主题/锁/编辑图标间距
  static const double _topBarTrailingIconsGap = 8;

  static const double _chartBelowToolbarGap = 5;

  /// 大路顶栏「长龙 / 图例」行（fontSize 13）约高
  static const double _bigRoadLegendRowHeight = 19;

  static const double _bigRoadBottomInset = 2;

  static const int _bigRoadVisibleRows = 6;

  /// 折线图与大路图同高，切换时下方统计区不跳动
  static const double _lineChartPlotHeight =
      _bigRoadLegendRowHeight + JiShuQiState.cellWidth * _bigRoadVisibleRows + _bigRoadBottomInset;

  /// 折线图容器上下内边距
  static const double _lineChartVerticalPadding = 4;

  /// 顶栏以下、统计区以上的图表块高度（含与统计区间距 5）
  double _chartBlockBelowToolbarHeight() {
    return _lineChartPlotHeight + _chartBelowToolbarGap;
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final viewPaddingBottom = MediaQuery.viewPaddingOf(context).bottom;
    final inputBarHeight = JiShuQiKeyboardAwareFabLocation.inputBarHeightForKeyboardInset(keyboardInset);
    return Listener(
      onPointerDown: (PointerDownEvent event) => controller.onUserInteraction(),
      onPointerMove: (event) => controller.onUserInteraction(),
      child: GetBuilder<JiShuQiController>(
        builder: (controller) {
          final overlay = DayNightTheme.systemUiOverlayStyle(controller.state.isDarkMode);
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlay,
            child: Scaffold(
              backgroundColor: controller.state.currentBgColor,
              resizeToAvoidBottomInset: false,
              body: SafeArea(
                child: LayoutBuilder(
                  builder: (context, pageConstraints) {
                    final areaSize = Size(pageConstraints.maxWidth, pageConstraints.maxHeight);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        GetBuilder<JiShuQiController>(
                          builder: (controller) => LayoutBuilder(
                            builder: (context, constraints) {
                              final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
                              controller.onKeyboardInsetChanged(keyboardInset);
                              // 键盘弹出时用 Offstage 藏图表（保留挂载，避免卸载导致输入框失焦）
                              final keyboardOpen = keyboardInset > 0;
                              final showChart = controller.state.isChartVisible;
                              final actionButtonsHeight = _platformActionButtonsHeight;

                              /// 顶栏 + 图表 + 统计 + 按钮区下拉刷新（逻辑仍为 refreshStatsArea）
                              Widget buildHeaderRefreshSection() {
                                final chartPartHeight = _chartRefreshSectionHeight(
                                  showChart: showChart,
                                  keyboardOpen: keyboardOpen,
                                );
                                const statsHeight = JiShuQiState.statsAreaHeight;
                                final totalHeight = chartPartHeight + statsHeight + actionButtonsHeight;

                                return ValueListenableBuilder<double>(
                                  valueListenable: controller.statsPullOffset,
                                  builder: (context, pullOffset, _) {
                                    final viewportHeight = totalHeight + pullOffset;
                                    return SizedBox(
                                      height: viewportHeight,
                                      child: GetBuilder<JiShuQiController>(
                                        builder: (c) => EasyRefresh(
                                          controller: c.statsRefreshController,
                                          header: c.state.pullRefreshHeader(
                                            backgroundColor: c.state.currentBgColor,
                                          ),
                                          onRefresh: c.refreshStatsArea,
                                          child: ListView(
                                            padding: EdgeInsets.zero,
                                            clipBehavior: Clip.none,
                                            physics: const AlwaysScrollableScrollPhysics(),
                                            children: [
                                              SizedBox(
                                                height: totalHeight,
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                                  children: [
                                                    _buildTopToolBar(c, showChart: showChart),
                                                    if (!keyboardOpen && showChart) ...[
                                                      _buildLineChats(),
                                                      const SizedBox(height: _chartBelowToolbarGap),
                                                    ],
                                                    SizedBox(
                                                      height: statsHeight,
                                                      child: _buildStatsTable(c),
                                                    ),
                                                    _buildActionButtonsRow(
                                                      c,
                                                      height: actionButtonsHeight,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              }

                              return Stack(
                                children: [
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    children: <Widget>[
                                      Expanded(
                                        child: JiShuQiPullLinkedBettingList(
                                          controller: controller,
                                          child: Column(
                                            children: [
                                              GestureDetector(
                                                behavior: HitTestBehavior.deferToChild,
                                                onTap: controller.dismissKeyboard,
                                                child: buildHeaderRefreshSection(),
                                              ),
                                              Expanded(
                                                child: GetBuilder<JiShuQiController>(
                                                  builder: (controller) => AbsorbPointer(
                                                    absorbing: controller.state.isRefreshing,
                                                    child: GestureDetector(
                                                      behavior: HitTestBehavior.translucent,
                                                      onTap: controller.dismissKeyboard,
                                                      child: ColoredBox(
                                                        color: controller.state.currentListViewColor,
                                                        child: controller.state.betRecordList.isEmpty
                                                            ? Column(
                                                                children: [
                                                                  Expanded(
                                                                    child: JiShuQiBettingListEmptyState(
                                                                      isInitialDataLoading:
                                                                          controller.state.isInitialDataLoading,
                                                                    ),
                                                                  ),
                                                                  if (_isComputer) _buildComputerBetInputRow(),
                                                                ],
                                                              )
                                                            : Stack(
                                                                fit: StackFit.expand,
                                                                children: [
                                                                  NotificationListener<ScrollNotification>(
                                                                    onNotification: (notification) {
                                                                      if (notification is ScrollStartNotification &&
                                                                          notification.dragDetails != null) {
                                                                        controller.onBettingListUserDragStart();
                                                                      } else if (notification
                                                                              is ScrollUpdateNotification &&
                                                                          notification.dragDetails != null) {
                                                                        controller
                                                                            .onBettingListUserDragPositionChanged();
                                                                      } else if (notification
                                                                          is ScrollEndNotification) {
                                                                        controller.onBettingListUserDragEnd();
                                                                      }
                                                                      return false;
                                                                    },
                                                                    child: ListView.builder(
                                                                      key: const PageStorageKey<String>(
                                                                        'ji_shu_qi_betting_list',
                                                                      ),
                                                                      reverse: false,
                                                                      controller: controller.scrollController,
                                                                      itemCount: controller.state.betRecordList.length +
                                                                          (_isComputer ? 1 : 0),
                                                                      findChildIndexCallback: (Key key) {
                                                                        if (_isComputer &&
                                                                            key == _desktopBetInputRowKey) {
                                                                          return controller.state.betRecordList.length;
                                                                        }
                                                                        return null;
                                                                      },
                                                                      itemBuilder: (BuildContext context, int index) {
                                                                        if (_isComputer &&
                                                                            index == controller.state.betRecordList.length) {
                                                                          return _buildComputerBetInputRow();
                                                                        }
                                                                        return _buildItem(index);
                                                                      },
                                                                    ),
                                                                  ),
                                                                  if (controller.isLoadingBettingHistory)
                                                                    Positioned(
                                                                      top: 8,
                                                                      left: 0,
                                                                      right: 0,
                                                                      child: IgnorePointer(
                                                                        child: Center(
                                                                          child: Semantics(
                                                                            label: '加载历史记录',
                                                                            child: Container(
                                                                              padding: const EdgeInsets.all(7),
                                                                              decoration: BoxDecoration(
                                                                                color: controller
                                                                                    .state.currentListViewColor,
                                                                                shape: BoxShape.circle,
                                                                                boxShadow: const [
                                                                                  BoxShadow(
                                                                                    color: Colors.black26,
                                                                                    blurRadius: 5,
                                                                                  ),
                                                                                ],
                                                                              ),
                                                                              child: SizedBox.square(
                                                                                dimension: 20,
                                                                                child: CircularProgressIndicator(
                                                                                  strokeWidth: 2.3,
                                                                                  color:
                                                                                      controller.state.currentTextColor,
                                                                                ),
                                                                              ),
                                                                            ),
                                                                          ),
                                                                        ),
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
                                        ),
                                      ),
                                      // 输入栏：仅此处随键盘上移，统计区不参与整体上移。
                                      // 电脑端改到列表最后一行，见 _buildComputerBetInputRow。
                                      if (!_isComputer)
                                      Padding(
                                        padding: EdgeInsets.only(bottom: keyboardInset),
                                        child: SafeArea(
                                          top: false,
                                          bottom: keyboardInset == 0,
                                          child: SizedBox(
                                            height: inputBarHeight,
                                            child: Row(
                                              children: [
                                                const SizedBox(width: 13),
                                                Expanded(
                                                  child: ListenableBuilder(
                                                    listenable: controller.focusNode,
                                                    builder: (context, _) {
                                                      final borderColor = controller.focusNode.hasFocus
                                                          ? controller.state.currentRestartRowBorderColor
                                                          : (controller.state.isDarkMode
                                                              ? Colors.white24
                                                              : Colors.grey);
                                                      return Container(
                                                        decoration: BoxDecoration(
                                                          border: Border(
                                                            bottom: BorderSide(width: 1, color: borderColor),
                                                          ),
                                                        ),
                                                        child: JiShuQiInputTouchGuard(
                                                          child: Row(
                                                            children: [
                                                              TextFieldTapRegion(
                                                                child: Row(
                                                                  mainAxisSize: MainAxisSize.min,
                                                                  children: [
                                                                    GestureDetector(
                                                                      behavior: HitTestBehavior.opaque,
                                                                      onTap: controller.clearBettingInputKeepKeyboard,
                                                                      child: Padding(
                                                                        padding:
                                                                            const EdgeInsets.only(left: 2, right: 2),
                                                                        child: _ThinCircledBetInputIcon(
                                                                          kind: _ThinCircledBetInputIconKind.clear,
                                                                          color: controller.state.currentTextColor,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    GestureDetector(
                                                                      behavior: HitTestBehavior.opaque,
                                                                      onTap: controller.restoreBettingInputKeepKeyboard,
                                                                      child: Padding(
                                                                        padding:
                                                                            const EdgeInsets.only(left: 2, right: 4),
                                                                        child: _ThinCircledBetInputIcon(
                                                                          kind: _ThinCircledBetInputIconKind.restore,
                                                                          color: controller.state.currentTextColor,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                              Expanded(
                                                                child: Theme(
                                                                  data: Theme.of(context).copyWith(
                                                                    textSelectionTheme: TextSelectionThemeData(
                                                                      selectionColor: controller.state.isDarkMode
                                                                          ? Colors.white.withValues(alpha: 0.4)
                                                                          : Colors.blue.withValues(alpha: 0.3),
                                                                      selectionHandleColor: controller.state.isDarkMode
                                                                          ? Colors.white
                                                                          : Colors.blue,
                                                                    ),
                                                                  ),
                                                                  child: TextField(
                                                                    key: const ValueKey('ji_shu_qi_bet_input'),
                                                                    focusNode: controller.focusNode,
                                                                    autofocus: false,
                                                                    controller: controller.textEditingController,
                                                                    onTapOutside: (_) => controller.onInputTapOutside(),
                                                                    onChanged: (value) {},
                                                                    keyboardType: const TextInputType.numberWithOptions(
                                                                        decimal: true),
                                                                    textInputAction: TextInputAction.done,
                                                                    inputFormatters: [
                                                                      FilteringTextInputFormatter.allow(
                                                                          RegExp(r'[0-9.]')),
                                                                    ],
                                                                    cursorColor: controller.state.isDarkMode
                                                                        ? Colors.white
                                                                        : Colors.blue,
                                                                    cursorHeight:
                                                                        jiShuQiBetInputCursorHeight(keyboardInset),
                                                                    style: TextStyle(
                                                                      fontSize: jiShuQiBetInputFontSize(keyboardInset),
                                                                      color: controller.state.currentTextColor,
                                                                    ),
                                                                    decoration: InputDecoration(
                                                                      contentPadding: const EdgeInsets.only(bottom: 7),
                                                                      border: InputBorder.none,
                                                                      enabledBorder: InputBorder.none,
                                                                      focusedBorder: InputBorder.none,
                                                                      hintText: "请输入下注金额",
                                                                      hintStyle: TextStyle(
                                                                        fontSize: 12,
                                                                        color: controller.state.isDarkMode
                                                                            ? controller.state.darkTextColor
                                                                                .withValues(alpha: 0.54)
                                                                            : Colors.grey,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (keyboardInset == 0) SizedBox(height: (!kIsWeb && Platform.isAndroid) ? 5 : 0),
                                    ],
                                  ),
                                  // 悬浮按钮：切换图表显示/隐藏（叠加在图表和统计区之间）
                                  if (showChart && !keyboardOpen)
                                    Positioned(
                                      // 折线图与大路图同高，按钮位置一致
                                      top: _lineChartPlotHeight - 20,
                                      right: 16,
                                      child: GestureDetector(
                                        onTap: () => controller.toggleChartVisibility(),
                                        child: Container(
                                          width: 30,
                                          height: 30,
                                          decoration: BoxDecoration(
                                            color: controller.state.isDarkMode
                                                ? Colors.white.withValues(alpha: 0.2)
                                                : Colors.black.withValues(alpha: 0.2),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.keyboard_arrow_up,
                                            color: controller.state.isDarkMode
                                                ? Colors.white.withValues(alpha: 0.4)
                                                : Colors.black.withValues(alpha: 0.4),
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    Positioned(
                                      top: 0,
                                      right: 20,
                                      child: GestureDetector(
                                        onTap: () => controller.toggleChartVisibility(),
                                        child: Container(
                                          width: 30,
                                          height: 30,
                                          decoration: BoxDecoration(
                                            color: controller.state.isDarkMode
                                                ? Colors.white.withValues(alpha: 0.1)
                                                : Colors.black.withValues(alpha: 0.1),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.keyboard_arrow_down,
                                            color: controller.state.isDarkMode
                                                ? Colors.white.withValues(alpha: 0.1)
                                                : Colors.black.withValues(alpha: 0.1),
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                    ),
                                  // 右下角悬浮钮：在底部↑去眼睛，不在底部↓回最底
                                  Positioned(
                                    right: -0,
                                    bottom: (_isComputer ? 16.0 : JiShuQiState.jumpToEyeFabBottom) + keyboardInset,
                                    child: GestureDetector(
                                      onTap: controller.onBettingListJumpFabTap,
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: controller.state.isDarkMode
                                              ? Colors.white.withValues(alpha: 0.15)
                                              : Colors.black.withValues(alpha: 0.15),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          controller.state.isBettingListAtBottom
                                              ? Icons.keyboard_arrow_up
                                              : Icons.keyboard_arrow_down,
                                          color: controller.state.isDarkMode
                                              ? Colors.white.withValues(alpha: 0.6)
                                              : Colors.black.withValues(alpha: 0.6),
                                          size: 24,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        ValueListenableBuilder<Offset?>(
                          valueListenable: controller.randomFabTopLeft,
                          builder: (context, savedTopLeft, _) {
                            final topLeft = controller.clampRandomFabTopLeft(
                              savedTopLeft ??
                                  JiShuQiController.defaultRandomFabTopLeft(
                                    areaSize: areaSize,
                                    keyboardInset: keyboardInset,
                                    viewPaddingBottom: viewPaddingBottom,
                                  ),
                              areaSize: areaSize,
                              keyboardInset: keyboardInset,
                              viewPaddingBottom: viewPaddingBottom,
                            );
                            return Positioned(
                              left: topLeft.dx,
                              top: topLeft.dy,
                              child: TextFieldTapRegion(
                                // 手势放在 Transform 外：用全局坐标跟手，避免 scale 放大 local delta。
                                child: GestureDetector(
                                  onLongPress: controller.showBottomFunction,
                                  onDoubleTap: controller.showBottomFunction,
                                  onTap: controller.onRandomFabTap,
                                  onPanStart: (details) {
                                    controller.onRandomFabPanStart(
                                      details.globalPosition,
                                      areaSize: areaSize,
                                      keyboardInset: keyboardInset,
                                      viewPaddingBottom: viewPaddingBottom,
                                    );
                                  },
                                  onPanUpdate: (details) {
                                    controller.onRandomFabPanUpdate(
                                      details.globalPosition,
                                      areaSize: areaSize,
                                      keyboardInset: keyboardInset,
                                      viewPaddingBottom: viewPaddingBottom,
                                    );
                                  },
                                  onPanEnd: (_) => controller.persistRandomFabPosition(),
                                  onPanCancel: controller.persistRandomFabPosition,
                                  child: Transform.scale(
                                    scale: JiShuQiState.randomFabScale,
                                    filterQuality: FilterQuality.medium,
                                    child: GetBuilder<JiShuQiController>(
                                      builder: (c) => AnimatedScale(
                                        scale: c.state.floatButtonScale,
                                        duration: const Duration(milliseconds: 300),
                                        curve: Curves.easeInOut,
                                        child: Semantics(
                                          button: true,
                                          label: '随机庄闲',
                                          hint: '拖动可移动位置，长按或双击打开更多功能',
                                          child: SizedBox(
                                            key: const ValueKey('ji_shu_qi_random_fab'),
                                            width: JiShuQiState.randomFabSize,
                                            height: JiShuQiState.randomFabSize,
                                            child: Image.asset(
                                              c.state.isDarkMode
                                                  ? 'assets/images/shai_dark.png'
                                                  : 'assets/images/shai_light.png',
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 电脑端列表行内清空/恢复图标的外径（手机端仍为 32）
  static const double _desktopBetInputIconSize = 22;

  /// 使用独立 PageStorageKey：
  /// 1. 配合 ListView.builder 的 findChildIndexCallback，新增/删除记录时直接复用输入行元素，不重建 TextField；
  /// 2. 与外层 ListView 的 PageStorageKey('ji_shu_qi_betting_list') 隔离，避免 TextField 内部横向 Scrollable
  ///    误把 ListView 的纵向滚动偏移当成自己的横向初始偏移，导致数字消失再从左边滑出。
  static const PageStorageKey<String> _desktopBetInputRowKey =
      PageStorageKey<String>('ji_shu_qi_desktop_bet_input_row');

  /// 电脑端：清空、恢复和下注输入作为列表最后一行，输入框落在下注金额列。
  Widget _buildComputerBetInputRow() {
    return Padding(
      key: _desktopBetInputRowKey,
      // 与列表底部保留间距，避免输入行紧贴窗口最底部
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.focusNode.requestFocus(),
      child: Container(
      key: const ValueKey('ji_shu_qi_desktop_bet_input_row'),
      margin: const EdgeInsets.symmetric(horizontal: 6),
      height: JiShuQiState.bettingTableRowHeight,
      color: controller.state.currentListViewColor,
      child: Row(
        children: [
          SizedBox(width: controller.state.isSeqVisible ? JiShuQiState.seqColMaxWidth : 10),
          const Expanded(flex: 1, child: SizedBox.shrink()),
          const SizedBox(width: 5),
          Expanded(
            flex: 1,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: controller.clearBettingInputKeepKeyboard,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 2, right: 2),
                        child: _ThinCircledBetInputIcon(
                          kind: _ThinCircledBetInputIconKind.clear,
                          color: controller.state.currentTextColor,
                          size: _desktopBetInputIconSize,
                        ),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: controller.restoreBettingInputKeepKeyboard,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 2, right: 2),
                        child: _ThinCircledBetInputIcon(
                          kind: _ThinCircledBetInputIconKind.restore,
                          color: controller.state.currentTextColor,
                          size: _desktopBetInputIconSize,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: JiShuQiState.betColWidth,
            child: ListenableBuilder(
              listenable: controller.focusNode,
              builder: (context, _) {
                final borderColor = controller.focusNode.hasFocus
                    ? controller.state.currentRestartRowBorderColor
                    : (controller.state.isDarkMode ? Colors.white24 : Colors.grey);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(width: 1, color: borderColor)),
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      textSelectionTheme: TextSelectionThemeData(
                        selectionColor: controller.state.isDarkMode
                            ? Colors.white.withValues(alpha: 0.4)
                            : Colors.blue.withValues(alpha: 0.3),
                        selectionHandleColor: controller.state.isDarkMode ? Colors.white : Colors.blue,
                      ),
                    ),
                    child: TextField(
                      key: const ValueKey('ji_shu_qi_bet_input'),
                      focusNode: controller.focusNode,
                      autofocus: false,
                      controller: controller.textEditingController,
                      textAlign: TextAlign.right,
                      textAlignVertical: TextAlignVertical.center,
                      onTapOutside: (_) => controller.onInputTapOutside(),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      cursorColor: controller.state.isDarkMode ? Colors.white : Colors.blue,
                      cursorHeight: 14,
                      // 与列表里的数字共用 DefaultTextStyle 的字间距和行高，避免 TextField 用 bodyLarge 的样式导致变小
                      style: DefaultTextStyle.of(context).style.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: controller.state.currentTextColor,
                          ),
                      decoration: const InputDecoration(
                        isDense: true,
                        // 底部留出空间，避免文字的下沿压到下划线
                        contentPadding: EdgeInsets.only(bottom: 4),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: JiShuQiState.sflColWidth),
          if (controller.state.isSnapshotVisible)
            const Expanded(flex: 1, child: SizedBox.shrink())
          else
            const SizedBox(width: 40),
        ],
      ),
      ),
      ),
    );
  }

  _buildItem(int index) => GetBuilder<JiShuQiController>(
        builder: (controller) {
          // 由于ListView是reverse的，需要转换index来获取正确的交替颜色
          final actualIndex = controller.state.betRecordList.length - 1 - index;
          // 根据index的奇偶性设置不同的背景色
          final backgroundColor = actualIndex % 2 == 0
              ? (controller.state.isDarkMode
                  ? const Color(0xFF182533) // 微蓝调斑马纹（略浅）
                  : Colors.grey.shade50) // 浅灰白色
              : (controller.state.isDarkMode ? controller.state.darkListViewColor : Colors.grey.shade200); // 稍深一点的浅灰色
          // 重启标记线：该行有重启统计快照则显示底部分隔线
          final restartSnapshot = controller.state.betRecordList[index].restartStatSnapshot?.trim() ?? '';
          final isRestartRow = restartSnapshot.isNotEmpty;
          final rowId = controller.state.betRecordList[index].id;
          final isEyeRow = rowId != null && rowId != 0 && rowId == controller.state.currentTempIndex;
          final shuyingRaw = controller.state.betRecordList[index].shuyingzhi;
          final shuyingDisplay = controller.state.formatShuyingzhiColumn(shuyingRaw);

          return Container(
            margin: EdgeInsets.symmetric(horizontal: 6),
            key: isEyeRow ? controller.tempIndexRowKey : (rowId != null ? ValueKey<int>(rowId) : ValueKey<int>(index)),
            height: JiShuQiState.bettingTableRowHeight,
            decoration: BoxDecoration(
              color: backgroundColor,
              border: Border(
                bottom: BorderSide(
                  color: isRestartRow ? controller.state.currentRestartRowBorderColor : Colors.transparent,
                  width: isRestartRow ? 0.5 : 0,
                ),
              ),
            ),
            child: Row(
              children: [
                // 序号列：显示序号时含眼睛与局部平衡双击；隐藏时仅占位
                if (controller.state.isSeqVisible)
                  GestureDetector(
                    onDoubleTap: () => controller.juBuPingHeng(controller.state.betRecordList[index].id!),
                    child: controller.state.betRecordList[index].id != null &&
                            controller.state.betRecordList[index].id == controller.state.currentTempIndex
                        ? SizedBox(
                            width: JiShuQiState.seqColMaxWidth,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.max,
                              children: [
                                Icon(
                                  Icons.visibility,
                                  size: 13,
                                  color: controller.state.isDarkMode ? Colors.amber.shade200 : Colors.amber.shade800,
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.center,
                                  child: Text(
                                    "${controller.state.betRecordList[index].seq}",
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 10,
                                      height: 1.0,
                                      fontWeight: FontWeight.w200,
                                      color: controller.state.isDarkMode
                                          ? controller.state.darkTextColor.withValues(alpha: 0.7)
                                          : Colors.black45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : SizedBox(
                            width: JiShuQiState.seqColMaxWidth,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.center,
                              child: Text(
                                "${controller.state.betRecordList[index].seq}",
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w200,
                                  color: controller.state.isDarkMode
                                      ? controller.state.darkTextColor.withValues(alpha: 0.7)
                                      : Colors.black45,
                                ),
                              ),
                            ),
                          ),
                  )
                else
                  const SizedBox(width: 10),

                // 输赢列：隐藏序号时眼睛与局部平衡双击在此列
                Expanded(
                  flex: 1,
                  child: GestureDetector(
                    onDoubleTap: controller.state.isSeqVisible
                        ? null
                        : () => controller.juBuPingHeng(controller.state.betRecordList[index].id!),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: !controller.state.isSeqVisible &&
                              controller.state.betRecordList[index].id != null &&
                              controller.state.betRecordList[index].id == controller.state.currentTempIndex
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.visibility,
                                  size: 13,
                                  color: controller.state.isDarkMode ? Colors.amber.shade200 : Colors.amber.shade800,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: _buildShuyingzhiText(
                                      controller: controller,
                                      display: shuyingDisplay,
                                      raw: shuyingRaw,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: _buildShuyingzhiText(
                                controller: controller,
                                display: shuyingDisplay,
                                raw: shuyingRaw,
                                fontSize: 12.5,
                              ),
                            ),
                    ),
                  ),
                ),
                SizedBox(width: 5),
                // 消数列：与输赢列均分剩余宽度；数字区过长缩小字体，右侧保留删除图标；隐藏时仅保留占位
                Expanded(
                  flex: 1,
                  child: Builder(
                    builder: (context) {
                      if (!controller.state.isXiaoshuVisible) return const SizedBox.shrink();
                      final xiaoshu = controller.state.betRecordList[index].shuyingzhiXiaoshu;
                      final xiaoshuText = controller.state.formatShuyingzhiColumn(xiaoshu);
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  xiaoshuText,
                                  maxLines: 1,
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w200,
                                    color: xiaoshuText.isEmpty
                                        ? controller.state.currentTextColor.withValues(alpha: 0.0)
                                        : controller.state.getValueColor(xiaoshu),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Visibility(
                            visible: xiaoshu != null,
                            child: GestureDetector(
                              onTap: () => controller.updateLists(index),
                              child: Icon(
                                Icons.close,
                                size: 16,
                                color: controller.state.currentTextColor.withValues(alpha: 0.75),
                              ),
                            ),
                          )
                        ],
                      );
                    },
                  ),
                ),
                //下注值列：宽约 5 个数字；过长时整体缩小字体（与统计区 FittedBox 一致）
                SizedBox(
                  width: JiShuQiState.betColWidth,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        controller.state.formatBetAmount(controller.state.betRecordList[index].xiazhujine),
                        maxLines: 1,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: controller.state.currentTextColor,
                        ),
                      ),
                    ),
                  ),
                ),
                //胜负路
                _sflContainer(index),
                // 重启快照列（最后一列，与输赢/消数列均分剩余宽度）
                if (controller.state.isSnapshotVisible)
                  Expanded(
                    flex: 1,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: restartSnapshot.isEmpty
                          ? const SizedBox.shrink()
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                restartSnapshot,
                                maxLines: 1,
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w100,
                                  color: controller.state.isDarkMode ? Colors.amber.shade200 : Colors.amber.shade800,
                                ),
                              ),
                            ),
                    ),
                  )
                else
                  const SizedBox(width: 40),
              ],
            ),
          );
        },
      );

  _sflContainer(int index) => GetBuilder<JiShuQiController>(
        builder: (controller) {
          final isZhengDa = controller.state.betRecordList[index].shengfulu == '正打';
          final isLose = controller.state.betRecordList[index].remark?.startsWith('-') ?? false;
          final dividerColor = controller.state.isDarkMode ? Colors.white24 : Colors.grey.withValues(alpha: 0.5);

          if (isZhengDa) {
            if (isLose) {
              return Container(
                color: Colors.transparent,
                width: JiShuQiState.sflColWidth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.0),
                      child: Text("1", style: TextStyle(color: controller.state.negativeColor)),
                    ),
                    _divier(dividerColor, 15),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.0),
                      child: Text("1", style: TextStyle(color: controller.state.negativeColor)),
                    ),
                  ],
                ),
              );
            } else {
              return Container(
                color: Colors.transparent,
                width: JiShuQiState.sflColWidth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.0),
                      child: Text("1", style: TextStyle(color: controller.state.positiveColor)),
                    ),
                    _divier(dividerColor, 15),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.0),
                      child: Text("1", style: TextStyle(color: controller.state.positiveColor)),
                    ),
                  ],
                ),
              );
            }
          } else {
            if (isLose) {
              return Container(
                color: Colors.transparent,
                width: JiShuQiState.sflColWidth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.0),
                      child: Text("1", style: TextStyle(color: controller.state.negativeColor)),
                    ),
                    _divier(dividerColor, 15),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.0),
                      child: Text("1", style: TextStyle(color: controller.state.positiveColor)),
                    ),
                  ],
                ),
              );
            } else {
              return Container(
                color: Colors.transparent,
                width: JiShuQiState.sflColWidth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.0),
                      child: Text("1", style: TextStyle(color: controller.state.positiveColor)),
                    ),
                    _divier(dividerColor, 15),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.0),
                      child: Text("1", style: TextStyle(color: controller.state.negativeColor)),
                    ),
                  ],
                ),
              );
            }
          }
        },
      );

  Widget _buildStatsTable(JiShuQiController controller) {
    return Table(
      border: TableBorder(
        horizontalInside: BorderSide(color: controller.state.currentLineColor, width: 0.1),
        verticalInside: BorderSide(color: controller.state.currentLineColor, width: 1),
      ),
      columnWidths: const {
        1: FlexColumnWidth(1.3),
        0: FlexColumnWidth(1),
        3: FlexColumnWidth(1),
        2: FlexColumnWidth(1.3),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: List.generate(
          8,
          (row) => TableRow(
              decoration: BoxDecoration(color: controller.state.currentBgColor),
              children: List.generate(4, (column) {
                final valueIndex = row * 4 + column;
                final cellWidget = GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (row == 0 && column == 2) {
                      controller.juBuPingHeng(JiShuQiState.tempIndexCmdCancel, v: controller.state.totalValue[29]);
                    }
                  },
                  onDoubleTap: valueIndex == 4
                      ? controller.showCurrentAmountReconcileDialog
                      : valueIndex == 0
                          ? controller.showBenJinEditDialog
                          : valueIndex == 28
                              ? controller.showPositionEditDialog
                              : valueIndex == 30
                                  ? controller.showOddsEditDialog
                                  : valueIndex == 19
                                      ? controller.showExpectedValueEditDialog
                                      : null,
                  onLongPress: valueIndex == 3 ? controller.confirmResetLiushui : null,
                  child: Align(
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 3.0, left: 3.0),
                        child: Text(
                          textAlign: TextAlign.left,
                          style: TextStyle(
                              height: 1.35,
                              wordSpacing: 0,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w400,
                              color: (valueIndex == 26 || valueIndex == 27)
                                  ? Colors.green
                                  : (valueIndex == 24 || valueIndex == 22)
                                      ? (controller.state.isDarkMode ? Colors.orange : Colors.red)
                                      : valueIndex == 2 && controller.state.currentTempIndex != 0
                                          ? Colors.amber
                                          : controller.state.currentTextColor),
                          controller.state.totalValue[valueIndex],
                        ),
                      ),
                    ),
                  ),
                );
                return Tooltip(
                  message: controller.state.description[row].elementAt(column),
                  preferBelow: true,
                  verticalOffset: 10,
                  waitDuration: const Duration(seconds: 3),
                  child: cellWidget,
                );
              }).toList())).toList(),
    );
  }

  /// 昵称在折线/图形绘制区内的顶部偏移（Y 轴最高刻度下方）
  static const double _chartNicknameTop = 12;

  TextStyle _chartAxisLikeTextStyle(JiShuQiController controller) => TextStyle(
        fontSize: 9,
        fontWeight: FontWeight.w600,
        height: 1.1,
        color: controller.state.isDarkMode ? controller.state.darkTextColor : Colors.black87,
      );

  Color _topBarBackground(JiShuQiController controller, {required bool showChart}) {
    if (!showChart) return controller.state.currentBgColor;
    return controller.state.isBigRoad ? controller.state.currentBgColor : controller.state.currentChartBgColor;
  }

  double _chartRefreshSectionHeight({
    required bool showChart,
    required bool keyboardOpen,
  }) {
    var h = _topToolBarHeight;
    if (showChart && !keyboardOpen) {
      h += _chartBlockBelowToolbarHeight();
    }
    return h;
  }

  Widget _buildActionButtonsRow(
    JiShuQiController controller, {
    required double height,
  }) {
    final isMobilePlatform = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
    final buttonHeight = height - 3;
    return TextFieldTapRegion(
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              _buildButton(
                controller.state.buttonPositiveBgColor,
                'P+',
                1,
                height: buttonHeight,
              ),
              _divier2(controller.state.currentTextColor, 38),
              _buildButton(
                controller.state.buttonPositiveBgColor,
                'B+',
                2,
                height: buttonHeight,
              ),
              _divier2(controller.state.currentTextColor, 38),
              _buildButton(
                controller.state.buttonNegativeBgColor,
                'P-',
                3,
                height: buttonHeight,
              ),
              _divier2(controller.state.currentTextColor, 38),
              _buildButton(
                controller.state.buttonNegativeBgColor,
                'B-',
                4,
                height: buttonHeight,
              ),
              if (!isMobilePlatform) ...[
                _divier2(controller.state.currentTextColor, 38),
                Semantics(
                  button: true,
                  label: '返回上一步',
                  hint: '撤销最后一条投注记录',
                  child: GestureDetector(
                    key: const ValueKey('undo-last-bet-button'),
                    behavior: HitTestBehavior.opaque,
                    onTap: controller.confirmDeleteLast,
                    child: Center(
                      child: Image.asset(
                        'assets/images/delete_last.png',
                        height: math.min(buttonHeight, 22),
                        fit: BoxFit.contain,
                        color: controller.state.deleteLastIconColor,
                        colorBlendMode: BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
              ],
              _divier2(controller.state.currentTextColor, 38),
              Expanded(
                child: Semantics(
                  button: true,
                  label: '重启回合',
                  hint: '长按或双击打开更多功能',
                  child: GestureDetector(
                    key: const ValueKey('restart-round-button'),
                    behavior: HitTestBehavior.opaque,
                    onTap: controller.reStart,
                    onLongPress: controller.showBottomFunction,
                    onDoubleTap: controller.showBottomFunction,
                    child: Center(
                      child: Image.asset(
                        'assets/images/restart3.png',
                        height: height,
                        width: height,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopToolBar(JiShuQiController controller, {required bool showChart}) {
    final axisStyle = _chartAxisLikeTextStyle(controller);
    final iconColor = controller.state.isDarkMode ? Colors.white : Colors.black87;
    return ColoredBox(
      color: _topBarBackground(controller, showChart: showChart),
      child: Padding(
        padding: EdgeInsets.only(left: _topBarLeftInset),
        child: SizedBox(
          height: _topToolBarHeight,
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onDoubleTap: () {
                    controller.dismissKeyboard();
                    controller.showDailyBetGoalEditor();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      Text(
                        '今日目标',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.clip,
                        style: axisStyle,
                      ),
                      const SizedBox(width: _topBarLabelProgressGap),
                      Expanded(
                        child: DailyGoalProgressBar(
                          progress: controller.todayBetProgressFraction,
                          isDarkMode: controller.state.isDarkMode,
                          edgeLabel: controller.todayBetProgressPercentLabel,
                          edgeLabelStyle: axisStyle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        controller.todayBetProgressCountLabel,
                        style: axisStyle,
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: _topBarTrailingIconsGap),
              GestureDetector(
                onTap: () {
                  controller.dismissKeyboard();
                  controller.toggleDarkMode();
                },
                child: Icon(
                  controller.state.isDarkMode ? Icons.light_mode : Icons.dark_mode,
                  size: 20,
                  color: iconColor,
                ),
              ),
              GestureDetector(
                onTap: () {
                  controller.dismissKeyboard();
                  controller.lockScreen();
                },
                child: Icon(Icons.lock, size: 20, color: iconColor),
              ),
              GestureDetector(
                onTap: () {
                  controller.dismissKeyboard();
                  controller.showBottomFunction();
                },
                child: Icon(Icons.edit, size: 20, color: iconColor),
              ),
              const SizedBox(width: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chartAreaNickname(JiShuQiController controller) {
    final name = GetStore.getInstance().userModel.nickname.trim();
    if (name.isEmpty) return const SizedBox.shrink();
    return Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.1,
        color: controller.state.isDarkMode
            ? controller.state.darkTextColor.withValues(alpha: 0.92)
            : Colors.black87.withValues(alpha: 0.88),
      ),
    );
  }

  _buildLineChats() => GetBuilder<JiShuQiController>(
        builder: (controller) => controller.state.isBigRoad
            ? (controller.state.hasBigRoadData
                //大路子图
                ? GestureDetector(
                    onDoubleTap: () => controller.changeChart(),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        int.tryParse(controller.state.totalValue[11]) != null &&
                                                int.parse(controller.state.totalValue[11]) > 6
                                            ? ' ${controller.state.totalValue[11]}长龙 '
                                            : '   ',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color:
                                              controller.state.isDarkMode ? Colors.grey.shade400 : Colors.grey.shade700,
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          _buildLegendItem('W', '赢', Colors.red),
                                          const SizedBox(width: 4),
                                          _buildLegendItem('L', '输', Colors.green),
                                          const SizedBox(width: 4),
                                        ],
                                      ),
                                    ],
                                  ),
                                  // 大路网格
                                  BaccaratBigRoadWidget(
                                    bigRoadData: controller.state.bigRoad,
                                    cellWidth: JiShuQiState.cellWidth,
                                    cellHeight: JiShuQiState.cellWidth,
                                    hasData: controller.state.hasBigRoadData,
                                    scrollController: controller.roadMapScrollController,
                                    borderColor: controller.state.isDarkMode ? Colors.white24 : Colors.grey.shade300,
                                    backgroundColor:
                                        controller.state.isDarkMode ? const Color(0xFF1E2A3A) : Colors.grey.shade50,
                                    borderRadius: 0.0,
                                    showBorder: false,
                                    front: "W",
                                    back: "L",
                                    textColor:
                                        controller.state.isDarkMode ? controller.state.darkTextColor : Colors.white,
                                  ),
                                  SizedBox(height: 2)
                                ],
                              ),
                            ),
                          ],
                        ),
                        Positioned(
                          left: _plotAreaLeftFromScreen(_chartAxisLikeTextStyle(controller)),
                          top: _chartNicknameTop,
                          right: 96,
                          child: IgnorePointer(
                            child: _chartAreaNickname(controller),
                          ),
                        ),
                      ],
                    ),
                  )
                : const Text('暂无数据📊'))
            : (controller.state.chartData.isNotEmpty
                ? SizedBox(
                    height: _lineChartPlotHeight,
                    child: Container(
                      color: controller.state.currentChartBgColor,
                      padding: const EdgeInsets.only(
                        top: _lineChartVerticalPadding,
                        right: 0.0,
                        bottom: _lineChartVerticalPadding,
                        left: _contentLeftInset,
                      ),
                      child: Builder(
                        builder: (context) {
                          final dataValues = controller.state.chartData.map((e) => e.sales).toList();
                          final dataMinY = dataValues.reduce((a, b) => a < b ? a : b);
                          final dataMaxY = dataValues.reduce((a, b) => a > b ? a : b);
                          final dataSpan = dataMaxY - dataMinY;
                          final fallbackSpan = dataMaxY.abs() * 0.2;
                          final hasUsableSpan = dataSpan.isFinite && dataSpan > 0.000000001;
                          final tickSpan = hasUsableSpan ? dataSpan : (fallbackSpan > 1.0 ? fallbackSpan : 1.0);
                          final tickMinY = hasUsableSpan ? dataMinY : dataMinY - tickSpan / 2;
                          final tickMaxY = hasUsableSpan ? dataMaxY : dataMaxY + tickSpan / 2;
                          final yAxisInterval = tickSpan / 2;
                          // 只给最高/最低点与刻度文字留出半行空间，曲线尽量占满高度
                          final axisPadding = yAxisInterval * 0.12;
                          final chartMinY = tickMinY - axisPadding;
                          final chartMaxY = tickMaxY + axisPadding;
                          final axisStyle = _chartAxisLikeTextStyle(controller);
                          final yAxisColW = _yAxisLabelColumnWidthForChart(
                            axisStyle,
                            chartMinY: chartMinY,
                            chartMaxY: chartMaxY,
                            yAxisInterval: yAxisInterval,
                          );
                          final yAxisReserved = _yAxisTitlesReservedWidth(
                            axisStyle,
                            labelColumnWidth: yAxisColW,
                          );

                          return GestureDetector(
                            onDoubleTap: () => controller.changeChart(),
                            behavior: HitTestBehavior.opaque,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                LineChart(
                                  LineChartData(
                                    baselineY: tickMinY,
                                    backgroundColor: Colors.transparent,
                                    borderData: FlBorderData(show: false),
                                    //网格线显示和样式
                                    gridData: FlGridData(
                                      show: true,
                                      // x轴线（横线）的间隔
                                      horizontalInterval: yAxisInterval,
                                      // x轴线（横线）的样式
                                      getDrawingHorizontalLine: (value) {
                                        return FlLine(
                                          color: Colors.white.withValues(alpha: 0.3),
                                          strokeWidth: 1,
                                          dashArray: [5, 5], // 虚线样式（线宽，间隔）
                                        );
                                      },
                                      //y轴竖线 垂直间隔
                                      verticalInterval: 1,
                                      // y轴竖线 垂直设置一个很小的值，但不显示垂直网格线
                                      getDrawingVerticalLine: (value) {
                                        return const FlLine(
                                          color: Colors.transparent, // 透明色，实际上不显示
                                          strokeWidth: 0,
                                        );
                                      },
                                    ),
                                    //左则轴标数据
                                    titlesData: FlTitlesData(
                                      show: true,
                                      rightTitles: const AxisTitles(
                                        sideTitles: SideTitles(showTitles: false),
                                      ),
                                      topTitles: const AxisTitles(
                                        sideTitles: SideTitles(showTitles: false),
                                      ),
                                      bottomTitles: const AxisTitles(
                                        sideTitles: SideTitles(showTitles: false),
                                      ),
                                      leftTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: true,
                                          reservedSize: yAxisReserved,
                                          // 最低值、中间值、最高值固定为三个内部刻度，避免边界标签重叠。
                                          minIncluded: false,
                                          maxIncluded: false,
                                          interval: yAxisInterval,
                                          getTitlesWidget: (value, meta) {
                                            // 子组件宽度须等于 reservedSize，SideTitleWidget 才不会把刻度整体右移；
                                            // 列内左对齐，与顶栏「今日目标」同起点。
                                            return SideTitleWidget(
                                              meta: meta,
                                              space: _chartAxisToPlotGap,
                                              fitInside:
                                                  SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 2),
                                              child: Container(
                                                width: yAxisReserved,
                                                alignment: Alignment.centerLeft,
                                                child: Text(
                                                  _formatValue(value),
                                                  maxLines: 1,
                                                  softWrap: false,
                                                  overflow: TextOverflow.visible,
                                                  style: axisStyle,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                    // 添加内边距
                                    minX: 0,
                                    maxX: controller.state.chartData.length.toDouble() + 0.5,
                                    minY: chartMinY,
                                    maxY: chartMaxY,
                                    // 设置图表边距
                                    clipData: const FlClipData.none(),
                                    // 添加一些内边距
                                    lineTouchData: const LineTouchData(
                                      enabled: false,
                                      handleBuiltInTouches: false,
                                    ),
                                    lineBarsData: [
                                      LineChartBarData(
                                        spots: controller.state.chartData
                                            .map((data) => FlSpot(data.year.toDouble(), data.sales))
                                            .toList(),
                                        // false：点与点用直线连接；true 会用曲线拟合，在急升急跌处容易「鼓包」略过中间点
                                        isCurved: false,
                                        color:
                                            controller.state.isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
                                        barWidth: 2,
                                        dotData: FlDotData(
                                          show: true,
                                          getDotPainter: (spot, percent, barData, index) {
                                            // 根据相对于上一个点的资金变化设置颜色
                                            Color dotColor;
                                            if (index == 0) {
                                              // 第一个点，无法比较，使用灰色
                                              dotColor = const Color(0xFF6B7280);
                                            } else {
                                              // 获取当前点和上一个点的值
                                              final currentValue = spot.y;
                                              final previousValue = barData.spots[index - 1].y;
                                              final change = currentValue - previousValue;

                                              if (change > 0) {
                                                dotColor = controller.state.positiveColor; // 资金增加
                                              } else if (change < 0) {
                                                dotColor = controller.state.negativeColor; // 资金减少
                                              } else {
                                                dotColor = const Color(0xFF6B7280); // 灰色 - 无变化
                                              }
                                            }
                                            return FlDotCirclePainter(
                                              radius: 2.6,
                                              color: dotColor,
                                              strokeWidth: 0,
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  left: _contentLeftInset + yAxisReserved,
                                  top: _chartNicknameTop,
                                  right: 36,
                                  child: IgnorePointer(
                                    child: _chartAreaNickname(controller),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  )
                : const Text('data')),
      );

  /// 输赢列：整数部分正常字号，小数点及小数部分略小（约 80%）
  Widget _buildShuyingzhiText({
    required JiShuQiController controller,
    required String display,
    required dynamic raw,
    required double fontSize,
  }) {
    final color = controller.state.getValueColor(raw);
    final baseStyle = TextStyle(
      fontSize: fontSize,
      height: 1.0,
      fontWeight: FontWeight.w300,
      color: color,
    );
    final decimalStyle = baseStyle.copyWith(fontSize: fontSize * 0.80);

    var body = display;
    var sign = '';
    if (body.startsWith('+') || body.startsWith('-')) {
      sign = body.substring(0, 1);
      body = body.substring(1);
    }
    final dot = body.indexOf('.');
    if (dot < 0) {
      return Text.rich(
        TextSpan(text: sign + body, style: baseStyle),
        maxLines: 1,
        textAlign: TextAlign.right,
      );
    }

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: sign + body.substring(0, dot), style: baseStyle),
          TextSpan(text: body.substring(dot), style: decimalStyle),
        ],
      ),
      maxLines: 1,
      textAlign: TextAlign.right,
    );
  }

  _divier(Color color, double height) => Container(height: height, width: 1, color: color);

  _divier2(Color color, double height) => Container(height: height, width: 5, color: Colors.transparent);

  _buildButton(
    Color bg,
    String str,
    int i, {
    required double height,
  }) =>
      Expanded(
        child: SizedBox(
          height: height,
          // TextButton 无双击回调，外层识别双击；单击会等双击判定超时后才记录
          child: GestureDetector(
            onDoubleTap: controller.showBottomFunction,
            child: TextButton(
              style: _buildButtonStyle(bg),
              onLongPress: controller.showBottomFunction,
              onPressed: () {
                switch (i) {
                  case 1: //闲赢
                    controller.betRecordButton(1, 'betRecord');
                    break;
                  case 2: //庄赢
                    controller.betRecordButton(2, 'betRecord');
                    break;
                  case 3: //闲输
                    controller.betRecordButton(3, 'betRecord');
                    break;
                  case 4: //庄输
                    controller.betRecordButton(4, 'betRecord');
                    break;
                }
              },
              child: controller.state.isLoading
                  ? const CupertinoActivityIndicator()
                  : Text(
                      str,
                      style: TextStyle(
                        color: (i == 1 || i == 2)
                            ? controller.state.buttonWinTextColor
                            : controller.state.buttonLossTextColor,
                        fontWeight: FontWeight.bold,
                        height: 0,
                        fontSize: 16,
                      ),
                    ),
            ),
          ),
        ),
      );

  _formatValue(double value) {
    final absValue = value.abs();
    if (absValue >= 1000) {
      final formatted = (value / 1000).toStringAsFixed(1);
      return '${formatted}k';
    } else if (absValue >= 100) {
      return value.toInt().toString();
    } else if (absValue < 0.1) {
      return '0';
    } else {
      return value.toStringAsFixed(1);
    }
  }

  _buildButtonStyle(Color bg) => ButtonStyle(
        backgroundColor: WidgetStateProperty.all(bg),
        overlayColor: WidgetStateProperty.all(Colors.black),
        padding: WidgetStateProperty.all(EdgeInsetsGeometry.lerp(EdgeInsets.zero, EdgeInsets.zero, 0)),
        shape: WidgetStateProperty.all<RoundedRectangleBorder>(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5.0), // 设置圆角大小
          ),
        ),
      );

  // 构建图例项
  _buildLegendItem(String label1, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
          child: Text(label1,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: controller.state.darkTextColor,
                fontSize: 10,
                height: 1.0,
                fontWeight: FontWeight.bold,
              )),
        ),
        const SizedBox(width: 1),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: controller.state.isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}

enum _ThinCircledBetInputIconKind { clear, restore }

/// 下注输入旁清空/恢复图标：外径仍为 32，描边比 Cupertino 原图标更细。
class _ThinCircledBetInputIcon extends StatelessWidget {
  const _ThinCircledBetInputIcon({
    required this.kind,
    required this.color,
    this.size = 32,
  });

  final _ThinCircledBetInputIconKind kind;
  final Color color;

  /// 外径，默认 32；电脑端列表行内使用更小的尺寸
  final double size;

  static const double strokeWidth = 1.5;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ThinCircledBetInputIconPainter(kind: kind, color: color),
      ),
    );
  }
}

class _ThinCircledBetInputIconPainter extends CustomPainter {
  _ThinCircledBetInputIconPainter({
    required this.kind,
    required this.color,
  });

  final _ThinCircledBetInputIconKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _ThinCircledBetInputIcon.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - _ThinCircledBetInputIcon.strokeWidth) / 2;
    canvas.drawCircle(center, radius, paint);

    if (kind == _ThinCircledBetInputIconKind.clear) {
      final inset = radius * 0.38;
      canvas.drawLine(
        Offset(center.dx - inset, center.dy - inset),
        Offset(center.dx + inset, center.dy + inset),
        paint,
      );
      canvas.drawLine(
        Offset(center.dx + inset, center.dy - inset),
        Offset(center.dx - inset, center.dy + inset),
        paint,
      );
      return;
    }

    // U 形返回箭头：放大到与清空叉相近的视觉占比，避免圆内显得过小。
    final r = radius * 0.62;
    final stemX = center.dx + r * 0.28;
    final topY = center.dy - r * 0.22;
    final bottomY = center.dy + r * 0.62;
    final tip = Offset(center.dx - r * 0.62, topY);
    final head = r * 0.36;

    final path = Path()
      ..moveTo(stemX, bottomY)
      ..lineTo(stemX, topY)
      ..arcToPoint(
        tip,
        radius: Radius.circular(r * 0.9),
        clockwise: false,
      );
    canvas.drawPath(path, paint);
    canvas.drawLine(tip, Offset(tip.dx + head, tip.dy - head), paint);
    canvas.drawLine(tip, Offset(tip.dx + head, tip.dy + head), paint);
  }

  @override
  bool shouldRepaint(covariant _ThinCircledBetInputIconPainter oldDelegate) {
    return oldDelegate.kind != kind || oldDelegate.color != color;
  }
}
