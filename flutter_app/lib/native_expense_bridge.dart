// flutter（Dart）から C++ で作られた家計簿エンジン（libnative_expense.so）を dart:ffi 経由で呼び出すためのブリッジクラス（NativeExpenseBridge）

import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:ffi/ffi.dart';

// C関数シグネチャ定義
typedef _CreateNative = ffi.Pointer<ffi.Void> Function();
typedef _CreateDart = ffi.Pointer<ffi.Void> Function();

typedef _DestroyNative = ffi.Void Function(ffi.Pointer<ffi.Void>);
typedef _DestroyDart = void Function(ffi.Pointer<ffi.Void>);

typedef _AddNative =
    ffi.Int32 Function(
      ffi.Pointer<ffi.Void> mgr,
      ffi.Pointer<Utf8> date,
      ffi.Int32 amount,
      ffi.Pointer<Utf8> item,
      ffi.Int32 categoryRaw,
      ffi.Int32 taxTypeRaw,
      ffi.Int32 taxRateRaw,
      ffi.Pointer<Utf8> memo,
    );
typedef _AddDart =
    int Function(
      ffi.Pointer<ffi.Void> mgr,
      ffi.Pointer<Utf8> date,
      int amount,
      ffi.Pointer<Utf8> item,
      int categoryRaw,
      int taxTypeRaw,
      int taxRateRaw,
      ffi.Pointer<Utf8> memo,
    );

typedef _CalcIncTaxNative = ffi.Int32 Function(ffi.Int32, ffi.Int32, ffi.Int32);
typedef _CalcIncTaxDart = int Function(int, int, int);

typedef _TotalNative = ffi.Int32 Function(ffi.Pointer<ffi.Void> mgr);
typedef _TotalDart = int Function(ffi.Pointer<ffi.Void> mgr);

typedef _ListJsonNative = ffi.Pointer<Utf8> Function(ffi.Pointer<ffi.Void> mgr);
typedef _ListJsonDart = ffi.Pointer<Utf8> Function(ffi.Pointer<ffi.Void> mgr);

typedef _DeleteNative =
    ffi.Int32 Function(ffi.Pointer<ffi.Void> mgr, ffi.Int32 id);
typedef _DeleteDart = int Function(ffi.Pointer<ffi.Void> mgr, int id);

typedef _FreeStringNative = ffi.Void Function(ffi.Pointer<Utf8> ptr);
typedef _FreeStringDart = void Function(ffi.Pointer<Utf8> ptr);

typedef _MonthlyJsonNative =
    ffi.Pointer<Utf8> Function(ffi.Pointer<ffi.Void> mgr);
typedef _MonthlyJsonDart =
    ffi.Pointer<Utf8> Function(ffi.Pointer<ffi.Void> mgr);

class NativeExpenseBridge {
  late final ffi.DynamicLibrary _dylib;
  late final _CreateDart _create;
  late final _DestroyDart _destroy;
  late final _AddDart _add;
  late final _CalcIncTaxDart _calcIncTax;
  late final _TotalDart _total;
  late final _ListJsonDart _listJson;
  late final _DeleteDart _delete;
  late final _FreeStringDart _freeString;
  late final _MonthlyJsonDart _monthlyJson;

  ffi.Pointer<ffi.Void>? _handle;

  NativeExpenseBridge(String libraryPath) {
    _dylib = ffi.DynamicLibrary.open(libraryPath);
    _create = _dylib
        .lookup<ffi.NativeFunction<_CreateNative>>('c_expense_create')
        .asFunction();
    _destroy = _dylib
        .lookup<ffi.NativeFunction<_DestroyNative>>('c_expense_destroy')
        .asFunction();
    _add = _dylib
        .lookup<ffi.NativeFunction<_AddNative>>('c_expense_add')
        .asFunction();
    _calcIncTax = _dylib
        .lookup<ffi.NativeFunction<_CalcIncTaxNative>>(
          'c_get_amount_including_tax',
        )
        .asFunction();
    _total = _dylib
        .lookup<ffi.NativeFunction<_TotalNative>>('c_expense_total')
        .asFunction();
    _listJson = _dylib
        .lookup<ffi.NativeFunction<_ListJsonNative>>('c_expense_list_json')
        .asFunction();
    _delete = _dylib
        .lookup<ffi.NativeFunction<_DeleteNative>>('c_expense_delete')
        .asFunction();
    _freeString = _dylib
        .lookup<ffi.NativeFunction<_FreeStringNative>>('c_free_string')
        .asFunction();
    // コンストラクタ内の他の lookup と並べて追加
    _monthlyJson = _dylib
        .lookup<ffi.NativeFunction<_MonthlyJsonNative>>(
          'c_expense_monthly_json',
        )
        .asFunction();
  }

  void init() {
    _handle ??= _create();
  }

  int calcIncludingTax(int amount, int taxTypeRaw, int taxRateRaw) {
    return _calcIncTax(amount, taxTypeRaw, taxRateRaw);
  }

  bool addExpense({
    required String date,
    required int amount,
    required String item,
    required int categoryRaw,
    required int taxTypeRaw,
    required int taxRateRaw,
    String memo = '',
  }) {
    final handle = _handle;
    if (handle == null) return false;

    final datePtr = date.toNativeUtf8();
    final itemPtr = item.toNativeUtf8();
    final memoPtr = memo.toNativeUtf8();
    try {
      final res = _add(
        handle,
        datePtr,
        amount,
        itemPtr,
        categoryRaw,
        taxTypeRaw,
        taxRateRaw,
        memoPtr,
      );
      return res == 1;
    } finally {
      calloc.free(datePtr);
      calloc.free(itemPtr);
      calloc.free(memoPtr);
    }
  }

  int getTotalAmount() {
    final handle = _handle;
    if (handle == null || handle == ffi.nullptr) return 0;
    return _total(handle);
  }

  List<Map<String, dynamic>> getExpenses() {
    final handle = _handle;
    if (handle == null || handle == ffi.nullptr) return [];

    final ptr = _listJson(handle);
    if (ptr == ffi.nullptr) return [];

    try {
      final jsonStr = ptr.toDartString();
      final decoded = jsonDecode(jsonStr) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    } finally {
      _freeString(ptr);
    }
  }

  bool deleteExpense(int id) {
    final handle = _handle;
    if (handle == null || handle == ffi.nullptr) return false;
    return _delete(handle, id) == 1;
  }

  void dispose() {
    final handle = _handle;
    if (handle != null) {
      _destroy(handle);
      _handle = null;
    }
  }

  static String resolveDefaultLibraryPath() {
    if (Platform.isLinux) {
      final candidates = <String>[
        '${Directory.current.path}/libnative_expense.so',
        '${Directory.current.path}/../backend/build/libnative_expense.so',
      ];
      for (final p in candidates) {
        if (File(p).existsSync()) return p;
      }
      return candidates.first;
    }
    throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
  }

  List<Map<String, dynamic>> getMonthlyTotals() {
    final handle = _handle;
    if (handle == null || handle == ffi.nullptr) return [];

    final ptr = _monthlyJson(handle);
    if (ptr == ffi.nullptr) return [];

    try {
      final jsonStr = ptr.toDartString();
      final decoded = jsonDecode(jsonStr) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    } finally {
      _freeString(ptr);
    }
  }
}
