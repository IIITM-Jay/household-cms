import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../core/api_client.dart';
import '../core/app_theme.dart';
import 'complaint_detail_screen.dart';
import 'login_screen.dart';

class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key});

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  List<dynamic> _complaints = [];
  bool _loading = true;
  String _activeFilter = 'ALL'; // ALL, ACTIVE, RESOLVED

  // Spotlight tour state
  final GlobalKey _menuKey = GlobalKey();
  final GlobalKey _statsKey = GlobalKey();
  final GlobalKey _categoriesKey = GlobalKey();
  final GlobalKey _fabKey = GlobalKey();

  bool _showTour = false;
  int _tourStep = 0;

  static const _quickCategories = [
    'WATER_LEAKAGE',
    'SEWAGE',
    'ELECTRICITY',
    'STRUCTURAL',
    'GARBAGE',
  ];

  List<Map<String, dynamic>> get _tourTargets => [
        {
          'key': _menuKey,
          'title': 'Navigation Menu',
          'desc':
              'Open the side panel anytime to filter Active or Resolved issues, replay this tour, or sign out.',
          'icon': Icons.menu_rounded,
        },
        {
          'key': _statsKey,
          'title': 'Live Ticket Summary',
          'desc':
              'Track your Total, Active, and Resolved household complaints at a glance.',
          'icon': Icons.analytics_outlined,
        },
        {
          'key': _categoriesKey,
          'title': 'Quick Report Categories',
          'desc':
              'Tap Water, Sewage, Electricity, Structural, or Garbage to instantly raise a service request.',
          'icon': Icons.flash_on_rounded,
        },
        {
          'key': _fabKey,
          'title': 'Create a New Issue',
          'desc':
              'Use this button anytime to submit a new complaint with priority, photo, and SLA tracking.',
          'icon': Icons.add_circle_outline_rounded,
        },
      ];

  @override
  void initState() {
    super.initState();
    _load();
    _checkTour();
  }

  Future<void> _checkTour() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final done = prefs.getBool('home_tour_done') ?? false;
      if (!done && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _showTour = true;
              _tourStep = 0;
            });
          }
        });
      }
    } catch (_) {}
  }

  void _finishTour() {
    setState(() {
      _showTour = false;
      _tourStep = 0;
    });
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setBool('home_tour_done', true))
        .catchError((_) => false);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.dio.get('/api/v1/complaints');
      if (mounted) {
        setState(() => _complaints = res.data as List<dynamic>);
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading complaints: ${e.message}')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    await ApiClient.clearToken();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  List<dynamic> get _filtered {
    if (_activeFilter == 'ACTIVE') {
      return _complaints
          .where((c) => !['RESOLVED', 'CLOSED', 'CANCELLED'].contains(c['status']))
          .toList();
    }
    if (_activeFilter == 'RESOLVED') {
      return _complaints
          .where((c) => ['RESOLVED', 'CLOSED'].contains(c['status']))
          .toList();
    }
    return _complaints;
  }

  Future<void> _openCreateSheet({String initialCategory = 'WATER_LEAKAGE'}) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String category = initialCategory;
    String priority = 'HIGH';
    final idempotencyKey = const Uuid().v4();

    XFile? pickedImage;
    Uint8List? pickedBytes;
    final picker = ImagePicker();
    bool submitting = false;

    List<dynamic> props = [];
    try {
      final pRes = await ApiClient.dio.get('/api/v1/properties');
      props = pRes.data as List<dynamic>;
    } catch (_) {}

    if (props.isEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a property in Swagger UI first.')),
      );
      return;
    }

    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1D5DB),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Raise a Service Request',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(
                      labelText: 'Category', border: OutlineInputBorder()),
                  items: _quickCategories
                      .map((k) => DropdownMenuItem(
                          value: k, child: Text(AppTheme.categoryLabel(k))))
                      .toList(),
                  onChanged: (v) => setSheetState(() => category = v!),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: priority,
                  decoration: const InputDecoration(
                      labelText: 'Priority', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'LOW', child: Text('Low (72h SLA)')),
                    DropdownMenuItem(
                        value: 'MEDIUM', child: Text('Medium (24h SLA)')),
                    DropdownMenuItem(value: 'HIGH', child: Text('High (8h SLA)')),
                    DropdownMenuItem(
                        value: 'EMERGENCY', child: Text('Emergency (2h SLA)')),
                  ],
                  onChanged: (v) => setSheetState(() => priority = v!),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Short Title', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'Describe the issue',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Attach Photo (Optional)',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: const Text('Camera'),
                        onPressed: () async {
                          final img = await picker.pickImage(
                            source: ImageSource.camera,
                            imageQuality: 75,
                          );
                          if (img != null) {
                            final bytes = await img.readAsBytes();
                            setSheetState(() {
                              pickedImage = img;
                              pickedBytes = bytes;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Gallery'),
                        onPressed: () async {
                          final img = await picker.pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 75,
                          );
                          if (img != null) {
                            final bytes = await img.readAsBytes();
                            setSheetState(() {
                              pickedImage = img;
                              pickedBytes = bytes;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                if (pickedBytes != null) ...[
                  const SizedBox(height: 10),
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          pickedBytes!,
                          height: 130,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: Colors.black54,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.close,
                                size: 16, color: Colors.white),
                            onPressed: () => setSheetState(() {
                              pickedImage = null;
                              pickedBytes = null;
                            }),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  icon: submitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(submitting ? 'Submitting...' : 'Submit Complaint'),
                  onPressed: submitting
                      ? null
                      : () async {
                          setSheetState(() => submitting = true);
                          try {
                            String? photoUrl;
                            if (pickedImage != null && pickedBytes != null) {
                              final formData = FormData.fromMap({
                                'file': MultipartFile.fromBytes(
                                  pickedBytes!,
                                  filename: pickedImage!.name.isNotEmpty
                                      ? pickedImage!.name
                                      : 'issue.jpg',
                                ),
                              });
                              final upRes = await ApiClient.dio
                                  .post('/api/v1/uploads', data: formData);
                              photoUrl = upRes.data['url'] as String?;
                            }

                            await ApiClient.dio.post(
                              '/api/v1/complaints',
                              options: Options(
                                  headers: {'Idempotency-Key': idempotencyKey}),
                              data: {
                                'property_id': props.first['id'],
                                'category': category,
                                'priority': priority,
                                'title': titleCtrl.text.trim(),
                                'description': descCtrl.text.trim(),
                                if (photoUrl != null)
                                  'attachment_urls': [photoUrl],
                              },
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            _load();
                          } on DioException catch (e) {
                            setSheetState(() => submitting = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                    content: Text(
                                        'Failed: ${e.response?.data ?? e.message}')),
                              );
                            }
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Rect? _getTargetRect(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final topLeft = box.localToGlobal(Offset.zero);
    return (topLeft & box.size).inflate(6);
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = _complaints
        .where((c) => !['RESOLVED', 'CLOSED', 'CANCELLED'].contains(c['status']))
        .length;
    final resolvedCount = _complaints
        .where((c) => ['RESOLVED', 'CLOSED'].contains(c['status']))
        .length;
    final items = _filtered;

    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            leading: Builder(
              builder: (ctx) => IconButton(
                key: _menuKey,
                icon: const Icon(Icons.menu_rounded),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('HomeCare CMS',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                Text('Household Maintenance & Support',
                    style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
              ],
            ),
            actions: [
              IconButton(
                  onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
            ],
          ),
          drawer: Drawer(
            backgroundColor: Colors.white,
            child: SafeArea(
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(color: AppTheme.primary),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: AppTheme.accent,
                          child: Icon(Icons.person_rounded,
                              color: Colors.white, size: 30),
                        ),
                        SizedBox(height: 12),
                        Text('Resident Portal',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700)),
                        SizedBox(height: 2),
                        Text('Manage household tickets',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.dashboard_outlined,
                        color: AppTheme.accent),
                    title: const Text('All Complaints',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    onTap: () {
                      setState(() => _activeFilter = 'ALL');
                      Navigator.pop(context);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.pending_actions_outlined,
                        color: Color(0xFFB45309)),
                    title: const Text('Active Issues'),
                    trailing: Chip(
                        label: Text('$activeCount'),
                        visualDensity: VisualDensity.compact),
                    onTap: () {
                      setState(() => _activeFilter = 'ACTIVE');
                      Navigator.pop(context);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.check_circle_outline,
                        color: Color(0xFF047857)),
                    title: const Text('Resolved'),
                    trailing: Chip(
                        label: Text('$resolvedCount'),
                        visualDensity: VisualDensity.compact),
                    onTap: () {
                      setState(() => _activeFilter = 'RESOLVED');
                      Navigator.pop(context);
                    },
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.add_circle_outline,
                        color: AppTheme.primary),
                    title: const Text('New Service Request'),
                    onTap: () {
                      Navigator.pop(context);
                      _openCreateSheet();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.explore_outlined,
                        color: AppTheme.accent),
                    title: const Text('Replay App Tour'),
                    onTap: () {
                      Navigator.pop(context);
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          setState(() {
                            _tourStep = 0;
                            _showTour = true;
                          });
                        }
                      });
                    },
                  ),
                  const Spacer(),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.logout_rounded,
                        color: Colors.redAccent),
                    title: const Text('Sign Out',
                        style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.w600)),
                    onTap: _logout,
                  ),
                ],
              ),
            ),
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(
                        key: _statsKey,
                        children: [
                          _statCard('Total', '${_complaints.length}',
                              AppTheme.primary, Icons.receipt_long_rounded),
                          const SizedBox(width: 10),
                          _statCard('Active', '$activeCount',
                              const Color(0xFFD97706), Icons.timelapse_rounded),
                          const SizedBox(width: 10),
                          _statCard('Resolved', '$resolvedCount',
                              const Color(0xFF059669), Icons.verified_rounded),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text('Quick Report',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary)),
                      const SizedBox(height: 10),
                      SizedBox(
                        key: _categoriesKey,
                        height: 92,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _quickCategories.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (_, i) {
                            final cat = _quickCategories[i];
                            final color = AppTheme.categoryColor(cat);
                            return InkWell(
                              onTap: () =>
                                  _openCreateSheet(initialCategory: cat),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                width: 86,
                                padding: const EdgeInsets.symmetric(
                                    vertical: 10, horizontal: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppTheme.border),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.12),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(AppTheme.categoryIcon(cat),
                                          color: color, size: 22),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      AppTheme.categoryLabel(cat)
                                          .split(' ')
                                          .first,
                                      style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textPrimary),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _activeFilter == 'ALL'
                                ? 'Recent Complaints'
                                : _activeFilter == 'ACTIVE'
                                    ? 'Active Complaints'
                                    : 'Resolved Complaints',
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary),
                          ),
                          if (_activeFilter != 'ALL')
                            TextButton(
                              onPressed: () =>
                                  setState(() => _activeFilter = 'ALL'),
                              child: const Text('Show All'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Center(
                            child: Text(
                              'No complaints here yet. Tap a category above to raise one!',
                              style: TextStyle(color: AppTheme.textMuted),
                            ),
                          ),
                        )
                      else
                        ...items.map((c) {
                          final category = (c['category'] ?? 'OTHER').toString();
                          final status =
                              (c['status'] ?? 'SUBMITTED').toString();
                          final priority =
                              (c['priority'] ?? 'MEDIUM').toString();
                          final catColor = AppTheme.categoryColor(category);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ComplaintDetailScreen(
                                        complaint:
                                            Map<String, dynamic>.from(c)),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: catColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                          AppTheme.categoryIcon(category),
                                          color: catColor,
                                          size: 24),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                c['ticket_code'] ?? '',
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.textMuted),
                                              ),
                                              const Spacer(),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                decoration: BoxDecoration(
                                                  color:
                                                      AppTheme.statusBg(status),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  status.replaceAll('_', ' '),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.statusFg(
                                                        status),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            c['title'] ?? '',
                                            style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.textPrimary),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            c['description'] ?? '',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: AppTheme.textMuted),
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Icon(Icons.flag_rounded,
                                                  size: 13,
                                                  color: AppTheme.priorityColor(
                                                      priority)),
                                              const SizedBox(width: 4),
                                              Text(
                                                priority,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.priorityColor(
                                                      priority),
                                                ),
                                              ),
                                              const Spacer(),
                                              const Text('View details',
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppTheme.accent)),
                                              const Icon(
                                                  Icons.chevron_right_rounded,
                                                  size: 16,
                                                  color: AppTheme.accent),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
          floatingActionButton: FloatingActionButton.extended(
            key: _fabKey,
            onPressed: () => _openCreateSheet(),
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded),
            label: const Text('New Issue'),
          ),
        ),
        if (_showTour && !_loading) _buildSpotlightOverlay(context),
      ],
    );
  }

  Widget _buildSpotlightOverlay(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final step = _tourTargets[_tourStep];
    final rect = _getTargetRect(step['key'] as GlobalKey);
    final isLast = _tourStep == _tourTargets.length - 1;

    final bool placeBelow =
        rect == null ? false : rect.center.dy < screenSize.height * 0.55;
    final double? topPos =
        (rect != null && placeBelow) ? rect.bottom + 14 : null;
    final double? bottomPos = (rect != null && !placeBelow)
        ? (screenSize.height - rect.top) + 14
        : (rect == null ? 28 : null);

    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: CustomPaint(
                size: screenSize,
                painter: _SpotlightPainter(targetRect: rect),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              left: 16,
              right: 16,
              top: topPos,
              bottom: bottomPos,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: AppTheme.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(step['icon'] as IconData,
                              color: AppTheme.accent, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'TOUR • STEP ${_tourStep + 1} OF ${_tourTargets.length}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.accent,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                step['title'] as String,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      step['desc'] as String,
                      style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Row(
                          children: List.generate(_tourTargets.length, (i) {
                            final active = i == _tourStep;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.only(right: 5),
                              width: active ? 18 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: active
                                    ? AppTheme.accent
                                    : const Color(0xFFD1D5DB),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            );
                          }),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: _finishTour,
                          child: const Text(
                            'Skip',
                            style: TextStyle(
                                color: AppTheme.textMuted,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (_tourStep > 0)
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(64, 38),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () => setState(() => _tourStep--),
                            child: const Text('Back'),
                          ),
                        if (_tourStep > 0) const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.accent,
                            minimumSize: const Size(86, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () {
                            if (isLast) {
                              _finishTour();
                            } else {
                              setState(() => _tourStep++);
                            }
                          },
                          child: Text(isLast ? 'Got it!' : 'Next'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary)),
            Text(label,
                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
          ],
        ),
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? targetRect;
  _SpotlightPainter({this.targetRect});

  @override
  void paint(Canvas canvas, Size size) {
    final fullScreen = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final overlayPaint = Paint()..color = Colors.black.withValues(alpha: 0.56);

    if (targetRect != null) {
      final cutout = Path()
        ..addRRect(
            RRect.fromRectAndRadius(targetRect!, const Radius.circular(14)));
      final path = Path.combine(PathOperation.difference, fullScreen, cutout);
      canvas.drawPath(path, overlayPaint);

      final ringPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawRRect(
          RRect.fromRectAndRadius(targetRect!, const Radius.circular(14)),
          ringPaint);
    } else {
      canvas.drawPath(fullScreen, overlayPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) =>
      oldDelegate.targetRect != targetRect;
}
