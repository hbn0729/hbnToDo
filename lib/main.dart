
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'providers/todo_provider.dart';
import 'screens/todo_list_screen.dart';
import 'screens/stats_screen.dart';
import 'screens/timer_screen.dart';

Future<void> main() async {
  // Required before using plugins like sqflite/shared_preferences
  WidgetsFlutterBinding.ensureInitialized();

  // 启用高帧率支持（Flutter 会自动适应显示器刷新率）
  SchedulerBinding.instance.addPostFrameCallback((_) {
    // 可以在这里添加性能监控或强制刷新率，但通常不需要
  });

  // Windows/macOS/Linux: initialize FFI database factory
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => TodoProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ListTodo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2196F3)),
        useMaterial3: true,
      ),
      home: const MainScreen(),
      routes: {
        TimerScreen.routeName: (ctx) => const TimerScreen(),
      },
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  
  final List<Widget> _pages = [
    const TodoListScreen(),
    const StatsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (int index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline),
            label: '待办',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            label: '统计',
          ),
        ],
      ),
      floatingActionButton: Consumer<TodoProvider>(
        builder: (ctx, todoProvider, child) {
          if (todoProvider.activeTaskId != null) {
            return FloatingActionButton.extended(
              onPressed: () {
                Navigator.of(context).pushNamed(TimerScreen.routeName);
              },
              label: const Text('正在计时'),
              icon: const Icon(Icons.timer),
              backgroundColor: Colors.amber,
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}
