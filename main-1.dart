import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox('tasks');
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Maka's ToDo",
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      home: const TodoPage(),
    );
  }
}

class Task {
  final dynamic key; // Hive key, stays stable even when other tasks are deleted
  String title;
  bool isDone;

  Task({this.key, required this.title, required this.isDone});

  Map<String, dynamic> toMap() => {'title': title, 'isDone': isDone};

  factory Task.fromMap(dynamic key, Map map) {
    return Task(
      key: key,
      title: map['title'] ?? '',
      isDone: map['isDone'] ?? false,
    );
  }
}

enum TaskFilter { all, active, done }

class TodoPage extends StatefulWidget {
  const TodoPage({super.key});

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  final Box tasksBox = Hive.box('tasks');
  final TextEditingController _controller = TextEditingController();
  TaskFilter _filter = TaskFilter.all;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void addTask(String title) {
    if (title.trim().isEmpty) return;
    tasksBox.add(Task(title: title.trim(), isDone: false).toMap());
    _controller.clear();
  }

  void toggleTask(Task task) {
    task.isDone = !task.isDone;
    tasksBox.put(task.key, task.toMap());
  }

  Future<void> editTask(Task task) async {
    final editController = TextEditingController(text: task.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit task'),
        content: TextField(
          controller: editController,
          autofocus: true,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, editController.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    editController.dispose();

    if (newTitle != null && newTitle.trim().isNotEmpty) {
      task.title = newTitle.trim();
      tasksBox.put(task.key, task.toMap());
    }
  }

  void deleteTask(Task task) {
    final backup = task.toMap();
    final key = task.key;
    tasksBox.delete(key);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('"${task.title}" deleted'),
          action: SnackBarAction(
            label: 'UNDO',
            onPressed: () => tasksBox.put(key, backup),
          ),
        ),
      );
  }

  void clearCompleted() {
    final doneKeys = tasksBox.keys
        .where((k) => (tasksBox.get(k) as Map)['isDone'] == true)
        .toList();
    tasksBox.deleteAll(doneKeys);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Maka's ToDo"),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Clear completed',
            icon: const Icon(Icons.cleaning_services_outlined),
            onPressed: clearCompleted,
          ),
        ],
      ),
      body: Column(
        children: [
          // Input row
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    textInputAction: TextInputAction.done,
                    onSubmitted: addTask,
                    decoration: const InputDecoration(
                      hintText: 'Add a new task',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => addTask(_controller.text),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(52, 52),
                  ),
                  child: const Icon(Icons.add),
                ),
              ],
            ),
          ),

          // Filter chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: TaskFilter.values.map((f) {
                final label = f == TaskFilter.all
                    ? 'All'
                    : f == TaskFilter.active
                        ? 'Active'
                        : 'Done';
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                );
              }).toList(),
            ),
          ),

          // Task list
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: tasksBox.listenable(),
              builder: (context, Box box, _) {
                // newest first
                final all = box.keys
                    .map((k) => Task.fromMap(k, box.get(k) as Map))
                    .toList()
                    .reversed
                    .toList();

                final tasks = all.where((t) {
                  switch (_filter) {
                    case TaskFilter.active:
                      return !t.isDone;
                    case TaskFilter.done:
                      return t.isDone;
                    case TaskFilter.all:
                      return true;
                  }
                }).toList();

                if (tasks.isEmpty) {
                  return Center(
                    child: Text(
                      all.isEmpty ? 'No tasks yet' : 'Nothing here',
                      style: const TextStyle(fontSize: 16),
                    ),
                  );
                }

                final remaining = all.where((t) => !t.isDone).length;

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '$remaining of ${all.length} remaining',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: tasks.length,
                        itemBuilder: (context, index) {
                          final task = tasks[index];

                          return Dismissible(
                            key: ValueKey(task.key),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              color: Colors.red,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              child:
                                  const Icon(Icons.delete, color: Colors.white),
                            ),
                            onDismissed: (_) => deleteTask(task),
                            child: ListTile(
                              onTap: () => editTask(task),
                              leading: Checkbox(
                                value: task.isDone,
                                onChanged: (_) => toggleTask(task),
                              ),
                              title: Text(
                                task.title,
                                style: TextStyle(
                                  decoration: task.isDone
                                      ? TextDecoration.lineThrough
                                      : TextDecoration.none,
                                  color: task.isDone ? Colors.grey : null,
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete,
                                    color: Colors.red),
                                onPressed: () => deleteTask(task),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
