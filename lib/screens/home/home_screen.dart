import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/task_model.dart';
import '../../services/task_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/task_card.dart';
import '../tasks/add_task_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TaskService _taskService = TaskService();
  int _selectedTab = 0;
  int _weeklyTotal = 0;
  int _weeklyCompleted = 0;

  @override
  void initState() {
    super.initState();
    _loadWeeklyStats();
  }

  Future<void> _loadWeeklyStats() async {
    final stats = await _taskService.getWeeklyStats();
    if (mounted) {
      setState(() {
        _weeklyTotal = stats['total'] ?? 0;
        _weeklyCompleted = stats['completed'] ?? 0;
      });
    }
  }

  double get _weeklyPercent =>
      _weeklyTotal == 0 ? 0 : (_weeklyCompleted / _weeklyTotal).clamp(0.0, 1.0);

  int get _weeklyPending => _weeklyTotal - _weeklyCompleted;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppTheme.primary, AppTheme.primaryDark],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: Container(
                color: Colors.white,
                child: StreamBuilder<List<TaskModel>>(
                  stream: _taskService.tasksStream(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child:
                            CircularProgressIndicator(color: AppTheme.primary),
                      );
                    }

                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          'Error al cargar tareas',
                          style: GoogleFonts.poppins(
                              color: AppTheme.textSecondary),
                        ),
                      );
                    }

                    final allTasks = snapshot.data ?? [];
                    final now = DateTime.now();
                    final startOfToday = DateTime(now.year, now.month, now.day);
                    final startOfTomorrow =
                        startOfToday.add(const Duration(days: 1));

                    final todayTasks = allTasks.where((t) {
                      final scheduled = t.scheduledTime;
                      if (scheduled == null) return false;
                      return !scheduled.isBefore(startOfToday) &&
                          scheduled.isBefore(startOfTomorrow);
                    }).toList();

                    final futureTasks = allTasks.where((t) {
                      final scheduled = t.scheduledTime;
                      if (scheduled == null) return false;
                      return !scheduled.isBefore(startOfTomorrow);
                    }).toList();

                    final completedToday =
                        todayTasks.where((t) => t.isCompleted).length;
                    final visibleTasks = [...todayTasks, ...futureTasks];

                    return Column(
                      children: [
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                            children: [
                              _buildWeeklyCard(),
                              const SizedBox(height: 26),
                              Row(
                                children: [
                                  Text(
                                    'Today Tasks',
                                    style: GoogleFonts.poppins(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '$completedToday of ${todayTasks.length}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _buildProgressBar(
                                  todayTasks.length, completedToday),
                              const SizedBox(height: 16),
                              if (visibleTasks.isEmpty)
                                _buildEmptyState()
                              else
                                ...visibleTasks.map(
                                  (task) => TaskCard(
                                    task: task,
                                    onToggle: (val) async {
                                      await _taskService.toggleTaskComplete(
                                          task.id, val);
                                      _loadWeeklyStats();
                                    },
                                    onDelete: () async {
                                      await _taskService.deleteTask(task.id);
                                      _loadWeeklyStats();
                                    },
                                  ),
                                ),
                              const SizedBox(height: 18),
                            ],
                          ),
                        ),
                        _buildBottomBar(),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeeklyCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEEEEEE), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircularPercentIndicator(
            radius: 42,
            lineWidth: 7,
            percent: _weeklyPercent,
            center: Text(
              '${(_weeklyPercent * 100).round()}%',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
            progressColor: AppTheme.primary,
            backgroundColor: const Color(0xFFE8F5EE),
            circularStrokeCap: CircularStrokeCap.round,
            animation: true,
            animationDuration: 800,
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Weekly Tasks',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.arrow_forward,
                      size: 18,
                      color: AppTheme.textPrimary,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _statBox(_weeklyCompleted.toString(), AppTheme.primary),
                    const SizedBox(width: 10),
                    _statBox(
                        _weeklyPending.toString(), const Color(0xFFE53935)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBox(String value, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFEEEEEE), width: 1.5),
      ),
      child: Text(
        value,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          fontSize: 15,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildProgressBar(int total, int completed) {
    final progress = total == 0 ? 0.0 : completed / total;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: LinearProgressIndicator(
        value: progress,
        minHeight: 10,
        backgroundColor: const Color(0xFFE0F2EB),
        valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primary),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.task_alt_rounded,
                color: AppTheme.primary, size: 32),
          ),
          const SizedBox(height: 14),
          Text(
            'No tasks for today',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap + to add your first task',
            style: GoogleFonts.poppins(
                fontSize: 13, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFEFEFEF), width: 1.2),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _navIcon(Icons.home_rounded, 0, onLongPress: _showSignOutDialog),
          _navIcon(Icons.description_outlined, 1),
          _navIcon(Icons.pie_chart_outline_rounded, 2),
          _addButton(),
        ],
      ),
    );
  }

  Widget _navIcon(IconData icon, int index, {VoidCallback? onLongPress}) {
    final isSelected = _selectedTab == index;
    final color = isSelected ? AppTheme.primary : const Color(0xFFBDBDBD);
    return GestureDetector(
      onLongPress: onLongPress,
      child: IconButton(
        onPressed: () => setState(() => _selectedTab = index),
        icon: Icon(icon, color: color, size: 26),
        splashRadius: 24,
      ),
    );
  }

  Widget _addButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddTaskScreen()),
        );
        _loadWeeklyStats();
      },
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppTheme.primary,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
      ),
    );
  }

  void _showSignOutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Sign out',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        content: Text('Do you want to sign out?',
            style: GoogleFonts.poppins(color: AppTheme.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel',
                style: GoogleFonts.poppins(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await Supabase.instance.client.auth.signOut();
            },
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}
