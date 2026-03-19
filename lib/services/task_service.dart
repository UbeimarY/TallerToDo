import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/task_model.dart';

class TaskService {
  TaskService._internal();
  static final TaskService _instance = TaskService._internal();
  factory TaskService() => _instance;

  final SupabaseClient _supabase = Supabase.instance.client;
  final StreamController<void> _refreshController =
      StreamController<void>.broadcast();

  String get _userId => _supabase.auth.currentUser!.id;

  Future<List<TaskModel>> fetchTasks() async {
    final response = await _supabase
        .from('tasks')
        .select()
        .eq('user_id', _userId)
        .order('created_at', ascending: false);

    final rows = response as List<dynamic>;
    final tasks = rows
        .map((row) => TaskModel.fromJson(row as Map<String, dynamic>))
        .toList();

    tasks.sort((a, b) {
      final aTime = a.scheduledTime;
      final bTime = b.scheduledTime;

      if (aTime == null && bTime == null) {
        return b.createdAt.compareTo(a.createdAt);
      }
      if (aTime == null) return 1;
      if (bTime == null) return -1;

      final timeCompare = aTime.compareTo(bTime);
      if (timeCompare != 0) return timeCompare;

      return b.createdAt.compareTo(a.createdAt);
    });

    return tasks;
  }

  Stream<List<TaskModel>> tasksStream() {
    return _pollingTasksStream();
  }

  Stream<List<TaskModel>> _pollingTasksStream({
    Duration interval = const Duration(seconds: 3),
  }) async* {
    yield await fetchTasks();
    await for (final _ in _triggers(interval: interval)) {
      yield await fetchTasks();
    }
  }

  Stream<void> _triggers({required Duration interval}) {
    late final StreamController<void> controller;
    Timer? timer;
    StreamSubscription<void>? refreshSub;

    controller = StreamController<void>.broadcast(
      onListen: () {
        timer = Timer.periodic(interval, (_) => controller.add(null));
        refreshSub = _refreshController.stream.listen((_) {
          if (!controller.isClosed) controller.add(null);
        });
      },
      onCancel: () async {
        timer?.cancel();
        await refreshSub?.cancel();
        if (!controller.isClosed) await controller.close();
      },
    );

    return controller.stream;
  }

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

    _refreshController.add(null);
    return TaskModel.fromJson(response);
  }

  Future<void> toggleTaskComplete(String taskId, bool isCompleted) async {
    await _supabase
        .from('tasks')
        .update({'is_completed': isCompleted})
        .eq('id', taskId)
        .eq('user_id', _userId);
    _refreshController.add(null);
  }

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

    _refreshController.add(null);
    return TaskModel.fromJson(response);
  }

  Future<void> deleteTask(String taskId) async {
    await _supabase
        .from('tasks')
        .delete()
        .eq('id', taskId)
        .eq('user_id', _userId);
    _refreshController.add(null);
  }
}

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
