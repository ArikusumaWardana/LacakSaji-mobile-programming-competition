import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/crypto/batch_qr_payload.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/editorial_widgets.dart';
import '../../../core/widgets/lacak_buttons.dart';
import '../../../core/widgets/lacak_feedback_states.dart';
import '../../../core/widgets/lacak_status_badge.dart';
import '../../../core/widgets/lacak_text_field.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/widgets/location_helper.dart';
import '../../kitchen/domain/kitchen_models.dart';
import '../../kitchen/presentation/kitchen_providers.dart';
import '../../school/domain/danger_zone_calculator.dart';
import '../../traceability/domain/traceability_models.dart';
import '../../traceability/presentation/traceability_providers.dart';

typedef CourierQrScannerViewBuilder =
    Widget Function(
      BuildContext context,
      bool torchEnabled,
      void Function(String rawQr) onDetected,
    );

final courierQrScannerViewBuilderProvider =
    Provider<CourierQrScannerViewBuilder>((ref) {
      return (context, torchEnabled, onDetected) => _LiveCourierScannerView(
        torchEnabled: torchEnabled,
        onDetected: onDetected,
      );
    });

/// K02: Courier load-at-kitchen & arrive-at-school QR seal scanner.
class CourierScanScreen extends ConsumerStatefulWidget {
  const CourierScanScreen({super.key, this.initialMode});

  final CourierScanMode? initialMode;

  @override
  ConsumerState<CourierScanScreen> createState() => _CourierScanScreenState();
}

