### 1. SQLiteってなに？（一言でいうと）
SQLiteは、一言で言うと**「ファイル1つで動く、超軽量で手軽なリレーショナルデータベース（RDB）」**です。

通常のデータベース（MySQLやPostgreSQL、Oracleなど）を使うときは、専用の「データベースサーバー」をパソコンやクラウド上に常に立ち上げておく必要があります。  
しかし、SQLiteには**専用のサーバーがありません**。データベース全体が、1つの「`.db`」のような普通のファイルとしてそのまま保存されます。
OSSとして公開されています。パブリックドメインに置かれており、商業利用・非商用利用・改変・再配布・プロプライエタリ（非公開）ソフトウェアへの組み込みなど、ほぼ無制限に利用できます。

通常はSQLite独自のバイナリ形式(B-treeページ構造)で保存されていますが、JSON形式にも対応しています。

### 2. 何で話そうと思ったか
暇つぶしにちまちま作っているアプリで使っているからですー

```mermaid
graph TD
    subgraph Frontend [フロントエンド]
        UI["Flutter App<br>(UI / 画面表示・入力)"]
    end

    subgraph Bridge [連携層]
        FFI["Dart FFI<br>(bridge.cc)"]
    end

    subgraph Backend [バックエンド]
        CPP["C++ Logic<br>(ExpenseManager.cc)"]
        SQLITE["SQLite Engine"]
    end

    subgraph Storage [永続化層]
        DB[("expenses.db<br>(ローカルDBファイル)")]
    end

    UI <-->|"関数呼び出し / データ受け渡し"| FFI
    FFI <-->|"C ABI経由でネイティブ実行"| CPP
    CPP <-->|"SQLクエリ発行 / 結果取得"| SQLITE
    SQLITE <-->|"バイナリ読み書き"| DB
```


支出/収入のデータを不揮発に保存するのによい方法だと思ったから

### 3. 最大の特徴とメリット
なぜ多くのアプリやシステムでSQLiteが選ばれているのか、主な理由は以下の4つです。

* **サーバー不要（Serverless）**
  * 常駐するサーバープログラムや面倒な初期設定（ポート番号の設定やユーザー権限管理など）が一切いりません。アプリから直接ファイルにアクセスして読み書きします。
* **ファイル1つで完結（Self-contained）**
  * データがすべて1つのファイルに収まるため、バックエンドの持ち運びや、他の環境へのコピーが驚くほど簡単です。
* **めちゃくちゃ軽い（Lightweight）**
  * ライブラリ自体が非常に小さく、メモリもほとんど食いません。
* **OSや環境を選ばない**
  * C言語で書かれており、Windows、macOS、Linuxはもちろん、スマホ（iOS/Android）、さらにはゲーム機や家電の組み込み機器まで、あらゆる場所で動きます。

### 4. 身の回りのどんなところで使われている？
「聞いたことないな？」と思うかもしれませんが、実は**世界で一番使われているデータベース**と言われています。

* **スマートフォン**：iPhoneやAndroidの中に標準で組み込まれており、アプリのデータ保存（連絡先、設定、アプリ内のデータなど）によく使われています。
* **ブラウザ**：Chrome、Firefox、SafariなどのWebブラウザが、履歴やブックマーク、クッキーの保存に使っています。
* **アプリケーション・ゲーム**：デスクトップアプリや、各種ゲームソフトのローカルデータ保存など。

### 5. 他のデータベース（MySQLなど）との違いは？
* **向いていること**
  * スマホアプリ、デスクトップアプリのローカル保存、小〜中規模のWebサイト、個人開発のサービス、テスト環境。
  * 「1つのアプリが自分の手元でデータを管理する」というシチュエーションには最強です。
* **向いていないこと**
  * 数千人〜数万人のユーザーが同時にガンガン書き込みを行うような大規模なWebサービス（アクセスが集中するとロックされて処理が追いつかなくなります）。
  * こういう場合は、クライアント・サーバー型のMySQLやPostgreSQLを使います。

### 6. C++でsqliteを使ってみる

