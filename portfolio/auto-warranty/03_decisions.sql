-- 契約ごとの規定選択と、修理請求ごとの支払判定を再現する MySQL 8.0 用ビュー。
-- 規定の改定（02b_apply_revision.sql）まで終えたら実行する。ビューは SELECT で利用する。

-- 1契約1行。適用開始日は含み、適用終了日は含まない。終了日 NULL は無期限。
-- 契約日で絞ってから件数を数える。参照先が0件または複数件なら規定の選択を保留する。
CREATE OR REPLACE VIEW v_contract_rule AS
SELECT
    c.contract_id,
    COUNT(r.rule_id) AS rule_match_count,
    CASE WHEN COUNT(r.rule_id) = 1 THEN MIN(r.rule_id) END AS rule_id
FROM warranty_contract AS c
LEFT JOIN warranty_rule AS r
    ON r.plan_code = c.plan_code
   AND r.effective_from <= c.signed_on
   AND (r.effective_to IS NULL OR c.signed_on < r.effective_to)
GROUP BY c.contract_id;

-- 1請求1行。修理時と契約時の積算走行距離の差が負なら、メーター値の逆転を示す。
CREATE OR REPLACE VIEW v_claim_detail AS
SELECT
    q.claim_id,
    c.contract_id,
    c.plan_code,
    c.signed_on,
    q.repaired_on,
    q.repair_cost_yen,
    q.odometer_at_repair_km - c.odometer_at_start_km AS distance_km
FROM repair_claim AS q
JOIN warranty_contract AS c ON c.contract_id = q.contract_id;

-- 1請求×同プランの規定1版につき1行。各版を仮に適用して実績判定と試算の両方に使う。
-- 契約から規定月数を加えた日が「保証終了日（その日は対象外）」となる。
CREATE OR REPLACE VIEW v_claim_scenario AS
WITH terms AS (
    SELECT
        d.claim_id,
        d.contract_id,
        d.plan_code,
        d.signed_on,
        d.repaired_on,
        d.repair_cost_yen,
        r.rule_id,
        DATE_ADD(d.signed_on, INTERVAL r.duration_months MONTH) AS coverage_end_exclusive,
        d.distance_km,
        r.mileage_limit_km,
        r.payout_limit_yen
    FROM v_claim_detail AS d
    JOIN warranty_rule AS r ON r.plan_code = d.plan_code
),
evaluated AS (
    SELECT
        terms.*,
        CASE
            WHEN repaired_on < signed_on THEN 'BEFORE_START'
            WHEN distance_km < 0 THEN 'ODOMETER_ERROR'
            WHEN repaired_on >= coverage_end_exclusive THEN 'EXPIRED'
            WHEN distance_km > mileage_limit_km THEN 'OVER_MILEAGE'
            ELSE 'APPROVED'
        END AS reason_code
    FROM terms
)
SELECT
    claim_id,
    contract_id,
    plan_code,
    signed_on,
    repaired_on,
    repair_cost_yen,
    rule_id,
    coverage_end_exclusive,
    distance_km,
    reason_code,
    CASE WHEN reason_code = 'APPROVED' THEN LEAST(repair_cost_yen, payout_limit_yen)
         ELSE 0 END AS payout_yen
FROM evaluated;

-- 実績は1請求1行。契約時の規定で評価した行を選び、規定が確定しない請求も一覧に残す。
CREATE OR REPLACE VIEW v_claim_decision AS
SELECT
    d.claim_id,
    d.contract_id,
    d.plan_code,
    d.signed_on,
    d.repaired_on,
    d.repair_cost_yen,
    m.rule_match_count,
    m.rule_id,
    s.coverage_end_exclusive,
    d.distance_km,
    CASE
        WHEN m.rule_match_count = 0 THEN 'NO_RULE'
        WHEN m.rule_match_count > 1 THEN 'MULTIPLE_RULES'
        ELSE s.reason_code
    END AS reason_code,
    COALESCE(s.payout_yen, 0) AS payout_yen
FROM v_claim_detail AS d
JOIN v_contract_rule AS m ON m.contract_id = d.contract_id
LEFT JOIN v_claim_scenario AS s
    ON s.claim_id = d.claim_id AND s.rule_id = m.rule_id;
