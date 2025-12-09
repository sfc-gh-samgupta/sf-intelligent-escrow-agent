-- ============================================================================
-- LERETA ESCROW CO-PILOT DEMO - Complete Setup Script
-- ============================================================================
-- This script creates a complete demo environment for portfolio-level 
-- escrow risk analysis and loan-level escrow explanations.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. DATABASE AND SCHEMA SETUP
-- ----------------------------------------------------------------------------

CREATE DATABASE IF NOT EXISTS LERETA_DEMO;
CREATE SCHEMA IF NOT EXISTS LERETA_DEMO.ESCROW_DEMO;

USE DATABASE LERETA_DEMO;
USE SCHEMA ESCROW_DEMO;

-- ----------------------------------------------------------------------------
-- 2. DROP EXISTING OBJECTS (for idempotency)
-- ----------------------------------------------------------------------------

DROP VIEW IF EXISTS ESCROW_LOAN_DETAIL;
DROP VIEW IF EXISTS ESCROW_RISK_COUNTY_SUMMARY;
DROP VIEW IF EXISTS ESCROW_RISK_STATE_SUMMARY;
DROP TABLE IF EXISTS TAX_LINES;
DROP TABLE IF EXISTS ESCROW_PROJECTIONS;
DROP TABLE IF EXISTS ESCROW_ACCOUNTS;
DROP TABLE IF EXISTS LOANS;

-- ----------------------------------------------------------------------------
-- 3. TABLE DEFINITIONS
-- ----------------------------------------------------------------------------

-- LOANS: Core loan portfolio data
CREATE OR REPLACE TABLE LOANS (
    loan_id STRING PRIMARY KEY,
    borrower_name STRING,
    servicer_name STRING,
    state STRING,
    county STRING,
    product_type STRING,
    property_id STRING,
    current_principal_balance NUMBER(18,2),
    interest_rate NUMBER(5,3),
    monthly_payment_current NUMBER(18,2),
    origination_date DATE,
    maturity_date DATE
);

-- ESCROW_ACCOUNTS: Current escrow status (1:1 with LOANS)
CREATE OR REPLACE TABLE ESCROW_ACCOUNTS (
    loan_id STRING PRIMARY KEY,
    current_escrow_balance NUMBER(18,2),
    monthly_escrow_collection NUMBER(18,2),
    last_analysis_date DATE,
    next_analysis_date DATE,
    FOREIGN KEY (loan_id) REFERENCES LOANS(loan_id)
);

-- ESCROW_PROJECTIONS: Forward-looking escrow projections and risk analysis
CREATE OR REPLACE TABLE ESCROW_PROJECTIONS (
    projection_id STRING PRIMARY KEY,
    loan_id STRING,
    analysis_date DATE,
    upcoming_cycle_year NUMBER(4,0),
    projected_tax_amt NUMBER(18,2),
    projected_insurance_amt NUMBER(18,2),
    projected_other_amt NUMBER(18,2),
    projected_total_escrow NUMBER(18,2),
    expected_escrow_balance_start NUMBER(18,2),
    projected_shortage_amt NUMBER(18,2),
    projected_shortage_pct_of_payment NUMBER(9,4),
    risk_band STRING,
    FOREIGN KEY (loan_id) REFERENCES LOANS(loan_id)
);

-- TAX_LINES: Tax obligation details per loan
CREATE OR REPLACE TABLE TAX_LINES (
    tax_line_id STRING PRIMARY KEY,
    loan_id STRING,
    agency_level STRING,
    agency_name STRING,
    tax_type STRING,
    next_due_date DATE,
    next_due_amount NUMBER(18,2),
    last_paid_date DATE,
    delinquent_flag BOOLEAN,
    FOREIGN KEY (loan_id) REFERENCES LOANS(loan_id)
);

-- ----------------------------------------------------------------------------
-- 4. DATA POPULATION
-- ----------------------------------------------------------------------------

