import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/transaction_draft_model.dart';
import '../models/transaction_model.dart';
import 'ai_transaction_service.dart';
import 'clipboard_transaction_parser.dart';
import 'quick_nav_controller.dart';
import 'storage_service.dart';
import 'upi_image_extractor_service.dart';

class _ShareJob {
  final String? imagePath;
  final String? text;
  final String signature;
  _ShareJob.image(this.imagePath, this.signature) : text = null;
  _ShareJob.text(this.text, this.signature) : imagePath = null;
}

/// Serial background queue for Android Share intents (images & text).
/// Never cancels an in-flight extraction when a second share arrives;
/// each completed share is persisted as a [SavedFormDraft] in [StorageService].
class ShareQueueService {
  ShareQueueService._internal();
  static final ShareQueueService instance = ShareQueueService._internal();

  final List<_ShareJob> _queue = [];
  bool _isProcessing = false;
  String? _lastSignature;
  DateTime? _lastEnqueuedAt;

  final ValueNotifier<int> pendingCountNotifier = ValueNotifier<int>(0);
  final ValueNotifier<String?> activeStatusNotifier = ValueNotifier<String?>(null);

  Future<void> enqueueImages(List<String> paths) async {
    if (paths.isEmpty) return;
    final now = DateTime.now();
    final sig = 'img:${paths.join('|')}';
    if (_lastSignature == sig &&
        _lastEnqueuedAt != null &&
        now.difference(_lastEnqueuedAt!).inSeconds < 3) {
      return;
    }
    _lastSignature = sig;
    _lastEnqueuedAt = now;

    for (final rawPath in paths) {
      final cachedPath = await _cacheSharedFile(rawPath);
      final jobSig = 'img:$rawPath';
      if (_queue.any((j) => j.signature == jobSig)) continue;
      _queue.add(_ShareJob.image(cachedPath, jobSig));
    }
    pendingCountNotifier.value = _queue.length + (_isProcessing ? 1 : 0);
    unawaited(_drainQueue());
  }

  Future<void> enqueueText(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final now = DateTime.now();
    final sig = 'txt:$trimmed';
    if (_lastSignature == sig &&
        _lastEnqueuedAt != null &&
        now.difference(_lastEnqueuedAt!).inSeconds < 3) {
      return;
    }
    _lastSignature = sig;
    _lastEnqueuedAt = now;

    if (!_queue.any((j) => j.signature == sig)) {
      _queue.add(_ShareJob.text(trimmed, sig));
    }
    pendingCountNotifier.value = _queue.length + (_isProcessing ? 1 : 0);
    unawaited(_drainQueue());
  }

  Future<String> _cacheSharedFile(String rawPath) async {
    try {
      final src = File(rawPath);
      if (!await src.exists()) return rawPath;
      final dir = await getApplicationDocumentsDirectory();
      final cacheDir = Directory('${dir.path}/shared_share_cache');
      if (!await cacheDir.exists()) {
        await cacheDir.create(recursive: true);
      }
      final ext = rawPath.contains('.') ? rawPath.split('.').last : 'jpg';
      final destPath =
          '${cacheDir.path}/share_${DateTime.now().microsecondsSinceEpoch}.$ext';
      await src.copy(destPath);
      return destPath;
    } catch (_) {
      return rawPath;
    }
  }

  Future<void> _drainQueue() async {
    if (_isProcessing) return;
    _isProcessing = true;
    try {
      final storage = StorageService.instance;
      while (_queue.isNotEmpty) {
        final job = _queue.removeAt(0);
        pendingCountNotifier.value = _queue.length + 1;

        if (job.imagePath != null) {
          activeStatusNotifier.value = _queue.isEmpty
              ? 'Extracting shared screenshot...'
              : 'Extracting shared screenshot (${_queue.length} more queued)...';
          await _processImageJob(storage, job.imagePath!);
        } else if (job.text != null) {
          activeStatusNotifier.value = 'Extracting shared text...';
          await _processTextJob(storage, job.text!);
        }
      }
    } finally {
      _isProcessing = false;
      pendingCountNotifier.value = 0;
      activeStatusNotifier.value = null;
    }
  }

