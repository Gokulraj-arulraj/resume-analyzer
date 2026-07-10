/// resume_detail_screen.dart — Full candidate profile (Phase 2 + Phase 3 ATS)
/// Left panel: Tab bar → Details | ATS Analysis
/// Right panel: Resume file preview
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/resume_model.dart';
import '../models/ats_model.dart';
import '../models/ai_analysis_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'dart:convert';
import '../widgets/sidebar_widget.dart';
import '../utils/responsive_layout.dart';

// ─── Section label mapping ─────────────────────────────────────────────────────
const _sectionLabels = {
  'contact':      'Contact Info',
  'structure':    'Resume Structure',
  'formatting':   'Formatting',
  'skills':       'Technical Skills',
  'experience':   'Experience',
  'projects':     'Projects',
  'education':    'Education',
  'keywords':     'Keywords',
  'action_verbs': 'Action Verbs',
  'grammar':      'Grammar & Readability',
};

const _sectionIcons = {
  'contact':      Icons.contact_page_rounded,
  'structure':    Icons.list_alt_rounded,
  'formatting':   Icons.format_align_left_rounded,
  'skills':       Icons.code_rounded,
  'experience':   Icons.work_rounded,
  'projects':     Icons.folder_rounded,
  'education':    Icons.school_rounded,
  'keywords':     Icons.key_rounded,
  'action_verbs': Icons.bolt_rounded,
  'grammar':      Icons.spellcheck_rounded,
};

// =============================================================================
// Screen widget
// =============================================================================

class ResumeDetailScreen extends StatefulWidget {
  final String resumeId;
  const ResumeDetailScreen({super.key, required this.resumeId});

  @override
  State<ResumeDetailScreen> createState() => _ResumeDetailScreenState();
}

