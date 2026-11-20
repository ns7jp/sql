-- MySQL 8.0.16 以降。空の演習用データベースで 1 回実行する。
-- 日付の単位は日、距離の単位は km、金額の単位は円。
SET NAMES utf8mb4;

-- 1 行は 1 プランの 1 世代。適用期間は開始日を含み、終了日を含まない。
CREATE TABLE warranty_rule (
    rule_id          INT          NOT NULL PRIMARY KEY,
    plan_code        VARCHAR(32)  NOT NULL,
    effective_from   DATE         NOT NULL,
    effective_to     DATE         NULL COMMENT 'NULL は終了日未定',
    duration_months  INT          NOT NULL,
    mileage_limit_km INT          NOT NULL COMMENT '契約時からの走行距離の上限',
    payout_limit_yen INT          NOT NULL COMMENT '修理請求 1 件当たりの支払上限',
    UNIQUE KEY uq_rule_plan_start (plan_code, effective_from),
    CONSTRAINT ck_rule_dates CHECK (effective_to IS NULL OR effective_from < effective_to),
    CONSTRAINT ck_rule_duration CHECK (duration_months > 0),
    CONSTRAINT ck_rule_mileage CHECK (mileage_limit_km >= 0),
    CONSTRAINT ck_rule_payout CHECK (payout_limit_yen >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 1 行は 1 台の車に対する 1 件の契約。契約日とプランから当時の規定を求める。
CREATE TABLE warranty_contract (
    contract_id          INT         NOT NULL PRIMARY KEY,
    plan_code            VARCHAR(32) NOT NULL,
    signed_on            DATE        NOT NULL,
    odometer_at_start_km INT         NOT NULL,
    CONSTRAINT ck_contract_odometer CHECK (odometer_at_start_km >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 1 行は 1 件の修理請求。日付やメーター値の契約との矛盾も照会対象として受け付ける。
CREATE TABLE repair_claim (
    claim_id              INT  NOT NULL PRIMARY KEY,
    contract_id           INT  NOT NULL,
    repaired_on           DATE NOT NULL,
    odometer_at_repair_km INT  NOT NULL,
    repair_cost_yen       INT  NOT NULL,
    KEY ix_claim_contract_date (contract_id, repaired_on),
    CONSTRAINT fk_claim_contract FOREIGN KEY (contract_id) REFERENCES warranty_contract (contract_id),
    CONSTRAINT ck_claim_odometer CHECK (odometer_at_repair_km >= 0),
    CONSTRAINT ck_claim_cost CHECK (repair_cost_yen >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
