-- 02b_apply_revision.sql で規定を改定し、03_decisions.sql のビューを作成した後に実行する。
-- mysql のバッチモードを使用する。検算値は仕様とサンプルから手計算した。
-- 9000 番台は試験用。重複する規定などを追加し、結果を確認して ROLLBACK する。
SET NAMES utf8mb4;

CREATE TEMPORARY TABLE qa_expected (
    test_target      VARCHAR(12) NOT NULL,
    claim_id         INT         NOT NULL,
    contract_id      INT         NOT NULL,
    rule_match_count INT         NULL,
    rule_id          INT         NULL,
    reason_code      VARCHAR(32) NOT NULL,
    payout_yen       INT         NOT NULL
);

INSERT INTO qa_expected
    (test_target, claim_id, contract_id, rule_match_count, rule_id, reason_code, payout_yen)
VALUES
    ('decision', 1001, 101, 1, 1, 'APPROVED',      100000),
    ('decision', 1002, 101, 1, 1, 'APPROVED',      100000),
    ('decision', 1003, 101, 1, 1, 'OVER_MILEAGE',       0),
    ('decision', 1004, 101, 1, 1, 'EXPIRED',            0),
    ('decision', 1005, 102, 1, 2, 'APPROVED',           0),
    ('decision', 1006, 102, 1, 2, 'APPROVED',      120000),
    ('decision', 1007, 102, 1, 2, 'APPROVED',      150000),
    ('decision', 1008, 102, 1, 2, 'EXPIRED',            0),
    ('decision', 1009, 102, 1, 2, 'OVER_MILEAGE',       0),
    ('decision', 1010, 102, 1, 2, 'BEFORE_START',       0),
    ('decision', 1011, 102, 1, 2, 'ODOMETER_ERROR',     0),
    ('decision', 1012, 103, 0, NULL, 'NO_RULE',         0),
    ('decision', 9001, 9001, 2, NULL, 'MULTIPLE_RULES', 0),
    ('decision', 9002, 9002, 1, 9001, 'BEFORE_START',   0),
    ('decision', 9003, 9002, 1, 9001, 'ODOMETER_ERROR', 0),
    ('decision', 9004, 9002, 1, 9001, 'EXPIRED',        0),
    ('decision', 9005, 9003, 1, 9003, 'APPROVED',    3000),
    ('decision', 9006, 9004, 0, NULL, 'NO_RULE',        0),
    -- 試算は同じ請求に各版を仮適用する。契約時点で該当版がなかった 1012 も試算できる。
    ('scenario', 1003, 101, NULL,    1, 'OVER_MILEAGE',      0),
    ('scenario', 1003, 101, NULL,    2, 'APPROVED',      50000),
    ('scenario', 1006, 102, NULL,    1, 'EXPIRED',           0),
    ('scenario', 1006, 102, NULL,    2, 'APPROVED',     120000),
    ('scenario', 1012, 103, NULL,    1, 'APPROVED',      30000),
    ('scenario', 1012, 103, NULL,    2, 'APPROVED',      30000),
    ('scenario', 9005, 9003, NULL, 9003, 'APPROVED',      3000);

CREATE TEMPORARY TABLE qa_verdict (
    difference_count INT NOT NULL,
    CONSTRAINT ck_warranty_result_must_match CHECK (difference_count = 0)
);

START TRANSACTION;
-- QA_A は 4 月から新旧規定が重複する。QA_B は同じ時期に別プランを販売する。
INSERT INTO warranty_rule
    (rule_id, plan_code, effective_from, effective_to, duration_months, mileage_limit_km, payout_limit_yen)
VALUES
    (9001, 'QA_A', '2025-01-01', NULL, 12, 10000, 100000),
    (9002, 'QA_A', '2025-04-01', NULL, 24, 20000, 150000),
    (9003, 'QA_B', '2025-01-01', NULL, 12, 10000,   3000);

INSERT INTO warranty_contract (contract_id, plan_code, signed_on, odometer_at_start_km)
VALUES
    (9001, 'QA_A', '2025-04-01', 1000),
    (9002, 'QA_A', '2025-03-31', 1000),
    (9003, 'QA_B', '2025-04-01', 1000),
    (9004, 'QA_B', '2023-01-01', 1000);

INSERT INTO repair_claim (claim_id, contract_id, repaired_on, odometer_at_repair_km, repair_cost_yen)
VALUES
    (9001, 9001, '2025-03-31',   999,  1000), -- 規定重複・契約前・メーター逆転
    (9002, 9002, '2025-03-30',   999, 10000), -- 契約前・メーター逆転
    (9003, 9002, '2026-03-31',   999, 10000), -- メーター逆転・期間外
    (9004, 9002, '2026-03-31', 11001, 10000), -- 期間外・距離超過
    (9005, 9003, '2025-04-01',  1500,  5000), -- QA_B の上限だけを適用
    (9006, 9004, '2022-12-31',     1, 10000); -- 規定なし・契約前・メーター逆転

-- 期待行と実績行を UNION ALL で重ね、同じ値の組ごとに出現回数を照合する。
-- GROUP BY は NULL を同じグループにまとめる。欠落・余分・二重計上も差分になる。
-- 理由コードは大文字・小文字も区別し、結果には元の文字列を表示する。
CREATE TEMPORARY TABLE qa_differences AS
WITH comparison AS (
    SELECT test_target, claim_id, contract_id, rule_match_count, rule_id, reason_code, payout_yen,
           1 AS expected_rows, 0 AS actual_rows
    FROM qa_expected
    UNION ALL
    SELECT 'decision', claim_id, contract_id, rule_match_count, rule_id, reason_code, payout_yen, 0, 1
    FROM v_claim_decision
    UNION ALL
    SELECT 'scenario', claim_id, contract_id, NULL, rule_id, reason_code, payout_yen, 0, 1
    FROM v_claim_scenario
    WHERE claim_id IN (1003, 1006, 1012, 9005)
)
SELECT test_target, claim_id, contract_id, rule_match_count, rule_id,
       MIN(reason_code) AS reason_code, payout_yen,
       SUM(expected_rows) AS expected_rows, SUM(actual_rows) AS actual_rows
FROM comparison
GROUP BY test_target, claim_id, contract_id, rule_match_count, rule_id,
         CAST(reason_code AS BINARY), payout_yen
HAVING SUM(expected_rows) <> SUM(actual_rows);

SELECT * FROM qa_differences ORDER BY test_target, claim_id, rule_id, expected_rows DESC;
SELECT COUNT(*) INTO @warranty_differences FROM qa_differences;
ROLLBACK;

-- 差分を表示してからエラーにする。接続中の一時テーブルのみを使用する。
SELECT @warranty_differences AS difference_count;
INSERT INTO qa_verdict VALUES (@warranty_differences);
SELECT 'PASS' AS result, test_target, COUNT(*) AS expected_rows
FROM qa_expected GROUP BY test_target ORDER BY test_target;
DROP TEMPORARY TABLE qa_differences, qa_verdict, qa_expected;