-- Generate 1,500 loans with geographic concentration in TX, CA, FL
INSERT INTO LOANS
WITH 
    -- State distribution: TX, CA, FL get ~60% of loans
    loan_sequence AS (
        SELECT 
            ROW_NUMBER() OVER (ORDER BY SEQ4()) AS loan_num
        FROM TABLE(GENERATOR(ROWCOUNT => 1500))
    ),
    state_county_mapping AS (
        SELECT 
            loan_num,
            CASE 
                WHEN loan_num <= 450 THEN 'TX'
                WHEN loan_num <= 850 THEN 'CA'
                WHEN loan_num <= 1200 THEN 'FL'
                WHEN loan_num <= 1275 THEN 'NJ'
                WHEN loan_num <= 1350 THEN 'NY'
                WHEN loan_num <= 1400 THEN 'AZ'
                WHEN loan_num <= 1450 THEN 'GA'
                ELSE 'NC'
            END AS state,
            CASE 
                WHEN loan_num <= 450 THEN 
                    CASE MOD(loan_num, 5)
                        WHEN 0 THEN 'Harris'
                        WHEN 1 THEN 'Dallas'
                        WHEN 2 THEN 'Travis'
                        WHEN 3 THEN 'Bexar'
                        ELSE 'Tarrant'
                    END
                WHEN loan_num <= 850 THEN 
                    CASE MOD(loan_num, 5)
                        WHEN 0 THEN 'Los Angeles'
                        WHEN 1 THEN 'Orange'
                        WHEN 2 THEN 'San Diego'
                        WHEN 3 THEN 'Santa Clara'
                        ELSE 'Alameda'
                    END
                WHEN loan_num <= 1200 THEN 
                    CASE MOD(loan_num, 4)
                        WHEN 0 THEN 'Miami-Dade'
                        WHEN 1 THEN 'Broward'
                        WHEN 2 THEN 'Palm Beach'
                        ELSE 'Orange'
                    END
                WHEN loan_num <= 1275 THEN 'Bergen'
                WHEN loan_num <= 1350 THEN 'Nassau'
                WHEN loan_num <= 1400 THEN 'Maricopa'
                WHEN loan_num <= 1450 THEN 'Fulton'
                ELSE 'Wake'
            END AS county
        FROM loan_sequence
    )
SELECT
    'LN' || LPAD(loan_num::STRING, 6, '0') AS loan_id,
    CASE MOD(loan_num, 20)
        WHEN 0 THEN 'John Smith'
        WHEN 1 THEN 'Maria Garcia'
        WHEN 2 THEN 'James Johnson'
        WHEN 3 THEN 'Jennifer Williams'
        WHEN 4 THEN 'Robert Brown'
        WHEN 5 THEN 'Patricia Jones'
        WHEN 6 THEN 'Michael Davis'
        WHEN 7 THEN 'Linda Miller'
        WHEN 8 THEN 'David Wilson'
        WHEN 9 THEN 'Barbara Moore'
        WHEN 10 THEN 'William Taylor'
        WHEN 11 THEN 'Elizabeth Anderson'
        WHEN 12 THEN 'Richard Thomas'
        WHEN 13 THEN 'Susan Jackson'
        WHEN 14 THEN 'Joseph White'
        WHEN 15 THEN 'Jessica Harris'
        WHEN 16 THEN 'Thomas Martin'
        WHEN 17 THEN 'Sarah Thompson'
        WHEN 18 THEN 'Charles Garcia'
        ELSE 'Nancy Martinez'
    END || ' ' || loan_num AS borrower_name,
    CASE MOD(loan_num, 4)
        WHEN 0 THEN 'Servicer A'
        WHEN 1 THEN 'Servicer B'
        WHEN 2 THEN 'Servicer C'
        ELSE 'Servicer D'
    END AS servicer_name,
    state,
    county,
    CASE MOD(loan_num, 10)
        WHEN 0 THEN 'FHA'
        WHEN 1 THEN 'VA'
        WHEN 2 THEN 'FHA'
        WHEN 3 THEN 'CONV'
        WHEN 4 THEN 'CONV'
        WHEN 5 THEN 'CONV'
        WHEN 6 THEN 'FHA'
        WHEN 7 THEN 'CONV'
        WHEN 8 THEN 'VA'
        ELSE 'CONV'
    END AS product_type,
    'PROP' || LPAD(loan_num::STRING, 6, '0') AS property_id,
    ROUND(150000 + (ABS(HASH(loan_num)) % 650000), 2) AS current_principal_balance,
    ROUND(2.500 + (ABS(HASH(loan_num * 7)) % 4500) / 1000.0, 3) AS interest_rate,
    ROUND(1200 + (ABS(HASH(loan_num * 11)) % 3300), 2) AS monthly_payment_current,
    DATEADD(MONTH, -(12 + (ABS(HASH(loan_num * 13)) % 168)), CURRENT_DATE()) AS origination_date,
    DATEADD(YEAR, 30, DATEADD(MONTH, -(12 + (ABS(HASH(loan_num * 13)) % 168)), CURRENT_DATE())) AS maturity_date
