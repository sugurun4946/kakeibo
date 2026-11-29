# CMake
CMakeはC++やFortranのプログラムでよく使用されているビルドツールの1つ

## なんでCMakeが必要なのか？
今の家計簿の構成は
```
kakeibo/backend
├── CMakeLists.txt
├── bridge.cc
├── ExpenseManager.cc
├── main.cc
├── Expense.h
├── ExpenseManager.h
└── build/
```
```
g++ -std=c++17 main.cc ExpenseManager.cc -o app -lsqlite3
```
で済むが、FFI用の共有ライブラリの生成とか、その他以下のようなことを考えると、コンパイルオプションだけでは対応しきれない、つらい
- ソースファイルが100個
- 外部ライブラリを使う
- Debug/Releaseを切り替える
- Windows/Linux/macOS対応
- 静的ライブラリ・共有ライブラリを作る
- テストを追加する
そこでCMakeを使うんだなあ


## ビルド時のコマンド
```
cmake -S . -B build
cmake --build build
```