# ビルド時のコマンド
```
cd ~/workspace/kakeibo/backend
```

```
mkdir -p build && cd build
cmake ..
make
```

生成された共有ライブラリ（例: .so ファイル）を Flutter アプリ側へコピー
バックエンドのビルド成果物（共有ライブラリ）を、Flutter 側が参照しているパス（通常は flutter_app/linux/ やアセット内など）に配置または上書きします。

```
cd ~/workspace/kakeibo/flutter_app
flutter build linux
```
# CMakeを導入する
```
backend/
├── CMakeLists.txt
├── ExpenseManager.h
├── ExpenseManager.cc
├── bridge.cc
└── test_expense.cc  ← ここに置く
```

## gccで共有ライブラリを生成する
```
cd backend
g++ -std=c++17 -shared -fPIC ExpenseManager.cc bridge.cc -o libnative_expense.so -lsqlite3
```

## 単体テストやデバッグ用の実行ファイル (app や main) を作る
```
cd backend
g++ -std=c++17 main.cc ExpenseManager.cc -o app -lsqlite3
./app
```