FROM state_county_mapping;

-- Generate ESCROW_ACCOUNTS (1:1 with LOANS)
INSERT INTO ESCROW_ACCOUNTS
SELECT
    loan_id,
    ROUND(800 + (ABS(HASH(loan_id)) % 3200), 2) AS current_escrow_balance,
    ROUND(200 + (ABS(HASH(loan_id || '_ESC')) % 600), 2) AS monthly_escrow_collection,
    DATEADD(DAY, -(30 + (ABS(HASH(loan_id || '_LA')) % 300)), CURRENT_DATE()) AS last_analysis_date,
    DATEADD(DAY, (30 + (ABS(HASH(loan_id || '_NA')) % 150)), CURRENT_DATE()) AS next_analysis_date
FROM LOANS;

-- Generate ESCROW_PROJECTIONS with risk stratification
-- TX, CA, FL will have significantly higher shortage amounts
INSERT INTO ESCROW_PROJECTIONS
WITH risk_assignment AS (
    SELECT
        l.loan_id,
        l.state,
        l.monthly_payment_current,
        ea.monthly_escrow_collection,
        ea.current_escrow_balance,
        ROW_NUMBER() OVER (ORDER BY HASH(l.loan_id)) AS rand_rank,
        COUNT(*) OVER () AS total_loans,
        -- Assign risk bands: more HIGH risk in TX, CA, FL
        CASE 
            -- High risk band: 30% of loans, heavily weighted to TX, CA, FL
            WHEN (l.state IN ('TX', 'CA', 'FL') AND rand_rank <= total_loans * 0.35) 
              OR (l.state NOT IN ('TX', 'CA', 'FL') AND rand_rank <= total_loans * 0.10) 
            THEN 'HIGH'
            -- Medium risk band: 20% of loans
            WHEN rand_rank <= total_loans * 0.50 THEN 'MEDIUM'
            -- Low risk: remaining 50%
            ELSE 'LOW'
        END AS risk_band
    FROM LOANS l
    JOIN ESCROW_ACCOUNTS ea ON l.loan_id = ea.loan_id
)
SELECT
    'PROJ' || LPAD(ROW_NUMBER() OVER (ORDER BY loan_id)::STRING, 6, '0') AS projection_id,
    loan_id,
    CURRENT_DATE() AS analysis_date,
    2025 AS upcoming_cycle_year,
    -- Higher tax amounts in high-risk states
    ROUND(
        CASE 
            WHEN state IN ('TX', 'CA', 'FL') THEN monthly_escrow_collection * 12 * (0.55 + (ABS(HASH(loan_id || '_TAX')) % 150) / 1000.0)
            ELSE monthly_escrow_collection * 12 * (0.50 + (ABS(HASH(loan_id || '_TAX')) % 100) / 1000.0)
        END::NUMBER, 2
    ) AS projected_tax_amt,
    ROUND(monthly_escrow_collection * 12 * (0.30 + (ABS(HASH(loan_id || '_INS')) % 100) / 1000.0)::NUMBER, 2) AS projected_insurance_amt,
    ROUND(monthly_escrow_collection * 12 * (0.00 + (ABS(HASH(loan_id || '_OTH')) % 50) / 1000.0)::NUMBER, 2) AS projected_other_amt,
    0 AS projected_total_escrow, -- Will be calculated below
    current_escrow_balance AS expected_escrow_balance_start,
    -- Shortage amounts based on risk band
    ROUND(
        CASE risk_band
            WHEN 'HIGH' THEN 
                CASE 
                    WHEN state IN ('TX', 'CA', 'FL') THEN 1500 + (ABS(HASH(loan_id || '_SHORT')) % 3000)
                    ELSE 800 + (ABS(HASH(loan_id || '_SHORT')) % 1200)
                END
            WHEN 'MEDIUM' THEN 300 + (ABS(HASH(loan_id || '_SHORT')) % 900)
            ELSE -200 + (ABS(HASH(loan_id || '_SHORT')) % 400) -- LOW risk can be slightly negative
        END::NUMBER, 2
    ) AS projected_shortage_amt,
    0 AS projected_shortage_pct_of_payment, -- Will be calculated below
    risk_band
