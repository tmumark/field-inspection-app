import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/defect_photo.dart';
import '../../../models/stair_model.dart';
import '../../../providers/defect_provider.dart';
import '../../../providers/location_matrix_provider.dart';
import '../../../providers/stair_provider.dart';
import '../../../widgets/app_theme_toggle_button.dart';
import '../../../widgets/control_dock.dart';
import '../../../widgets/inspection_entry_switch.dart';
import '../../../widgets/line_filter_chip.dart';
import '../../../widgets/progress_bar.dart';

const _kDefaultMatrixSpaces = ['公共區', '樓廳', '位置 1', '位置 2', '位置 3'];

class LocationMatrixScreen extends ConsumerStatefulWidget {
  final String caseId;

  const LocationMatrixScreen({super.key, required this.caseId});

  @override
  ConsumerState<LocationMatrixScreen> createState() =>
      _LocationMatrixScreenState();
}

class _LocationMatrixScreenState extends ConsumerState<LocationMatrixScreen> {
  String _activeBuilding = '';
  String _activeStairName = '';
  String _selectedFloor = '';
  String _selectedSpace = '';

  String _normalized(String value) => value.trim();

  void _syncSelection(List<Stair> stairs, List<String> buildings) {
    if (_activeBuilding.isEmpty && buildings.isNotEmpty) {
      _activeBuilding = buildings.first;
    }
    if (_activeBuilding.isNotEmpty && !buildings.contains(_activeBuilding)) {
      _activeBuilding = buildings.isEmpty ? '' : buildings.first;
    }
    final visibleStairs = _activeBuilding.isEmpty
        ? stairs
        : stairs.where((stair) => stair.buildingValue == _activeBuilding).toList();
    if (_activeStairName.isEmpty && visibleStairs.isNotEmpty) {
      _activeStairName = visibleStairs.first.name;
    }
    if (_activeStairName.isNotEmpty &&
        visibleStairs.every((stair) => stair.name != _activeStairName)) {
      _activeStairName = visibleStairs.isEmpty ? '' : visibleStairs.first.name;
    }
    final stair = visibleStairs.cast<Stair?>().firstWhere(
      (item) => item?.name == _activeStairName,
      orElse: () => null,
    );
    if (stair == null) {
      _selectedFloor = '';
      return;
    }
    if (_selectedFloor.isNotEmpty && !stair.allFloors.contains(_selectedFloor)) {
      _selectedFloor = '';
    }
  }

  List<String> _matrixSpaces({
    required List<String> pinnedSpaces,
    required List<DefectPhoto> photos,
    required String building,
    required String stair,
  }) {
    final seen = <String>{};
    final result = <String>[];
    void add(String value) {
      final normalized = value.trim();
      if (normalized.isEmpty || !seen.add(normalized)) return;
      result.add(normalized);
    }

    for (final item in _kDefaultMatrixSpaces) {
      add(item);
    }
    for (final item in pinnedSpaces) {
      add(item);
    }
    for (final photo in photos) {
      if (_normalized(photo.building ?? '') != building) continue;
      if (_normalized(photo.stair ?? '') != stair) continue;
      add(photo.space ?? '');
    }
    return result;
  }

  int _defectCountForCell({
    required List<DefectPhoto> photos,
    required String building,
    required String stair,
    required String floor,
    required String space,
  }) {
    return photos.where((photo) {
      return _normalized(photo.building ?? '') == building &&
          _normalized(photo.stair ?? '') == stair &&
          _normalized(photo.floor ?? '') == floor &&
          _normalized(photo.space ?? '') == space;
    }).length;
  }

  void _openStructureSetup() {
    context.push('/case/${widget.caseId}/stair-setup');
  }

  void _openDefectMode() {
    ref
        .read(currentDefectBuildingProvider(widget.caseId).notifier)
        .setBuilding(_activeBuilding);
    context.go('/case/${widget.caseId}/defect');
  }