```
#include <iostream>
#include <sqlite3.h>

int main()
{
    //xxx
    sqlite3* db = nullptr;

    // データベースを開く（存在しなければ作成）
    int rc = sqlite3_open("sample.db", &db);

    //データベースへの接続に失敗した場合のエラー処理
    if (rc != SQLITE_OK) {
        std::cerr << "DB open error: "
                  << sqlite3_errmsg(db) << std::endl;
        sqlite3_close(db);
        return 1;
    }

    std::cout << "Database opened!" << std::endl;

    // テーブルを作成(ID, item名、価格からなるテーブル)
    const char* sql =
        "CREATE TABLE IF NOT EXISTS expenses ("
        "id INTEGER PRIMARY KEY AUTOINCREMENT,"
        "item TEXT NOT NULL,"
        "price INTEGER NOT NULL"
        ");";

    //エラーメッセージを受け取るための変数
    char* error_message = nullptr;

    /*sqlite3_exec() はSQL文を実行する関数。引数は5つ(db : 操作対象のデータベース, sql : 実行するSQL文, 
    nullptr : 結果を受け取るコールバック関数（今回は使わない）, nullptr : コールバック関数に渡す追加データ, &error_message : エラー情報を受け取る)*/
    rc = sqlite3_exec(db, sql, nullptr, nullptr, &error_message);

    //テーブル作成のSQLを実行
    if (rc != SQLITE_OK) {
        std::cerr << "SQL error: "
                  << error_message << std::endl;
        sqlite3_free(error_message); //SQLの実行に失敗した場合の処理
    }

    // データ追加① : ランチのデータを追加
    sql = "INSERT INTO expenses (item, price) "
          "VALUES ('Lunch', 1000);";
    // SQL文の実行
    rc = sqlite3_exec(db, sql, nullptr, nullptr, &error_message);

    // データを追加② : ディナーのデータを追加
    sql = "INSERT INTO expenses (item, price) "
      "VALUES ('Dinner', 1500);";
    // SQL文の実行
    rc = sqlite3_exec(db, sql, nullptr, nullptr, &error_message);

    //INSERTに失敗した場合のエラー処理
    if (rc != SQLITE_OK) {
        std::cerr << "Insert error: "
                  << error_message << std::endl;
        sqlite3_free(error_message);
    }

    //データを取得するSQLを用意
    sql = "SELECT * FROM expenses;";

    //SELECTでデータを取得したら呼び出されるコールバック関数(画面にデータを表示する)
    auto callback = [](void*, int argc,
                       char** argv, char** column_name) -> int
    {
        for (int i = 0; i < argc; i++) {
            std::cout << column_name[i]
                      << ": "
                      << (argv[i] ? argv[i] : "NULL")
                      << " ";
        }

        std::cout << std::endl;
        return 0;
    };

    sqlite3_exec(db, sql, callback, nullptr, &error_message);

    // データベースを閉じる
    sqlite3_close(db);

    return 0;
}
```

### 6. ACIDの担保
#### 1. Atomicity（原子性 / A）
* **どういう意味？**：
  * 「複数の処理をまとめて1つのセットにする」特性です。途中でアプリが落ちたりエラーが起きた場合、**「すべて成功して保存されるか、さもなくば1件も変更されず最初の状態に戻る（全か無か）」**のどちらかしか起きないようにします。
* **どうやって担保している？**：
  * C++側で `BEGIN IMMEDIATE` から `COMMIT` までをトランザクションで囲むことで実現します。
  * 万が一途中でエラーが起きたら、C++のRAIIパターン（デストラクタ）によって自動で `ROLLBACK` が走り、中途半端なデータが残るのを完全に防ぎます。

#### 2. Consistency（一貫性 / C）
* **どういう意味？**：
  * 「ルール違反の変なデータが入り込まない」特性です。例えば「金額は必ず数値でマイナスは不可」「日付は必須」といったアプリのルール（制約）が常に守られます。
* **どうやって担保している？**：
  * テーブル作成時（`CREATE TABLE`）に設定した制約（`NOT NULL` や `PRIMARY KEY` など）によって強制されます。
  * もしルールに違反するデータを入れようとすると、トランザクション全体が失敗（エラー）になり、データベースが矛盾した状態になるのを防ぎます。

#### 3. Isolation（独立性・分離性 / I）
* **どういう意味？**：
  * 「同時に複数の操作（読み込みと書き込み）を行っても、お互いの邪魔をしない」特性です。画面を見ている最中に裏でデータを保存しても、データがごちゃ混ぜになりません。
* **どうやって担保している？**：
  * **WALモード（Write-Ahead Logging）**：読み込み専用の処理と、書き込み専用の処理の部屋を分けることで、お互いにブロックし合わずに並行処理を可能にします。
  * **ロック制御（`BEGIN IMMEDIATE` ＆ タイムアウト）**：書き込み同士のタイミングが被ったときは、デッドロックを防ぐために最初から予約ロックを取り、必要なら数秒間リトライ待ち（`sqlite3_busy_timeout`）をさせることで安全に順番をコントロールします。

#### 4. Durability（耐久性 / D）
* **どういう意味？**：
  * 「一度『保存した（コミットした）』データは、その後にアプリが強制終了したりスマホの電源がプツッと切れたりしても、絶対に消えずに残る」特性です。
* **どうやって担保している？**：
  * コミットが成功した時点で、変更内容が確実にストレージ（ディスクやフラッシュメモリ）のファイルに書き込まれます（SQLiteの同期メカニズム）。
  * WALモードの場合も、チェックポイントと呼ばれる仕組みで安全にメインのDBファイルにデータが反映されるため、電源断などのトラブルがあっても次回の起動時にデータが復旧・維持されます。