FROM risk_assignment;

-- Update calculated fields in ESCROW_PROJECTIONS
UPDATE ESCROW_PROJECTIONS
SET projected_total_escrow = projected_tax_amt + projected_insurance_amt + projected_other_amt;

MERGE INTO ESCROW_PROJECTIONS ep
USING (
    SELECT 
        loan_id,
        monthly_payment_current
    FROM LOANS
) l
ON ep.loan_id = l.loan_id
WHEN MATCHED THEN UPDATE SET
    projected_shortage_pct_of_payment = 
        CASE 
            WHEN l.monthly_payment_current * 12 > 0
            THEN ROUND(ep.projected_shortage_amt / (l.monthly_payment_current * 12), 4)
            ELSE 0
        END;

-- Generate TAX_LINES (1-3 per loan, with some delinquencies in high-risk states)
INSERT INTO TAX_LINES
WITH loan_tax_counts AS (
    SELECT 
        l.loan_id,
        l.state,
        l.county,
        ep.risk_band,
        CASE 
            WHEN MOD(ABS(HASH(l.loan_id)), 10) IN (0, 1, 2, 3) THEN 1  -- 40% have 1 tax line
            WHEN MOD(ABS(HASH(l.loan_id)), 10) IN (4, 5, 6) THEN 2     -- 30% have 2 tax lines
            ELSE 3                                                       -- 30% have 3 tax lines
        END AS num_tax_lines
    FROM LOANS l
    JOIN ESCROW_PROJECTIONS ep ON l.loan_id = ep.loan_id
),
tax_line_sequence AS (
    SELECT 
        loan_id,
        state,
        county,
        risk_band,
        num_tax_lines,
        line_num
    FROM loan_tax_counts
    CROSS JOIN (
        SELECT 1 AS line_num
        UNION ALL SELECT 2
        UNION ALL SELECT 3
    )
    WHERE line_num <= num_tax_lines
)
SELECT
    loan_id || '_TL' || line_num AS tax_line_id,
    loan_id,
    CASE line_num
        WHEN 1 THEN 'COUNTY'
        WHEN 2 THEN 'SCHOOL'
        ELSE 'CITY'
    END AS agency_level,
    CASE line_num
        WHEN 1 THEN county || ' County Tax Office'
        WHEN 2 THEN county || ' School District'
        ELSE county || ' City Tax Assessor'
    END AS agency_name,
    CASE line_num
        WHEN 1 THEN 'PROPERTY_TAX'
        WHEN 2 THEN 'SCHOOL_TAX'
        ELSE CASE MOD(ABS(HASH(loan_id)), 3)
            WHEN 0 THEN 'PROPERTY_TAX'
            WHEN 1 THEN 'SPECIAL_ASSESSMENT'
            ELSE 'CITY_TAX'
        END
    END AS tax_type,
    CASE 
        -- High-risk loans in TX, CA, FL: 15% chance of delinquent with past due date
        WHEN risk_band = 'HIGH' 
             AND state IN ('TX', 'CA', 'FL') 
             AND MOD(ABS(HASH(loan_id || line_num)), 100) < 15
        THEN DATEADD(DAY, -(30 + (ABS(HASH(loan_id || '_DD' || line_num)) % 150)), CURRENT_DATE())
        ELSE DATEADD(DAY, (15 + (ABS(HASH(loan_id || '_FD' || line_num)) % 75)), CURRENT_DATE())
    END AS next_due_date,
    ROUND(800 + (ABS(HASH(loan_id || '_AMT' || line_num)) % 2700), 2) AS next_due_amount,
    DATEADD(DAY, -(30 + (ABS(HASH(loan_id || '_LP' || line_num)) % 90)), CURRENT_DATE()) AS last_paid_date,
    CASE 
        WHEN risk_band = 'HIGH' 
             AND state IN ('TX', 'CA', 'FL') 
             AND MOD(ABS(HASH(loan_id || line_num)), 100) < 15
        THEN TRUE
        ELSE FALSE
    END AS delinquent_flag