  void _recordDefect() {
    if (_activeStairName.isEmpty ||
        _selectedFloor.isEmpty ||
        _selectedSpace.isEmpty) {
      return;
    }
    ref
        .read(currentDefectBuildingProvider(widget.caseId).notifier)
        .setBuilding(_activeBuilding);
    ref
        .read(currentDefectFloorProvider(widget.caseId).notifier)
        .setFloor(_rawFromDisplay(_selectedFloor));
    ref.read(pendingDefectLocationProvider.notifier).state = PendingDefectLocation(
      building: _activeBuilding,
      stair: _activeStairName,
      floor: _rawFromDisplay(_selectedFloor),
      space: _selectedSpace,
      source: 'matrix',
    );
    context.go('/case/${widget.caseId}/defect/shoot');
  }

  void _toggleNormal({
    required bool isDone,
  }) {
    if (_activeStairName.isEmpty ||
        _selectedFloor.isEmpty ||
        _selectedSpace.isEmpty) {
      return;
    }
    final notifier = ref.read(locationMatrixStatusProvider(widget.caseId).notifier);
    if (isDone) {
      notifier.markUndone(
        building: _activeBuilding,
        stair: _activeStairName,
        floor: _selectedFloor,
        space: _selectedSpace,
      );
    } else {
      notifier.markDone(
        building: _activeBuilding,
        stair: _activeStairName,
        floor: _selectedFloor,
        space: _selectedSpace,
      );
    }
  }