class _ResumeDetailScreenState extends State<ResumeDetailScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  late Future<ResumeModel> _future;
  late TabController _tabController;

  // ATS state
  AtsReport? _atsReport;
  bool _atsLoading = false;
  String? _atsError;
  bool _atsGenerated = false;

  // AI Analysis state
  AiAnalysisReport? _aiReport;
  bool _aiLoading = false;
  String? _aiError;
  bool _aiLoaded = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _future = _fetch();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<ResumeModel> _fetch() async {
    final data = await _api.getResumeById(widget.resumeId);
    final resume = ResumeModel.fromJson(data);
    
    // If ATS report already exists in the document, use it
    if (resume.atsReport != null) {
      setState(() {
        _atsReport = resume.atsReport;
        _atsGenerated = true;
      });
    }

    // Proactively fetch cached AI analysis if it exists
    _fetchCachedAiAnalysisHelpfully();

    return resume;
  }

  Future<void> _fetchCachedAiAnalysisHelpfully() async {
    try {
      final aiData = await _api.getOrGenerateAiAnalysis(widget.resumeId);
      final aiJson = aiData['ai_analysis'] as Map<String, dynamic>?;
      if (aiJson != null) {
        setState(() {
          _aiReport = AiAnalysisReport.fromJson(aiJson);
          _aiLoaded = true;
        });
      }
    } catch (e) {
      debugPrint('[FETCH_AI] No cached AI analysis found or error loading: $e');
    }
  }

  Future<void> _fetchOrGenerateAiAnalysis({bool force = false}) async {
    setState(() {
      _aiLoading = true;
      _aiError = null;
      if (force) {
        _aiReport = null;
        _aiLoaded = false;
      }
    });
    try {
      final Map<String, dynamic> data;
      if (force) {
        data = await _api.recalculateAiAnalysis(widget.resumeId);
      } else {
        data = await _api.getOrGenerateAiAnalysis(widget.resumeId);
      }
      final aiJson = data['ai_analysis'] as Map<String, dynamic>?;
      if (aiJson != null) {
        setState(() {
          _aiReport = AiAnalysisReport.fromJson(aiJson);
          _aiLoaded = true;
        });
      } else {
        setState(() => _aiError = 'Server returned empty AI analysis.');
      }
    } catch (e) {
      setState(() => _aiError = e.toString());
    } finally {
      setState(() => _aiLoading = false);
    }
  }

  Future<void> _generateAts() async {
    setState(() {
      _atsLoading = true;
      _atsError = null;
    });
    try {
      final data = await _api.generateAts(widget.resumeId);
      final reportJson = data['ats_report'] as Map<String, dynamic>?;
      if (reportJson != null) {
        setState(() {
          _atsReport = AtsReport.fromJson(reportJson);
          _atsGenerated = true;
        });
      } else {
        setState(() => _atsError = 'Server returned an empty report.');
      }
    } catch (e) {
      setState(() => _atsError = e.toString());
    } finally {
      setState(() => _atsLoading = false);
    }
  }

  Future<void> _recalculateAts() async {
    setState(() {
      _atsLoading = true;
      _atsError = null;
      _atsReport = null;
      _atsGenerated = false;
    });
    try {
      final data = await _api.recalculateAts(widget.resumeId);
      final reportJson = data['ats_report'] as Map<String, dynamic>?;
      if (reportJson != null) {
        setState(() {
          _atsReport = AtsReport.fromJson(reportJson);
          _atsGenerated = true;
        });
      }
    } catch (e) {
      setState(() => _atsError = e.toString());
    } finally {
      setState(() => _atsLoading = false);
    }
  }

  // ===========================================================================
  // Build
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return ResponsiveScaffold(
      selectedIndex: 2,
      child: FutureBuilder<ResumeModel>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          if (snap.hasError) {
            return _buildError(snap.error.toString());
          }
          final resume = snap.data!;
          return _buildDetail(resume);
        },
      ),
    );
  }

  Widget _buildError(String error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 48, color: AppColors.error),
          const SizedBox(height: 16),
          Text('Failed to load resume',
              style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(error,
              style:
                  GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => context.go('/resumes'),
            child: const Text('Back to Resumes'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetail(ResumeModel r) {
    final isMobile = ResponsiveBreakpoints.isMobile(context) || ResponsiveBreakpoints.isTablet(context);

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left panel: tab bar
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Back button + Header
                Padding(
                  padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBackButton(),
                      const SizedBox(height: 12),
                      _buildProfileHeader(r),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
                // Tab bar
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.divider, width: 1)),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    labelColor: AppColors.primaryLight,
                    unselectedLabelColor: AppColors.textMuted,
                    indicatorColor: AppColors.primary,
                    indicatorWeight: 2,
                    labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13),
                    unselectedLabelStyle: GoogleFonts.inter(fontWeight: FontWeight.w400, fontSize: 13),
                    tabs: const [
                      Tab(icon: Icon(Icons.person_rounded, size: 16), text: 'Details'),
                      Tab(icon: Icon(Icons.analytics_rounded, size: 16), text: 'ATS Analysis'),
                      Tab(icon: Icon(Icons.auto_awesome_rounded, size: 16), text: 'AI Analysis'),
                    ],
                  ),
                ),
                // Tab views
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildDetailsTab(r),
                      _buildAtsTab(),
                      _buildAiAnalysisTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.divider, height: 1),
          // Right panel: Preview
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                          decoration: const BoxDecoration(
                            border: Border(bottom: BorderSide(color: AppColors.divider)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.preview_rounded, size: 18, color: AppColors.primaryLight),
                              const SizedBox(width: 10),
                              Text(
                                'Resume Preview',
                                style: GoogleFonts.inter(
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryGlow,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  r.fileType.toUpperCase(),
                                  style: GoogleFonts.inter(
                                    color: AppColors.primaryLight,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(child: _buildFileViewer(r)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Left panel: tab bar ───────────────────────────────────────────
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Back button + Header
              Padding(
                padding:
                    const EdgeInsets.only(left: 28, right: 28, top: 28, bottom: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBackButton(),
                    const SizedBox(height: 16),
                    _buildProfileHeader(r),
                    const SizedBox(height: 16),
                  ],
                ),
              ),

              // Tab bar
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 28),
                decoration: const BoxDecoration(
                  border: Border(
                      bottom: BorderSide(color: AppColors.divider, width: 1)),
                ),
                child: TabBar(
                  controller: _tabController,
                  labelColor: AppColors.primaryLight,
                  unselectedLabelColor: AppColors.textMuted,
                  indicatorColor: AppColors.primary,
                  indicatorWeight: 2,
                  labelStyle: GoogleFonts.inter(
                      fontWeight: FontWeight.w600, fontSize: 13),
                  unselectedLabelStyle:
                      GoogleFonts.inter(fontWeight: FontWeight.w400, fontSize: 13),
                  tabs: const [
                    Tab(icon: Icon(Icons.person_rounded, size: 16), text: 'Details'),
                    Tab(icon: Icon(Icons.analytics_rounded, size: 16), text: 'ATS Analysis'),
                    Tab(icon: Icon(Icons.auto_awesome_rounded, size: 16), text: 'AI Analysis'),
                  ],
                ),
              ),

              // Tab views
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildDetailsTab(r),
                    _buildAtsTab(),
                    _buildAiAnalysisTab(),
                  ],
                ),
              ),
            ],
          ),
        ),

        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  margin:
                      const EdgeInsets.only(top: 28, right: 28, bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 14),
                        decoration: const BoxDecoration(
                          border:
                              Border(bottom: BorderSide(color: AppColors.divider)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.preview_rounded,
                                size: 18, color: AppColors.primaryLight),
                            const SizedBox(width: 10),
                            Text(
                              'Resume Preview',
                              style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.primaryGlow,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                r.fileType.toUpperCase(),
                                style: GoogleFonts.inter(
                                  color: AppColors.primaryLight,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(child: _buildFileViewer(r)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // DETAILS TAB
  // ===========================================================================

  Widget _buildDetailsTab(ResumeModel r) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildContactSection(r),
          const SizedBox(height: 20),
          if (r.summary.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.description_rounded,
              title: 'Professional Summary',
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  r.summary,
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.6,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (r.education.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.school_rounded,
              title: 'Education',
              child: _buildEducationList(r.education),
            ),
            const SizedBox(height: 16),
          ],
          if (r.experience.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.work_rounded,
              title: 'Experience',
              child: _buildExperienceList(r.experience),
            ),
            const SizedBox(height: 16),
          ],
          if (r.projects.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.folder_rounded,
              title: 'Projects',
              child: _buildProjectsList(r.projects),
            ),
            const SizedBox(height: 16),
          ],
          if (r.certifications.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.verified_rounded,
              title: 'Certifications',
              child: _buildCertsList(r.certifications),
            ),
            const SizedBox(height: 16),
          ],
          if (r.technicalSkills.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.code_rounded,
              title: 'Technical Skills',
              child: _buildTechSkills(r.technicalSkills),
            ),
            const SizedBox(height: 16),
          ],
          if (r.softSkills.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.people_rounded,
              title: 'Soft Skills',
              child: _buildChips(
                  r.softSkills.map((s) => s.toString()).toList(),
                  color: const Color(0xFF0D9488)),
            ),
            const SizedBox(height: 16),
          ],
          if (r.languages.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.language_rounded,
              title: 'Languages',
              child: _buildChips(
                  r.languages.map((s) => s.toString()).toList(),
                  color: AppColors.warning),
            ),
            const SizedBox(height: 16),
          ],
          if (r.resumeText.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.article_rounded,
              title: 'Extracted Resume Text',
              child: _buildResumeText(r.resumeText),
              initiallyExpanded: false,
            ),
            const SizedBox(height: 16),
          ],
          _buildMetaInfo(r),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // ===========================================================================
  // ATS ANALYSIS TAB
  // ===========================================================================

  Widget _buildAtsTab() {
    if (_atsLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 16),
            Text('Analyzing resume...',
                style: GoogleFonts.inter(
                    color: AppColors.textSecondary, fontSize: 14)),
          ],
        ),
      );
    }

    if (!_atsGenerated && _atsReport == null) {
      return _buildAtsEmpty();
    }

    if (_atsError != null) {
      return _buildAtsError(_atsError!);
    }

    if (_atsReport == null) {
      return _buildAtsEmpty();
    }

    return _buildAtsReport(_atsReport!);
  }

  Widget _buildAtsEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.primaryGlow,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.analytics_rounded,
                size: 40, color: AppColors.primaryLight),
          ),
          const SizedBox(height: 20),
          Text(
            'ATS Report Not Generated Yet',
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Generate an ATS report to see how this resume\nperforms against Applicant Tracking Systems.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 28),
          if (_atsError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _atsError!,
                style:
                    GoogleFonts.inter(color: AppColors.error, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          ElevatedButton.icon(
            onPressed: _generateAts,
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Generate ATS Report'),
            style: ElevatedButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAtsError(String msg) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 48, color: AppColors.error),
          const SizedBox(height: 12),
          Text('ATS Generation Failed',
              style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(msg,
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 12),
              textAlign: TextAlign.center),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _generateAts,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildAtsReport(AtsReport report) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Hero score card ───────────────────────────────────────────────
          _buildAtsHeroCard(report),
          const SizedBox(height: 20),

          // ── Section scores ────────────────────────────────────────────────
          _buildAtsSectionTitle('Section Scores', Icons.bar_chart_rounded),
          const SizedBox(height: 12),
          ...report.sectionScores.entries
              .map((e) => _buildSectionScoreRow(e.key, e.value, report)),
          const SizedBox(height: 20),

          // ── Strengths ─────────────────────────────────────────────────────
          if (report.strengths.isNotEmpty) ...[
            _buildAtsSectionTitle('Strengths', Icons.check_circle_rounded,
                color: AppColors.success),
            const SizedBox(height: 10),
            ...report.strengths.map((s) => _buildBulletItem(
                s, Icons.check_circle_outline_rounded, AppColors.success)),
            const SizedBox(height: 20),
          ],

          // ── Weaknesses ────────────────────────────────────────────────────
          if (report.weaknesses.isNotEmpty) ...[
            _buildAtsSectionTitle('Weaknesses', Icons.warning_rounded,
                color: AppColors.warning),
            const SizedBox(height: 10),
            ...report.weaknesses.map((s) => _buildBulletItem(
                s, Icons.warning_amber_rounded, AppColors.warning)),
            const SizedBox(height: 20),
          ],

          // ── Suggestions ───────────────────────────────────────────────────
          if (report.suggestions.isNotEmpty) ...[
            _buildAtsSectionTitle(
                'Improvement Suggestions', Icons.lightbulb_rounded,
                color: AppColors.primaryLight),
            const SizedBox(height: 10),
            ...report.suggestions.asMap().entries.map((e) =>
                _buildSuggestionItem(e.key + 1, e.value)),
            const SizedBox(height: 20),
          ],

          // ── Missing sections ──────────────────────────────────────────────
          if (report.missingSections.isNotEmpty) ...[
            _buildAtsSectionTitle(
                'Missing Sections', Icons.error_outline_rounded,
                color: AppColors.error),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: report.missingSections
                  .map((s) => _buildTagChip(s, AppColors.error))
                  .toList(),
            ),
            const SizedBox(height: 20),
          ],

          // ── Missing keywords ──────────────────────────────────────────────
          if (report.missingKeywords.isNotEmpty) ...[
            _buildAtsSectionTitle(
                'Missing Keywords', Icons.search_off_rounded,
                color: AppColors.textMuted),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: report.missingKeywords
                  .map((k) => _buildTagChip(k, AppColors.textMuted))
                  .toList(),
            ),
            const SizedBox(height: 20),
          ],

          // ── Recalculate button ────────────────────────────────────────────
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _recalculateAts,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Recalculate'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryLight,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Generated: v${report.version}',
                style: GoogleFonts.inter(
                    color: AppColors.textMuted, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // ── ATS Hero Score Card ─────────────────────────────────────────────────────

  Widget _buildAtsHeroCard(AtsReport report) {
    final color = report.scoreColor;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.12),
            AppColors.card,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          // Circular score
          _buildCircularScore(report.overallScore, color),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ATS Score',
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${report.overallScore}',
                      style: GoogleFonts.inter(
                        color: color,
                        fontSize: 48,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    Text(
                      ' / 100',
                      style: GoogleFonts.inter(
                        color: AppColors.textMuted,
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: color.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    report.label,
                    style: GoogleFonts.inter(
                      color: color,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${report.strengths.length} strengths  •  '
                  '${report.weaknesses.length} weaknesses  •  '
                  '${report.suggestions.length} suggestions',
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircularScore(int score, Color color) {
    return SizedBox(
      width: 100,
      height: 100,
      child: CustomPaint(
        painter: _CircleScorePainter(score / 100, color),
        child: Center(
          child: Text(
            '$score',
            style: GoogleFonts.inter(
              color: color,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  // ── Section score row ───────────────────────────────────────────────────────

  Widget _buildSectionScoreRow(
      String key, SectionScore ss, AtsReport report) {
    final label = _sectionLabels[key] ?? key;
    final icon  = _sectionIcons[key] ?? Icons.circle;
    final detail = report.sectionDetails[key];

    Color barColor;
    if (ss.pct >= 85) barColor = AppColors.success;
    else if (ss.pct >= 60) barColor = AppColors.primary;
    else if (ss.pct >= 40) barColor = AppColors.warning;
    else barColor = AppColors.error;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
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
              Icon(icon, size: 15, color: AppColors.primaryLight),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                '${ss.score} / ${ss.maxScore}',
                style: GoogleFonts.inter(
                  color: barColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${ss.pct}%',
                style: GoogleFonts.inter(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ss.fraction,
              backgroundColor: AppColors.divider,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
              minHeight: 5,
            ),
          ),
          // Show top strength/weakness inline
          if (detail != null) ...[
            if (detail.strengths.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded,
                        size: 11, color: AppColors.success),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        detail.strengths.first,
                        style: GoogleFonts.inter(
                            color: AppColors.success,
                            fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            if (detail.weaknesses.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        size: 11, color: AppColors.warning),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        detail.weaknesses.first,
                        style: GoogleFonts.inter(
                            color: AppColors.warning, fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────

  Widget _buildAtsSectionTitle(String title, IconData icon,
      {Color color = AppColors.textPrimary}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildBulletItem(String text, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionItem(int number, String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primaryGlow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Center(
              child: Text(
                '$number',
                style: GoogleFonts.inter(
                  color: AppColors.primaryLight,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style:
                  GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTagChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // ===========================================================================
  // DETAILS TAB helpers (preserved from Phase 2)
  // ===========================================================================

  Widget _buildBackButton() {
    return TextButton.icon(
      onPressed: () => context.go('/resumes'),
      icon: const Icon(Icons.arrow_back_rounded,
          size: 16, color: AppColors.textSecondary),
      label: Text('Back to Resumes',
          style:
              GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13)),
    );
  }

  Widget _buildProfileHeader(ResumeModel r) {
    final initials = _initials(r.displayName);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.15),
            AppColors.primaryLight.withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                initials,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.displayName,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _statusBadge(r.status),
                    const SizedBox(width: 8),
                    if (r.fileType.isNotEmpty)
                      Text(
                        r.fileType.toUpperCase(),
                        style: GoogleFonts.inter(
                          color: AppColors.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactSection(ResumeModel r) {
    return Container(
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
              const Icon(Icons.contact_page_rounded,
                  size: 16, color: AppColors.primaryLight),
              const SizedBox(width: 8),
              Text(
                'Contact Information',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 10,
            children: [
              if (r.email.isNotEmpty)
                _contactChip(Icons.email_rounded, r.email),
              if (r.phone.isNotEmpty)
                _contactChip(Icons.phone_rounded, r.phone),
              if (r.linkedin.isNotEmpty)
                _contactChip(Icons.link_rounded, r.linkedin),
              if (r.github.isNotEmpty)
                _contactChip(Icons.code_rounded, r.github),
              if (r.portfolio.isNotEmpty)
                _contactChip(Icons.language_rounded, r.portfolio),
            ],
          ),
        ],
      ),
    );
  }

  Widget _contactChip(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.primaryLight),
        const SizedBox(width: 6),
        Text(
          value,
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required Widget child,
    bool initiallyExpanded = true,
  }) {
    return Theme(
      data: Theme.of(context).copyWith(
        dividerColor: Colors.transparent,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          childrenPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          leading: Icon(icon, size: 18, color: AppColors.primaryLight),
          title: Text(
            title,
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          iconColor: AppColors.textMuted,
          collapsedIconColor: AppColors.textMuted,
          children: [child],
        ),
      ),
    );
  }

  Widget _buildEducationList(List<dynamic> education) {
    if (education.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('No education details available.',
            style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: education.map((e) {
        final edu = e as Map<String, dynamic>;
        
        final deg = edu['degree'] as String? ?? '';
        final fos = edu['field_of_study'] as String? ?? edu['field'] as String? ?? '';
        final inst = edu['institution'] as String? ?? '';
        final board = edu['board'] as String? ?? '';
        final location = edu['location'] as String? ?? '';
        final startYear = edu['start_year']?.toString() ?? '';
        final endYear = edu['end_year']?.toString() ?? edu['graduation_year']?.toString() ?? edu['year']?.toString() ?? '';
        final cgpaVal = edu['cgpa']?.toString() ?? '';
        final pctVal = edu['percentage']?.toString() ?? '';
        
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.cardBorder, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.school_rounded, size: 18, color: AppColors.primaryLight),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (deg.isNotEmpty)
                          Text(
                            deg,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (fos.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            fos,
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (startYear.isNotEmpty || endYear.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primaryGlow,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        startYear.isNotEmpty ? '$startYear – $endYear' : endYear,
                        style: GoogleFonts.inter(
                          color: AppColors.primaryLight,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              if (inst.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  inst,
                  style: GoogleFonts.inter(
                    color: AppColors.primaryLight,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              
              // Board, Location, Scores
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (board.isNotEmpty)
                    _eduMetaItem(Icons.gavel_rounded, 'Board/Univ: $board'),
                  if (location.isNotEmpty)
                    _eduMetaItem(Icons.location_on_rounded, location),
                  if (cgpaVal.isNotEmpty)
                    _eduMetaItem(Icons.grade_rounded, 'CGPA: $cgpaVal'),
                  if (pctVal.isNotEmpty)
                    _eduMetaItem(Icons.percent_rounded, 'Percentage: $pctVal'),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _eduMetaItem(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Text(
          value,
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }

  Widget _buildExperienceList(List<dynamic> experience) {
    if (experience.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('No experience details available.',
            style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13)),
      );
    }
    return Column(
      children: experience.map((e) {
        final exp = e as Map<String, dynamic>;
        
        final role = exp['role'] as String? ?? exp['job_title'] as String? ?? exp['title'] as String? ?? '';
        final company = exp['company'] as String? ?? '';
        final employmentType = exp['employment_type'] as String? ?? '';
        final location = exp['location'] as String? ?? '';
        final dur = exp['duration'] as String? ?? '';
        final desc = exp['description'] as String? ?? '';
        final details = List<String>.from(exp['details'] as List? ?? []);
        final techs = List<String>.from(exp['technologies'] as List? ?? exp['technologies_used'] as List? ?? []);
        
        // Show dur block
        String dateRange = dur;
        if (exp['start_date'] != null && exp['end_date'] != null && (exp['start_date'] as String).isNotEmpty) {
          dateRange = '${exp['start_date']} – ${exp['end_date']}';
          if (dur.isNotEmpty && dur != 'N/A') {
            dateRange += ' ($dur)';
          }
        }

        // Special check for Fresher
        final isFresher = role.toLowerCase() == 'fresher' || company.toLowerCase() == 'fresher';
        if (isFresher) {
          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.cardBorder, width: 1),
            ),
            child: Row(
              children: [
                const Icon(Icons.school_rounded, color: AppColors.primaryLight, size: 20),
                const SizedBox(width: 12),
                Text(
                  'Fresher (No professional experience yet)',
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (role.isNotEmpty)
                          Text(
                            role,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (company.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            company,
                            style: GoogleFonts.inter(
                              color: AppColors.primaryLight,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Date range / Duration badge
                  if (dateRange.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primaryGlow,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        dur.isNotEmpty ? dur : dateRange,
                        style: GoogleFonts.inter(
                          color: AppColors.primaryLight,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              
              // Date Range, Employment Type & Location subtitle row
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (exp['start_date'] != null && (exp['start_date'] as String).isNotEmpty)
                    _expMetaItem(Icons.calendar_month_rounded, '${exp['start_date']} – ${exp['end_date']}'),
                  if (employmentType.isNotEmpty && employmentType != 'N/A')
                    _expMetaItem(Icons.badge_rounded, employmentType),
                  if (location.isNotEmpty)
                    _expMetaItem(Icons.location_on_rounded, location),
                ],
              ),

              if (desc.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  desc,
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.6,
                  ),
                ),
              ],

              // Responsibilities (displaying details list)
              if (details.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Key Responsibilities:',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                ...details.map((d) => Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Container(
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                            color: AppColors.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          d,
                          style: GoogleFonts.inter(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
              ],

              // Technologies Used
              if (techs.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: techs.map((t) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.divider.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.cardBorder, width: 0.5),
                    ),
                    child: Text(
                      t,
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )).toList(),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _expMetaItem(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Text(
          value,
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }

  Widget _buildProjectsList(List<dynamic> projects) {
    if (projects.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('No project details available.',
            style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13)),
      );
    }
    return Column(
      children: projects.map((p) {
        final proj = p as Map<String, dynamic>;
        final name = proj['name'] as String? ?? proj['title'] as String? ?? 'Project';
        final desc = proj['description'] as String? ?? '';
        final role = proj['role'] as String? ?? '';
        final dur = proj['duration'] as String? ?? proj['year'] as String? ?? '';
        final techs = List<String>.from(proj['technologies'] as List? ?? []);
        
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.cardBorder, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.folder_open_rounded, size: 18, color: AppColors.primaryLight),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (role.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            role,
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (dur.isNotEmpty && dur != 'N/A')
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primaryGlow,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        dur,
                        style: GoogleFonts.inter(
                          color: AppColors.primaryLight,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  desc,
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
              if (techs.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: techs.map((t) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primaryGlow,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
                    ),
                    child: Text(
                      t,
                      style: GoogleFonts.inter(
                        color: AppColors.primaryLight,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )).toList(),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCertsList(List<dynamic> certs) {
    if (certs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('No certifications details available.',
            style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13)),
      );
    }
    return Column(
      children: certs.map((c) {
        Map<String, dynamic> cert;
        if (c is Map) {
          cert = Map<String, dynamic>.from(c);
        } else if (c is String) {
          final trimmed = c.trim();
          if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
            try {
              cert = Map<String, dynamic>.from(jsonDecode(trimmed));
            } catch (e) {
              cert = {'name': trimmed};
            }
          } else {
            cert = {'name': trimmed};
          }
        } else {
          cert = {'name': c.toString()};
        }

        final name = cert['name']?.toString() ?? '';
        final issuer = cert['issuer']?.toString() ?? '';
        final issueDate = cert['issue_date']?.toString() ?? cert['date']?.toString() ?? '';
        final expiryDate = cert['expiry_date']?.toString() ?? '';
        final credId = cert['credential_id']?.toString() ?? '';

        if (name.isEmpty) return const SizedBox.shrink();

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.cardBorder, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.verified_rounded, size: 18, color: AppColors.success),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (issuer.isNotEmpty || issueDate.isNotEmpty || expiryDate.isNotEmpty || credId.isNotEmpty)
                const SizedBox(height: 12),
              if (issuer.isNotEmpty) ...[
                _certDetailRow(Icons.business_rounded, 'Issuer', issuer),
                const SizedBox(height: 6),
              ],
              if (issueDate.isNotEmpty) ...[
                _certDetailRow(Icons.calendar_month_rounded, 'Issue Date', issueDate),
                const SizedBox(height: 6),
              ],
              if (expiryDate.isNotEmpty) ...[
                _certDetailRow(Icons.event_busy_rounded, 'Expiry Date', expiryDate),
                const SizedBox(height: 6),
              ],
              if (credId.isNotEmpty) ...[
                _certDetailRow(Icons.card_membership_rounded, 'Credential ID', credId),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _certDetailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: 28), // Align with the name text (18 icon + 10 spacing)
        Icon(icon, size: 14, color: AppColors.textMuted),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTechSkills(Map<String, dynamic> skills) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: skills.entries.map((entry) {
        final items = entry.value is List
            ? (entry.value as List).map((s) => s.toString()).toList()
            : [entry.value.toString()];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.key,
                style: GoogleFonts.inter(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              _buildChips(items, color: AppColors.primaryLight),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildChips(List<String> items, {required Color color}) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: items
          .map((s) => Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.withValues(alpha: 0.4)),
                ),
                child: Text(s,
                    style: GoogleFonts.inter(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w500)),
              ))
          .toList(),
    );
  }

  Widget _buildResumeText(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: SelectableText(
        text,
        style: GoogleFonts.sourceCodePro(
          color: AppColors.textSecondary,
          fontSize: 11,
          height: 1.6,
        ),
      ),
    );
  }

  Widget _buildMetaInfo(ResumeModel r) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Processing Metadata',
              style: GoogleFonts.inter(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          _metaRow('Parser', r.parser),
          _metaRow('File Type', r.fileType.toUpperCase()),
          _metaRow('File Size', r.fileSizeFormatted),
          if (r.pageCount > 0) _metaRow('Pages', '${r.pageCount}'),
          _metaRow('Processing Time', '${r.processingTimeMs} ms'),
          _metaRow('Upload ID', r.resumeId, mono: true),
        ],
      ),
    );
  }

  Widget _metaRow(String label, String value, {bool mono = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(label,
                style: GoogleFonts.inter(
                    color: AppColors.textMuted, fontSize: 12)),
          ),
          Expanded(
            child: Text(value,
                style: mono
                    ? GoogleFonts.sourceCodePro(
                        color: AppColors.textSecondary, fontSize: 11)
                    : GoogleFonts.inter(
                        color: AppColors.textSecondary, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildFileViewer(ResumeModel r) {
    final fileUrl = _api.getResumeFileUrl(r.resumeId);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.12),
                  AppColors.primaryLight.withValues(alpha: 0.04),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primaryGlow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        r.fileType == 'pdf'
                            ? Icons.picture_as_pdf_rounded
                            : Icons.description_rounded,
                        size: 22,
                        color: AppColors.primaryLight,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.resumeOriginalName,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${r.fileType.toUpperCase()} • ${r.fileSizeFormatted}'
                            '${r.pageCount > 0 ? ' • ${r.pageCount} pages' : ''}',
                            style: GoogleFonts.inter(
                                color: AppColors.textMuted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _openUrl(fileUrl),
                        icon: const Icon(
                            Icons.open_in_new_rounded, size: 16),
                        label: const Text('Open in Browser'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          textStyle: GoogleFonts.inter(
                              fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _downloadFile(fileUrl, r.resumeOriginalName),
                        icon: const Icon(Icons.download_rounded, size: 16),
                        label: const Text('Download'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryLight,
                          side: const BorderSide(
                              color: AppColors.primary, width: 1),
                          padding:
                              const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          textStyle: GoogleFonts.inter(
                              fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (r.resumeText.isNotEmpty) ...[
            Text(
              'Extracted Content Preview',
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.cardBorder),
              ),
              constraints: const BoxConstraints(maxHeight: 450),
              child: SingleChildScrollView(
                child: SelectableText(
                  r.resumeText,
                  style: GoogleFonts.sourceCodePro(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    height: 1.65,
                  ),
                ),
              ),
            ),
          ] else
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text(
                  'No text could be extracted from this file.',
                  style: GoogleFonts.inter(
                      color: AppColors.textMuted, fontSize: 13),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: AppColors.error,
        content: Text('Could not open file.',
            style: GoogleFonts.inter(color: Colors.white)),
      ));
    }
  }

  Future<void> _downloadFile(String url, String filename) async {
    final downloadUrl =
        url.contains('?') ? '$url&download=1' : '$url?download=1';
    final uri = Uri.parse(downloadUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }



  Widget _statusBadge(String status) {
    final isOk = status == 'parsed';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: isOk
            ? AppColors.success.withValues(alpha: 0.15)
            : AppColors.error.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isOk ? '✓ Parsed' : '✗ Error',
        style: GoogleFonts.inter(
          color: isOk ? AppColors.success : AppColors.error,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildAiAnalysisTab() {
    if (_aiLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 16),
            Text(
              'Gemini AI is analyzing resume data...',
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Evaluating candidate experience, technical skills, and communication...',
              style: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    if (_aiError != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
            const SizedBox(height: 16),
            Text(
              'AI Analysis Generation Failed',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _aiError!,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _fetchOrGenerateAiAnalysis(force: false),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    if (!_aiLoaded || _aiReport == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.primaryGlow,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.auto_awesome_rounded,
                  size: 40, color: AppColors.primaryLight),
            ),
            const SizedBox(height: 20),
            Text(
              'AI Resume Analysis Not Run Yet',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Click the "Analyze Resume" button below the file preview\nto run Gemini AI analysis on the candidate.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: () => _fetchOrGenerateAiAnalysis(force: false),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('Run AI Analysis'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
            ),
          ],
        ),
      );
    }

    // Fully populated dashboard
    final report = _aiReport!;
    Color atsColor = report.atsScore >= 80 
        ? AppColors.success 
        : (report.atsScore >= 60 ? AppColors.primary : AppColors.warning);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row with circular score indicators and Reanalyze button
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              children: [
                Center(
                  child: Column(
                    children: [
                      Text(
                        'Recruiter Match Score',
                        style: GoogleFonts.inter(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildCircularScore(report.atsScore, atsColor),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Divider(color: AppColors.divider, height: 1),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _fetchOrGenerateAiAnalysis(force: true),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Reanalyze Resume'),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.cardBorder),
                      foregroundColor: AppColors.primaryLight,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Evaluation levels
          Row(
            children: [
              Expanded(
                child: _buildMetaMetric(
                  'Experience Level',
                  report.experienceLevel,
                  Icons.trending_up_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetaMetric(
                  'Technical Level',
                  report.technicalLevel,
                  Icons.psychology_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetaMetric(
                  'Communication Level',
                  report.communicationLevel,
                  Icons.chat_bubble_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Summary card
          _buildSectionCard(
            icon: Icons.auto_awesome_rounded,
            title: 'AI Summary',
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                report.summary,
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Strengths
          if (report.strengths.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.check_circle_rounded,
              title: 'Strengths',
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: report.strengths.map((str) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_outline_rounded, size: 16, color: AppColors.success),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            str,
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )).toList(),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Weaknesses
          if (report.weaknesses.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.warning_rounded,
              title: 'Weaknesses',
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: report.weaknesses.map((weak) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.warning),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            weak,
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )).toList(),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Missing Skills
          if (report.missingSkills.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.remove_circle_rounded,
              title: 'Missing Skills',
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: report.missingSkills.map((skill) => Chip(
                      label: Text(
                        skill,
                        style: GoogleFonts.inter(
                          color: AppColors.error,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: AppColors.error.withValues(alpha: 0.1),
                      side: const BorderSide(color: AppColors.error, width: 0.5),
                    )).toList(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Recommended Roles
          if (report.recommendedRoles.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.work_rounded,
              title: 'Recommended Roles',
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: report.recommendedRoles.map((role) => Chip(
                      label: Text(
                        role,
                        style: GoogleFonts.inter(
                          color: Colors.purpleAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: Colors.purple.withValues(alpha: 0.1),
                      side: const BorderSide(color: Colors.purpleAccent, width: 0.5),
                    )).toList(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }

  Widget _buildMetaMetric(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primaryLight),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.isEmpty || parts[0].isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
  }
}

// =============================================================================
// Custom Circular Score Painter
// =============================================================================

class _CircleScorePainter extends CustomPainter {
  final double fraction;
  final Color color;

  const _CircleScorePainter(this.fraction, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;
    const strokeWidth = 8.0;

    // Background track
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.divider
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    // Foreground arc
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,              // start at top
      fraction * 2 * math.pi,   // sweep angle
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_CircleScorePainter old) =>
      old.fraction != fraction || old.color != color;
}
