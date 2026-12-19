import 'dart:convert';
import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_theme.dart';

class ComplaintDetailScreen extends StatelessWidget {
  final Map<String, dynamic> complaint;

  const ComplaintDetailScreen({super.key, required this.complaint});

  static const _steps = ['SUBMITTED', 'TRIAGED', 'ASSIGNED', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'];

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    try {
      final dt = DateTime.parse(iso).toLocal();
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final m = dt.minute.toString().padLeft(2, '0');
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $h:$m $ampm';
    } catch (_) {
      return iso;
    }
  }

  
  List<String> _extractPhotos(Map<String, dynamic> c) {
    final raw = c['attachment_urls'];
    if (raw == null) return [];
    List<dynamic> list = [];
    if (raw is List) {
      list = raw;
    } else if (raw is String && raw.trim().startsWith('[')) {
      try {
        list = jsonDecode(raw) as List<dynamic>;
      } catch (_) {}
    }
    return list.map((u) {
      final s = u.toString();
      if (s.startsWith('http')) return s;
      return '${ApiClient.baseUrl}$s';
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final category = (complaint['category'] ?? 'OTHER').toString();
    final status = (complaint['status'] ?? 'SUBMITTED').toString();
    final priority = (complaint['priority'] ?? 'MEDIUM').toString();
    final catColor = AppTheme.categoryColor(category);
    final currentIndex = _steps.indexOf(status);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          complaint['ticket_code'] ?? 'Complaint Details',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              label: Text(
                status.replaceAll('_', ' '),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.statusFg(status)),
              ),
              backgroundColor: AppTheme.statusBg(status),
              side: BorderSide.none,
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Top hero card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [catColor, catColor.withValues(alpha: 0.78)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(AppTheme.categoryIcon(category), color: Colors.white, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppTheme.categoryLabel(category).toUpperCase(),
                        style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        complaint['title'] ?? '',
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Priority: $priority',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Description card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Issue Description', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                  const SizedBox(height: 8),
                  Text(
                    complaint['description'] ?? 'No description provided.',
                    style: const TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF374151)),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Visual Progress Timeline
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Live Status Tracker', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                  const SizedBox(height: 14),
                  ...List.generate(_steps.length, (i) {
                    final step = _steps[i];
                    final isDone = currentIndex >= i;
                    final isCurrent = currentIndex == i;
                    final isLast = i == _steps.length - 1;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: isDone ? AppTheme.accent : const Color(0xFFE5E7EB),
                                shape: BoxShape.circle,
                                border: isCurrent ? Border.all(color: AppTheme.accent.withValues(alpha: 0.35), width: 4) : null,
                              ),
                              child: isDone
                                  ? const Icon(Icons.check, size: 13, color: Colors.white)
                                  : null,
                            ),
                            if (!isLast)
                              Container(
                                width: 2,
                                height: 24,
                                color: isDone && currentIndex > i ? AppTheme.accent : const Color(0xFFE5E7EB),
                              ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            step.replaceAll('_', ' '),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                              color: isDone ? AppTheme.textPrimary : AppTheme.textMuted,
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Metadata Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ticket Details', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                  const SizedBox(height: 12),
                  _metaRow(Icons.confirmation_number_outlined, 'Ticket Code', complaint['ticket_code'] ?? '—'),
                  const Divider(height: 20),
                  _metaRow(Icons.schedule_outlined, 'Created On', _formatDate(complaint['created_at'])),
                  const Divider(height: 20),
                  _metaRow(Icons.timer_outlined, 'SLA Due By', _formatDate(complaint['sla_due_at'])),
                  const Divider(height: 20),
                  _metaRow(Icons.engineering_outlined, 'Assigned Tech', complaint['assigned_tech_id'] ?? 'Awaiting assignment'),
                  const Divider(height: 20),
                  _metaRow(Icons.layers_outlined, 'Record Version', 'v${complaint['version'] ?? 1}'),
                ],
              ),
            ),
          ),
          
            if (_extractPhotos(complaint).isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Attached Photos',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              ..._extractPhotos(complaint).map((url) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(
                        url,
                        width: double.infinity,
                        height: 220,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          height: 120,
                          color: const Color(0xFFF3F4F6),
                          alignment: Alignment.center,
                          child: const Text('Could not load image'),
                        ),
                      ),
                    ),
                  )),
            ],

            const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _metaRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.textMuted),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.textMuted)),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
          ),
        ),
      ],
    );
  }
}
