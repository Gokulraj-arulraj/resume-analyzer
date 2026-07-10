import 'dart:html' as html;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/resume_model.dart';
import '../models/job_match_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_layout.dart';
import '../widgets/sidebar_widget.dart';

class JobMatchScreen extends StatefulWidget {
  const JobMatchScreen({super.key});

  @override
  State<JobMatchScreen> createState() => _JobMatchScreenState();
}

class _JobMatchScreenState extends State<JobMatchScreen> {
  final _api = ApiService();
  final _jobDescController = TextEditingController();

  List<ResumeModel> _resumes = [];
  bool _loadingResumes = true;
  String? _selectedResumeId = 'all'; // 'all' means Compare All Candidates

  bool _analyzing = false;
  String? _errorMsg;

  // Single candidate evaluation report details
  JobMatchReport? _singleReport;
  String? _singleCandidateName;

  // Compare all candidate ranked details
  List<_CompareResult> _compareResults = [];

  @override
  void initState() {
    super.initState();
    _loadResumes();
  }

  @override
  void dispose() {
    _jobDescController.dispose();
    super.dispose();
  }

  Future<void> _loadResumes() async {
    try {
      final data = await _api.getResumes();
      final list = List<dynamic>.from(data['resumes'] ?? []);
      setState(() {
        _resumes = list.map((e) => ResumeModel.fromJson(e as Map<String, dynamic>)).toList();
        _loadingResumes = false;
      });
    } catch (e) {
      setState(() {
        _errorMsg = 'Failed to load resumes: $e';
        _loadingResumes = false;
      });
    }
  }

