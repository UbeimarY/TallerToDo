import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/task_model.dart';

class TaskService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _userId => _supabase.auth.currentUser!.id;

  // ── REALTIME STREAM ──────────────────────────────────────────────────────────
  Stream<List<TaskModel>> tasksStream() {
    return _supabase
        .from('tasks')
        .stream(primaryKey: ['id'])
        .eq('user_id', _userId)
        .order('created_at', ascending: false)
        .map((rows) => rows.map((row) => TaskModel.fromJson(row)).toList());
  }

  // ── WEEKLY STATS ─────────────────────────────────────────────────────────────
  Future<Map<String, int>> getWeeklyStats() async {
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final start =
        DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day).toUtc();

    final response = await _supabase
        .from('tasks')
        .select()
        .eq('user_id', _userId)
        .gte('created_at', start.toIso8601String());

    final tasks = (response as List<dynamic>)
        .map((row) => TaskModel.fromJson(row as Map<String, dynamic>))
        .toList();

    final total = tasks.length;
    final completed = tasks.where((t) => t.isCompleted).length;

    return {'total': total, 'completed': completed};
  }

  // ── CREATE ───────────────────────────────────────────────────────────────────
  Future<TaskModel> createTask({
    required String title,
    String? description,
    String category = 'Job',
    DateTime? scheduledTime,
  }) async {
    final data = {
      'user_id': _userId,
      'title': title,
      'description': description,
      'category': category,
      'scheduled_time': scheduledTime?.toUtc().toIso8601String(),
      'is_completed': false,
    };

    final response =
        await _supabase.from('tasks').insert(data).select().single();

    return TaskModel.fromJson(response);
  }

  // ── TOGGLE COMPLETE ──────────────────────────────────────────────────────────
  Future<void> toggleTaskComplete(String taskId, bool isCompleted) async {
    await _supabase
        .from('tasks')
        .update({'is_completed': isCompleted})
        .eq('id', taskId)
        .eq('user_id', _userId);
  }

  // ── UPDATE ───────────────────────────────────────────────────────────────────
  Future<TaskModel> updateTask(TaskModel task) async {
    final response = await _supabase
        .from('tasks')
        .update({
          'title': task.title,
          'description': task.description,
          'category': task.category,
          'scheduled_time': task.scheduledTime?.toUtc().toIso8601String(),
          'is_completed': task.isCompleted,
        })
        .eq('id', task.id)
        .eq('user_id', _userId)
        .select()
        .single();

    return TaskModel.fromJson(response);
  }

  // ── DELETE ───────────────────────────────────────────────────────────────────
  Future<void> deleteTask(String taskId) async {
    await _supabase
        .from('tasks')
        .delete()
        .eq('id', taskId)
        .eq('user_id', _userId);
  }
}

// ── AUTH SERVICE ─────────────────────────────────────────────────────────────
class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  User? get currentUser => _supabase.auth.currentUser;
  bool get isLoggedIn => currentUser != null;

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signUp(email: email, password: password);
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }
}
