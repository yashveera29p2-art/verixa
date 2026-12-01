import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../core/theme/theme.dart';
import '../application/resume_builder_controller.dart';
import '../data/resume_pdf.dart';
import '../domain/resume_builder.dart';
import '../domain/resume_version.dart';

/// Shows the generated PDF with Share and Print (feature 10).
class ResumePreviewScreen extends ConsumerWidget {
  const ResumePreviewScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(resumeVersionProvider(id)).value;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        appBar: AppBar(title: Text(version?.name ?? 'Preview')),
        body: version == null
            ? const _Loading()
            : watchResumeContent(ref, version).when(
                loading: () => const _Loading(),
                error: (_, _) =>
                    const Center(child: Text('Couldn’t load your profile.')),
                data: (content) => _OnePagePreview(
                  key: ValueKey('${version.template.name}${content.hashCode}'),
                  content: content,
                  version: version,
                ),
              ),
      ),
    );
  }
}

/// The one-page resume, with a note when something was left out to fit.
class _OnePagePreview extends ConsumerStatefulWidget {
  const _OnePagePreview({
    super.key,
    required this.content,
    required this.version,
  });

  final ResumeContent content;
  final ResumeVersion version;

  @override
  ConsumerState<_OnePagePreview> createState() => _OnePagePreviewState();
}

class _OnePagePreviewState extends ConsumerState<_OnePagePreview> {
  late final Future<FittedResume> _fitted = ref
      .read(resumeExporterProvider)
      .onePage(widget.content, widget.version);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<FittedResume>(
      future: _fitted,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(
            child: Text('Couldn’t create the PDF. Please try again.'),
          );
        }
        final fitted = snap.data;
        if (fitted == null) return const _Loading();
        return Column(
          children: [
            if (fitted.removed.isNotEmpty) _TrimNote(removed: fitted.removed),
            Expanded(
              child: PdfDocumentPreview(
                generate: () async => fitted.bytes,
                fileName:
                    '${ResumeExporter.fileBase(widget.content, widget.version)}.pdf',
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "Shortened to one page: left out Class X details, extra bullet points."
class _TrimNote extends StatelessWidget {
  const _TrimNote({required this.removed});

  final List<String> removed;

  @override
  Widget build(BuildContext context) {
    final list = removed.join(', ');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.pageGutter,
        AppSpacing.sm,
        AppSpacing.pageGutter,
        0,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.glassCard,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.stone),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.content_cut_rounded,
            size: 18,
            color: AppColors.botanicalGreen,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'Kept to one page. Left out: $list. '
              'Your profile still has everything.',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.charcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A PdfPreview with the app's colours and only Share and Print.
class PdfDocumentPreview extends StatelessWidget {
  const PdfDocumentPreview({
    super.key,
    required this.generate,
    required this.fileName,
    this.cacheKey,
  });

  final Future<Uint8List> Function() generate;
  final String fileName;
  final String? cacheKey;

  @override
  Widget build(BuildContext context) {
    return PdfPreview(
      key: ValueKey(cacheKey),
      build: (_) => generate(),
      pdfFileName: fileName,
      initialPageFormat: PdfPageFormat.a4,
      canChangePageFormat: false,
      canChangeOrientation: false,
      canDebug: false,
      allowPrinting: true,
      allowSharing: true,
      scrollViewDecoration: const BoxDecoration(color: AppColors.ivory),
      pdfPreviewPageDecoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.stone),
      ),
      loadingWidget: const _Loading(),
      onError: (context, _) => const Center(
        child: Text('Couldn’t create the PDF. Please try again.'),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Center(
    child: CircularProgressIndicator(color: AppColors.botanicalGreen),
  );
}