  Future<void> _analyzeMatch() async {
    final jd = _jobDescController.text.trim();
    if (jd.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Please paste a Job Description before analyzing.'),
        ),
      );
      return;
    }

    setState(() {
      _analyzing = true;
      _errorMsg = null;
      _singleReport = null;
      _singleCandidateName = null;
      _compareResults = [];
    });

    try {
      if (_selectedResumeId == 'all') {
        if (_resumes.isEmpty) {
          throw Exception("No uploaded candidates to compare. Please upload resumes first.");
        }

        // Match all candidates in parallel using standard Future.wait
        final futures = _resumes.map((resume) async {
          try {
            final res = await _api.matchJobDescription(resume.resumeId, jd);
            final report = JobMatchReport.fromJson(res);
            return _CompareResult(
              resume: resume,
              report: report,
              success: true,
            );
          } catch (e) {
            return _CompareResult(
              resume: resume,
              report: null,
              success: false,
              error: e.toString(),
            );
          }
        }).toList();

        final results = await Future.wait(futures);

        // Filter and sort successful results by matchPercentage descending
        results.sort((a, b) {
          if (!a.success) return 1;
          if (!b.success) return -1;
          return b.report!.matchPercentage.compareTo(a.report!.matchPercentage);
        });

        setState(() {
          _compareResults = results;
          _analyzing = false;
        });

      } else {
        final resumeId = _selectedResumeId!;
        final resume = _resumes.firstWhere((r) => r.resumeId == resumeId);
        final res = await _api.matchJobDescription(resumeId, jd);
        setState(() {
          _singleReport = JobMatchReport.fromJson(res);
          _singleCandidateName = resume.displayName;
          _analyzing = false;
        });
      }
    } catch (e) {
      setState(() {
        _analyzing = false;
        _errorMsg = e is DioException ? (e.response?.data?['error'] ?? e.message) : e.toString();
      });
    }
  }

  Future<void> _downloadQuestionsPdf(String candidateName, String jobTitle, List<String> questions) async {
    try {
      final pdfDoc = pw.Document();
      pdfDoc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Padding(
              padding: const pw.EdgeInsets.all(20),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'AI Generated Interview Questions',
                    style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Text('Candidate: $candidateName', style: const pw.TextStyle(fontSize: 13)),
                  pw.Text('Target Role: $jobTitle', style: const pw.TextStyle(fontSize: 13)),
                  pw.Text(
                    'Generated on: ${DateTime.now().toLocal().toString().substring(0, 16)}',
                    style: pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
                  ),
                  pw.SizedBox(height: 15),
                  pw.Divider(thickness: 1.5),
                  pw.SizedBox(height: 15),
                  ...List.generate(questions.length, (i) {
                    return pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 14),
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Q${i + 1}: ',
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
                          ),
                          pw.Expanded(
                            child: pw.Text(
                              questions[i],
                              style: const pw.TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  pw.Spacer(),
                  pw.Divider(thickness: 0.5),
                  pw.SizedBox(height: 6),
                  pw.Align(
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      'AI Resume Analyzer & Recruitment Assistant - Confident Sourcing Platform',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
                    ),
                  )
                ],
              ),
            );
          },
        ),
      );

      final bytes = await pdfDoc.save();
      final blob = html.Blob([bytes], 'application/pdf');
      final url = html.Url.createObjectUrlFromBlob(blob);
      html.AnchorElement(href: url)
        ..setAttribute("download", "${candidateName.replaceAll(' ', '_')}_interview_questions.pdf")
        ..click();
      html.Url.revokeObjectUrl(url);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.success,
          content: Text('Interview questions PDF downloaded successfully!'),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text('PDF generation failed: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = ResponsiveBreakpoints.isMobile(context) || ResponsiveBreakpoints.isTablet(context);

    return ResponsiveScaffold(
      selectedIndex: 3, // Job Matching
      child: _loadingResumes
          ? const Center(child: CircularProgressIndicator())
          : isNarrow
              ? SingleChildScrollView(
                  key: const ValueKey('job_match_scroll_narrow'),
                  child: ResponsivePageWrapper(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildInputPanel(shrinkWrap: true),
                        const SizedBox(height: 28),
                        _buildResultsPanel(shrinkWrap: true),
                        const SizedBox(height: 80),
                      ],
                    ),
                  ),
                )
              : ResponsivePageWrapper(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Left: Job matching input area
                      Expanded(
                        flex: 4,
                        child: Column(
                          children: [
                            Expanded(child: _buildInputPanel(shrinkWrap: false)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 28),
                      // Right: Analysis / Comparison result view
                      Expanded(
                        flex: 6,
                        child: Column(
                          children: [
                            Expanded(child: _buildResultsPanel(shrinkWrap: false)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildInputPanel({bool shrinkWrap = false}) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      padding: const EdgeInsets.all(24),
      height: shrinkWrap ? null : double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryGlow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.description_rounded, color: AppColors.primaryLight, size: 22),
              ),
              const SizedBox(width: 14),
              Text(
                'Job Matching',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Select Candidate',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedResumeId,
                dropdownColor: AppColors.card,
                isExpanded: true,
                style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14),
                items: [
                  const DropdownMenuItem(
                    value: 'all',
                    child: Text('Compare All Candidates'),
                  ),
                  ..._resumes.map((r) => DropdownMenuItem(
                        value: r.resumeId,
                        child: Text(r.displayName),
                      )),
                ],
                onChanged: (val) {
                  setState(() => _selectedResumeId = val);
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Paste Job Description',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          if (shrinkWrap)
            SizedBox(
              height: 250,
              child: TextField(
                key: const ValueKey('job_desc_field_narrow'),
                controller: _jobDescController,
                textAlignVertical: TextAlignVertical.top,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  hintText: 'Paste the requirements or description of the target career path here to match...',
                  hintStyle: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13),
                  fillColor: AppColors.surface,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.cardBorder),
                  ),
                ),
                style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13, height: 1.4),
              ),
            )
          else
            Expanded(
              child: TextField(
                key: const ValueKey('job_desc_field_wide'),
                controller: _jobDescController,
                textAlignVertical: TextAlignVertical.top,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  hintText: 'Paste the requirements or description of the target career path here to match...',
                  hintStyle: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13),
                  fillColor: AppColors.surface,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.cardBorder),
                  ),
                ),
                style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13, height: 1.4),
              ),
            ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _analyzing ? null : _analyzeMatch,
              icon: _analyzing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.flash_on_rounded, size: 16),
              label: Text(_analyzing ? 'Evaluating Match...' : 'Analyze Match'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsPanel({bool shrinkWrap = false}) {
    if (_analyzing) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 24),
            Text(
              'Running AI Job Match Engine...',
              style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Comparing parsed skills against job description',
              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
      );
    }

    if (_errorMsg != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 48),
            const SizedBox(height: 16),
            Text(
              'Analysis Failed',
              style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _errorMsg!,
                style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: _analyzeMatch,
              child: const Text('Try Again'),
            )
          ],
        ),
      );
    }

    if (_singleReport != null) {
      return _buildSingleReportView(_singleCandidateName!, _singleReport!, shrinkWrap: shrinkWrap);
    }

    if (_compareResults.isNotEmpty) {
      return _buildCompareAllView(shrinkWrap: shrinkWrap);
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primaryGlow,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.rocket_launch_rounded, color: AppColors.primaryLight, size: 40),
          ),
          const SizedBox(height: 24),
          Text(
            'Ready to Analyze Compatibility',
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Select a candidate or compare all to evaluate fit percentages',
            style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleReportView(String candidateName, JobMatchReport report, {bool shrinkWrap = false}) {
    return SingleChildScrollView(
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Score
                    _buildCircularScore(report.matchPercentage),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            candidateName,
                            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Matched Role: ${report.jobTitle}',
                            style: GoogleFonts.inter(color: AppColors.primaryLight, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          _buildRecommendationBadge(report.recommendation),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(color: AppColors.divider),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'AI Match Summary',
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  report.analysisSummary,
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Skills lists
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSkillSection('Matched Skills', report.matchedSkills, AppColors.success),
                const SizedBox(height: 20),
                _buildSkillSection('Missing Skills Gaps', report.missingSkills, AppColors.error),
                const SizedBox(height: 20),
                _buildSkillSection('JD Required Skills', report.requiredSkills, AppColors.textMuted),
                const SizedBox(height: 20),
                _buildSkillSection('JD Preferred Skills', report.preferredSkills, AppColors.primaryLight),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Intervew Topics & Questions card
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'AI Suggested Interview Guide',
                      style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _downloadQuestionsPdf(
                            candidateName,
                            report.jobTitle,
                            report.interviewQuestions,
                          ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGlow,
                        foregroundColor: AppColors.primaryLight,
                        side: const BorderSide(color: AppColors.primary, width: 0.5),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('Download PDF'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Suggested Interview Topics Focus:',
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: report.suggestedTopics
                      .map((topic) => Chip(
                            backgroundColor: AppColors.surface,
                            label: Text(topic),
                            labelStyle: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 11),
                            side: const BorderSide(color: AppColors.cardBorder, width: 0.5),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 24),
                Text(
                  'Tailored Interview Questions:',
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...List.generate(
                  report.interviewQuestions.length,
                  (index) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${index + 1}. ',
                          style: GoogleFonts.inter(color: AppColors.primaryLight, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        Expanded(
                          child: Text(
                            report.interviewQuestions[index],
                            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompareAllView({bool shrinkWrap = false}) {
    final listView = ListView.builder(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      itemCount: _compareResults.length,
      itemBuilder: (context, i) {
        final result = _compareResults[i];
        String rankPrefix = "${i + 1}";
        if (i == 0) rankPrefix = "🥇 First";
        if (i == 1) rankPrefix = "🥈 Second";
        if (i == 2) rankPrefix = "🥉 Third";

        if (!result.success) {
          return Card(
            color: AppColors.card,
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.error.withValues(alpha: 0.15),
                child: const Icon(Icons.error_outline_rounded, color: AppColors.error),
              ),
              title: Text(result.resume.displayName),
              subtitle: Text(
                'Failed evaluation: ${result.error}',
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
          );
        }

        final report = result.report!;
        return Card(
          color: AppColors.card,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.cardBorder),
          ),
          child: ExpansionTile(
            leading: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                rankPrefix,
                style: GoogleFonts.inter(
                  color: i == 0
                      ? const Color(0xFFFFD700)
                      : i == 1
                          ? const Color(0xFFC0C0C0)
                          : i == 2
                              ? const Color(0xCD7F3200)
                              : AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            title: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  result.resume.displayName,
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppColors.textPrimary, fontSize: 14),
                ),
                Text(
                  '${report.matchPercentage}%',
                  style: GoogleFonts.inter(
                    color: report.matchPercentage >= 85
                        ? AppColors.success
                        : report.matchPercentage >= 70
                            ? AppColors.warning
                            : AppColors.error,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                _buildRecommendationBadge(report.recommendation),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: _buildSingleReportView(result.resume.displayName, report, shrinkWrap: shrinkWrap),
              )
            ],
          ),
        );
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ranked Candidates Comparison',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Candidates ordered from highest match percentage to lowest',
          style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 20),
        if (shrinkWrap)
          listView
        else
          Expanded(child: listView),
      ],
    );
  }

  Widget _buildCircularScore(int value) {
    final double fraction = value / 100.0;
    Color color = AppColors.error;
    if (value >= 85) color = AppColors.success;
    else if (value >= 70) color = AppColors.warning;

    return SizedBox(
      width: 80,
      height: 80,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: fraction,
            strokeWidth: 7,
            backgroundColor: AppColors.cardBorder,
            color: color,
          ),
          Text(
            '$value%',
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
          )
        ],
      ),
    );
  }

  Widget _buildRecommendationBadge(String rec) {
    Color bg = AppColors.error.withValues(alpha: 0.15);
    Color fg = AppColors.error;
    if (rec.toLowerCase().contains("highly")) {
      bg = AppColors.success.withValues(alpha: 0.15);
      fg = AppColors.success;
    } else if (rec.toLowerCase().contains("recommended")) {
      bg = AppColors.primaryGlow;
      fg = AppColors.primaryLight;
    } else if (rec.toLowerCase().contains("review")) {
      bg = AppColors.warning.withValues(alpha: 0.15);
      fg = AppColors.warning;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        rec,
        style: GoogleFonts.inter(color: fg, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildSkillSection(String title, List<String> skills, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        skills.isEmpty
            ? Text(
                'None identified',
                style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 12),
              )
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: skills
                    .map((s) => Chip(
                          backgroundColor: color.withValues(alpha: 0.1),
                          label: Text(s),
                          labelStyle: TextStyle(color: color, fontSize: 11),
                          side: BorderSide(color: color, width: 0.5),
                        ))
                    .toList(),
              ),
      ],
    );
  }
}

class _CompareResult {
  final ResumeModel resume;
  final JobMatchReport? report;
  final bool success;
  final String? error;

  _CompareResult({
    required this.resume,
    required this.report,
    required this.success,
    this.error,
  });
}
