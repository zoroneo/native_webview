import 'package:flutter/material.dart';
import 'services/customer_display_service.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Customer Display Demo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const CustomerDisplayControlScreen(),
    );
  }
}

class CustomerDisplayControlScreen extends StatefulWidget {
  const CustomerDisplayControlScreen({super.key});

  @override
  State<CustomerDisplayControlScreen> createState() =>
      _CustomerDisplayControlScreenState();
}

class _CustomerDisplayControlScreenState
    extends State<CustomerDisplayControlScreen> {
  final _displayService = CustomerDisplayService();
  bool _isOpen = false;
  double _currentTotal = 0.0;
  String _statusMessage = 'Sẵn sàng';

  // HTML template cho customer display
  static const String _htmlTemplate = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    * {
      margin: 0;
      padding: 0;
      box-sizing: border-box;
    }
    
    body {
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
      color: white;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      height: 100vh;
      overflow: hidden;
    }
    
    .container {
      text-align: center;
      padding: 40px;
      animation: fadeIn 0.5s ease-in;
    }
    
    .store-name {
      font-size: 3vw;
      font-weight: 300;
      opacity: 0.9;
      margin-bottom: 20px;
      letter-spacing: 2px;
    }
    
    .label {
      font-size: 2vw;
      font-weight: 400;
      opacity: 0.8;
      margin-bottom: 10px;
    }
    
    .total {
      font-size: 12vw;
      font-weight: bold;
      margin: 30px 0;
      text-shadow: 0 4px 8px rgba(0, 0, 0, 0.2);
      transition: all 0.3s ease;
    }
    
    .total.updated {
      transform: scale(1.1);
    }
    
    .thank-you {
      font-size: 2.5vw;
      font-weight: 300;
      opacity: 0.9;
      margin-top: 20px;
    }
    
    .items-list {
      max-width: 600px;
      margin: 20px auto;
      padding: 20px;
      background: rgba(255, 255, 255, 0.1);
      border-radius: 12px;
      backdrop-filter: blur(10px);
    }
    
    .item {
      display: flex;
      justify-content: space-between;
      padding: 10px 0;
      border-bottom: 1px solid rgba(255, 255, 255, 0.2);
      font-size: 1.5vw;
    }
    
    .item:last-child {
      border-bottom: none;
    }
    
    @keyframes fadeIn {
      from {
        opacity: 0;
        transform: translateY(20px);
      }
      to {
        opacity: 1;
        transform: translateY(0);
      }
    }
  </style>
</head>
<body>
  <div class="container">
    <div class="store-name">HỆ THỐNG POS</div>
    <div class="label">Tổng Thanh Toán</div>
    <div class="total" id="total">0₫</div>
    <div class="items-list" id="items-list" style="display: none;"></div>
    <div class="thank-you">Cảm ơn quý khách!</div>
  </div>
  
  <script>
    function updateTotal(amount) {
      const totalElement = document.getElementById('total');
      totalElement.textContent = new Intl.NumberFormat('vi-VN', {
        style: 'currency',
        currency: 'VND'
      }).format(amount);
      totalElement.classList.add('updated');
      setTimeout(() => {
        totalElement.classList.remove('updated');
      }, 300);
    }
    
    function updateItems(items) {
      const itemsList = document.getElementById('items-list');
      if (items && items.length > 0) {
        itemsList.style.display = 'block';
        itemsList.innerHTML = items.map(item => 
          '<div class="item">' +
            '<span>' + item.name + '</span>' +
            '<span>' + new Intl.NumberFormat('vi-VN', {
              style: 'currency',
              currency: 'VND'
            }).format(item.price) + '</span>' +
          '</div>'
        ).join('');
      } else {
        itemsList.style.display = 'none';
      }
    }
    
    function updateDisplay(data) {
      if (data.total !== undefined) {
        updateTotal(data.total);
      }
      if (data.items !== undefined) {
        updateItems(data.items);
      }
    }
    
    console.log('Customer display ready');
  </script>
</body>
</html>
''';

  @override
  void initState() {
    super.initState();
    _checkDisplayStatus();
  }

  Future<void> _checkDisplayStatus() async {
    try {
      final isOpen = await _displayService.isOpen();
      setState(() {
        _isOpen = isOpen;
        _statusMessage = isOpen ? 'Màn hình đang mở' : 'Màn hình đã đóng';
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Lỗi kiểm tra trạng thái: $e';
      });
    }
  }

  Future<void> _openDisplay() async {
    try {
      setState(() {
        _statusMessage = 'Đang mở màn hình...';
      });

      await _displayService.openDisplay(_htmlTemplate);

      setState(() {
        _isOpen = true;
        _statusMessage = 'Đã mở màn hình trên monitor phụ';
      });

      // Cập nhật tổng tiền ban đầu
      await _updateTotal(_currentTotal);
    } catch (e) {
      setState(() {
        _statusMessage = 'Lỗi mở màn hình: $e';
      });
    }
  }

  Future<void> _closeDisplay() async {
    try {
      setState(() {
        _statusMessage = 'Đang đóng màn hình...';
      });

      await _displayService.closeDisplay();

      setState(() {
        _isOpen = false;
        _statusMessage = 'Đã đóng màn hình';
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Lỗi đóng màn hình: $e';
      });
    }
  }

  Future<void> _reloadDisplay() async {
    try {
      setState(() {
        _statusMessage = 'Đang tải lại màn hình...';
      });

      await _displayService.reload();

      setState(() {
        _statusMessage = 'Đã tải lại màn hình';
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Lỗi tải lại: $e';
      });
    }
  }

  Future<void> _updateTotal(double amount) async {
    try {
      setState(() {
        _currentTotal = amount;
      });

      if (_isOpen) {
        await _displayService.evaluateJavaScript('updateTotal($_currentTotal)');
        setState(() {
          _statusMessage = 'Đã cập nhật: ${_formatCurrency(_currentTotal)}';
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = 'Lỗi cập nhật: $e';
      });
    }
  }

  Future<void> _updateWithItems() async {
    try {
      final items = [
        {'name': 'Cà phê', 'price': 45000},
        {'name': 'Bánh mì', 'price': 25000},
        {'name': 'Nước cam', 'price': 35000},
      ];

      final total = items.fold<double>(
        0.0,
        (sum, item) => sum + (item['price'] as int).toDouble(),
      );

      setState(() {
        _currentTotal = total;
      });

      if (_isOpen) {
        final itemsJson = items
            .map(
                (item) => '{"name":"${item['name']}","price":${item['price']}}')
            .join(',');

        await _displayService.evaluateJavaScript('''
          updateDisplay({
            items: [$itemsJson],
            total: $total
          });
        ''');

        setState(() {
          _statusMessage = 'Đã cập nhật danh sách sản phẩm';
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = 'Lỗi cập nhật sản phẩm: $e';
      });
    }
  }

  String _formatCurrency(double amount) {
    return '${amount.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        )}₫';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Điều khiển màn hình khách hàng'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Trạng thái
              Card(
                color: _isOpen ? Colors.green.shade50 : Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isOpen ? Icons.check_circle : Icons.cancel,
                        color: _isOpen ? Colors.green : Colors.red,
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          _statusMessage,
                          style: TextStyle(
                            color: _isOpen
                                ? Colors.green.shade900
                                : Colors.red.shade900,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Nút điều khiển
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _isOpen ? null : _openDisplay,
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Mở màn hình'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isOpen ? _closeDisplay : null,
                    icon: const Icon(Icons.close),
                    label: const Text('Đóng màn hình'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade400,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isOpen ? _reloadDisplay : null,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tải lại'),
                  ),
                ],
              ),

              const SizedBox(height: 32),
              const Divider(),
              const SizedBox(height: 16),

              // Điều khiển tổng tiền
              Text(
                'Tổng tiền: ${_formatCurrency(_currentTotal)}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),

              const SizedBox(height: 16),

              Slider(
                value: _currentTotal,
                min: 0,
                max: 1000000,
                divisions: 100,
                label: _formatCurrency(_currentTotal),
                onChanged: (value) {
                  _updateTotal(value);
                },
              ),

              const SizedBox(height: 16),

              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isOpen ? () => _updateTotal(50000) : null,
                    icon: const Icon(Icons.add),
                    label: const Text('50.000₫'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isOpen ? () => _updateTotal(100000) : null,
                    icon: const Icon(Icons.add),
                    label: const Text('100.000₫'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isOpen ? () => _updateTotal(250000) : null,
                    icon: const Icon(Icons.add),
                    label: const Text('250.000₫'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isOpen ? _updateWithItems : null,
                    icon: const Icon(Icons.list),
                    label: const Text('Hiển thị sản phẩm'),
                  ),
                ],
              ),

              const SizedBox(height: 32),

              // Hướng dẫn
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hướng dẫn sử dụng',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '1. Nhấn "Mở màn hình" để hiển thị cửa sổ khách hàng\n'
                        '2. Cửa sổ sẽ xuất hiện trên màn hình thứ hai (nếu có)\n'
                        '3. Dùng thanh trượt hoặc nút để cập nhật tổng tiền\n'
                        '4. Nhấn "Hiển thị sản phẩm" để xem danh sách mẫu\n'
                        '5. Nhấn "Đóng màn hình" khi hoàn tất',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
