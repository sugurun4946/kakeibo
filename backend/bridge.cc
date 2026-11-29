#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <sstream>
#include <string>
#include <vector>
#include "Expense.h"
#include "ExpenseManager.h"

namespace
{
    // Dart側からFFI経由で渡された整数 v を、C++側の列挙型 Category に安全に変換するためのヘルパー関数
    Category to_category(int v)
    {
        if (v >= static_cast<int>(Category::Food) && v <= static_cast<int>(Category::Other))
        {
            return static_cast<Category>(v);
        }
        return Category::Other;
    }

    // 0: 税込 (Included), 1: 税抜 (Excluded)
    TaxType to_tax_type(int v)
    {
        return (v == 1) ? TaxType::Excluded : TaxType::Included;
    }

    // 0: 8% (Tax8), 1: 10% (Tax10)
    TaxRate to_tax_rate(int v)
    {
        return (v == 1) ? TaxRate::Tax10 : TaxRate::Tax8;
    }

    // JSON文字列の中で壊れやすい文字（" や \ や改行など）をエスケープする
    std::string escape_json(const std::string &s)
    {
        std::ostringstream oss;
        for (unsigned char c : s)
        {
            switch (c)
            {
            case '\"':
                oss << "\\\"";
                break;
            case '\\':
                oss << "\\\\";
                break;
            case '\b':
                oss << "\\b";
                break;
            case '\f':
                oss << "\\f";
                break;
            case '\n':
                oss << "\\n";
                break;
            case '\r':
                oss << "\\r";
                break;
            case '\t':
                oss << "\\t";
                break;
            default:
                if (c < 0x20)
                {
                    oss << "\\u00";
                    const char *hex = "0123456789abcdef";
                    oss << hex[(c >> 4) & 0x0f] << hex[c & 0x0f];
                }
                else
                {
                    oss << static_cast<char>(c);
                }
            }
        }
        return oss.str();
    }

    // Dart側へ返す文字列をヒープ（malloc）に確保してコピーする（解放は c_free_string で行う）
    char *alloc_c_string(const std::string &s)
    {
        char *buf = static_cast<char *>(std::malloc(s.size() + 1));
        if (!buf)
            return nullptr;
        std::memcpy(buf, s.c_str(), s.size() + 1);
        return buf;
    }
} // namespace

extern "C"
{

    // Flutter（Dart）側からC++の ExpenseManager を使い始めるための「初期化＋インスタンス生成」用の入口関数
    __attribute__((visibility("default")))
    ExpenseManager *
    c_expense_create()
    {
        auto *mgr = new ExpenseManager();
        mgr->initDb();
        mgr->loadFromDb();
        return mgr;
    }

    // 使っていたヒープメモリやDB接続などのリソースを解放するための終了処理用関数
    __attribute__((visibility("default"))) void c_expense_destroy(ExpenseManager *mgr)
    {
        delete mgr;
    }

    // Flutter（Dart）側から渡された支出1件分のデータをC++の ExpenseManager に渡し、SQLiteデータベースへ保存（追加）するための関数
    __attribute__((visibility("default")))
    int32_t
    c_expense_add(
        ExpenseManager *mgr,
        const char *date,
        int32_t amount,
        const char *item,
        int32_t category_raw,
        int32_t tax_type_raw,
        int32_t tax_rate_raw,
        const char *memo)
    {
        if (!mgr)
            return 0;
        return mgr->addExpenseRecord(
                   date ? date : "",
                   amount,
                   item ? item : "",
                   to_category(category_raw),
                   to_tax_type(tax_type_raw),
                   to_tax_rate(tax_rate_raw),
                   memo ? memo : "")
                   ? 1
                   : 0;
    }

    // Flutter（Dart）側から渡された「金額・税区分・税率」をもとに、C++側の計算ロジックを使って税込・対象金額を計算して返す関数
    __attribute__((visibility("default")))
    int32_t
    c_get_amount_including_tax(int32_t amount, int32_t tax_type_raw, int32_t tax_rate_raw)
    {
        ExpenseManager mgr;
        Expense exp{};
        exp.amount = amount;
        exp.taxtype = to_tax_type(tax_type_raw);
        exp.taxrate = to_tax_rate(tax_rate_raw);
        return mgr.getAmountIncludingTax(exp);
    }

    // 現在の支出一覧の合計金額（税込・対象額ベース）を返す関数
    __attribute__((visibility("default")))
    int32_t
    c_expense_total(ExpenseManager *mgr)
    {
        if (!mgr)
            return 0;
        int32_t total = 0;
        for (const auto &exp : mgr->getExpenses())
        {
            total += mgr->getAmountIncludingTax(exp);
        }
        return total;
    }

    // 現在の支出履歴一覧をJSON文字列として返す関数（使い終わったら必ず c_free_string で解放する）
    __attribute__((visibility("default"))) char *c_expense_list_json(ExpenseManager *mgr)
    {
        if (!mgr)
        {
            return alloc_c_string("[]");
        }

        const auto &list = mgr->getExpenses();
        std::ostringstream oss;
        oss << "[";
        for (size_t i = 0; i < list.size(); ++i)
        {
            const auto &e = list[i];
            if (i > 0)
                oss << ",";
            oss << "{"
                << "\"id\":" << e.id << ","
                << "\"date\":\"" << escape_json(e.date) << "\","
                << "\"amount\":" << e.amount << ","
                << "\"includingTax\":" << mgr->getAmountIncludingTax(e) << ","
                << "\"item\":\"" << escape_json(e.item) << "\","
                << "\"category\":" << static_cast<int>(e.category) << ","
                << "\"taxType\":" << static_cast<int>(e.taxtype) << ","
                << "\"taxRate\":" << static_cast<int>(e.taxrate) << ","
                << "\"memo\":\"" << escape_json(e.memo) << "\""
                << "}";
        }
        oss << "]";
        return alloc_c_string(oss.str());
    }

    // 指定した id の支出データをSQLiteとメモリ上の履歴から削除する（成功: 1 / 失敗: 0）
    __attribute__((visibility("default")))
    int32_t
    c_expense_delete(ExpenseManager *mgr, int32_t id)
    {
        if (!mgr)
            return 0;
        return mgr->deleteExpenseById(id) ? 1 : 0;
    }

    // c_expense_list_json や c_expense_monthly_json で確保した文字列メモリを解放する関数
    __attribute__((visibility("default"))) void c_free_string(char *ptr)
    {
        std::free(ptr);
    }

    // 月ごとの合計金額をJSON文字列として返す関数（使い終わったら必ず c_free_string で解放する）
    __attribute__((visibility("default"))) char *c_expense_monthly_json(ExpenseManager *mgr)
    {
        if (!mgr)
        {
            return alloc_c_string("[]");
        }

        const auto totals = mgr->getMonthlyTotals();
        std::ostringstream oss;
        oss << "[";
        bool first = true;
        for (const auto &[ym, sum] : totals)
        {
            if (!first)
                oss << ",";
            first = false;
            oss << "{\"month\":\"" << escape_json(ym) << "\",\"total\":" << sum << "}";
        }
        oss << "]";
        return alloc_c_string(oss.str());
    }

} // extern "C"