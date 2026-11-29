import 'package:flutter/material.dart';
import 'native_expense_bridge.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kakeibo Premium',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF12141C),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF12141C),
          elevation: 0,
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

  final List<Map<String, dynamic>> _history = [
    {
      'title': 'カフェ・ランチ',
      'date': '今日',
      'amount': '¥ 1,200',
      'color': Colors.orangeAccent,
      'icon': Icons.restaurant,
    },
    {
      'title': '交通費（ICチャージ）',
      'date': '昨日',
      'amount': '¥ 3,000',
      'color': Colors.blueAccent,
      'icon': Icons.train,
    },
  ];

  @override
  void initState() {
    super.initState();
    _bridge = NativeExpenseBridge(NativeExpenseBridge.resolveDefaultLibraryPath());
    try {
      _bridge.init();
    } catch (e) {
      debugPrint('FFI init failed: $e');
    }
  }

  @override
  void dispose() {
    _bridge.dispose();
    super.dispose();
  }

  String _todayString() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  void _showInputBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E2130),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) {
        return _ExpenseInputForm(
          onSave: (price, type, rate, categoryId, categoryName, categoryIcon, categoryColor) {
            final resultAmount = _bridge.calcIncludingTax(price, type, rate);
            final saved = _bridge.addExpense(
              date: _todayString(),
              amount: price,
              item: categoryName,
              categoryRaw: categoryId,
              taxTypeRaw: type,
              taxRateRaw: rate,
              memo: '',
            );
            if (!saved) {
              debugPrint('SQLiteへの保存に失敗しました');
            }

            setState(() {
              _history.insert(0, {
                'title': categoryName,
                'date': 'たった今',
                'amount': '¥ $resultAmount',
                'color': categoryColor,
                'icon': categoryIcon,
              });
            });
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'KAKEIBO',
          style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold, fontSize: 20),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('今月の資産状況', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('総残高', style: TextStyle(color: Colors.white70, fontSize: 14)),
                  SizedBox(height: 8),
                  Text('¥ 128,450', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('最近の支出履歴', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                TextButton(
                  onPressed: _showInputBottomSheet,
                  child: const Row(
                    children: [
                      Icon(Icons.add, color: Colors.indigoAccent, size: 18),
                      SizedBox(width: 4),
                      Text('追加する', style: TextStyle(color: Colors.indigoAccent, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._history.map((item) => _buildHistoryItem(
                  item['icon'] as IconData,
                  item['title'] as String,
                  item['date'] as String,
                  item['amount'] as String,
                  item['color'] as Color,
                )),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showInputBottomSheet,
        backgroundColor: const Color(0xFF4F46E5),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildHistoryItem(IconData icon, String title, String date, String amount, Color iconBg) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2130),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBg.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconBg),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 4),
                Text(date, style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
          ),
          Text(amount, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white70)),
        ],
      ),
    );
  }
}

class _ExpenseInputForm extends StatefulWidget {
  final void Function(
    int price,
    int type,
    int rate,
    int categoryId,
    String categoryName,
    IconData categoryIcon,
    Color categoryColor,
  ) onSave;

  const _ExpenseInputForm({required this.onSave});

  @override
  State<_ExpenseInputForm> createState() => _ExpenseInputFormState();
}

class _ExpenseInputFormState extends State<_ExpenseInputForm> {
  final _priceController = TextEditingController();
  int _selectedType = 2;
  int _selectedRate = 2;

final List<Map<String, dynamic>> _categories = [
  {'id': 1, 'name': '食費', 'icon': Icons.restaurant, 'color': Colors.orangeAccent},
  {'id': 4, 'name': '交通費', 'icon': Icons.train, 'color': Colors.blueAccent},
  {'id': 8, 'name': '衣服・雑貨', 'icon': Icons.shopping_bag, 'color': Colors.purpleAccent},
  {'id': 2, 'name': '趣味・娯楽', 'icon': Icons.sports_esports, 'color': Colors.pinkAccent},
  {'id': 3, 'name': '日用品', 'icon': Icons.chair, 'color': Colors.tealAccent},
];

  int _selectedCategoryIndex = 0;

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: 24,
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('支出の記録', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          TextField(
            controller: _priceController,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              prefixText: '¥ ',
              hintText: '0',
              hintStyle: const TextStyle(color: Colors.grey),
              filled: true,
              fillColor: const Color(0xFF12141C),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.all(20),
            ),
          ),
          const SizedBox(height: 20),
          const Text('カテゴリ', style: TextStyle(color: Colors.grey, fontSize: 14)),
          const SizedBox(height: 8),
          SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = _selectedCategoryIndex == index;
                final catColor = cat['color'] as Color;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ChoiceChip(
                    avatar: Icon(cat['icon'] as IconData, color: isSelected ? Colors.white : catColor, size: 18),
                    label: Text(cat['name'] as String),
                    selected: isSelected,
                    onSelected: (bool selected) {
                      if (selected) setState(() => _selectedCategoryIndex = index);
                    },
                    selectedColor: catColor.withValues(alpha: 0.8),
                    backgroundColor: const Color(0xFF12141C),
                    labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.grey, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          const Text('税区分', style: TextStyle(color: Colors.grey, fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildChoiceChip('税込 (1)', _selectedType == 1, () => setState(() => _selectedType = 1)),
              const SizedBox(width: 12),
              _buildChoiceChip('税抜 (2)', _selectedType == 2, () => setState(() => _selectedType = 2)),
            ],
          ),
          const SizedBox(height: 20),
          const Text('税率', style: TextStyle(color: Colors.grey, fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildChoiceChip('軽税 8% (1)', _selectedRate == 1, () => setState(() => _selectedRate = 1)),
              const SizedBox(width: 12),
              _buildChoiceChip('標準 10% (2)', _selectedRate == 2, () => setState(() => _selectedRate = 2)),
            ],
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: () {
                final price = int.tryParse(_priceController.text) ?? 0;
                final selectedCat = _categories[_selectedCategoryIndex];
                widget.onSave(
                  price,
                  _selectedType,
                  _selectedRate,
                  selectedCat['id'] as int,
                  selectedCat['name'] as String,
                  selectedCat['icon'] as IconData,
                  selectedCat['color'] as Color,
                );
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('C++に計算させて保存', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChoiceChip(String label, bool isSelected, VoidCallback onSelected) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (bool selected) {
        if (selected) onSelected();
      },
      selectedColor: const Color(0xFF4F46E5),
      backgroundColor: const Color(0xFF12141C),
      labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.grey, fontWeight: FontWeight.bold),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}