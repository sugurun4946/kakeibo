#pragma once

#include <vector>
#include <iostream>
#include <sstream>
#include <fstream>
#include <sqlite3.h>
#include <functional>
#include <map>
#include <string>

#include "Expense.h"

class ExpenseManager
{
private:
    std::vector<Expense> expenses;
    sqlite3 *db = nullptr; // initialize

public:
    ~ExpenseManager(); // Destructor

    void addExpense();                                                              // 品目・価格を入力して、構造体に追加する関数
    void deleteExpense();                                                           // 入力内容を削除する関数
    std::string categoryToString(Category category);                                // カテゴリの日本語変換関数
    std::string TaxTypeToString(TaxType taxtype);                                   // 税区分の日本語変換関数
    std::string TaxRateToString(TaxRate taxrate);                                   // 税率の日本語変換関数
    void showExpenses();                                                            // 入力内容を表示する関数
    int getTotalAmount();                                                           // 入力したものの総額を表示する関数
    int getAmountIncludingTax(const Expense &expense);                              // 税込み金額の算出関数
    int getAmountExcludingTax(const Expense &expense);                              // 税抜き金額の算出関数
    bool deleteExpenseById(int id);                                                 // DBから登録したデータを削除する関数
    std::map<std::string, long long, std::greater<std::string>> getMonthlyTotals(); // 月ごとの金額集計関数
    void showMonthlyTotals();                                                       // 月ごとの集計を表示する関数

    //カテゴリ・月ごとの金額集計関数
    //カテゴリ・月ごとの金額集計の表示

    // SQLite
    void initDb();     // Initialize DB
    void loadFromDb(); // アプリ起動時にSQLiteのデータを読み込んで expenses ベクターに格納する関数（セミコロンを追加）

    // --- CSV関連の関数（不要なら削除してもOKです） ---
    void exportCsv(); // Input csv
    void loadCsv();   // Load csv

    // プログラムや FFI（bridge.cc）から直接データを扱えるようにするためのメソッド
    bool addExpenseRecord(
        const std::string &date,
        int amount,
        const std::string &item,
        Category category,
        TaxType taxtype,
        TaxRate taxrate,
        const std::string &memo);
    // クラス内の private なメンバ変数 std::vector<Expense> expenses（現在メモリに読み込まれている支出一覧）を外部へ読み取り専用で公開するゲッター
    const std::vector<Expense> &getExpenses() const { return expenses; }
};