#pragma once
#include <string>

// 税込みか税抜きか
enum class TaxType
{
    Included, // Included Tax
    Excluded  // Excluded Tax
};

// 消費税率
enum class TaxRate
{
    Tax8, // 税込
    Tax10 // 税抜
};

// カテゴリのenum定義
enum class Category
{
    Food = 1,           // 食費
    Entertainment,      // 娯楽・交際費
    DailyNecessities,   // 日用品費
    Transportation,     // 交通費
    Medical,            // 医療費
    Telecommunications, // 通信費
    Utilities,          // 水道光熱費
    Other               // その他
};

// 家計簿の構造体定義
struct Expense
{
    int id;            // Data ID
    std::string date;  // Date
    int amount;        // amount
    std::string item;  // 品名
    Category category; // Category
    TaxType taxtype;   // Tax rate
    TaxRate taxrate;   // 税込みか税抜きか
    std::string memo;  // Memo
};
