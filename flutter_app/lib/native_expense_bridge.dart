import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:ffi/ffi.dart';

// C関数シグネチャ定義
typedef _CreateNative = ffi.Pointer<ffi.Void> Function();
typedef _CreateDart = ffi.Pointer<ffi.Void> Function();

typedef _DestroyNative = ffi.Void Function(ffi.Pointer<ffi.Void>);
typedef _DestroyDart = void Function(ffi.Pointer<ffi.Void>);

typedef _AddNative = ffi.Int32 Function(
  ffi.Pointer<ffi.Void> mgr,
  ffi.Pointer<Utf8> date,
  ffi.Int32 amount,
  ffi.Pointer<Utf8> item,
  ffi.Int32 categoryRaw,
  ffi.Int32 taxTypeRaw,
  ffi.Int32 taxRateRaw,
  ffi.Pointer<Utf8> memo,
);
typedef _AddDart = int Function(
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

class NativeExpenseBridge {
  late final ffi.DynamicLibrary _dylib;
  late final _CreateDart _create;
  late final _DestroyDart _destroy;
  late final _AddDart _add;
  late final _CalcIncTaxDart _calcIncTax;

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
        .lookup<ffi.NativeFunction<_CalcIncTaxNative>>('c_get_amount_including_tax')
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
}
