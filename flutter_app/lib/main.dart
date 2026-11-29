import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'native_expense_bridge.dart';

void main() {
  runApp(const ExpenseApp());
}

class ExpenseApp extends StatelessWidget {
  const ExpenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '家計簿 (C++ FFI)',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF12141C),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigoAccent,
          brightness: Brightness.dark,
        ),
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final NativeExpenseBridge _bridge;

  // C++側の enum 定義に合わせて調整してください
  static const Map<int, String> _categories = {
    1: '食費',
    2: '娯楽・交際費',
    3: '日用品費',
    4: '交通費',
    5: '医療費',
    6: '通信費',
    7: '水道光熱費',
    8: 'その他',
  };

  static const Map<int, String> _taxTypes = {0: '税込', 1: '税抜'};

  static const Map<int, String> _taxRates = {0: '8%', 1: '10%'};

  int _currentTab = 0; // 0: 履歴・入力, 1: 月別集計
  late String _selectedMonth;

  // 初期値も有効なキーに合わせる
  int _categoryRaw = 1; // 1: 食費
  int _taxTypeRaw = 0; // 0: 税込
  int _taxRateRaw = 1; // 1: 10%

  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _monthlyTotals = [];

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _itemController = TextEditingController(
    text: '昼食',
  );
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _memoController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _bridge = NativeExpenseBridge(
      NativeExpenseBridge.resolveDefaultLibraryPath(),
    );
    _bridge.init();

    final now = DateTime.now();
    _selectedMonth = _formatMonth(now);
    _dateController.text = _formatDate(now);
    _refreshFromDb();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _itemController.dispose();
    _dateController.dispose();
    _memoController.dispose();
    _bridge.dispose();
    super.dispose();
  }

  String _formatMonth(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    return '${dt.year}-$m';
  }

  String _formatDate(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  String _formatYen(int value) {
    final sign = value < 0 ? '-' : '';
    final digits = value.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(digits[i]);
    }
    return '$sign¥${buf.toString()}';
  }

  int get _previewIncludingTax {
    final amount = int.tryParse(_amountController.text.trim()) ?? 0;
    if (amount <= 0) return 0;
    return _bridge.calcIncludingTax(amount, _taxTypeRaw, _taxRateRaw);
  }

  void _refreshFromDb() {
    final expenses = _bridge.getExpenses();
    final monthly = _bridge.getMonthlyTotals();
    setState(() {
      _history = expenses;
      _monthlyTotals = monthly;
    });
  }

  void _addExpense() {
    final amount = int.tryParse(_amountController.text.trim());
    final item = _itemController.text.trim();
    final date = _dateController.text.trim();
    final memo = _memoController.text.trim();

    if (amount == null || amount <= 0 || item.isEmpty || date.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('金額・品目・日付を正しく入力してください')));
      return;
    }

    final ok = _bridge.addExpense(
      date: date,
      amount: amount,
      item: item,
      categoryRaw: _categoryRaw,
      taxTypeRaw: _taxTypeRaw,
      taxRateRaw: _taxRateRaw,
      memo: memo,
    );

    if (ok) {
      _amountController.clear();
      _memoController.clear();
      if (date.length >= 7) {
        _selectedMonth = date.substring(0, 7);
      }
      _refreshFromDb();
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('支出の追加に失敗しました')));
    }
  }

  void _deleteExpense(int id) {
    final ok = _bridge.deleteExpense(id);
    if (ok) {
      _refreshFromDb();
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('削除に失敗しました')));
    }
  }

  List<String> get _monthOptions {
    final set = <String>{
      _selectedMonth,
      for (final item in _monthlyTotals)
        if ((item['month'] as String?) != null) item['month'] as String,
    };
    final list = set.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  List<Map<String, dynamic>> get _filteredHistory {
    return _history
        .where(
          (row) => ((row['date'] as String?) ?? '').startsWith(_selectedMonth),
        )
        .toList()
        .reversed
        .toList();
  }

  int get _selectedMonthTotal {
    for (final item in _monthlyTotals) {
      if (item['month'] == _selectedMonth) {
        final raw = item['total'];
        if (raw is int) return raw;
        if (raw is num) return raw.toInt();
      }
    }
    return 0;
  }

  String _resolveCategoryLabel(dynamic rawCategory) {
    if (rawCategory is String && rawCategory.isNotEmpty) return rawCategory;
    if (rawCategory is int) return _categories[rawCategory] ?? 'その他';
    return 'その他';
  }

  Widget _buildMonthDropdown() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('表示対象月', style: TextStyle(color: Colors.grey)),
        DropdownButton<String>(
          value: _selectedMonth,
          dropdownColor: const Color(0xFF1E2130),
          items: _monthOptions
              .map((m) => DropdownMenuItem(value: m, child: Text(m)))
              .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _selectedMonth = value);
            }
          },
        ),
      ],
    );
  }

  Widget _buildHistoryTab() {
    final filtered = _filteredHistory;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildMonthDropdown(),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFF1E2130),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$_selectedMonth の合計',
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatYen(_selectedMonthTotal),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: '金額 (円)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _itemController,
                  decoration: const InputDecoration(
                    labelText: '品目',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _dateController,
                  decoration: const InputDecoration(
                    labelText: '日付 (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _categoryRaw,
                  decoration: const InputDecoration(
                    labelText: 'カテゴリ',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: _categories.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _categoryRaw = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _taxTypeRaw,
                  decoration: const InputDecoration(
                    labelText: '税区分',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: _taxTypes.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _taxTypeRaw = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _taxRateRaw,
                  decoration: const InputDecoration(
                    labelText: '税率',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: _taxRates.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _taxRateRaw = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(onPressed: _addExpense, child: const Text('追加')),
            ],
          ),
          if (_previewIncludingTax > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '税込換算額: ${_formatYen(_previewIncludingTax)}',
                style: const TextStyle(
                  color: Colors.indigoAccent,
                  fontSize: 13,
                ),
              ),
            ),
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('この月の支出データはありません'))
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final row = filtered[index];
                      final id = (row['id'] as int?) ?? 0;
                      final item = (row['item'] as String?) ?? '';
                      final categoryLabel = _resolveCategoryLabel(
                        row['category'],
                      );
                      final date = (row['date'] as String?) ?? '';
                      final incTax =
                          (row['includingTax'] as int?) ??
                          ((row['amount'] as int?) ?? 0);

                      return Card(
                        color: const Color(0xFF1E2130),
                        child: ListTile(
                          title: Text(
                            '[$categoryLabel] $item  ${_formatYen(incTax)}',
                          ),
                          subtitle: Text('$date  (ID: $id)'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: id > 0 ? () => _deleteExpense(id) : null,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlySummaryTab() {
    if (_monthlyTotals.isEmpty) {
      return const Center(child: Text('月別集計データがありません'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _monthlyTotals.length,
      itemBuilder: (context, index) {
        final item = _monthlyTotals[index];
        final month = (item['month'] as String?) ?? '';
        final rawTotal = item['total'];
        final total = rawTotal is int
            ? rawTotal
            : ((rawTotal as num?)?.toInt() ?? 0);
        final isSelected = month == _selectedMonth;

        return Card(
          color: isSelected ? const Color(0xFF282E4A) : const Color(0xFF1E2130),
          child: ListTile(
            title: Text(
              month,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            trailing: Text(
              _formatYen(total),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            onTap: () {
              setState(() {
                _selectedMonth = month;
                _currentTab = 0;
              });
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _currentTab == 0 ? '家計簿 - 履歴 ($_selectedMonth)' : '家計簿 - 月別集計',
        ),
      ),
      body: _currentTab == 0 ? _buildHistoryTab() : _buildMonthlySummaryTab(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTab,
        onTap: (index) => setState(() => _currentTab = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.receipt_long), label: '履歴'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: '月別集計'),
        ],
      ),
    );
  }
}
