-- 問1　窓口用の契約一覧。修理請求がまだない契約も表示する。
SELECT c.contract_id,
       c.signed_on,
       COUNT(q.claim_id) AS claim_count
FROM warranty_contract AS c
LEFT JOIN repair_claim AS q ON q.contract_id = c.contract_id
GROUP BY c.contract_id, c.signed_on
ORDER BY c.contract_id;

-- 問2　契約時点で有効な保証条件の候補。該当なしは NULL、重複時は候補ごとに1行。
SELECT c.contract_id,
       c.signed_on,
       r.rule_id,
       r.duration_months,
       r.mileage_limit_km,
       r.payout_limit_yen
FROM warranty_contract AS c
LEFT JOIN warranty_rule AS r
       ON r.plan_code = c.plan_code
      AND r.effective_from <= c.signed_on
      AND (c.signed_on < r.effective_to OR r.effective_to IS NULL)
ORDER BY c.contract_id, r.rule_id;

-- 問3　窓口からの照会。契約時の条件で、各請求の支払額と理由を調べる。
SELECT claim_id,
       contract_id,
       rule_id,
       repaired_on,
       repair_cost_yen,
       reason_code,
       payout_yen
FROM v_claim_decision
ORDER BY claim_id;

-- 問4　条件別の件数・支払額を経理に渡す。条件を一意に決められない請求も1つの区分に残す。
SELECT rule_id,
       COUNT(*) AS claim_count,
       SUM(CASE WHEN reason_code = 'APPROVED' THEN 1 ELSE 0 END) AS approved_count,
       SUM(payout_yen) AS total_payout_yen
FROM v_claim_decision
GROUP BY rule_id
ORDER BY rule_id IS NULL, rule_id;

-- 問5　同じ請求に STANDARD の旧条件（1）と新条件（2）を適用した場合の支払差額。
-- 実契約の条件がこの2版のいずれかに一意に定まる請求を、各1回比較する。
WITH paired AS (
    SELECT d.claim_id,
           old_rule.reason_code AS old_reason,
           new_rule.reason_code AS new_reason,
           old_rule.payout_yen AS old_payout_yen,
           new_rule.payout_yen AS new_payout_yen,
           CAST(new_rule.payout_yen AS SIGNED) - CAST(old_rule.payout_yen AS SIGNED) AS change_yen
    FROM v_claim_decision AS d
    JOIN v_claim_scenario AS old_rule
      ON old_rule.claim_id = d.claim_id AND old_rule.rule_id = 1
    JOIN v_claim_scenario AS new_rule
      ON new_rule.claim_id = d.claim_id AND new_rule.rule_id = 2
    WHERE d.plan_code = 'STANDARD' AND d.rule_id IN (1, 2)
)
SELECT claim_id,
       old_reason,
       new_reason,
       old_payout_yen,
       new_payout_yen,
       change_yen,
       SUM(change_yen) OVER () AS total_change_yen
FROM paired
ORDER BY claim_id;
