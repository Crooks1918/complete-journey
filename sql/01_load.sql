-- 01_load.sql: load raw dunnhumby CSVs into DuckDB
-- causal_data (~36M rows) is skipped 
CREATE OR REPLACE TABLE transactions  AS SELECT * FROM read_csv_auto('data/raw/transaction_data.csv');
CREATE OR REPLACE TABLE products      AS SELECT * FROM read_csv_auto('data/raw/product.csv');
CREATE OR REPLACE TABLE households    AS SELECT * FROM read_csv_auto('data/raw/hh_demographic.csv');
CREATE OR REPLACE TABLE campaigns     AS SELECT * FROM read_csv_auto('data/raw/campaign_table.csv');
CREATE OR REPLACE TABLE campaign_desc AS SELECT * FROM read_csv_auto('data/raw/campaign_desc.csv');
CREATE OR REPLACE TABLE coupons       AS SELECT * FROM read_csv_auto('data/raw/coupon.csv');
CREATE OR REPLACE TABLE coupon_redeem AS SELECT * FROM read_csv_auto('data/raw/coupon_redempt.csv');

SELECT 'transactions' AS tbl, COUNT(*) AS n FROM transactions
UNION ALL SELECT 'products',      COUNT(*) FROM products
UNION ALL SELECT 'households',    COUNT(*) FROM households
UNION ALL SELECT 'campaigns',     COUNT(*) FROM campaigns
UNION ALL SELECT 'campaign_desc', COUNT(*) FROM campaign_desc
UNION ALL SELECT 'coupons',       COUNT(*) FROM coupons
UNION ALL SELECT 'coupon_redeem', COUNT(*) FROM coupon_redeem;