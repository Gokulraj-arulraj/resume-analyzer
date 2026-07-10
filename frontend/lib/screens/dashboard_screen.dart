import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dio/dio.dart';
import 'dart:async';
import 'package:flutter/services.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/sidebar_widget.dart';
import '../utils/responsive_layout.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _api = ApiService();
  bool _loading = true;
  String? _error;
  List<dynamic> _roles = [];
  int _totalCandidatesCount = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final rolesData = await _api.getJobRoles();
      final resumesData = await _api.getResumes();
      final totalResumes = (resumesData['resumes'] as List?)?.length ?? 0;

      if (mounted) {
        setState(() {
          _roles = rolesData;
          _totalCandidatesCount = totalResumes;
          _loading = false;
        });
      }
    } catch (exc) {
      if (mounted) {
        setState(() {
          _error = 'Failed to load recruitment dashboard data. Please try again.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _showCreateRoleDialog() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _CreateRoleDialog(),
    );

    if (result == true) {
      _loadData();
    }
  }

  Future<void> _editRole(Map<String, dynamic> role) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _CreateRoleDialog(role: role),
    );

    if (result == true) {
      _loadData();
    }
  }

  Future<void> _deleteRole(String roleId, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Job Role',
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
        content: Text(
          'Are you sure you want to delete the job role "$title"?\n\nExisting candidate resumes will not be deleted, but match scores for this role will be removed.',
          style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: GoogleFonts.inter(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _api.deleteJobRole(roleId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          backgroundColor: AppColors.success,
          content: Text('Job role deleted successfully.'),
        ));
        _loadData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Failed to delete job role: $e'),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveScaffold(
      selectedIndex: 0,
      child: RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ResponsivePageWrapper(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ResponsiveHeader(
                  title: 'Recruitment Dashboard',
                  subtitle: 'Manage job roles, evaluate applicant fits, and run semantic skill matchings.',
                  action: ElevatedButton.icon(
                    onPressed: _showCreateRoleDialog,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Create Job Role'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                if (_loading)
                  const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()))
                else if (_error != null)
                  _buildErrorState()
                else ...[
                  _buildStatsGrid(),
                  const SizedBox(height: 32),
                  _buildRolesListHeader(),
                  const SizedBox(height: 16),
                  if (_roles.isEmpty) _buildEmptyState() else _buildRolesList(),
                  const SizedBox(height: 80),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 40),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 48),
            const SizedBox(height: 16),
            Text(_error!, style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadData, child: const Text('Try Again')),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsGrid() {
    double avgMatchSum = 0;
    int rolesCount = _roles.length;

    for (var r in _roles) {
      avgMatchSum += (r['avg_match_score'] as num?)?.toDouble() ?? 0;
    }

    double avgMatchGlobal = rolesCount > 0 ? (avgMatchSum / rolesCount) : 0;

    return ResponsiveGrid(
      children: [
        _StatsCard(
          title: 'Job Roles',
          value: '$rolesCount',
          icon: Icons.work_outline_rounded,
          color: AppColors.primaryLight,
        ),
        _StatsCard(
          title: 'Total Resumes',
          value: '$_totalCandidatesCount',
          icon: Icons.people_outline_rounded,
          color: Colors.blueAccent,
        ),
        _StatsCard(
          title: 'Average Match Fit',
          value: '${avgMatchGlobal.toStringAsFixed(0)}%',
          icon: Icons.auto_awesome_outlined,
          color: AppColors.success,
        ),
      ],
    );
  }

  Widget _buildRolesListHeader() {
    return Text(
      'Active Job Roles',
      style: GoogleFonts.inter(
        color: AppColors.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          const Icon(Icons.work_off_outlined, color: AppColors.textMuted, size: 54),
          const SizedBox(height: 16),
          Text(
            'No Job Roles Exist',
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Create a Job Role to begin automatically matching candidates.',
            style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _showCreateRoleDialog,
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Create Role'),
          )
        ],
      ),
    );
  }

  Widget _buildRolesList() {
    return Column(
      children: _roles.map((role) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _RoleCard(
            key: ValueKey(role['role_id']),
            role: role,
            onEdit: () => _editRole(role),
            onDelete: () => _deleteRole(role['role_id'], role['title']),
          ),
        );
      }).toList(),
    );
  }
}

class _StatsCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatsCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}

