import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CountdownEvent {
  final String id;
  final String name;
  final DateTime date;
  final String type; // 'anniversary', 'birthday', 'holiday', 'exam', 'custom'
  final int color;

  CountdownEvent({required this.id, required this.name, required this.date, required this.type, required this.color});

  int get daysUntil {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var target = DateTime(date.year, date.month, date.day);
    // If the date has passed this year, use next year (for recurring events)
    if (target.isBefore(today) && type != 'once') {
      target = DateTime(now.year + 1, date.month, date.day);
    }
    return target.difference(today).inDays;
  }

  int get daysPassed {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    return today.difference(target).inDays;
  }

  String get daysLabel {
    final d = daysUntil;
    if (d == 0) return '今天';
    if (d > 0) return '还有 $d 天';
    return '已过 ${-d} 天';
  }

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'type': type, 'color': color,
    'date': date.toIso8601String(),
  };

  factory CountdownEvent.fromJson(Map<String, dynamic> json) => CountdownEvent(
    id: json['id'], name: json['name'], type: json['type'] ?? 'custom',
    color: json['color'] ?? 0xFF5C6BC0,
    date: DateTime.parse(json['date']),
  );
}

class EventStorage {
  static const _key = 'events';
  static Future<List<CountdownEvent>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getStringList(_key) ?? [];
    return data.map((s) => CountdownEvent.fromJson(json.decode(s))).toList();
  }
  static Future<void> save(List<CountdownEvent> events) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, events.map((e) => json.encode(e.toJson())).toList());
  }
}

final typeConfig = {
  'anniversary': {'icon': Icons.favorite, 'label': '纪念日'},
  'birthday': {'icon': Icons.cake, 'label': '生日'},
  'holiday': {'icon': Icons.flight, 'label': '旅行'},
  'exam': {'icon': Icons.school, 'label': '考试'},
  'custom': {'icon': Icons.flag, 'label': '其他'},
};

final eventColors = [0xFFE91E63, 0xFF2196F3, 0xFF4CAF50, 0xFFFF9800, 0xFF9C27B0, 0xFF00BCD4, 0xFFFF5722, 0xFF5C6BC0];

void main() => runApp(const CountdownApp());

class CountdownApp extends StatelessWidget {
  const CountdownApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '倒数日', debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF5C6BC0), brightness: Brightness.light, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<CountdownEvent> _events = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final events = await EventStorage.load();
    events.sort((a, b) => a.daysUntil.compareTo(b.daysUntil));
    if (mounted) setState(() => _events = events);
  }

  Future<void> _delete(String id) async {
    _events.removeWhere((e) => e.id == id);
    await EventStorage.save(_events);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('倒数日'), backgroundColor: Theme.of(context).colorScheme.primaryContainer),
      body: _events.isEmpty
          ? const Center(child: Text('还没有倒数事件，点击右下角添加'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _events.length,
              itemBuilder: (_, i) {
                final e = _events[i];
                final days = e.daysUntil;
                final isToday = days == 0;
                final config = typeConfig[e.type] ?? typeConfig['custom']!;
                final color = Color(e.color);
                return Dismissible(
                  key: Key(e.id),
                  direction: DismissDirection.endToStart,
                  onDismissed: (_) => _delete(e.id),
                  background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), color: Colors.red, child: const Icon(Icons.delete, color: Colors.white)),
                  child: Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: InkWell(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditEventScreen(event: e))).then((_) => _load()),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 64, height: 64,
                              decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(16)),
                              child: Icon(config['icon'] as IconData, color: color, size: 30),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Text(e.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                                    const SizedBox(width: 6),
                                    Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)), child: Text(config['label'] as String, style: TextStyle(fontSize: 10, color: color))),
                                  ]),
                                  const SizedBox(height: 4),
                                  Text('${e.date.year}年${e.date.month}月${e.date.day}日', style: const TextStyle(fontSize: 13, color: Colors.grey)),
                                  const SizedBox(height: 6),
                                  LinearProgressIndicator(value: _progress(e), backgroundColor: color.withValues(alpha: 0.1), color: isToday ? Colors.orange : color),
                                ],
                              ),
                            ),
                            Column(
                              children: [
                                Text('$days', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: isToday ? Colors.orange : (days < 0 ? Colors.red : color))),
                                Text(days == 0 ? '今天' : '天', style: TextStyle(fontSize: 14, color: isToday ? Colors.orange : Colors.grey)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditEventScreen())).then((_) => _load()),
        child: const Icon(Icons.add),
      ),
    );
  }

  double _progress(CountdownEvent e) {
    if (e.type == 'once') return e.daysPassed > 365 ? 1.0 : 0.5;
    final total = e.daysPassed + e.daysUntil.abs();
    if (total == 0) return 0;
    return (e.daysPassed / total).clamp(0.0, 1.0);
  }
}

class EditEventScreen extends StatefulWidget {
  final CountdownEvent? event;
  const EditEventScreen({super.key, this.event});

  @override
  State<EditEventScreen> createState() => _EditEventScreenState();
}

class _EditEventScreenState extends State<EditEventScreen> {
  final _nameController = TextEditingController();
  String _type = 'anniversary';
  int _color = eventColors.first;
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.event != null) {
      _nameController.text = widget.event!.name;
      _type = widget.event!.type;
      _color = widget.event!.color;
      _date = widget.event!.date;
    }
  }

  @override
  void dispose() { _nameController.dispose(); super.dispose(); }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请输入事件名称'))); return; }
    final event = CountdownEvent(
      id: widget.event?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: name, type: _type, color: _color, date: _date,
    );
    final events = await EventStorage.load();
    final idx = events.indexWhere((e) => e.id == event.id);
    if (idx >= 0) { events[idx] = event; } else { events.add(event); }
    await EventStorage.save(events);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(1900), lastDate: DateTime(2100));
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final color = Color(_color);
    return Scaffold(
      appBar: AppBar(title: Text(widget.event == null ? '新建事件' : '编辑事件')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: _nameController, decoration: const InputDecoration(labelText: '事件名称', border: OutlineInputBorder()), autofocus: true),
            const SizedBox(height: 16),
            const Text('事件类型', style: TextStyle(fontSize: 14, color: Colors.grey)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8,
              children: typeConfig.entries.map((e) => ChoiceChip(
                label: Row(mainAxisSize: MainAxisSize.min, children: [Icon(e.value['icon'] as IconData, size: 18, color: _type == e.key ? Colors.white : color), const SizedBox(width: 4), Text(e.value['label'] as String)]),
                selected: _type == e.key,
                onSelected: (_) => setState(() => _type = e.key),
              )).toList(),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.calendar_today), title: Text('${_date.year}年${_date.month}月${_date.day}日'),
              trailing: const Icon(Icons.chevron_right), onTap: _pickDate,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8,
              children: eventColors.map((c) => GestureDetector(
                onTap: () => setState(() => _color = c),
                child: Container(width: 36, height: 36, decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: _color == c ? Border.all(color: Colors.black, width: 3) : null)),
              )).toList(),
            ),
            const SizedBox(height: 32),
            SizedBox(width: double.infinity, height: 48, child: FilledButton(onPressed: _save, child: const Text('保存'))),
          ],
        ),
      ),
    );
  }
}