FROM tax_line_sequence;

-- ----------------------------------------------------------------------------
-- 5. CREATE VIEWS
-- ----------------------------------------------------------------------------

-- View 1: State-level escrow risk summary
CREATE OR REPLACE VIEW ESCROW_RISK_STATE_SUMMARY AS
SELECT
    l.state,
    COUNT(DISTINCT l.loan_id) AS loan_count,
    COUNT(DISTINCT CASE WHEN ep.risk_band IN ('MEDIUM', 'HIGH') THEN l.loan_id END) AS loans_at_risk,
    ROUND(SUM(CASE WHEN ep.projected_shortage_amt > 0 THEN ep.projected_shortage_amt ELSE 0 END), 2) AS projected_shortage_total,
    ROUND(AVG(CASE WHEN ep.projected_shortage_amt > 0 THEN ep.projected_shortage_amt END), 2) AS avg_shortage_per_risk_loan
FROM LOANS l
JOIN ESCROW_PROJECTIONS ep ON l.loan_id = ep.loan_id
GROUP BY l.state
ORDER BY projected_shortage_total DESC;

-- View 2: County-level escrow risk summary
CREATE OR REPLACE VIEW ESCROW_RISK_COUNTY_SUMMARY AS
SELECT
    l.state,
    l.county,
    COUNT(DISTINCT l.loan_id) AS loan_count,
    COUNT(DISTINCT CASE WHEN ep.risk_band IN ('MEDIUM', 'HIGH') THEN l.loan_id END) AS loans_at_risk,
    ROUND(SUM(CASE WHEN ep.projected_shortage_amt > 0 THEN ep.projected_shortage_amt ELSE 0 END), 2) AS projected_shortage_total,
    ROUND(AVG(CASE WHEN ep.projected_shortage_amt > 0 THEN ep.projected_shortage_amt END), 2) AS avg_shortage_per_risk_loan
FROM LOANS l
JOIN ESCROW_PROJECTIONS ep ON l.loan_id = ep.loan_id
GROUP BY l.state, l.county
ORDER BY projected_shortage_total DESC;