class _RoleCard extends StatefulWidget {
  final Map<String, dynamic> role;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RoleCard({
    super.key,
    required this.role,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_RoleCard> createState() => _RoleCardState();
}

class _RoleCardState extends State<_RoleCard> {
  bool _expanded = false;

  Widget _buildSkillTag(String skill, {required bool isRequired}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isRequired 
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.textSecondary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isRequired 
              ? AppColors.primary.withValues(alpha: 0.25)
              : AppColors.textSecondary.withValues(alpha: 0.2),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            skill,
            style: GoogleFonts.inter(
              color: isRequired ? AppColors.primaryLight : AppColors.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (isRequired) ...[
            const SizedBox(width: 4),
            Text(
              'Req',
              style: GoogleFonts.inter(
                color: AppColors.primaryLight.withValues(alpha: 0.6),
                fontSize: 8,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCandidateList(List candidates) {
    final sortedCandidates = List.from(candidates);
    sortedCandidates.sort((a, b) {
      final scoreA = (a['match_percentage'] as num?)?.toDouble() ?? 0.0;
      final scoreB = (b['match_percentage'] as num?)?.toDouble() ?? 0.0;
      return scoreB.compareTo(scoreA);
    });

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: sortedCandidates.map<Widget>((c) {
          final resumeId = c['resume_id'];
          final name = c['candidate_name'] ?? 'Candidate';
          final matchPercent = (c['match_percentage'] as num?)?.toDouble() ?? 0.0;
          final status = c['status'] ?? 'Needs Review';
          final atsScore = c['ats_score'] ?? 0;
          final aiScore = c['ai_score'] ?? 0;
          final List matchedSkills = c['matched_skills'] ?? [];
          final List missingSkills = c['missing_skills'] ?? [];

          Color matchColor = AppColors.error;
          if (matchPercent >= 85) {
            matchColor = AppColors.success;
          } else if (matchPercent >= 70) {
            matchColor = AppColors.warning;
          }

          Color statusBoxColor = Colors.white10;
          Color statusColor = AppColors.textSecondary;
          if (status.toString().toLowerCase().contains('highly')) {
            statusColor = AppColors.success;
            statusBoxColor = AppColors.success.withValues(alpha: 0.12);
          } else if (status.toString().toLowerCase().contains('recommended')) {
            statusColor = AppColors.primaryLight;
            statusBoxColor = AppColors.primary.withValues(alpha: 0.12);
          } else if (status.toString().toLowerCase().contains('needs')) {
            statusColor = AppColors.warning;
            statusBoxColor = AppColors.warning.withValues(alpha: 0.12);
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.background,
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
                          Text(
                            name,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _buildStaticBadge(status, statusColor, statusBoxColor),
                              _buildScoreLabel('ATS:', '$atsScore/100'),
                              _buildScoreLabel('AI Score:', '$aiScore/100'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: matchColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: matchColor.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            '${matchPercent.toStringAsFixed(0)}% Fit',
                            style: GoogleFonts.inter(
                              color: matchColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextButton.icon(
                          onPressed: () => context.push('/resume/$resumeId'),
                          icon: const Icon(Icons.open_in_new_rounded, size: 14),
                          label: Text('Open Resume', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold)),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primaryLight,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (matchedSkills.isNotEmpty || missingSkills.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(color: AppColors.divider, height: 1),
                  ),
                  if (matchedSkills.isNotEmpty) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Matched: ',
                          style: GoogleFonts.inter(
                            color: AppColors.success,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            matchedSkills.join(', '),
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (matchedSkills.isNotEmpty && missingSkills.isNotEmpty)
                    const SizedBox(height: 4),
                  if (missingSkills.isNotEmpty) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Missing: ',
                          style: GoogleFonts.inter(
                            color: AppColors.error,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            missingSkills.join(', '),
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStaticBadge(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: textColor,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildScoreLabel(String prefix, String score) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.cardBorder.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            prefix,
            style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 10),
          ),
          const SizedBox(width: 3),
          Text(
            score,
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.role['title'] ?? 'Role';
    final candidateCount = widget.role['candidate_count'] ?? 0;
    final avgMatch = widget.role['avg_match_score'] ?? 0;
    final topMatch = widget.role['top_candidate_score'] ?? 0;
    final List candidates = widget.role['candidates'] ?? [];
    final List<String> reqSkills = List<String>.from(widget.role['required_skills'] ?? []);
    final List<String> prefSkills = List<String>.from(widget.role['preferred_skills'] ?? []);

    String createdStr = '';
    try {
      final rawCreated = widget.role['created_at'];
      if (rawCreated != null) {
        final dt = DateTime.parse(rawCreated.toString()).toLocal();
        final monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        createdStr = '${monthNames[dt.month - 1]} ${dt.day}, ${dt.year}';
      }
    } catch (_) {}

    final isPageNarrow = ResponsiveBreakpoints.isMobile(context);

    Widget headerContent;
    if (isPageNarrow) {
      headerContent = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      _expanded ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_right_rounded,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (createdStr.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Created: $createdStr',
                              style: GoogleFonts.inter(
                                color: AppColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: widget.onEdit,
                    icon: const Icon(Icons.edit_outlined, color: AppColors.primaryLight, size: 20),
                    tooltip: 'Edit Job Role',
                  ),
                  IconButton(
                    onPressed: widget.onDelete,
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                    tooltip: 'Delete Job Role',
                  ),
                ],
              ),
            ],
          ),
          if (reqSkills.isNotEmpty || prefSkills.isNotEmpty) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 32),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...reqSkills.map((s) => _buildSkillTag(s, isRequired: true)),
                  ...prefSkills.map((s) => _buildSkillTag(s, isRequired: false)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(left: 32),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _buildMetricChip('$candidateCount Candidates', Colors.blue),
                _buildMetricChip('Average Match $avgMatch%', AppColors.primaryLight),
                _buildMetricChip('Top Candidate $topMatch%', AppColors.success),
              ],
            ),
          ),
        ],
      );
    } else {
      headerContent = Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      _expanded ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_right_rounded,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (createdStr.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Created: $createdStr',
                              style: GoogleFonts.inter(
                                color: AppColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (reqSkills.isNotEmpty || prefSkills.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(left: 32),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ...reqSkills.map((s) => _buildSkillTag(s, isRequired: true)),
                        ...prefSkills.map((s) => _buildSkillTag(s, isRequired: false)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildMetricChip('$candidateCount Candidates', Colors.blue),
              _buildMetricChip('Average Match $avgMatch%', AppColors.primaryLight),
              _buildMetricChip('Top Candidate $topMatch%', AppColors.success),
            ],
          ),
          const SizedBox(width: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: widget.onEdit,
                icon: const Icon(Icons.edit_outlined, color: AppColors.primaryLight, size: 20),
                tooltip: 'Edit Job Role',
              ),
              IconButton(
                onPressed: widget.onDelete,
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                tooltip: 'Delete Job Role',
              ),
            ],
          ),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: headerContent,
            ),
          ),
          if (_expanded) ...[
            const Divider(color: AppColors.divider, height: 1, thickness: 1),
            if (candidates.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No candidates matched yet. Upload resumes to see fit scores.',
                    style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 12),
                  ),
                ),
              )
            else
              _buildCandidateList(candidates),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricChip(String text, Color baseColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: baseColor.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          color: baseColor,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SkillChipInput extends StatefulWidget {
  final String label;
  final List<String> skills;
  final List<String> excludedSkills;
  final ValueChanged<List<String>> onChanged;

  const _SkillChipInput({
    required this.label,
    required this.skills,
    this.excludedSkills = const [],
    required this.onChanged,
  });

  @override
  State<_SkillChipInput> createState() => _SkillChipInputState();
}

class _SkillChipInputState extends State<_SkillChipInput> {
  final _inputController = TextEditingController();
  final _focusNode = FocusNode();
  final _api = ApiService();
  final _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;

  int _highlightedIndex = 0;
  List<String> _filteredSuggestions = [];
  Timer? _debounceTimer;

  // Local cache of unique skills
  static final Set<String> _cachedSkills = {};

  static final List<String> _commonSkills = [
    'Python', 'Flask', 'MongoDB', 'React', 'React Native', 'Django', 'FastAPI',
    'Node.js', 'Express', 'Next.js', 'Nuxt', 'Svelte', 'Laravel', 'Ruby on Rails',
    'ASP.NET', 'jQuery', 'GraphQL', 'MySQL', 'PostgreSQL', 'SQLite', 'Redis',
    'Cassandra', 'Elasticsearch', 'Oracle', 'SQL Server', 'DynamoDB', 'Firebase',
    'Supabase', 'MariaDB', 'Neo4j', 'InfluxDB', 'AWS', 'Azure', 'GCP', 'Google Cloud',
    'Docker', 'Kubernetes', 'Terraform', 'Ansible', 'Jenkins', 'GitHub Actions',
    'GitLab CI', 'CircleCI', 'Helm', 'Prometheus', 'Grafana', 'Nginx', 'Apache',
    'TensorFlow', 'PyTorch', 'Scikit-Learn', 'Pandas', 'NumPy', 'Keras', 'Spark',
    'Hadoop', 'Airflow', 'Kafka', 'dbt', 'Tableau', 'Power BI', 'Machine Learning',
    'Deep Learning', 'NLP', 'Computer Vision', 'JUnit', 'PyTest', 'Selenium',
    'Cypress', 'Jest', 'Mocha', 'Chai', 'Postman', 'TestNG', 'Playwright',
    'Cucumber', 'Robot Framework', 'Flutter', 'Android', 'iOS', 'Swift', 'Kotlin',
    'Xamarin', 'Ionic', 'OAuth', 'JWT', 'SSL', 'TLS', 'Penetration Testing', 'OWASP',
    'Cybersecurity', 'Encryption', 'Firewalls', 'SIEM', 'Git', 'GitHub', 'GitLab',
    'C++', 'C#', '.NET', 'HTML', 'CSS', 'REST API', 'RESTful API', 'CI/CD',
    'Java', 'Java EE', 'JavaFX', 'Spring Boot', 'ReasonML', 'PySpark',
    'Communication', 'Leadership', 'Problem Solving', 'Teamwork', 'Agile',
    'Scrum', 'Management', 'Project Management'
  ];

  @override
  void initState() {
    super.initState();
    if (_cachedSkills.isEmpty) {
      _cachedSkills.addAll(_commonSkills);
    }
    _inputController.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _inputController.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    _inputController.dispose();
    _focusNode.dispose();
    _closeOverlay();
    super.dispose();
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus) {
      // Delay slightly so that mouse clicks on suggestions register before the overlay is removed
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted && !_focusNode.hasFocus) {
          _closeOverlay();
        }
      });
    } else {
      if (_inputController.text.isNotEmpty) {
        _updateSuggestions();
      }
    }
  }

  void _onTextChanged() {
    _updateSuggestions();

    _debounceTimer?.cancel();
    final query = _inputController.text.trim();
    if (query.isEmpty) return;

    _debounceTimer = Timer(const Duration(milliseconds: 250), () async {
      try {
        final list = await _api.getSkillSuggestions(query);
        bool hasNew = false;
        for (final item in list) {
          final norm = item.trim().toLowerCase();
          if (!_cachedSkills.any((s) => s.trim().toLowerCase() == norm)) {
            _cachedSkills.add(item);
            hasNew = true;
          }
        }
        if (hasNew && mounted && _focusNode.hasFocus) {
          _updateSuggestions();
        }
      } catch (_) {}
    });
  }

  void _updateSuggestions() {
    final query = _inputController.text;
    if (query.isEmpty) {
      _closeOverlay();
      return;
    }

    final normQuery = query.toLowerCase().trim();
    final matches = <String>[];

    // Handle user rules:
    // (a) "jav" -> Java, Java EE, JavaFX, Spring Boot
    // (b) "rea" -> React, React Native, ReasonML
    // (c) "py" -> Python, PyTorch, PySpark
    final extraRules = <String>[];
    if (normQuery.contains('jav')) {
      extraRules.addAll(['Java', 'Java EE', 'JavaFX', 'Spring Boot']);
    }
    if (normQuery.contains('rea')) {
      extraRules.addAll(['React', 'React Native', 'ReasonML']);
    }
    if (normQuery.contains('py')) {
      extraRules.addAll(['Python', 'PyTorch', 'PySpark']);
    }

    final candidates = <String>{}
      ..addAll(extraRules)
      ..addAll(_cachedSkills);

    for (final s in candidates) {
      if (s.toLowerCase().contains(normQuery)) {
        matches.add(s);
      }
    }

    // Add extraRules that might not contain the text but are specifically mapped
    for (final s in extraRules) {
      if (!matches.any((m) => m.toLowerCase() == s.toLowerCase())) {
        matches.add(s);
      }
    }

    // Exclude selected and opposite skills
    final excludeSet = <String>{}
      ..addAll(widget.skills.map((s) => s.toLowerCase().trim()))
      ..addAll(widget.excludedSkills.map((s) => s.toLowerCase().trim()));

    final filteredMatches = <String>[];
    final seen = <String>{};
    for (final s in matches) {
      final sLower = s.toLowerCase().trim();
      if (excludeSet.contains(sLower) || seen.contains(sLower)) {
        continue;
      }
      filteredMatches.add(s);
      seen.add(sLower);
    }

    // If NO matching skill exists, highlight "➕ Create new skill 'MySkill'" option.
    if (filteredMatches.isEmpty) {
      // Direct custom skill option
      final sClean = query.trim();
      if (sClean.isNotEmpty && !excludeSet.contains(sClean.toLowerCase())) {
        filteredMatches.add('➕ Create new skill "$sClean"');
      }
    }

    setState(() {
      _filteredSuggestions = filteredMatches;
      if (_highlightedIndex >= _filteredSuggestions.length) {
        _highlightedIndex = 0;
      }
    });

    if (_filteredSuggestions.isEmpty) {
      _closeOverlay();
    } else {
      _showOverlay();
    }
  }

  void _showOverlay() {
    if (_overlayEntry != null) {
      _overlayEntry!.markNeedsBuild();
      return;
    }

    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final size = renderBox.size;

    _overlayEntry = OverlayEntry(
      builder: (context) {
        return Positioned(
          width: size.width,
          child: CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            offset: Offset(0, size.height + 4),
            child: Material(
              elevation: 8,
              color: AppColors.card,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardBorder, width: 1.5),
                ),
                constraints: const BoxConstraints(maxHeight: 220),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: _filteredSuggestions.length,
                    itemBuilder: (context, index) {
                      final item = _filteredSuggestions[index];
                      final isHighlighted = index == _highlightedIndex;
                      return InkWell(
                        onTap: () => _selectSuggestion(index),
                        onHover: (hovering) {
                          if (hovering) {
                            setState(() {
                              _highlightedIndex = index;
                            });
                            _overlayEntry?.markNeedsBuild();
                          }
                        },
                        hoverColor: Colors.transparent,
                        child: Container(
                          width: double.infinity,
                          color: isHighlighted ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Text(
                            item,
                            style: GoogleFonts.inter(
                              color: isHighlighted ? AppColors.primaryLight : AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _closeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _highlightedIndex = 0;
  }

  void _selectSuggestion(int index) {
    if (index < 0 || index >= _filteredSuggestions.length) return;
    final selection = _filteredSuggestions[index];

    String finalSkill;
    if (selection.startsWith('➕ Create new skill')) {
      finalSkill = _inputController.text.trim();
    } else {
      finalSkill = selection;
    }

    if (finalSkill.isNotEmpty) {
      final norm = finalSkill.toLowerCase().trim();
      final exists = widget.skills.any((s) => s.toLowerCase().trim() == norm) ||
                     widget.excludedSkills.any((s) => s.toLowerCase().trim() == norm);
      if (!exists) {
        final updated = List<String>.from(widget.skills)..add(finalSkill);
        widget.onChanged(updated);
      }
    }

    _inputController.clear();
    _closeOverlay();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  void _moveSelection(int offset) {
    if (_filteredSuggestions.isEmpty) return;
    setState(() {
      _highlightedIndex = (_highlightedIndex + offset) % _filteredSuggestions.length;
    });
    _overlayEntry?.markNeedsBuild();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        CompositedTransformTarget(
          link: _layerLink,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.cardBorder, width: 1.5),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.skills.isNotEmpty) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.skills.map((skill) {
                      return Chip(
                        label: Text(
                          skill,
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                        backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: AppColors.primary.withValues(alpha: 0.3)),
                        ),
                        deleteIcon: const Icon(Icons.close, size: 14, color: AppColors.textSecondary),
                        onDeleted: () {
                          final updated = List<String>.from(widget.skills)..remove(skill);
                          widget.onChanged(updated);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                ],
                Focus(
                  onKeyEvent: (FocusNode node, KeyEvent event) {
                    if (event is KeyDownEvent || event is KeyRepeatEvent) {
                      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
                        _moveSelection(1);
                        return KeyEventResult.handled;
                      } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                        _moveSelection(-1);
                        return KeyEventResult.handled;
                      } else if (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.tab) {
                        if (_overlayEntry != null && _filteredSuggestions.isNotEmpty) {
                          _selectSuggestion(_highlightedIndex);
                          return KeyEventResult.handled;
                        }
                      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
                        _closeOverlay();
                        return KeyEventResult.handled;
                      } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
                        if (_inputController.text.isEmpty && widget.skills.isNotEmpty) {
                          final updated = List<String>.from(widget.skills)..removeLast();
                          widget.onChanged(updated);
                          return KeyEventResult.handled;
                        }
                      }
                    }
                    return KeyEventResult.ignored;
                  },
                  child: TextField(
                    controller: _inputController,
                    focusNode: _focusNode,
                    decoration: InputDecoration(
                      hintText: 'Type skill and press Enter',
                      hintStyle: GoogleFonts.inter(color: AppColors.textSecondary.withValues(alpha: 0.5), fontSize: 13),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CreateRoleDialog extends StatefulWidget {
  final Map<String, dynamic>? role;
  const _CreateRoleDialog({this.role});

  @override
  State<_CreateRoleDialog> createState() => _CreateRoleDialogState();
}

class _CreateRoleDialogState extends State<_CreateRoleDialog> {
  final _formKey = GlobalKey<FormState>();
  final _api = ApiService();
  bool _saving = false;

  final _titleCtrl = TextEditingController();
  List<String> _reqSkills = [];
  List<String> _prefSkills = [];

  String? _duplicateError;

  @override
  void initState() {
    super.initState();
    if (widget.role != null) {
      _titleCtrl.text = widget.role!['job_title'] ?? widget.role!['title'] ?? '';
      _reqSkills = List<String>.from(widget.role!['required_skills'] ?? []);
      _prefSkills = List<String>.from(widget.role!['preferred_skills'] ?? []);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_reqSkills.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        backgroundColor: AppColors.error,
        content: Text('At least one Required Skill must be provided'),
      ));
      return;
    }

    setState(() {
      _duplicateError = null;
      _saving = true;
    });

    final payload = {
      'job_title': _titleCtrl.text.trim(),
      'required_skills': _reqSkills,
      'preferred_skills': _prefSkills,
    };

    try {
      if (widget.role != null) {
        await _api.updateJobRole(widget.role!['role_id'], payload);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Job role updated successfully.'),
          ));
          Navigator.of(context).pop(true);
        }
      } else {
        await _api.createJobRole(payload);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Job role created successfully.'),
          ));
          Navigator.of(context).pop(true);
        }
      }
    } catch (exc) {
      if (mounted) {
        String errorMsg = 'Failed to save job role.';
        if (exc is DioException && exc.response?.statusCode == 409) {
          final resData = exc.response?.data;
          if (resData is Map && resData['message'] != null) {
            errorMsg = resData['message'].toString();
          } else {
            errorMsg = 'Job role already exists.';
          }
          
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            backgroundColor: AppColors.error,
            content: Text(errorMsg),
          ));

          setState(() {
            _duplicateError = errorMsg;
            _saving = false;
          });
          _formKey.currentState?.validate();
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppColors.error,
          content: Text(exc.toString()),
        ));
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveDialog(
      title: Row(
        children: [
          Text(
            widget.role != null ? 'Edit Job Role' : 'Create Job Role',
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Job Role *',
                hintText: 'e.g. Python Backend Developer',
              ),
              onChanged: (val) {
                if (_duplicateError != null) {
                  setState(() {
                    _duplicateError = null;
                  });
                  _formKey.currentState?.validate();
                }
              },
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Required';
                }
                if (_duplicateError != null) {
                  return _duplicateError;
                }
                return null;
              },
              style: GoogleFonts.inter(color: AppColors.textPrimary),
            ),
            const SizedBox(height: 20),
            _SkillChipInput(
              label: 'Required Skills *',
              skills: _reqSkills,
              excludedSkills: _prefSkills,
              onChanged: (updated) {
                setState(() {
                  _reqSkills = updated;
                });
              },
            ),
            const SizedBox(height: 20),
            _SkillChipInput(
              label: 'Preferred Skills (Optional)',
              skills: _prefSkills,
              excludedSkills: _reqSkills,
              onChanged: (updated) {
                setState(() {
                  _prefSkills = updated;
                });
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text('Cancel', style: GoogleFonts.inter(color: AppColors.textSecondary)),
        ),
        const SizedBox(width: 12),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : Text(widget.role != null ? 'Save Changes' : 'Create Role'),
        ),
      ],
    );
  }
}