  Future<void> _processImageJob(StorageService storage, String imagePath) async {
    try {
      final mappings = await storage.getAccountMappings();
      final purposeMappings = await storage.getPurposeMappings();
      final catAccounts = await storage.getCategoryAccounts();
      final knownAccounts = catAccounts.values.expand((e) => e).toSet().toList();
      final purposes = await storage.getPurposes();

      final extracted = await UpiImageExtractorService.extractFromImage(
        imagePath,
        accountMappings: mappings,
        availablePurposes: purposes,
        purposeMappings: purposeMappings,
        knownAccounts: knownAccounts,
      );

      final refId = FinanceTransaction.generateReferenceId(extracted.date);
      final purpose = extracted.purpose ??
          (purposes.contains('Others')
              ? 'Others'
              : (purposes.isNotEmpty ? purposes.first : null));

      final isUpiOrCredit = extracted.paymentType.toUpperCase() == 'UPI' ||
          extracted.paymentType.toUpperCase().contains('CREDIT');
      final upiApp = isUpiOrCredit &&
              extracted.app.trim().isNotEmpty &&
              extracted.app.trim().toLowerCase() != 'null'
          ? extracted.app.trim()
          : null;

      final List<PaymentBreakdown> breakdowns;
      if (extracted.charges > 0) {
        final gross = double.parse(
          (extracted.amount + extracted.charges.abs()).toStringAsFixed(2),
        );
        final negCharges = -double.parse(
          extracted.charges.abs().toStringAsFixed(2),
        );
        breakdowns = [
          PaymentBreakdown(
            paymentType: extracted.paymentType,
            account: extracted.account ?? '',
            upiApp: upiApp,
            amount: gross,
          ),
          PaymentBreakdown(
            paymentType: 'Charges',
            account: 'Charges',
            amount: negCharges,
          ),
        ];
      } else {
        breakdowns = [
          PaymentBreakdown(
            paymentType: extracted.paymentType,
            account: extracted.account ?? '',
            upiApp: upiApp,
            amount: extracted.amount,
          ),
        ];
      }

      final draft = SavedFormDraft(
        id: 'draft_${DateTime.now().microsecondsSinceEpoch}',
        updatedAt: DateTime.now(),
        source: 'shared_image',
        sharedImagePath: imagePath,
        date: extracted.date,
        referenceId: refId,
        narration: extracted.buildNarration(),
        flow: extracted.flow,
        purpose: purpose,
        breakdowns: breakdowns,
      );

      await storage.upsertFormDraft(draft);
      final engineNote = (extracted.aiError != null && extracted.sourceEngine == 'On-Device OCR')
          ? '${extracted.sourceEngine} • ${extracted.aiError}'
          : extracted.sourceEngine;
      final isWarn = extracted.aiError != null && extracted.sourceEngine == 'On-Device OCR';
      QuickNavController.instance.notifySharedDraftReady(
        draft.id,
        engineNote: engineNote,
        isWarning: isWarn,
      );
    } catch (e) {
      debugPrint('ShareQueueService image error: $e');
    }
  }

  Future<void> _processTextJob(StorageService storage, String text) async {
    try {
      final purposes = await storage.getPurposes();
      if (ClipboardTransactionParser.isStructuredFormat(text)) {
        final parsed = ClipboardTransactionParser.parse(text);
        for (final p in parsed) {
          final draft = SavedFormDraft(
            id: 'draft_${DateTime.now().microsecondsSinceEpoch}',
            updatedAt: DateTime.now(),
            source: 'shared_text',
            date: p.date,
            referenceId: p.referenceId.isNotEmpty
                ? p.referenceId
                : FinanceTransaction.generateReferenceId(p.date),
            narration: p.narration,
            flow: p.flow,
            purpose: p.purpose,
            spentFor: p.spentFor == '__LEAVE_BLANK__' ? null : p.spentFor,
            breakdowns: p.charges > 0
                ? [
                    PaymentBreakdown(
                      paymentType: p.paymentType,
                      account: p.account,
                      amount: double.parse(
                        (p.amount + p.charges.abs()).toStringAsFixed(2),
                      ),
                    ),
                    PaymentBreakdown(
                      paymentType: 'Charges',
                      account: 'Charges',
                      amount: -double.parse(p.charges.abs().toStringAsFixed(2)),
                    ),
                  ]
                : [
                    PaymentBreakdown(
                      paymentType: p.paymentType,
                      account: p.account,
                      amount: p.amount,
                    ),
                  ],
          );
          await storage.upsertFormDraft(draft);
          QuickNavController.instance.notifySharedDraftReady(draft.id);
        }
        return;
      }

      final catAccounts = await storage.getCategoryAccounts();
      final spentFors = await storage.getSpentFors();
      final aiRes = await AiTransactionService.instance.parse(
        text: text,
        availablePurposes: purposes,
        availableSpentFors: spentFors,
        categoryAccounts: catAccounts,
      );
      final dt = aiRes.date ?? DateTime.now();
      final draft = SavedFormDraft(
        id: 'draft_${DateTime.now().microsecondsSinceEpoch}',
        updatedAt: DateTime.now(),
        source: 'shared_text',
        date: dt,
        referenceId: FinanceTransaction.generateReferenceId(dt),
        narration: (aiRes.narration ?? '').isNotEmpty ? aiRes.narration! : text,
        flow: aiRes.flow ?? 'Withdraw',
        purpose: aiRes.purpose,
        spentFor: aiRes.spentFor,
        breakdowns: [
          PaymentBreakdown(
            paymentType: aiRes.paymentType ?? 'UPI',
            account: aiRes.account ?? '',
            amount: aiRes.amount ?? 0.0,
          ),
        ],
      );
      await storage.upsertFormDraft(draft);
      QuickNavController.instance.notifySharedDraftReady(
        draft.id,
        engineNote: aiRes.source,
      );
    } catch (e) {
      debugPrint('ShareQueueService text error: $e');
    }
  }
}
