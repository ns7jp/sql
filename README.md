# SQL学習ポートフォリオ

MySQL 8.0で、自動車保証サービスの仕様変更を設計し、SQLに実装して、テストで支払額まで確かめる学習リポジトリです。SQLを初めて学ぶ方向けに、ネットショップを題材にした基礎演習も収録しています。

## 自動車保証サービスの改定

**3月31日に契約し、改定当日の4月1日に修理した場合、いくら支払うか。** 架空の修理請求1001は費用12万円に対し、契約時の旧規定が適用されて支払額は10万円になります。この判断を、規定の有効期間、契約日、修理日、走行距離からSQLで再現します。

| 見たいもの | 入口 |
|---|---|
| 要件、テーブル設計、判定順と実行方法 | [自動車保証のケーススタディ](portfolio/auto-warranty/README.md) |
| 改定日で旧規定を終了し、新規定を登録する手順 | [改定適用SQL](portfolio/auto-warranty/02b_apply_revision.sql) |
| 請求ごとの判定から改定の影響試算までの5問 | [演習・結果の読み方](portfolio/auto-warranty/exercises.md) |
| 境界日・距離上限・適用規定の重複を検査するSQL | [受入テスト](portfolio/auto-warranty/05_verify.sql) |

DockerとBashが使える環境で、リポジトリのルートから次の1行で帳票とテスト結果を再現できます。

```bash
bash portfolio/auto-warranty/run.sh
```

## SQL基礎演習案件パック

SQLを初めて学ぶ人向けに作成した、**SQLの基礎を体系的に学べる演習パック**です。
架空のネットショップ運営会社のデータベースを題材に、`SELECT`の基本から、集計・結合・サブクエリ・
トランザクション・ビュー/インデックス/ウィンドウ関数まで、初心者が一人でも理解して進められるよう、
問題・ヒント・模範解答・解説をすべてセットにして構成しています。

### 基礎演習で示したいこと

社内ヘルプデスク・ITサポートでも、問い合わせ件数の集計や、利用者・機器の台帳から条件に合う行を探すといった場面で、データを正しく取り出す力が役立ちます。
そのため、このポートフォリオでは単なるSQL問題集ではなく、以下の3点をあわせて示しています。

- **SQLの体系的な理解**：基本文法から実務でよく使う応用（VIEW・INDEX・ウィンドウ関数）まで、
  段階を踏んで学べる構成にしていること
- **サーバー構築の実践**：Docker Composeで実際にMySQLサーバーを構築・起動し、
  手を動かして検証していること
- **わかりやすいドキュメント作成力**：初心者が迷わないよう、環境構築からER図、
  用語の早見表までドキュメントを整備していること

### 使用技術

| 分類 | 使用技術 |
|---|---|
| データベース | MySQL 8.0 |
| サーバー構築 | Docker / Docker Compose |
| ドキュメント | Markdown / Mermaid（ER図） |

### 基礎演習のクイックスタート

```bash
git clone https://github.com/ns7jp/sql.git
cd sql/docker
docker compose up -d
docker compose exec mysql mysql -u sql_user -psql_pass sql_exercise
```

詳しい手順・トラブルシューティングは [docs/00_setup.md](docs/00_setup.md) を参照してください。

## リポジトリ構成

```text
sql/
├── README.md                    … このファイル
├── portfolio/auto-warranty/     … 自動車保証改定の設計・実装・テストと演習
├── docs/                        … ドキュメント
│   ├── 00_setup.md              … 環境構築ガイド（Docker Composeでの起動手順）
│   ├── 01_schema.md             … テーブル構造の解説とER図
│   ├── 02_how_to_use.md         … 演習の進め方・学習のコツ
│   └── 03_sql_cheatsheet.md     … SQL早見表（チートシート）
├── db/                          … データベース定義
│   ├── schema.sql                … テーブル定義（DDL）
│   └── seed_data.sql             … サンプルデータ（DML）
├── docker/
│   └── docker-compose.yml       … MySQLサーバー起動用の構成ファイル
└── exercises/                   … 演習問題（問題・ヒント・模範解答・解説）
    ├── level1_select_basics.md      … レベル1: SELECTの基本
    ├── level2_aggregate_groupby.md  … レベル2: 集計とグループ化
    ├── level3_join.md               … レベル3: テーブルの結合（JOIN）
    ├── level4_subquery.md           … レベル4: サブクエリ
    ├── level5_dml_transaction.md    … レベル5: データ操作とトランザクション
    └── level6_advanced.md           … レベル6: 実務でよく使う応用
```

## 学習の進め方

1. [docs/00_setup.md](docs/00_setup.md) の手順でMySQLサーバーを起動する
2. [docs/01_schema.md](docs/01_schema.md) でテーブル構造（ER図）を把握する
3. [docs/02_how_to_use.md](docs/02_how_to_use.md) を読み、演習の取り組み方を確認する
4. `exercises/level1_select_basics.md` から順番に演習を進める
5. 詰まったら [docs/03_sql_cheatsheet.md](docs/03_sql_cheatsheet.md) を見返す

各問題は、ヒントと模範解答を折りたたみ（`<details>`）で隠してあります。
まず自分で考えてSQLを書いてみてから答え合わせをする、という流れで進めてください。

## お題のデータベースについて

架空のネットショップ運営会社「サンプル商事」の社内データと受注データを題材にしています。

- 部署（departments）／社員（employees）
- 商品カテゴリ（categories）／商品（products）
- 顧客（customers）／注文（orders）／注文明細（order_items）

の7テーブルで構成されています。詳細は [docs/01_schema.md](docs/01_schema.md) を参照してください。

## ライセンス

[MIT License](LICENSE)