  String _rawFromDisplay(String display) {
    if (display.endsWith('F')) {
      return display.substring(0, display.length - 1);
    }
    return display;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final stairs = ref.watch(stairsProvider(widget.caseId));
    final photos = ref.watch(defectPhotosProvider(widget.caseId));
    final pinnedSpaces = ref.watch(pinnedSpacesProvider(widget.caseId));
    final buildingTabs = ref.watch(stairBuildingTabsProvider(widget.caseId));
    final matrixStatus = ref.watch(locationMatrixStatusProvider(widget.caseId));

    final buildings = <String>{
      ...buildingTabs.map((item) => item.trim()).where((item) => item.isNotEmpty),
      ...stairs.map((item) => item.buildingValue).where((item) => item.isNotEmpty),
    }.toList()
      ..sort();

    _syncSelection(stairs, buildings);

    final visibleStairs = _activeBuilding.isEmpty
        ? stairs
        : stairs.where((stair) => stair.buildingValue == _activeBuilding).toList();
    final activeStair = visibleStairs.cast<Stair?>().firstWhere(
      (item) => item?.name == _activeStairName,
      orElse: () => null,
    );
    final spaces = activeStair == null
        ? const <String>[]
        : _matrixSpaces(
            pinnedSpaces: pinnedSpaces,
            photos: photos,
            building: _activeBuilding,
            stair: activeStair.name,
          );

    final floors = activeStair?.allFloors ?? const <String>[];
    final totalCells = floors.length * spaces.length;
    final issueCells = <String>{};
    for (final photo in photos) {
      if (_normalized(photo.building ?? '') != _activeBuilding) continue;
      if (_normalized(photo.stair ?? '') != _activeStairName) continue;
      final floor = _normalized(photo.floor ?? '');
      final space = _normalized(photo.space ?? '');
      if (floor.isEmpty || space.isEmpty) continue;
      issueCells.add('$floor||$space');
    }
    final doneCells = matrixStatus.entries.where((entry) {
      if (entry.value != true) return false;
      final parts = entry.key.split('||');
      if (parts.length != 4) return false;
      return parts[0] == _activeBuilding &&
          parts[1] == _activeStairName &&
          floors.contains(parts[2]) &&
          spaces.contains(parts[3]);
    }).length;
    final inspectedCells = (issueCells.length + doneCells).clamp(0, totalCells);
    final progress = totalCells == 0 ? 0.0 : inspectedCells / totalCells;
    final totalDefects = photos.where((photo) {
      return _normalized(photo.building ?? '') == _activeBuilding &&
          _normalized(photo.stair ?? '') == _activeStairName;
    }).length;

    final selectedHasDefect = _selectedFloor.isNotEmpty &&
        _selectedSpace.isNotEmpty &&
        _defectCountForCell(
              photos: photos,
              building: _activeBuilding,
              stair: _activeStairName,
              floor: _selectedFloor,
              space: _selectedSpace,
            ) >
            0;
    final selectedIsDone = matrixStatus[LocationMatrixStatusNotifier.cellKey(
          building: _activeBuilding,
          stair: _activeStairName,
          floor: _selectedFloor,
          space: _selectedSpace,
        )] ==
        true;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/${widget.caseId}'),
        ),
        title: InspectionEntrySwitch(
          current: InspectionEntryMode.matrix,
          onDefectTap: _openDefectMode,
        ),
        actions: const [AppThemeToggleButton()],
      ),
      bottomNavigationBar: BottomActionDock(
        label: '操作',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_selectedFloor.isNotEmpty && _selectedSpace.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  [
                    if (_activeBuilding.isNotEmpty) _activeBuilding,
                    if (_activeStairName.isNotEmpty) _activeStairName,
                    _selectedFloor,
                    _selectedSpace,
                  ].join(' / '),
                  style: TextStyle(
                    fontSize: 11,
                    color: tokens.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openDefectMode,
                    icon: const Icon(Icons.arrow_back_outlined, size: 16),
                    label: const Text('返回'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectedFloor.isEmpty ||
                            _selectedSpace.isEmpty ||
                            selectedHasDefect
                        ? null
                        : () => _toggleNormal(isDone: selectedIsDone),
                    icon: const Icon(Icons.check_outlined, size: 16),
                    label: Text(selectedIsDone ? '取消正常' : '正常'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed:
                        _selectedFloor.isEmpty || _selectedSpace.isEmpty
                            ? null
                            : _recordDefect,
                    icon: const Icon(Icons.report_problem_outlined, size: 16),
                    label: const Text('登錄缺陷'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          TopFunctionDock(
            label: '功能',
            trailing: TextButton.icon(
              onPressed: _openStructureSetup,
              icon: const Icon(Icons.account_tree_outlined, size: 16),
              label: const Text('樓梯結構'),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (buildings.isNotEmpty)
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: buildings.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, index) {
                        final building = buildings[index];
                        return LineFilterChip(
                          label: building,
                          selected: _activeBuilding == building,
                          onTap: () => setState(() {
                            _activeBuilding = building;
                            _activeStairName = '';
                            _selectedFloor = '';
                            _selectedSpace = '';
                          }),
                        );
                      },
                    ),
                  ),
                if (visibleStairs.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: visibleStairs.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, index) {
                        final stair = visibleStairs[index];
                        return LineFilterChip(
                          label: stair.name,
                          selected: _activeStairName == stair.name,
                          onTap: () => setState(() {
                            _activeStairName = stair.name;
                            _selectedFloor = '';
                            _selectedSpace = '';
                          }),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      '$inspectedCells / $totalCells 格',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: tokens.accent,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '$totalDefects 筆缺失',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: tokens.danger,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${(progress * 100).round()}% 完成',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: tokens.text,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                AppProgressBar(progress: progress, color: tokens.accent, height: 6),
              ],
            ),
          ),
          Expanded(
            child: activeStair == null || spaces.isEmpty
                ? _EmptyMatrixState(onOpenStructure: _openStructureSetup)
                : _LocationMatrixTable(
                    floors: floors,
                    spaces: spaces,
                    selectedFloor: _selectedFloor,
                    selectedSpace: _selectedSpace,
                    issueCountFor: (floor, space) => _defectCountForCell(
                      photos: photos,
                      building: _activeBuilding,
                      stair: _activeStairName,
                      floor: floor,
                      space: space,
                    ),
                    isDone: (floor, space) => matrixStatus[
                          LocationMatrixStatusNotifier.cellKey(
                            building: _activeBuilding,
                            stair: _activeStairName,
                            floor: floor,
                            space: space,
                          )
                        ] ==
                        true,
                    onCellTap: (floor, space) => setState(() {
                      _selectedFloor = floor;
                      _selectedSpace = space;
                    }),
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyMatrixState extends StatelessWidget {
  final VoidCallback onOpenStructure;

  const _EmptyMatrixState({required this.onOpenStructure});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.grid_view_rounded, size: 36, color: tokens.textSubtle),
            const SizedBox(height: 12),
            Text(
              '先建立樓梯結構，才能生成位置巡檢矩陣。',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.text,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onOpenStructure,
              icon: const Icon(Icons.account_tree_outlined, size: 18),
              label: const Text('新增樓梯結構'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationMatrixTable extends StatelessWidget {
  final List<String> floors;
  final List<String> spaces;
  final String selectedFloor;
  final String selectedSpace;
  final int Function(String floor, String space) issueCountFor;
  final bool Function(String floor, String space) isDone;
  final void Function(String floor, String space) onCellTap;

  const _LocationMatrixTable({
    required this.floors,
    required this.spaces,
    required this.selectedFloor,
    required this.selectedSpace,
    required this.issueCountFor,
    required this.isDone,
    required this.onCellTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    const floorWidth = 84.0;
    const cellWidth = 92.0;
    const rowHeight = 70.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      scrollDirection: Axis.horizontal,
      child: Container(
        decoration: BoxDecoration(
          color: tokens.panel,
          border: Border.all(color: tokens.stroke),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Row(
              children: [
                _HeaderCell(label: '樓層', width: floorWidth),
                for (final space in spaces) _HeaderCell(label: space, width: cellWidth),
              ],
            ),
            for (final floor in floors)
              Row(
                children: [
                  _FloorHeaderCell(
                    label: floor,
                    width: floorWidth,
                    selected: selectedFloor == floor,
                  ),
                  for (final space in spaces)
                    _MatrixCell(
                      width: cellWidth,
                      height: rowHeight,
                      selected: selectedFloor == floor && selectedSpace == space,
                      defectCount: issueCountFor(floor, space),
                      isDone: isDone(floor, space),
                      onTap: () => onCellTap(floor, space),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  final String label;
  final double width;

  const _HeaderCell({required this.label, required this.width});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      width: width,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        border: Border(
          right: BorderSide(color: tokens.stroke),
          bottom: BorderSide(color: tokens.stroke),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: tokens.textMuted,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _FloorHeaderCell extends StatelessWidget {
  final String label;
  final double width;
  final bool selected;

  const _FloorHeaderCell({
    required this.label,
    required this.width,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      width: width,
      height: 70,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? tokens.tableCellActive : tokens.panel,
        border: Border(
          right: BorderSide(color: tokens.stroke),
          bottom: BorderSide(color: tokens.stroke),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: selected ? tokens.accent : tokens.textMuted,
          fontSize: 14,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _MatrixCell extends StatelessWidget {
  final double width;
  final double height;
  final bool selected;
  final int defectCount;
  final bool isDone;
  final VoidCallback onTap;

  const _MatrixCell({
    required this.width,
    required this.height,
    required this.selected,
    required this.defectCount,
    required this.isDone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final hasIssue = defectCount > 0;
    final background = hasIssue
        ? tokens.danger.withValues(alpha: 0.24)
        : isDone
        ? tokens.success.withValues(alpha: 0.18)
        : selected
        ? tokens.tableCellActive
        : Colors.transparent;
    final borderColor = selected
        ? tokens.accent
        : hasIssue
        ? tokens.danger.withValues(alpha: 0.45)
        : tokens.stroke;

    return InkWell(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: background,
          border: Border(
            right: BorderSide(color: tokens.stroke),
            bottom: BorderSide(color: tokens.stroke),
          ),
        ),
        child: Center(
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: 1.4),
              color: selected ? tokens.panelRaised.withValues(alpha: 0.8) : null,
            ),
            child: hasIssue
                ? Text(
                    '$defectCount',
                    style: TextStyle(
                      color: tokens.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'JetBrains Mono',
                    ),
                  )
                : isDone
                ? Icon(Icons.check_rounded, color: tokens.success, size: 24)
                : Icon(Icons.circle_outlined, color: tokens.textSubtle, size: 18),
          ),
        ),
      ),
    );
  }
}