-- View 3: Denormalized loan-level detail for Codex Analyst
CREATE OR REPLACE VIEW ESCROW_LOAN_DETAIL AS
SELECT
    l.loan_id,
    l.borrower_name,
    l.servicer_name,
    l.state,
    l.county,
    l.product_type,
    l.current_principal_balance,
    l.interest_rate,
    l.monthly_payment_current,
    l.origination_date,
    l.maturity_date,
    ea.current_escrow_balance,
    ea.monthly_escrow_collection,
    ea.last_analysis_date,
    ea.next_analysis_date,
    ep.analysis_date,
    ep.upcoming_cycle_year,
    ep.projected_tax_amt,
    ep.projected_insurance_amt,
    ep.projected_other_amt,
    ep.projected_total_escrow,
    ep.expected_escrow_balance_start,
    ep.projected_shortage_amt,
    ep.projected_shortage_pct_of_payment,
    ep.risk_band
FROM LOANS l
JOIN ESCROW_ACCOUNTS ea ON l.loan_id = ea.loan_id
JOIN ESCROW_PROJECTIONS ep ON l.loan_id = ep.loan_id;

-- ----------------------------------------------------------------------------
-- 6. ADD TABLE AND COLUMN COMMENTS
-- ----------------------------------------------------------------------------

-- LOANS table comments
COMMENT ON TABLE LOANS IS 'Core loan portfolio data with borrower and property information';
COMMENT ON COLUMN LOANS.loan_id IS 'Unique loan identifier';
COMMENT ON COLUMN LOANS.borrower_name IS 'Name of the borrower';
COMMENT ON COLUMN LOANS.servicer_name IS 'Name of the loan servicer';
COMMENT ON COLUMN LOANS.state IS 'US state (2-letter code) where property is located';
COMMENT ON COLUMN LOANS.county IS 'County where property is located';
COMMENT ON COLUMN LOANS.product_type IS 'Loan product type (FHA, CONV, VA)';
COMMENT ON COLUMN LOANS.property_id IS 'Unique property identifier';
COMMENT ON COLUMN LOANS.current_principal_balance IS 'Current outstanding principal balance in dollars';
COMMENT ON COLUMN LOANS.interest_rate IS 'Current interest rate as percentage (e.g., 3.250)';
COMMENT ON COLUMN LOANS.monthly_payment_current IS 'Current total monthly payment including principal, interest, and escrow';
COMMENT ON COLUMN LOANS.origination_date IS 'Date when the loan was originated';
COMMENT ON COLUMN LOANS.maturity_date IS 'Date when the loan will mature';

-- ESCROW_ACCOUNTS table comments
COMMENT ON TABLE ESCROW_ACCOUNTS IS 'Current escrow account status for each loan (1:1 relationship with LOANS)';
COMMENT ON COLUMN ESCROW_ACCOUNTS.loan_id IS 'Loan identifier (foreign key to LOANS)';
COMMENT ON COLUMN ESCROW_ACCOUNTS.current_escrow_balance IS 'Current balance in the escrow account in dollars';
COMMENT ON COLUMN ESCROW_ACCOUNTS.monthly_escrow_collection IS 'Monthly escrow portion of the payment in dollars';
COMMENT ON COLUMN ESCROW_ACCOUNTS.last_analysis_date IS 'Date of the last escrow analysis';
COMMENT ON COLUMN ESCROW_ACCOUNTS.next_analysis_date IS 'Date when the next escrow analysis is scheduled';

