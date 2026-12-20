import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:printing/printing.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/theme/theme.dart';
import 'dashboard_screen.dart';

class RulebookViewerScreen extends ConsumerStatefulWidget {
  final String fileUrl;

  const RulebookViewerScreen({super.key, required this.fileUrl});

  @override
  ConsumerState<RulebookViewerScreen> createState() => _RulebookViewerScreenState();
}

class _RulebookViewerScreenState extends ConsumerState<RulebookViewerScreen> {
  Uint8List? _pdfBytes;
  bool _isLoading = false;
  double _downloadProgress = 0.0;
  String? _errorMessage;
  String? _downloadedUrl;
  http.Client? _httpClient;

  @override
  void initState() {
    super.initState();
    if (widget.fileUrl.isNotEmpty) {
      _startDownload(widget.fileUrl);
    }
  }

  @override
  void dispose() {
    _httpClient?.close();
    super.dispose();
  }

  void _startDownload(String url) async {
    if (_downloadedUrl == url && _pdfBytes != null) return;

    _httpClient?.close();
    _httpClient = http.Client();

    setState(() {
      _isLoading = true;
      _downloadProgress = 0.0;
      _errorMessage = null;
      _downloadedUrl = url;
    });

    try {
      final request = http.Request('GET', Uri.parse(url));
      final response = await _httpClient!.send(request);

      if (response.statusCode == 200) {
        final contentLength = response.contentLength;
        final List<int> bytes = [];
        int downloaded = 0;

        await for (final chunk in response.stream) {
          if (!mounted) return;
          bytes.addAll(chunk);
          downloaded += chunk.length;
          if (contentLength != null && contentLength > 0) {
            setState(() {
              _downloadProgress = downloaded / contentLength;
            });
          }
        }

        if (!mounted) return;
        setState(() {
          _pdfBytes = Uint8List.fromList(bytes);
          _isLoading = false;
        });
      } else {
        throw Exception('Failed to load PDF (HTTP ${response.statusCode})');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _printPdf() async {
    if (_pdfBytes == null) return;
    try {
      await Printing.layoutPdf(
        onLayout: (format) async => _pdfBytes!,
        name: 'Fest_Rulebook.pdf',
      );
    } catch (e) {
      if (mounted) {
        AppToast.error(context, 'Error printing: $e');
      }
    }
  }

  Future<void> _sharePdf() async {
    if (_pdfBytes == null) return;
    try {
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/Fest_Rulebook.pdf');
      await file.writeAsBytes(_pdfBytes!);

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Fest Rulebook',
      );
    } catch (e) {
      if (mounted) {
        AppToast.error(context, 'Error sharing: $e');
      }
    }
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, {required bool showActions}) {
    return LitLifeAppBar(
      title: 'Fest Rulebook',
      showBack: true,
      actions: showActions && _pdfBytes != null
          ? [
              CircleIconButton(
                icon: Icons.refresh_rounded,
                tooltip: 'Refresh',
                onTap: () {
                  if (widget.fileUrl.isNotEmpty) {
                    _startDownload(widget.fileUrl);
                  } else {
                    final rulebook = ref.read(rulebookStreamProvider).value;
                    if (rulebook != null) {
                      _startDownload(rulebook.fileUrl);
                    }
                  }
                },
              ),
              const SizedBox(width: 8),
              CircleIconButton(
                icon: Icons.print_rounded,
                tooltip: 'Print',
                onTap: _printPdf,
              ),
              const SizedBox(width: 8),
              CircleIconButton(
                icon: Icons.share_rounded,
                tooltip: 'Share',
                onTap: _sharePdf,
              ),
            ]
          : null,
    );
  }

  Widget _buildLoadingScaffold(BuildContext context, double? progress) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: _buildAppBar(context, showActions: false),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: ClayCard(
            borderRadius: 24,
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.blueBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.picture_as_pdf_rounded,
                    color: p.iosBlue,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Downloading Rulebook',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  progress != null && progress > 0
                      ? 'Loading pages... ${(progress * 100).toStringAsFixed(0)}%'
                      : 'Connecting to server...',
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 8,
                    width: double.infinity,
                    color: p.subtle,
                    child: progress != null && progress > 0
                        ? FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: progress.clamp(0.0, 1.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: p.iosBlue,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          )
                        : LinearProgressIndicator(
                            backgroundColor: p.subtle,
                            color: p.iosBlue,
                          ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorScaffold(BuildContext context, String message) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: _buildAppBar(context, showActions: false),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: ClayCard(
            borderRadius: 24,
            borderColor: p.redFg.withValues(alpha: 0.35),
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.redBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.error_outline_rounded,
                    color: p.redFg,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Failed to Load Rulebook',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),
                ClayButton(
                  onPressed: () {
                    setState(() {
                      _errorMessage = null;
                    });
                    if (widget.fileUrl.isNotEmpty) {
                      _startDownload(widget.fileUrl);
                    } else {
                      final rulebook = ref.read(rulebookStreamProvider).value;
                      if (rulebook != null) {
                        _startDownload(rulebook.fileUrl);
                      }
                    }
                  },
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildViewer(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: _buildAppBar(context, showActions: true),
      body: PdfPreview(
        build: (format) async => _pdfBytes!,
        allowPrinting: false,
        allowSharing: false,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        pdfFileName: 'Fest_Rulebook.pdf',
        scrollViewDecoration: BoxDecoration(color: p.canvas),
        pdfPreviewPageDecoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          boxShadow: p.cardShadow,
        ),
        loadingWidget: Center(
          child: CircularProgressIndicator(color: p.iosBlue),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_errorMessage != null) {
      return _buildErrorScaffold(context, _errorMessage!);
    }

    if (_isLoading || _pdfBytes == null) {
      if (widget.fileUrl.isEmpty) {
        final rulebookAsync = ref.watch(rulebookStreamProvider);
        return rulebookAsync.when(
          data: (rulebook) {
            if (rulebook == null) {
              return _buildErrorScaffold(context, 'Rulebook not available.');
            }
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _startDownload(rulebook.fileUrl);
              }
            });
            return _buildLoadingScaffold(context, _downloadProgress);
          },
          loading: () => _buildLoadingScaffold(context, null),
          error: (e, _) => _buildErrorScaffold(context, 'Error loading rulebook link: $e'),
        );
      }
      return _buildLoadingScaffold(context, _downloadProgress);
    }

    return _buildViewer(context);
  }
}