class _CourierScanScreenState extends ConsumerState<CourierScanScreen> {
  late CourierScanMode _mode;
  bool _torchEnabled = false;
  bool _includeGps = false;
  bool _busy = false;
  bool _showSpinner = false;
  List<PartnerSchoolItem> _schools = const [];
  PartnerSchoolItem? _selectedSchool;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode ?? CourierScanMode.loadAtKitchen;
    Future.microtask(_loadPartnerSchoolsBestEffort);
  }

  Future<void> _loadPartnerSchoolsBestEffort() async {
    final kitchen = ref.read(authControllerProvider).kitchen;
    if (kitchen == null) {
      return;
    }
    try {
      final list = await ref
          .read(kitchenRepositoryProvider)
          .fetchPartnerSchools(sppgId: kitchen.id);
      if (mounted) {
        setState(() {
          _schools = list
              .where(
                (s) => s.verificationStatus == SchoolVerificationStatus.approved,
              )
              .toList(growable: false);
        });
      }
    } catch (_) {
      // Handled explicitly when arriveAtSchool requires partner school selection.
    }
  }

  Future<bool> _confirmLoadBatchDialog({
    required BatchQrPayload payload,
    required int currentLoadCount,
    required int maxLoadCount,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.bgCanvas,
          title: Text(
            'Konfirmasi Muat Batch',
            style: AppTypography.titleSection,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${payload.menuName} (${payload.batchCode})',
                style: AppTypography.titleItem.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Apakah Anda yakin ingin memuat batch ini ke kendaraan pengantar? Jika tidak sengaja terpindai, pilih Batal.',
                style: AppTypography.bodyLarge,
              ),
              if (maxLoadCount > 0) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Kapasitas pengantaran SPPG: $currentLoadCount dari $maxLoadCount sekolah mitra terdata.',
                  style: AppTypography.captionMuted,
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            LacakPrimaryButton(
              label: 'Ya, Muat Sekarang',
              icon: Icons.local_shipping_rounded,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  Future<({PartnerSchoolItem school, int portions})?> _showRequiredSchoolDropPicker({
    required BatchQrPayload payload,
    required Set<String> droppedSchoolIds,
    PartnerSchoolItem? initialSchool,
    required int totalBatchPortions,
    int? remainingPortions,
  }) {
    return showModalBottomSheet<({PartnerSchoolItem school, int portions})>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.bgCanvas,
      constraints: const BoxConstraints(
        maxWidth: AppSpacing.tabletFormMaxWidth,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusHero),
        ),
      ),
      builder: (_) => _RequiredSchoolDropSheet(
        payload: payload,
        schools: _schools,
        droppedSchoolIds: droppedSchoolIds,
        initialSchool: initialSchool,
        totalBatchPortions: totalBatchPortions,
        remainingPortions: remainingPortions,
      ),
    );
  }

  Future<void> _handleDetectedQr(String rawQr) async {
    if (_busy || rawQr.trim().isEmpty) {
      return;
    }
    final auth = ref.read(authControllerProvider);
    final kitchen = auth.kitchen;
    final actor = auth.profile;
    if (kitchen == null || actor == null) {
      return;
    }

    setState(() {
      _busy = true;
      _showSpinner = true;
    });
    unawaited(HapticFeedback.mediumImpact().catchError((_) {}));

    final parsed = BatchQrPayload.tryParse(rawQr.trim());
    if (parsed == null) {
      if (mounted) {
        setState(() => _showSpinner = false);
      }
      await _showResultSheet(
        isError: true,
        title: 'QR Segel Tidak Dikenali',
        message:
            'Pastikan kamera mengarah ke QR Segel LacakSaji yang tercetak di wadah atau Surat Jalan Digital.',
      );
      if (mounted) {
        setState(() => _busy = false);
      }
      return;
    }

    if (parsed.sppgId != kitchen.id) {
      if (mounted) {
        setState(() => _showSpinner = false);
      }
      await _showResultSheet(
        isError: true,
        title: 'QR Bukan Milik SPPG Ini',
        message:
            'QR Segel ini berasal dari Dapur SPPG lain dan tidak dapat dipindai oleh kurir SPPG ini.',
      );
      if (mounted) {
        setState(() => _busy = false);
      }
      return;
    }

    final isOffline = ref.read(isOfflineProvider).value ?? false;
    final repo = ref.read(traceabilityRepositoryProvider);
    if (_schools.isEmpty) {
      await _loadPartnerSchoolsBestEffort();
    }
    final existingHandovers = await repo.fetchBatchHandovers(
      sppgId: kitchen.id,
      batchId: parsed.batchId,
      isOffline: isOffline,
    );
    if (!mounted) {
      return;
    }

    final maxLoadCount = _schools.length;
    PartnerSchoolItem? targetSchool;
    int? deliveredPortions;
    var totalBatchPortions = 0;

    if (_mode == CourierScanMode.loadAtKitchen) {
      final hasOpenHandover = existingHandovers.any(
        (h) => h.schoolId == null && h.arrivedAtUtc == null,
      );
      if (!hasOpenHandover &&
          maxLoadCount > 0 &&
          existingHandovers.length >= maxLoadCount) {
        setState(() => _showSpinner = false);
        await _showResultSheet(
          isError: true,
          title: 'Batas Scan Muat Tercapai',
          message:
              'Batch ini sudah mencapai batas maksimal $maxLoadCount kali muat sesuai jumlah sekolah mitra SPPG.',
        );
        if (mounted) {
          setState(() => _busy = false);
        }
        return;
      }

      setState(() => _showSpinner = false);
      final confirmed = await _confirmLoadBatchDialog(
        payload: parsed,
        currentLoadCount: existingHandovers.length,
        maxLoadCount: maxLoadCount,
      );
      if (!mounted) {
        return;
      }
      if (!confirmed) {
        setState(() => _busy = false);
        return;
      }
      setState(() => _showSpinner = true);
    } else {
      if (_schools.isEmpty) {
        setState(() => _showSpinner = false);
        await _showResultSheet(
          isError: true,
          title: 'Daftar Sekolah Belum Tersedia',
          message:
              'Sekolah tujuan wajib dipilih saat scan tiba. Pastikan koneksi internet aktif atau muat ulang halaman.',
        );
        if (mounted) {
          setState(() => _busy = false);
        }
        return;
      }

      final droppedSchoolIds = existingHandovers
          .where((h) => h.arrivedAtUtc != null && h.schoolId != null)
          .map((h) => h.schoolId!)
          .toSet();

      final remainingSchools = _schools
          .where((s) => !droppedSchoolIds.contains(s.id))
          .toList(growable: false);
      if (remainingSchools.isEmpty) {
        setState(() => _showSpinner = false);
        await _showResultSheet(
          isError: true,
          title: 'Semua Sekolah Sudah Diantar',
          message:
              'Seluruh sekolah mitra (${_schools.length} sekolah) untuk batch ${parsed.batchCode} sudah tercatat selesai diantar.',
        );
        if (mounted) {
          setState(() => _busy = false);
        }
        return;
      }

      try {
        final recentBatches = await repo.fetchRecentKitchenBatches(
          kitchen: kitchen,
          days: 7,
        );
        for (final b in recentBatches) {
          if (b.id == parsed.batchId && b.portionCount > 0) {
            totalBatchPortions = b.portionCount;
            break;
          }
        }
      } catch (_) {
        // Fallback to 0 when batch metadata is unavailable offline.
      }
      if (!mounted) {
        return;
      }

      final allocatedPortions = existingHandovers
          .where(
            (h) =>
                h.arrivedAtUtc != null &&
                h.schoolId != null &&
                h.deliveredPortions != null,
          )
          .fold<int>(0, (sum, h) => sum + h.deliveredPortions!);
      final remainingPortions = totalBatchPortions > 0
          ? (totalBatchPortions - allocatedPortions).clamp(
              0,
              totalBatchPortions,
            )
          : null;

      if (remainingPortions != null && remainingPortions <= 0) {
        setState(() => _showSpinner = false);
        await _showResultSheet(
          isError: true,
          title: 'Sisa Porsi Habis',
          message:
              'Seluruh $totalBatchPortions porsi dari batch ${parsed.batchCode} sudah habis didistribusikan ke sekolah sebelumnya.',
        );
        if (mounted) {
          setState(() => _busy = false);
        }
        return;
      }

      final preselected = _selectedSchool;
      if (preselected != null && droppedSchoolIds.contains(preselected.id)) {
        setState(() => _selectedSchool = null);
      }
      setState(() => _showSpinner = false);
      final dropSelection = await _showRequiredSchoolDropPicker(
        payload: parsed,
        droppedSchoolIds: droppedSchoolIds,
        initialSchool: preselected,
        totalBatchPortions: totalBatchPortions,
        remainingPortions: remainingPortions,
      );
      if (!mounted) {
        return;
      }
      if (dropSelection == null) {
        setState(() => _busy = false);
        return;
      }
      targetSchool = dropSelection.school;
      deliveredPortions = dropSelection.portions;
      setState(() {
        _selectedSchool = targetSchool;
        _showSpinner = true;
      });
    }

    double? lat;
    double? lng;
    if (_includeGps) {
      final gps = await captureDeviceCoordinates();
      if (gps.success) {
        lat = gps.lat;
        lng = gps.lng;
      }
    }

    try {
      final recorded = await repo.recordCourierScan(
        kitchen: kitchen,
        actor: actor,
        qrPayload: parsed,
        mode: _mode,
        isOffline: isOffline,
        schoolId: targetSchool?.id,
        schoolName: targetSchool?.name,
        lat: lat,
        lng: lng,
        maxSchoolsCount: maxLoadCount > 0 ? maxLoadCount : null,
        deliveredPortions: deliveredPortions,
        totalBatchPortions: totalBatchPortions > 0 ? totalBatchPortions : null,
      );
      invalidateTraceabilityProviders(ref);
      if (!mounted) {
        return;
      }
      setState(() {
        _showSpinner = false;
        if (_mode == CourierScanMode.arriveAtSchool) {
          _selectedSchool = null;
        }
      });
      final transitMin = recorded.transitDurationMinutes;
      final timestampText = _mode == CourierScanMode.loadAtKitchen
          ? formatWibDateTime(recorded.effectiveDepartedAtUtc)
          : formatWibDateTime(recorded.arrivedAtUtc ?? recorded.loadedAtUtc);

      final details = <String>[
        'Batch: ${parsed.menuName} (${parsed.batchCode})',
        if (targetSchool != null) 'Sekolah tujuan: ${targetSchool.name}',
        if (deliveredPortions != null)
          'Jumlah diberikan: $deliveredPortions porsi',
        'Waktu terkunci: $timestampText',
        if (_mode == CourierScanMode.arriveAtSchool && transitMin != null)
          'Durasi transit jalan: ${formatDurationMinutes(transitMin)}',
        if (lat != null && lng != null)
          'Koordinat GPS: ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
        recorded.isPendingSync
            ? 'Tersimpan offline di HP dan akan otomatis terkirim saat ada sinyal.'
            : 'Tersinkronisasi ke server SPPG.',
      ].join('\n');

      await _showResultSheet(
        isError: false,
        title: _mode == CourierScanMode.loadAtKitchen
            ? 'Muat Batch Berhasil Dicatat'
            : 'Kedatangan di Sekolah Dicatat',
        message: details,
      );
      if (mounted) {
        context.pop();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _showSpinner = false);
      await _showResultSheet(
        isError: true,
        title: 'Gagal Mencatat Pindai Kurir',
        message: error.toString().replaceFirst('FormatException: ', ''),
      );
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _showResultSheet({
    required bool isError,
    required String title,
    required String message,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCanvas,
      constraints: const BoxConstraints(
        maxWidth: AppSpacing.tabletFormMaxWidth,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusHero),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LacakStatusBanner(
                  level: isError ? LacakStatusLevel.danger : LacakStatusLevel.safe,
                  title: title,
                  description: message,
                ),
                const SizedBox(height: AppSpacing.lg),
                LacakPrimaryButton(
                  label: isError ? 'Coba Lagi' : 'Selesai',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openManualDialog() async {
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => const _ManualCourierQrDialog(),
    );
    if (raw != null && raw.trim().isNotEmpty && mounted) {
      await _handleDetectedQr(raw);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kitchen = ref.watch(authControllerProvider).kitchen;
    final scannerBuilder = ref.watch(courierQrScannerViewBuilderProvider);
    final size = MediaQuery.sizeOf(context);
    final horizontalPad = AppSpacing.horizontalPadding(size.width);
    final maxWidth = AppSpacing.maxContentWidth(size.width);
    final frameSize = AppSpacing.adaptiveQrSize(size.width, size.height);

    if (kitchen == null) {
      return const Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: LacakErrorState(message: 'SPPG mitra belum dimuat.'),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.textPrimary,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                scannerBuilder(context, _torchEnabled, _handleDetectedQr),
                IgnorePointer(
                  child: Center(
                    child: Container(
                      width: frameSize,
                      height: frameSize,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: AppColors.surfaceBase,
                          width: 2.5,
                        ),
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusHero,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.md,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _CircleOverlayButton(
                            icon: Icons.arrow_back_ios_new_rounded,
                            tooltip: 'Kembali',
                            onTap: () => context.pop(),
                          ),
                          Flexible(
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.scrimPill,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _mode.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelTag.copyWith(
                                  color: AppColors.onPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          _CircleOverlayButton(
                            icon: _torchEnabled
                                ? Icons.flashlight_off_rounded
                                : Icons.flashlight_on_rounded,
                            tooltip: _torchEnabled
                                ? 'Matikan Senter'
                                : 'Nyalakan Senter',
                            onTap: () => setState(
                              () => _torchEnabled = !_torchEnabled,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_showSpinner)
                  Container(
                    color: AppColors.textPrimary.withValues(alpha: 0.72),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.surfaceBase,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: Material(
              color: AppColors.surfaceBase,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppSpacing.radiusHero),
              ),
              clipBehavior: Clip.antiAlias,
              child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  AppSpacing.md,
                  horizontalPad,
                  AppSpacing.lg,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilterChipStrip<CourierScanMode>(
                          padding: EdgeInsets.zero,
                          selectedValue: _mode,
                          onSelected: (next) => setState(() => _mode = next),
                          items: CourierScanMode.values
                              .map(
                                (mode) => FilterChipItem(
                                  value: mode,
                                  label: mode.label,
                                ),
                              )
                              .toList(growable: false),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _mode.subtitle,
                          style: AppTypography.captionMuted,
                        ),
                        if (_mode == CourierScanMode.arriveAtSchool &&
                            _schools.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedSchool?.id,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              hintText: 'Pilih sekolah tujuan (Wajib)',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: 10,
                              ),
                            ),
                            items: _schools
                                .map(
                                  (s) => DropdownMenuItem<String>(
                                    value: s.id,
                                    child: Text(
                                      s.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: (id) {
                              setState(() {
                                _selectedSchool = _schools
                                    .where((s) => s.id == id)
                                    .firstOrNull;
                              });
                            },
                          ),
                        ],
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          activeThumbColor: AppColors.primary,
                          title: Text(
                            'Catat Lokasi GPS Opsional',
                            style: AppTypography.labelTag.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          value: _includeGps,
                          onChanged: (v) => setState(() => _includeGps = v),
                        ),
                        LacakSecondaryButton(
                          label: 'Input Kode QR Manual',
                          icon: Icons.keyboard_rounded,
                          onPressed: _busy ? null : _openManualDialog,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleOverlayButton extends StatelessWidget {
  const _CircleOverlayButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.scrimPill,
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget,
        ),
        icon: Icon(icon, size: 22, color: AppColors.onPrimary),
      ),
    );
  }
}

class _LiveCourierScannerView extends StatefulWidget {
  const _LiveCourierScannerView({
    required this.torchEnabled,
    required this.onDetected,
  });

  final bool torchEnabled;
  final void Function(String rawQr) onDetected;

  @override
  State<_LiveCourierScannerView> createState() =>
      _LiveCourierScannerViewState();
}

class _LiveCourierScannerViewState extends State<_LiveCourierScannerView> {
  final MobileScannerController _controller = MobileScannerController();

  @override
  void didUpdateWidget(covariant _LiveCourierScannerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.torchEnabled != widget.torchEnabled) {
      unawaited(_controller.toggleTorch().catchError((_) {}));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileScanner(
      controller: _controller,
      onDetect: (capture) {
        final rawValue = capture.barcodes.firstOrNull?.rawValue;
        if (rawValue != null && rawValue.isNotEmpty) {
          widget.onDetected(rawValue);
        }
      },
    );
  }
}

class _ManualCourierQrDialog extends StatefulWidget {
  const _ManualCourierQrDialog();

  @override
  State<_ManualCourierQrDialog> createState() => _ManualCourierQrDialogState();
}

class _ManualCourierQrDialogState extends State<_ManualCourierQrDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Input Payload QR Segel'),
      content: LacakTextField(
        label: 'JSON Payload QR',
        controller: _controller,
        hintText: 'Tempel JSON QR Segel di sini',
        maxLines: 3,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        LacakPrimaryButton(
          label: 'Proses QR',
          onPressed: () =>
              Navigator.of(context).pop(_controller.text.trim()),
        ),
      ],
    );
  }
}

class _RequiredSchoolDropSheet extends StatefulWidget {
  const _RequiredSchoolDropSheet({
    required this.payload,
    required this.schools,
    required this.droppedSchoolIds,
    required this.totalBatchPortions,
    this.initialSchool,
    this.remainingPortions,
  });

  final BatchQrPayload payload;
  final List<PartnerSchoolItem> schools;
  final Set<String> droppedSchoolIds;
  final PartnerSchoolItem? initialSchool;
  final int totalBatchPortions;
  final int? remainingPortions;

  @override
  State<_RequiredSchoolDropSheet> createState() =>
      _RequiredSchoolDropSheetState();
}

class _RequiredSchoolDropSheetState extends State<_RequiredSchoolDropSheet> {
  final TextEditingController _portionsController = TextEditingController();
  PartnerSchoolItem? _candidate;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSchool;
    if (initial != null && !widget.droppedSchoolIds.contains(initial.id)) {
      _candidate = initial;
    }
  }

  @override
  void dispose() {
    _portionsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final remaining = widget.remainingPortions;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.xl + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pilih Sekolah Tujuan Drop',
              style: AppTypography.titleSection,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${widget.payload.menuName} (${widget.payload.batchCode}) - Pilih sekolah dan masukkan jumlah porsi yang diberikan.',
              style: AppTypography.captionMuted,
            ),
            if (remaining != null) ...[
              const SizedBox(height: AppSpacing.sm),
              LacakStatusBanner(
                level: LacakStatusLevel.safe,
                title: 'Sisa Porsi Tersedia: $remaining Porsi',
                description:
                    'Dari total produksi ${widget.totalBatchPortions} porsi di dapur.',
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.schools.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, index) {
                  final school = widget.schools[index];
                  final isDropped = widget.droppedSchoolIds.contains(school.id);
                  final isSelected = _candidate?.id == school.id;
                  return InkWell(
                    onTap: isDropped
                        ? null
                        : () => setState(() {
                            _candidate = school;
                            _inlineError = null;
                          }),
                    borderRadius: BorderRadius.circular(
                      AppSpacing.radiusControl,
                    ),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: AppSpacing.selectionRowMinHeight,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primaryTint
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusControl,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isDropped
                                ? Icons.check_circle_rounded
                                : isSelected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 22,
                            color: isDropped
                                ? AppColors.textMuted
                                : isSelected
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              school.name,
                              style: AppTypography.titleItem.copyWith(
                                color: isDropped
                                    ? AppColors.textMuted
                                    : AppColors.textPrimary,
                                decoration: isDropped
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                          if (isDropped)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceSoft,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusTag,
                                ),
                              ),
                              child: Text(
                                'Sudah Diantar',
                                style: AppTypography.captionLegal.copyWith(
                                  color: AppColors.textMuted,
                                  fontWeight: FontWeight.w600,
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
            const SizedBox(height: AppSpacing.md),
            LacakTextField(
              label: 'Jumlah Porsi Diberikan ke Sekolah Ini',
              controller: _portionsController,
              hintText: remaining != null
                  ? 'Maksimal $remaining porsi'
                  : 'Contoh: 60',
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
              ],
              onChanged: (_) {
                if (_inlineError != null) {
                  setState(() => _inlineError = null);
                }
              },
            ),
            if (_inlineError != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _inlineError!,
                style: AppTypography.captionMuted.copyWith(
                  color: AppColors.dangerFg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            LacakPrimaryButton(
              label: 'Konfirmasi Tiba di Sekolah',
              icon: Icons.verified_rounded,
              onPressed: _candidate == null
                  ? null
                  : () {
                      final qty = int.tryParse(
                        _portionsController.text.trim(),
                      );
                      if (qty == null || qty <= 0) {
                        setState(() {
                          _inlineError =
                              'Masukkan jumlah porsi yang diberikan (angka > 0).';
                        });
                        return;
                      }
                      if (remaining != null && qty > remaining) {
                        setState(() {
                          _inlineError =
                              'Jumlah melebihi sisa porsi tersedia ($remaining porsi).';
                        });
                        return;
                      }
                      Navigator.of(
                        context,
                      ).pop((school: _candidate!, portions: qty));
                    },
            ),
            const SizedBox(height: AppSpacing.sm),
            LacakSecondaryButton(
              label: 'Batal',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