-- ESCROW_PROJECTIONS table comments
COMMENT ON TABLE ESCROW_PROJECTIONS IS 'Forward-looking escrow projections and shortage analysis for the upcoming cycle';
COMMENT ON COLUMN ESCROW_PROJECTIONS.projection_id IS 'Unique projection identifier';
COMMENT ON COLUMN ESCROW_PROJECTIONS.loan_id IS 'Loan identifier (foreign key to LOANS)';
COMMENT ON COLUMN ESCROW_PROJECTIONS.analysis_date IS 'Date when this projection was created';
COMMENT ON COLUMN ESCROW_PROJECTIONS.upcoming_cycle_year IS 'Calendar year for the upcoming escrow cycle';
COMMENT ON COLUMN ESCROW_PROJECTIONS.projected_tax_amt IS 'Projected annual property tax amount in dollars';
COMMENT ON COLUMN ESCROW_PROJECTIONS.projected_insurance_amt IS 'Projected annual homeowners insurance amount in dollars';
COMMENT ON COLUMN ESCROW_PROJECTIONS.projected_other_amt IS 'Projected annual other escrow items (HOA, flood insurance, etc.) in dollars';
COMMENT ON COLUMN ESCROW_PROJECTIONS.projected_total_escrow IS 'Total projected annual escrow amount (sum of tax, insurance, and other)';
COMMENT ON COLUMN ESCROW_PROJECTIONS.expected_escrow_balance_start IS 'Expected escrow balance at the start of the next cycle';
COMMENT ON COLUMN ESCROW_PROJECTIONS.projected_shortage_amt IS 'Projected shortage amount in dollars (positive = shortage, negative = surplus)';
COMMENT ON COLUMN ESCROW_PROJECTIONS.projected_shortage_pct_of_payment IS 'Projected shortage as a percentage of annual payment';
COMMENT ON COLUMN ESCROW_PROJECTIONS.risk_band IS 'Risk classification: LOW, MEDIUM, or HIGH based on shortage amount';

-- TAX_LINES table comments
COMMENT ON TABLE TAX_LINES IS 'Property tax obligation details per loan, with multiple tax lines per loan for different agencies';
COMMENT ON COLUMN TAX_LINES.tax_line_id IS 'Unique tax line identifier';
COMMENT ON COLUMN TAX_LINES.loan_id IS 'Loan identifier (foreign key to LOANS)';
COMMENT ON COLUMN TAX_LINES.agency_level IS 'Level of taxing agency (COUNTY, CITY, SCHOOL, OTHER)';
COMMENT ON COLUMN TAX_LINES.agency_name IS 'Name of the taxing agency';
COMMENT ON COLUMN TAX_LINES.tax_type IS 'Type of tax (PROPERTY_TAX, SCHOOL_TAX, SPECIAL_ASSESSMENT, CITY_TAX)';
COMMENT ON COLUMN TAX_LINES.next_due_date IS 'Next due date for this tax obligation';
COMMENT ON COLUMN TAX_LINES.next_due_amount IS 'Amount due for the next payment in dollars';
COMMENT ON COLUMN TAX_LINES.last_paid_date IS 'Date when this tax line was last paid';
COMMENT ON COLUMN TAX_LINES.delinquent_flag IS 'Whether this tax line is currently delinquent (TRUE/FALSE)';

-- View comments
COMMENT ON VIEW ESCROW_RISK_STATE_SUMMARY IS 'State-level summary of escrow risk metrics for portfolio analysis';
COMMENT ON VIEW ESCROW_RISK_COUNTY_SUMMARY IS 'County-level summary of escrow risk metrics for geographic drill-down analysis';
COMMENT ON VIEW ESCROW_LOAN_DETAIL IS 'Denormalized loan-level view combining loan, escrow account, and projection data for detailed analysis';

-- ----------------------------------------------------------------------------
-- 7. VERIFICATION QUERIES (optional - can be run separately)
-- ----------------------------------------------------------------------------

-- Uncomment these to verify the data after setup:
-- SELECT COUNT(*) AS total_loans FROM LOANS;
-- SELECT state, COUNT(*) AS loan_count FROM LOANS GROUP BY state ORDER BY loan_count DESC;
-- SELECT * FROM ESCROW_RISK_STATE_SUMMARY ORDER BY projected_shortage_total DESC LIMIT 10;
-- SELECT COUNT(*) AS delinquent_tax_lines FROM TAX_LINES WHERE delinquent_flag = TRUE;
-- SELECT risk_band, COUNT(*) AS loan_count FROM ESCROW_PROJECTIONS GROUP BY risk_band;

-- ============================================================================
-- END OF SETUP SCRIPT
-- ============================================================================

