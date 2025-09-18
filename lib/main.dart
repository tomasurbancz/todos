import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.database;
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: TodoList(),
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.black87,
        textTheme: TextTheme(
          bodyLarge: TextStyle(color: Colors.white, fontFamily: 'Roboto'),
          bodyMedium: TextStyle(color: Colors.white70),
        ),
      ),
    );
  }
}

class TodoList extends StatefulWidget {
  @override
  _TodoListState createState() => _TodoListState();
}

class _TodoListState extends State<TodoList> {
  final TextEditingController _controller = TextEditingController();
  List<TodoItem> _todoItems = [];

  @override
  void initState() {
    super.initState();
    _loadTodosFromDb();
  }

  Future<void> _loadTodosFromDb() async {
    List<TodoItem> todos = await DatabaseHelper.instance.getTodos();
    setState(() {
      _todoItems = todos.reversed.toList(); // zobrazujeme poslední přidané nahoře
    });
  }

  Future<void> _addTodoItem(String task) async {
    if (task.isEmpty) return;

    TodoItem newItem = TodoItem(task);
    int id = await DatabaseHelper.instance.insertTodo(newItem);
    newItem.id = id;

    setState(() {
      _todoItems.insert(0, newItem);
      _controller.clear();
    });
  }

  Future<void> _toggleTodoItem(int index) async {
    TodoItem item = _todoItems[index];
    item.isDone = !item.isDone;
    await DatabaseHelper.instance.updateTodo(item);

    setState(() {});
  }

  void _handleSubmitted(String value) {
    _addTodoItem(value);
  }

  Widget _buildItem(BuildContext context, int index) {
    final item = _todoItems[index];
    return Container(
      margin: EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      padding: EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(12.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 10.0,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: () => _toggleTodoItem(index),
            child: Text(
              item.task,
              style: TextStyle(
                color: Colors.white,
                fontSize: 18.0,
                fontWeight: FontWeight.w500,
                decoration: item.isDone ? TextDecoration.lineThrough : TextDecoration.none,
              ),
            ),
          ),
          Checkbox(
            value: item.isDone,
            onChanged: (bool? value) => _toggleTodoItem(index),
            checkColor: Colors.black,
            activeColor: Colors.greenAccent,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('To-Do List', style: TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.bold)),
        backgroundColor: Colors.black,
        elevation: 5,
        shadowColor: Colors.black54,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.only(top: 8.0),
              itemCount: _todoItems.length,
              itemBuilder: (context, index) => _buildItem(context, index),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    style: TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Přidej novou úlohu...',
                      hintStyle: TextStyle(color: Colors.white54),
                      filled: true,
                      fillColor: Colors.black45,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30.0),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.greenAccent, width: 2.0),
                        borderRadius: BorderRadius.circular(30.0),
                      ),
                    ),
                    onSubmitted: _handleSubmitted,
                  ),
                ),
                SizedBox(width: 12.0),
                GestureDetector(
                  onTap: () {
                    _addTodoItem(_controller.text);
                  },
                  child: Container(
                    padding: EdgeInsets.all(14.0),
                    decoration: BoxDecoration(
                      color: Colors.greenAccent,
                      borderRadius: BorderRadius.circular(30.0),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.greenAccent.withOpacity(0.5),
                          blurRadius: 8.0,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(Icons.add, color: Colors.black),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TodoItem {
  int? id;
  String task;
  bool isDone;

  TodoItem(this.task, {this.id, this.isDone = false});

  // Převod na map pro DB
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'task': task,
      'isDone': isDone ? 1 : 0,
    };
  }

  // Převod z map z DB
  factory TodoItem.fromMap(Map<String, dynamic> map) {
    return TodoItem(
      map['task'],
      id: map['id'],
      isDone: map['isDone'] == 1,
    );
  }
}

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();

  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('todo.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE todos(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        task TEXT NOT NULL,
        isDone INTEGER NOT NULL
      )
    ''');
  }

  Future<int> insertTodo(TodoItem todo) async {
    final db = await instance.database;
    return await db.insert('todos', todo.toMap());
  }

  Future<List<TodoItem>> getTodos() async {
    final db = await instance.database;
    final result = await db.query('todos');

    return result.map((map) => TodoItem.fromMap(map)).toList();
  }

  Future<int> updateTodo(TodoItem todo) async {
    final db = await instance.database;
    return await db.update(
      'todos',
      todo.toMap(),
      where: 'id = ?',
      whereArgs: [todo.id],
    );
  }

  Future<int> deleteTodo(int id) async {
    final db = await instance.database;
    return await db.delete(
      'todos',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}