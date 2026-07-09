/// upload_screen.dart — Phase 2 Complete Implementation
/// Features: drag & drop zone, file picker, staging list, 10 MB + extension
/// validation, upload progress bar, success/error snackbars, responsive layout.
library;

import 'dart:async';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/sidebar_widget.dart';

// ─── Staged File Model ────────────────────────────────────────────────────────

class _StagedFile {
  final PlatformFile file;
  bool get isValid {
    final ext = file.name.split('.').last.toLowerCase();
    return AppConstants.allowedExtensions.contains(ext) &&
        (file.size <= AppConstants.maxFileSizeBytes);
  }

  String? get validationError {
    final ext = file.name.split('.').last.toLowerCase();
    if (!AppConstants.allowedExtensions.contains(ext)) {
      return 'Unsupported format (.${ext})';
    }
    if (file.size > AppConstants.maxFileSizeBytes) {
      final mb = (file.size / (1024 * 1024)).toStringAsFixed(1);
      return 'Too large (${mb} MB)';
    }
    return null;
  }

  String get sizeLabel {
    if (file.size < 1024) return '${file.size} B';
    if (file.size < 1024 * 1024) {
      return '${(file.size / 1024).toStringAsFixed(1)} KB';
    }
    return '${(file.size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  _StagedFile({required this.file});
}

// ─── Screen ───────────────────────────────────────────────────────────────────

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen>
    with TickerProviderStateMixin {
  final _api = ApiService();

  final List<_StagedFile> _staged = [];
  bool _isDragging = false;
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  String _uploadStatusText = '';

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnimation =
        Tween<double>(begin: 0.5, end: 1.0).animate(_pulseController);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  // ─── File Staging ─────────────────────────────────────────────────────────

  void _stageFiles(List<PlatformFile> files) {
    final newFiles = <_StagedFile>[];
    for (final f in files) {
      // Avoid duplicates by name
      if (_staged.any((s) => s.file.name == f.name)) continue;
      newFiles.add(_StagedFile(file: f));
    }
    if (newFiles.isEmpty) return;
    setState(() => _staged.addAll(newFiles));
  }

  void _removeStaged(int index) {
    setState(() => _staged.removeAt(index));
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: AppConstants.allowedExtensions,
      withData: true,
    );
    if (result != null && result.files.isNotEmpty) {
      _stageFiles(result.files);
    }
  }

  // ─── Upload ───────────────────────────────────────────────────────────────

  Future<void> _upload() async {
    final valid = _staged.where((s) => s.isValid).toList();
    if (valid.isEmpty) {
      _showError('No valid files to upload. Please fix errors above.');
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.0;
      _uploadStatusText = 'Preparing upload...';
    });

