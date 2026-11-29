# FFIについて学ぶ
## FFIとは
FFI（Foreign Function Interface：外部関数インターフェース）は、あるプログラミング言語から、異なるプログラミング言語で書かれたコード（関数やデータ）を直接呼び出す仕組みのこと。主に Dart、Python、Rust、Go などの高レベル言語から、C/C++ で書かれた高速な処理や既存のライブラリ（OpenCV、SQLite、各種OS機能など）を利用する際に使われる。

## FFIの特徴
- 圧倒的な処理速度  
重い計算処理（画像処理、音声解析、暗号化など）を C/C++ や Rust に任せることで、ネイティブ級のパフォーマンスを得られる

- 膨大な既存資産の再利用  
長年使われているC/C++の優秀なオープンソースライブラリを、別の言語でイチから書き直すことなくそのまま利用できる

- OS直下のローカルリソース操作  
OSのネイティブAPIやハードウェア制御など、高レベル言語からは直接触りにくい領域にアクセスできる

## FFIの仕組み
FFIは、共通のルール（C ABI） と メモリの直接参照 によって実現される。
```
[ 高レベル言語（例: Dart） ]
       │
       │ ① DynamicLibrary.open() で共有ライブラリをロード
       │ ② lookup() で関数アドレスを特定＆型をマッピング
       ▼
[ C ABI（共通のインターフェース規約） ]
       ▼
[ ネイティブ言語（例: C++ / C / Rust） ] ── ③ メモリ（Heap/Stack）上で直接実行
```
- 共有ライブラリ（.so / .dylib / .dll）  
C/C++ コードを事前コンパイル（AOT）して生成したファイル。FFIはこのライブラリを動的に読み込む

- C ABI（Application Binary Interface）  
関数の呼び出し方」「データの並び順（メモリレイアウト）」に関する低レイヤーの標準ルール。ほぼ全ての言語がC言語のABIに対応しているため、C言語の形を介して会話する

- extern "C"  
C++で書く際、コンパイラによる関数名の自動変更（マングリング）を防ぎ、C言語形式のシンボル名としてライブラリにエクスポートするためのお約束

## FFIを使う際の注意点
- 手動のメモリ管理（メモリリークに注意）  
高レベル言語（DartやPythonなど）はガベージコレクション（GC）が自動でメモリを掃除してくれますが、FFI経由でネイティブ側に確保したメモリはGCの対象外です。malloc したものは明示的に free する必要があります。

- 型のマッピングミス  
Dartの int（64bit）と C++ の int32_t（32bit）など、型のサイズ指定を誤るとメモリ破損やクラッシュの原因になります。

- 型安全性の低下  
ポインタ（メモリのアドレス）を直接扱うため、間違ったアドレスにアクセスするとプログラム全体が即座にクラッシュ（Segmentation Fault）します。

型安全 : プログラムの中で「データの種類（型）に関するエラーや不正な操作を、未然に防ぐ仕組み」のこと  
もしDart側で Int32（4バイト整数）と定義した関数に対し、C++側で int64_t（8バイト整数）の処理を書いてしまうと、型チェックが効かずにメモリが壊れるなどの問題が発生してしまう。そのため、FFIを使うときは「Dart側とC++側で指定している型やメモリサイズが完全に一致しているか」を人間がしっかり確認する必要がある。

## FFIのコード例
Native言語側
```
// native.cpp
#include <cstdint>

// C言語互換のシンボルとしてエクスポート
extern "C" {
    int32_t add_numbers(int32_t a, int32_t b) {
        return a + b;
    }
}
```
コンパイル時のコマンド
```
g++ -shared -fPIC native.cpp -o libnative.so
```
コンパイルオプション
- -shared : 実行可能ファイル（バイナリ）ではなく、他プログラムからリンク・ロードして使える共有ライブラリ（.so）を出力するためのコンパイルオプション
- -fPIC : Position Independent Code（位置独立コード）を生成します。共有ライブラリがメモリ上のどの位置に配置されても正常に実行できるようにするために必須のオプション

高レベル言語側(Dart)
```
// bin/main.dart
import 'dart:ffi';
import 'dart:io';
import 'package:path/path.dart' as p;

// 1. C言語側のシグネチャ（型定義）
typedef NativeAdd = Int32 Function(Int32 a, Int32 b);

// 2. Dart側のシグネチャ
typedef DartAdd = int Function(int a, int b);

void main() {
  // OSに応じたライブラリファイルのパスを取得
  final libraryPath = _getLibraryPath();

  // 3. 動的ライブラリのロード
  final dylib = DynamicLibrary.open(libraryPath);

  // 4. シンボル（関数名）の検索とバインド
  final DartAdd addNumbers = dylib
      .lookup<NativeFunction<NativeAdd>>('add_numbers')
      .asFunction();

  // 5. 関数の実行
  final result = addNumbers(15, 27);
  print('C++ Add Result: 15 + 27 = $result');
}

String _getLibraryPath() {
  final currentDir = Directory.current.path;
  if (Platform.isMacOS) return p.join(currentDir, 'libnative.dylib');
  if (Platform.isLinux) return p.join(currentDir, 'libnative.so');
  if (Platform.isWindows) return p.join(currentDir, 'libnative.dll');
  throw UnsupportedError('Unsupported platform');
}
```

実行時のコマンド
```
g++ -shared -fPIC native.cpp -o libnative.so
mkdir dart_ffi_sample
cd dart_ffi_sample
dart create -t console . --force
dart pub add ffi
dart run bin/main.dart
```







