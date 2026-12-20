import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/responsive.dart';

class VerifyCertificateScreen extends ConsumerStatefulWidget {
  final String qrCode;
  const VerifyCertificateScreen({super.key, required this.qrCode});
  @override
  ConsumerState<VerifyCertificateScreen> createState() => _VerifyCertificateScreenState();
}

class _VerifyCertificateScreenState extends ConsumerState<VerifyCertificateScreen> {
  Map<String, dynamic>? _cert;
  bool _loading = true;
  bool _valid = false;

  @override
  void initState() {
    super.initState();
    _verify();
  }

  Future<void> _verify() async {
    try {
      final data = await SupabaseConfig.client
          .from(SupabaseTables.certificates)
          .select('*,events(title),student_master(name,usn)')
          .eq('qr_code', widget.qrCode)
          .maybeSingle();
      setState(() {
        _cert = data;
        _valid = data != null;
        _loading = false;
      });
    } catch (e) {

      setState(() {
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = context.r;
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Certificate Verification',
        showBack: true,
      ),
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: r.w(24)),
          child: _loading
              ? const LoadingView(message: 'Verifying Certificate...')
              : _valid
                  ? ClayCard(
                      borderColor: p.greenFg.withValues(alpha: 0.35),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified, size: r.icon(64), color: p.greenFg),
                          SizedBox(height: r.h(16)),
                          Text(
                            'VALID CERTIFICATE',
                            style: GoogleFonts.inter(
                              fontSize: r.sp(18),
                              fontWeight: FontWeight.w800,
                              color: p.greenFg,
                              letterSpacing: 0.5,
                            ),
                          ),
                          SizedBox(height: r.h(24)),
                          _infoRow('Name', _cert?['student_master']?['name'] ?? 'N/A'),
                          _infoRow('USN', _cert?['student_master']?['usn'] ?? 'N/A'),
                          _infoRow('Event', (_cert?['events']?['title'] ?? _cert?['events']?['name'] ?? 'N/A') as String),
                          _infoRow('Type', _cert?['certificate_type']?.toString().toUpperCase() ?? 'N/A'),
                          _infoRow(
                            'Issued',
                            _cert?['issued_at'] != null
                                ? AppUtils.formatDate(DateTime.parse(_cert!['issued_at']))
                                : 'N/A',
                          ),
                        ],
                      ),
                    )
                  : ClayCard(
                      borderColor: p.redFg.withValues(alpha: 0.35),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.error_outline, size: r.icon(64), color: p.redFg),
                          SizedBox(height: r.h(16)),
                          Text(
                            'INVALID CERTIFICATE',
                            style: GoogleFonts.inter(
                              fontSize: r.sp(18),
                              fontWeight: FontWeight.w800,
                              color: p.redFg,
                              letterSpacing: 0.5,
                            ),
                          ),
                          SizedBox(height: r.h(12)),
                          Text(
                            'This QR code does not match any certificate in our records.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              color: p.textSecondary,
                              fontSize: r.sp(12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    final r = context.r;
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: r.h(6)),
      child: Row(
        children: [
          SizedBox(
            width: r.w(80),
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: p.textMuted,
                fontSize: r.sp(12),
              ),
            ),
          ),
          SizedBox(width: r.w(8)),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                color: p.textPrimary,
                fontSize: r.sp(12.5),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