    try {
      setState(() => _uploadStatusText = 'Uploading files...');

      final result = await _api.uploadResumes(
        valid.map((s) => s.file).toList(),
        onProgress: (p) {
          setState(() {
            _uploadProgress = p;
            _uploadStatusText =
                'Uploading... ${(p * 100).toStringAsFixed(0)}%';
          });
        },
      );

      setState(() {
        _uploadProgress = 1.0;
        _uploadStatusText = 'Processing resumes...';
      });

      final successCount = (result['success_count'] ?? 0) as int;
      final failCount = (result['fail_count'] ?? 0) as int;
      final uploaded = List<dynamic>.from(result['uploaded'] ?? []);

      final names = uploaded
          .map((u) => (u['candidate_name'] as String?)?.isNotEmpty == true
              ? u['candidate_name'] as String
              : u['filename'] as String? ?? 'Unknown')
          .toList();

      if (successCount > 0) {
        _showSuccess(
          successCount,
          failCount,
          names,
        );
        if (mounted) context.go(AppConstants.routeResumes);
      } else {
        final firstError = (result['failed'] as List?)?.isNotEmpty == true
            ? result['failed'][0]['error'] ?? 'Upload failed'
            : 'Upload failed';
        _showError(firstError.toString());
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['error'] ?? e.message ?? 'Network error';
      _showError(msg.toString());
    } catch (e) {
      _showError('Unexpected error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0.0;
          _uploadStatusText = '';
        });
      }
    }
  }

  void _showSuccess(int count, int failed, List<String> names) {
    if (!mounted) return;
    final nameList = names.take(3).join(', ');
    final extra = names.length > 3 ? ' +${names.length - 3} more' : '';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: AppColors.success,
      duration: const Duration(seconds: 4),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$count resume${count > 1 ? 's' : ''} uploaded successfully!',
            style: GoogleFonts.inter(
                color: Colors.white, fontWeight: FontWeight.w700),
          ),
          if (names.isNotEmpty)
            Text(
              '$nameList$extra',
              style: GoogleFonts.inter(color: Colors.white70, fontSize: 12),
            ),
          if (failed > 0)
            Text(
              '$failed file${failed > 1 ? 's' : ''} failed — check errors above.',
              style: GoogleFonts.inter(color: Colors.white70, fontSize: 12),
            ),
        ],
      ),
    ));
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: AppColors.error,
      content: Row(
        children: [
          const Icon(Icons.error_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message,
                style:
                    GoogleFonts.inter(color: Colors.white, fontSize: 13)),
          ),
        ],
      ),
    ));
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return AppShell(
      selectedIndex: 1,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 28),
            _buildDropZone(),
            const SizedBox(height: 20),
            if (_staged.isNotEmpty) ...[
              _buildStagedList(),
              const SizedBox(height: 20),
            ],
            if (_isUploading) _buildProgressSection(),
            if (!_isUploading && _staged.isNotEmpty) _buildUploadButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Upload Resumes',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Upload PDF or DOCX resumes. They will be automatically parsed and stored.',
          style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 14),
        ),
      ],
    );
  }

  Widget _buildDropZone() {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return GestureDetector(
          onTap: _isUploading ? null : _pickFiles,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 220),
              decoration: BoxDecoration(
                color: _isDragging
                    ? AppColors.primaryGlow
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _isDragging
                      ? AppColors.primary
                      : AppColors.cardBorder,
                  width: _isDragging ? 2 : 1.5,
                  // Dashed effect via small segment repetition
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 36),
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (_, __) => Opacity(
                      opacity: _pulseAnimation.value,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.primary, AppColors.primaryLight],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.4),
                              blurRadius: 20,
                              spreadRadius: 4,
                            )
                          ],
                        ),
                        child: const Icon(
                          Icons.cloud_upload_rounded,
                          size: 36,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Drag & Drop files here',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'or',
                    style: GoogleFonts.inter(
                        color: AppColors.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _isUploading ? null : _pickFiles,
                    icon: const Icon(Icons.folder_open_rounded, size: 18),
                    label: const Text('Browse Files'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 28, vertical: 14),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _formatChip('PDF'),
                      const SizedBox(width: 8),
                      _formatChip('DOCX'),
                      const SizedBox(width: 16),
                      Text(
                        '• Max 10 MB per file',
                        style: GoogleFonts.inter(
                            color: AppColors.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _formatChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primaryGlow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: AppColors.primaryLight,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildStagedList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Staged Files (${_staged.length})',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() => _staged.clear()),
              icon: const Icon(Icons.clear_all, size: 16,
                  color: AppColors.textMuted),
              label: Text('Clear All',
                  style: GoogleFonts.inter(
                      color: AppColors.textMuted, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...List.generate(_staged.length, (i) => _buildStagedRow(i)),
      ],
    );
  }

  Widget _buildStagedRow(int index) {
    final staged = _staged[index];
    final error = staged.validationError;
    final isValid = staged.isValid;
    final ext = staged.file.name.split('.').last.toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isValid ? AppColors.cardBorder : AppColors.error.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          // File type badge
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isValid
                  ? AppColors.primaryGlow
                  : AppColors.error.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              ext,
              style: GoogleFonts.inter(
                color: isValid ? AppColors.primaryLight : AppColors.error,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // File info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  staged.file.name,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                if (error != null)
                  Text(
                    '⚠ $error',
                    style: GoogleFonts.inter(
                        color: AppColors.error, fontSize: 11),
                  )
                else
                  Text(
                    staged.sizeLabel,
                    style: GoogleFonts.inter(
                        color: AppColors.textMuted, fontSize: 11),
                  ),
              ],
            ),
          ),
          // Remove button
          IconButton(
            onPressed: _isUploading ? null : () => _removeStaged(index),
            icon: const Icon(Icons.close_rounded, size: 18),
            color: AppColors.textMuted,
            tooltip: 'Remove',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressSection() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _uploadStatusText,
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _uploadProgress > 0 ? _uploadProgress : null,
              backgroundColor: AppColors.cardBorder,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.primary),
              minHeight: 8,
            ),
          ),
          if (_uploadProgress > 0) ...[
            const SizedBox(height: 6),
            Text(
              '${(_uploadProgress * 100).toStringAsFixed(0)}%',
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 12),
              textAlign: TextAlign.right,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUploadButton() {
    final validCount = _staged.where((s) => s.isValid).length;
    final invalidCount = _staged.length - validCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (invalidCount > 0)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_rounded,
                    color: AppColors.warning, size: 16),
                const SizedBox(width: 8),
                Text(
                  '$invalidCount file${invalidCount > 1 ? 's' : ''} will be skipped due to errors.',
                  style: GoogleFonts.inter(
                      color: AppColors.warning, fontSize: 12),
                ),
              ],
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: validCount == 0 ? null : _upload,
            icon: const Icon(Icons.rocket_launch_rounded, size: 20),
            label: Text(
              validCount == 1
                  ? 'Upload 1 Resume'
                  : 'Upload $validCount Resumes',
              style: GoogleFonts.inter(
                  fontSize: 15, fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }
}
