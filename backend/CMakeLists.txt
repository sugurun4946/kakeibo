# 
cmake_minimum_required(VERSION 3.14)
project(kakeibo_backend)

# C++ の標準を 17 に設定
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# 共有ライブラリ（libnative_expense.so）のターゲットを作成
# ※ソースファイルに ExpenseManager.cc と bridge.cc を含めます
add_library(native_expense SHARED
    ExpenseManager.cc
    bridge.cc
)

# SQLite3 ライブラリのリンク
# Linux環境で pkg-config や標準パスから sqlite3 を探してリンクします
find_package(SQLite3 REQUIRED)
target_link_libraries(native_expense PRIVATE SQLite::SQLite3)
