import 'dart:io';

import 'package:flutter/material.dart';

import '../services/db/app_database.dart';
import '../services/download/download.dart';
import '../services/download_manager.dart';
import '../theme.dart';

/// Queues a download and tells the user, with a shortcut to the list. Shared by
/// the board's long-press download and the "동영상 가져오기" screen.
Future<void> enqueueDownload(
  BuildContext context, {
  required String sourceUrl,
  required String title,
  required DownloadOption option,
  required String savePath,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  await DownloadManager.instance.enqueue(
    sourceUrl: sourceUrl,
    title: title,
    option: option,
    savePath: savePath,
  );
  messenger.showSnackBar(SnackBar(
    content: const Text('다운로드 목록에 추가했어요.'),
    action: SnackBarAction(
      label: '보기',
      onPressed: () => navigator
          .push(MaterialPageRoute<void>(builder: (_) => const DownloadsPage())),
    ),
  ));
}

/// The download queue (plan P1-DL): progress, pause / resume / cancel, and
/// downloads interrupted by closing the app, ready to resume.
class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key, DownloadManager? manager})
      : _manager = manager;

  final DownloadManager? _manager;

  @override
  Widget build(BuildContext context) {
    final manager = _manager ?? DownloadManager.instance;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.panel,
        foregroundColor: AppColors.text,
        title: const Text('다운로드'),
        actions: [
          ListenableBuilder(
            listenable: manager,
            builder: (_, __) => manager.records.any((r) => r.canResume)
                ? TextButton.icon(
                    onPressed: manager.resumeAll,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('모두 이어받기'),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: manager,
        builder: (context, _) {
          final records = manager.records;
          if (records.isEmpty) {
            return const Center(
              child: Text(
                  '다운로드한 동영상이 없어요.\n보드의 영상을 길게 누르거나 '
                  '"동영상 가져오기"에서 저장하면 여기에 표시됩니다.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textDim)),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: records.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _DownloadTile(manager, records[i]),
          );
        },
      ),
    );
  }
}

class _DownloadTile extends StatelessWidget {
  const _DownloadTile(this.manager, this.rec);
  final DownloadManager manager;
  final DownloadRecord rec;

  String get _statusText {
    final pct = '${(rec.progress * 100).clamp(0, 100).toStringAsFixed(0)}%';
    switch (rec.state) {
      case DownloadStatus.queued:
        return '대기 중';
      case DownloadStatus.running:
        return rec.progress > 0 ? '받는 중 $pct' : '시작하는 중…';
      case DownloadStatus.paused:
        return '일시정지됨 $pct';
      case DownloadStatus.failed:
        return '실패: ${rec.error ?? ''}';
      case DownloadStatus.done:
        return '완료 · ${rec.savePath}';
      case DownloadStatus.cancelled:
        return '취소됨';
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = rec.state;
    final option = rec.downloadOption;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rec.title.isEmpty ? rec.sourceUrl : rec.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.text, fontSize: 14),
              ),
              const SizedBox(height: 2),
              Text(
                '${option.label} · $_statusText',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: s == DownloadStatus.failed
                        ? AppColors.danger
                        : AppColors.textDim,
                    fontSize: 11),
              ),
              if (s == DownloadStatus.running ||
                  s == DownloadStatus.paused ||
                  s == DownloadStatus.queued) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: s == DownloadStatus.running && rec.progress <= 0
                      ? null
                      : rec.progress,
                  color: AppColors.brass,
                  backgroundColor: AppColors.line,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 6),
        ..._actions(context),
      ]),
    );
  }

  List<Widget> _actions(BuildContext context) {
    IconButton btn(IconData icon, String tip, VoidCallback onTap) => IconButton(
          icon: Icon(icon, color: AppColors.text, size: 20),
          tooltip: tip,
          onPressed: onTap,
        );
    switch (rec.state) {
      case DownloadStatus.queued:
      case DownloadStatus.running:
        return [
          btn(Icons.pause_rounded, '일시정지', () => manager.pause(rec.id)),
          btn(Icons.close_rounded, '취소', () => manager.cancel(rec.id)),
        ];
      case DownloadStatus.paused:
      case DownloadStatus.failed:
        return [
          btn(Icons.play_arrow_rounded, '이어받기', () => manager.resume(rec.id)),
          btn(Icons.close_rounded, '취소', () => manager.cancel(rec.id)),
        ];
      case DownloadStatus.done:
        return [
          if (Platform.isWindows)
            btn(Icons.folder_open_outlined, '폴더 열기', () {
              Process.run('explorer.exe', ['/select,', rec.savePath]);
            }),
          btn(Icons.delete_outline, '목록에서 지우기(파일은 유지)',
              () => manager.remove(rec.id)),
        ];
      case DownloadStatus.cancelled:
        return [
          btn(Icons.delete_outline, '목록에서 지우기', () => manager.remove(rec.id)),
        ];
    }
  }
}
