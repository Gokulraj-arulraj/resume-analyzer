import 'dart:async';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/constants.dart';
import '../utils/responsive_layout.dart';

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

class UploadDialog extends StatefulWidget {
  final VoidCallback? onUploadComplete;

  const UploadDialog({super.key, this.onUploadComplete});

  @override
  State<UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends State<UploadDialog> with TickerProviderStateMixin {
  final _api = ApiService();
  final List<_StagedFile> _staged = [];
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
    _pulseAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(_pulseController);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _stageFiles(List<PlatformFile> files) {
    final newFiles = <_StagedFile>[];
    for (final f in files) {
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

  Future<void> _upload() async {
    final valid = _staged.where((s) => s.isValid).toList();
    if (valid.isEmpty) {
      _showError('No valid files to upload. Please fix errors below.');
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
            _uploadStatusText = 'Uploading... ${(p * 100).toStringAsFixed(0)}%';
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
        _showSuccess(successCount, failCount, names);
        if (mounted) {
          Navigator.of(context).pop();
          if (widget.onUploadComplete != null) {
            widget.onUploadComplete!();
          }
        }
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
            style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          if (names.isNotEmpty)
            Text(
              '$nameList$extra',
              style: GoogleFonts.inter(color: Colors.white70, fontSize: 12),
            ),
          if (failed > 0)
            Text(
              '$failed file${failed > 1 ? 's' : ''} failed — check errors.',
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
            child: Text(message, style: GoogleFonts.inter(color: Colors.white, fontSize: 13)),
          ),
        ],
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveDialog(
      title: Row(
        children: [
          Expanded(child: _buildHeader()),
          IconButton(
            onPressed: _isUploading ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
          )
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildDropZone(),
          const SizedBox(height: 20),
          if (_staged.isNotEmpty) ...[
            _buildStagedList(),
            const SizedBox(height: 20),
          ],
          if (_isUploading) _buildProgressSection(),
          if (!_isUploading && _staged.isNotEmpty) ...[
            const SizedBox(height: 20),
            _buildUploadButton(),
          ],
        ],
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
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Upload PDF/DOCX resumes (automatic parsing and role categorisation).',
          style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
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
              constraints: const BoxConstraints(minHeight: 180),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.cardBorder,
                  width: 1.5,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 20),
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (_, __) => Opacity(
                      opacity: _pulseAnimation.value,
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.primary, AppColors.primaryLight],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.3),
                              blurRadius: 15,
                              spreadRadius: 2,
                            )
                          ],
                        ),
                        child: const Icon(
                          Icons.cloud_upload_rounded,
                          size: 28,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Select files to upload',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: _isUploading ? null : _pickFiles,
                    icon: const Icon(Icons.folder_open_rounded, size: 16),
                    label: const Text('Browse Files'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _formatChip('PDF'),
                      const SizedBox(width: 8),
                      _formatChip('DOCX'),
                      const SizedBox(width: 12),
                      Text(
                        '• Max 10 MB per file',
                        style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primaryGlow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: AppColors.primaryLight,
          fontSize: 10,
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
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() => _staged.clear()),
              icon: const Icon(Icons.clear_all, size: 14, color: AppColors.textMuted),
              label: Text('Clear All', style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 11)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          constraints: const BoxConstraints(maxHeight: 180),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _staged.length,
            itemBuilder: (context, i) => _buildStagedRow(i),
          ),
        ),
      ],
    );
  }

  Widget _buildStagedRow(int index) {
    final staged = _staged[index];
    final error = staged.validationError;
    final isValid = staged.isValid;
    final ext = staged.file.name.split('.').last.toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isValid ? AppColors.cardBorder : AppColors.error.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isValid ? AppColors.primaryGlow : AppColors.error.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              ext,
              style: GoogleFonts.inter(
                color: isValid ? AppColors.primaryLight : AppColors.error,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  staged.file.name,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (error != null)
                  Text('⚠ $error', style: GoogleFonts.inter(color: AppColors.error, fontSize: 10))
                else
                  Text(staged.sizeLabel, style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 10)),
              ],
            ),
          ),
          IconButton(
            onPressed: _isUploading ? null : () => _removeStaged(index),
            icon: const Icon(Icons.close_rounded, size: 16),
            color: AppColors.textMuted,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Text(
                _uploadStatusText,
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: _uploadProgress > 0 ? _uploadProgress : null,
              backgroundColor: AppColors.cardBorder,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadButton() {
    final validCount = _staged.where((s) => s.isValid).length;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: validCount == 0 ? null : _upload,
        icon: const Icon(Icons.rocket_launch_rounded, size: 18),
        label: Text(
          validCount == 1 ? 'Upload 1 Resume' : 'Upload $validCount Resumes',
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}
