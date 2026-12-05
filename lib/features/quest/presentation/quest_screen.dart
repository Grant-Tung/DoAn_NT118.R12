import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../explore/data/explore_repository.dart';
import '../../tracker/data/tracker_models.dart';
import '../application/quest_provider.dart';
import '../data/quest_models.dart';
import 'qr_scan_screen.dart';

/// Quest (Trò chơi truy tìm) theo mục 4.8 đặc tả.
/// P0-5: nối backend thật — GET /quests, POST /quest-runs/,
/// POST /quest-runs/{id}/checkpoints (sai -> 400 kèm hint, hết checkpoint
/// -> finished + cộng sao). Quiz mock cũ giữ làm fallback khi offline hoặc
/// server chưa có quest. QR/AR thật làm ở P1.
class QuestListScreen extends ConsumerWidget {
  const QuestListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(questProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quest Truy Tìm'),
        actions: [
          // P2-2: AR chưa có thật — nút này mở màn giải thích lý do,
          // không giả vờ mở camera AR.
          IconButton(
            onPressed: () => context.push('/quests/ar'),
            icon: const Icon(Icons.view_in_ar),
            tooltip: 'Chế độ AR',
          ),
          TextButton.icon(
            onPressed: () => context.push('/quests/builder'),
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('Tạo quest'),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoading && state.quests.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.quests.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state.error ?? 'Chưa có quest nào',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () =>
                          ref.read(questProvider.notifier).load(),
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.read(questProvider.notifier).load(),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount:
                  state.quests.length +
                  (state.quests.any((q) => !q.fromServer) ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                if (i == state.quests.length) {
                  return Text(
                    'Đang dùng quiz mẫu — server chưa có quest để chơi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  );
                }
                final q = state.quests[i];
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(14),
                    leading: CircleAvatar(
                      backgroundColor: const Color(
                        0xFFF59E0B,
                      ).withValues(alpha: 0.16),
                      child: const Icon(
                        LucideIcons.trophy,
                        color: Color(0xFFF59E0B),
                      ),
                    ),
                    title: Text(
                      q.title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${q.city} · Độ khó: ${q.difficulty} · Thưởng +${q.rewardStars} sao · ${q.checkpoints.length} checkpoint',
                    ),
                    trailing: FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _QuestPlayScreen(quest: q),
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      child: const Text('Chơi'),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _QuestPlayScreen extends ConsumerStatefulWidget {
  const _QuestPlayScreen({required this.quest});

  final Quest quest;

  @override
  ConsumerState<_QuestPlayScreen> createState() => _QuestPlayScreenState();
}

class _QuestPlayScreenState extends ConsumerState<_QuestPlayScreen> {
  int? _picked;
  final _answerCtrl = TextEditingController();
  bool _submitting = false;

  /// Khoảng cách tới checkpoint hiện tại (m) — null = chưa đo.
  double? _distanceM;
  bool _locLoading = false;
  String? _locError;
  String? _measuredForCpId;

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(questProvider.notifier).startRun(widget.quest),
    );
  }

  @override
  void dispose() {
    _answerCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitAnswer(String answer) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final ok = await ref.read(questProvider.notifier).answer(answer);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (ok) _picked = null;
    });
    if (ok) {
      final state = ref.read(questProvider);
      if (state.currentRun?.isFinished ?? false) {
        showTopAppToast(
          context,
          'Hoàn thành quest! +${widget.quest.rewardStars} sao',
        );
      }
    } else {
      final hint = ref.read(questProvider).lastHint;
      if (hint != null) showTopAppToast(context, hint);
    }
  }

  /// Quét QR checkpoint: mã phải thuộc checkpoint hiện tại; đáp án nhúng
  /// trong QR được gửi lên server như đáp án thường.
  Future<void> _scanQr(QuestCheckpoint cp) async {
    final result = await Navigator.of(context).push<(String, String?)>(
      MaterialPageRoute<(String, String?)>(
        builder: (_) => QrScanScreen(questTitle: widget.quest.title),
      ),
    );
    if (result == null || !mounted) return;
    final (scannedCpId, scannedAnswer) = result;
    if (scannedCpId != cp.id) {
      showTopAppToast(
        context,
        'Mã QR này không phải của checkpoint hiện tại.',
      );
      return;
    }
    await _submitAnswer(scannedAnswer ?? scannedCpId);
  }

  /// Gợi ý nóng/lạnh: đo khoảng cách từ GPS hiện tại tới địa điểm của
  /// checkpoint (placeId -> tọa độ trong danh sách địa điểm).
  Future<void> _updateLocation(QuestCheckpoint cp) async {
    if (cp.placeId == null || cp.placeId!.isEmpty) {
      setState(() {
        _locError = 'Checkpoint này chưa gắn địa điểm nên không có gợi ý vị trí.';
        _distanceM = null;
      });
      return;
    }
    setState(() {
      _locLoading = true;
      _locError = null;
    });
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 8),
        ),
      );
      final places = await ref
          .read(exploreRepositoryProvider)
          .getPlaces();
      final place = places.where((p) => p.id == cp.placeId).firstOrNull;
      if (place == null) {
        setState(() {
          _locLoading = false;
          _locError = 'Không tìm thấy tọa độ địa điểm ${cp.placeId}.';
        });
        return;
      }
      final d = haversineMeters(
        pos.latitude,
        pos.longitude,
        place.lat,
        place.lng,
      );
      if (!mounted) return;
      setState(() {
        _locLoading = false;
        _distanceM = d;
        _measuredForCpId = cp.id;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locLoading = false;
        _locError = 'Không lấy được vị trí của bạn: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(questProvider);
    final quest = widget.quest;
    final run = state.currentRun;
    final finished = run?.isFinished ?? false;
    final cp = finished
        ? null
        : ref.read(questProvider.notifier).currentCheckpoint;
    final total = quest.checkpoints.length;
    final idx = finished
        ? total
        : ref.read(questProvider.notifier).currentCheckpointIndex + 1;

    return Scaffold(
      appBar: AppBar(title: Text(quest.title)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: AppColors.onboardingLightBlue,
              child: ListTile(
                leading: const Icon(
                  LucideIcons.flame,
                  color: AppColors.accentPink,
                ),
                title: Text(
                  finished
                      ? 'Đã hoàn thành quest!'
                      : 'Checkpoint $idx/$total',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkBackground,
                  ),
                ),
                subtitle: Text(
                  _distanceM != null &&
                          cp != null &&
                          _measuredForCpId == cp.id
                      ? hotColdLabel(_distanceM!)
                      : 'Quét QR tại địa điểm để qua checkpoint.',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            if (_locLoading) ...[
              const SizedBox(height: 12),
              const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ],
            if (_locError != null) ...[
              const SizedBox(height: 12),
              Text(
                _locError!,
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            ],
            if (cp != null && cp.placeId != null && cp.placeId!.isNotEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _locLoading ? null : () => _updateLocation(cp),
                icon: const Icon(LucideIcons.navigation, size: 16),
                label: const Text('Tôi đang cách checkpoint bao xa?'),
              ),
            ],
            if (state.error != null) ...[
              const SizedBox(height: 12),
              Text(
                state.error!,
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            ],
            if (run == null && state.error == null) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
            ] else if (finished) ...[
              const SizedBox(height: 24),
              const Icon(
                LucideIcons.trophy,
                size: 64,
                color: Color(0xFFF59E0B),
              ),
              const SizedBox(height: 16),
              Text(
                'Chúc mừng! Bạn đã hoàn thành quest và nhận +${quest.rewardStars} sao.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                child: const Text('Về danh sách quest'),
              ),
            ] else if (cp != null) ...[
              const SizedBox(height: 18),
              Text(
                cp.question,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 12),
              if (cp.choices.isNotEmpty) ...[
                ...cp.choices.asMap().entries.map((e) {
                  final selected = _picked == e.key;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: finished
                          ? null
                          : () => setState(() => _picked = e.key),
                      leading: Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: selected
                            ? AppColors.accentPink
                            : AppColors.textMuted,
                      ),
                      title: Text(e.value),
                    ),
                  );
                }),
              ] else ...[
                TextField(
                  controller: _answerCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Câu trả lời của bạn',
                    hintText: 'Nhập đáp án...',
                  ),
                ),
                if (cp.hint != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Gợi ý: ${cp.hint}',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ],
              const Spacer(),
              if (state.lastHint != null) ...[
                Text(
                  state.lastHint!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting ? null : () => _scanQr(cp),
                      icon: const Icon(LucideIcons.qr_code),
                      label: const Text('Quét QR'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed:
                          (_submitting ||
                              (cp.choices.isNotEmpty && _picked == null) ||
                              (cp.choices.isEmpty &&
                                  _answerCtrl.text.trim().isEmpty))
                          ? null
                          : () {
                              if (cp.choices.isNotEmpty) {
                                _submitAnswer(cp.choices[_picked!]);
                              } else {
                                _submitAnswer(_answerCtrl.text.trim());
                                _answerCtrl.clear();
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accentPink,
                      ),
                      child: Text(_submitting ? 'Đang gửi...' : 'Trả lời'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
