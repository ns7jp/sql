-- 対象はこの演習用 DB。02_seed.sql の STANDARD 旧規定 1 件を前提とする。
-- 次の SELECT を改定の前後で実行すると、有効期間がどう分かれたか確認できる。
-- SELECT rule_id, effective_from, effective_to FROM warranty_rule ORDER BY rule_id;
-- 改定後の期待値は (1, 2024-01-01, 2025-04-01)、(2, 2025-04-01, NULL)。
SET NAMES utf8mb4;
DROP PROCEDURE IF EXISTS apply_warranty_revision_20250401;
DELIMITER //
CREATE PROCEDURE apply_warranty_revision_20250401()
BEGIN
    DECLARE rule_count INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    SELECT COUNT(*) INTO rule_count
    FROM warranty_rule
    WHERE plan_code = 'STANDARD'
    FOR UPDATE;

    IF rule_count <> 1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '改定済み、または想定外の規定件数です。STANDARD の履歴を確認してください。';
    END IF;

    UPDATE warranty_rule
    SET effective_to = '2025-04-01'
    WHERE rule_id = 1 AND plan_code = 'STANDARD'
      AND effective_from = '2024-01-01' AND effective_to IS NULL
      AND duration_months = 12 AND mileage_limit_km = 10000 AND payout_limit_yen = 100000;

    IF ROW_COUNT() <> 1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '旧規定の期間または保証条件が想定と異なります。';
    END IF;

    INSERT INTO warranty_rule
        (rule_id, plan_code, effective_from, effective_to, duration_months, mileage_limit_km, payout_limit_yen)
    VALUES
        (2, 'STANDARD', '2025-04-01', NULL, 24, 20000, 150000);
    COMMIT;
END//
DELIMITER ;
CALL apply_warranty_revision_20250401();
DROP PROCEDURE apply_warranty_revision_20250401;
