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

  double get _weeklyPercent {
    if (_weeklyTotal == 0) return 0;
    return _weeklyCompleted / _weeklyTotal;
  }

  int get _weeklyPending => _weeklyTotal - _weeklyCompleted;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: StreamBuilder<List<TaskModel>>(
                stream: _taskService.tasksStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppTheme.primary),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Error al cargar tareas',
                        style:
                            GoogleFonts.poppins(color: AppTheme.textSecondary),
                      ),
                    );
                  }

                  final allTasks = snapshot.data ?? [];

                  // Filter today's tasks
                  final now = DateTime.now();
                  final todayTasks = allTasks.where((t) {
                    if (t.scheduledTime == null) return false;
                    final d = t.scheduledTime!;
                    return d.year == now.year &&
                        d.month == now.month &&
                        d.day == now.day;
                  }).toList();

                  final completedToday =
                      todayTasks.where((t) => t.isCompleted).length;

                  return ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      const SizedBox(height: 8),
                      _buildWeeklyCard(),
                      const SizedBox(height: 28),
                      _buildTodaySectionHeader(
                          todayTasks.length, completedToday),
                      const SizedBox(height: 12),
                      _buildProgressBar(todayTasks.length, completedToday),
                      const SizedBox(height: 16),
                      if (todayTasks.isEmpty)
                        _buildEmptyState()
                      else
                        ...todayTasks.map(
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
                      const SizedBox(height: 100),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
      floatingActionButton: _buildFAB(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }

  Widget _buildHeader() {
    final user = Supabase.instance.client.auth.currentUser;
    final email = user?.email ?? '';
    final name = email.split('@').first;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hola, ${name[0].toUpperCase()}${name.substring(1)} 👋',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                'Organiza tu día con éxito',
                style: GoogleFonts.poppins(
                    fontSize: 12, color: AppTheme.textSecondary),
              ),
            ],
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => _showSignOutDialog(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.person_outline_rounded,
                  color: AppTheme.primary, size: 22),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircularPercentIndicator(
            radius: 45,
            lineWidth: 8,
            percent: _weeklyPercent.clamp(0.0, 1.0),
            center: Text(
              '${(_weeklyPercent * 100).round()}%',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
            progressColor: AppTheme.primary,
            backgroundColor: AppTheme.primaryLight,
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
                      'Tareas Semanales',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.arrow_forward_rounded,
                        size: 18, color: AppTheme.textSecondary),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _statChip(_weeklyTotal.toString(), AppTheme.textPrimary),
                    const SizedBox(width: 12),
                    _statChip(_weeklyPending.toString(), Colors.red),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statChip(String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.border,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        value,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: color,
        ),
      ),
    );
  }

  Widget _buildTodaySectionHeader(int total, int completed) {
    return Row(
      children: [
        Text(
          'Tareas de Hoy',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const Spacer(),
        Text(
          '$completed de $total',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressBar(int total, int completed) {
    final progress = total == 0 ? 0.0 : completed / total;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(
        value: progress,
        minHeight: 8,
        backgroundColor: AppTheme.primaryLight,
        valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primary),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 40),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.task_alt_rounded,
                color: AppTheme.primary, size: 36),
          ),
          const SizedBox(height: 16),
          Text(
            'Sin tareas para hoy',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Toca + para añadir tu primera tarea',
            style: GoogleFonts.poppins(
                fontSize: 13, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav() {
    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 8,
      color: Colors.white,
      elevation: 8,
      child: SizedBox(
        height: 60,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navItem(Icons.home_rounded, 0),
            _navItem(Icons.list_alt_rounded, 1),
            const SizedBox(width: 48), // FAB space
            _navItem(Icons.bar_chart_rounded, 2),
            _navItem(Icons.settings_rounded, 3),
          ],
        ),
      ),
    );
  }

  Widget _navItem(IconData icon, int index) {
    final isSelected = _selectedTab == index;
    return IconButton(
      icon: Icon(
        icon,
        color: isSelected ? AppTheme.primary : AppTheme.textHint,
        size: 26,
      ),
      onPressed: () => setState(() => _selectedTab = index),
    );
  }

  Widget _buildFAB() {
    return FloatingActionButton(
      onPressed: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddTaskScreen()),
        );
        _loadWeeklyStats();
      },
      backgroundColor: AppTheme.primary,
      elevation: 4,
      child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
    );
  }

  void _showSignOutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Cerrar sesión',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: Text(
          '¿Deseas cerrar tu sesión?',
          style: GoogleFonts.poppins(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancelar',
                style: GoogleFonts.poppins(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await Supabase.instance.client.auth.signOut();
            },
            child: const Text('Salir'),
          ),
        ],
      ),
    );
  }
}
