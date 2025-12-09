-- ============================================================================
-- LERETA ESCROW CO-PILOT DEMO - FEMA Enrichment (Incremental)
-- ============================================================================
-- This script adds FEMA disaster data enrichment to the existing escrow demo.
-- Run this AFTER the main setup.sql script.
-- ============================================================================

USE DATABASE LERETA_DEMO;
USE SCHEMA ESCROW_DEMO;

-- ----------------------------------------------------------------------------
-- 1. CREATE FEMA_COUNTY_RISK TABLE
-- ----------------------------------------------------------------------------
-- Aggregates FEMA disaster declarations by state and county for the last 10 years

CREATE OR REPLACE TABLE FEMA_COUNTY_RISK AS
WITH fema_enriched AS (
    SELECT
        areas.DISASTER_ID,
        areas.DESIGNATED_DATE,
        decl.DISASTER_TYPE,
        state_geo.ISO_ALPHA2 AS state,
        county_geo.GEO_NAME AS county
    FROM LERETA_DEMO_PUBLIC_DATA_FREE.PUBLIC_DATA_FREE.FEMA_DISASTER_DECLARATION_AREAS_INDEX areas
    INNER JOIN LERETA_DEMO_PUBLIC_DATA_FREE.PUBLIC_DATA_FREE.FEMA_DISASTER_DECLARATION_INDEX decl
        ON areas.DISASTER_ID = decl.DISASTER_ID
    LEFT JOIN LERETA_DEMO_PUBLIC_DATA_FREE.PUBLIC_DATA_FREE.GEOGRAPHY_INDEX state_geo
        ON areas.STATE_GEO_ID = state_geo.GEO_ID
        AND state_geo.LEVEL = 'State'
    LEFT JOIN LERETA_DEMO_PUBLIC_DATA_FREE.PUBLIC_DATA_FREE.GEOGRAPHY_INDEX county_geo
        ON areas.COUNTY_GEO_ID = county_geo.GEO_ID
        AND county_geo.LEVEL = 'County'
    WHERE areas.DESIGNATED_DATE >= DATEADD(YEAR, -10, CURRENT_DATE())
        AND state_geo.ISO_ALPHA2 IS NOT NULL
        AND county_geo.GEO_NAME IS NOT NULL
)
SELECT
    state,
    county,
    COUNT(DISTINCT DISASTER_ID) AS disaster_count_last_10y,
    COUNT(DISTINCT CASE 
        WHEN UPPER(DISASTER_TYPE) LIKE '%FLOOD%'
            OR UPPER(DISASTER_TYPE) LIKE '%HURRICANE%'
            OR UPPER(DISASTER_TYPE) LIKE '%COASTAL%'
            OR UPPER(DISASTER_TYPE) LIKE '%STORM%'
        THEN DISASTER_ID 
    END) AS flood_disaster_count_last_10y
FROM fema_enriched
GROUP BY state, county;

-- Add comments to FEMA_COUNTY_RISK table
COMMENT ON TABLE FEMA_COUNTY_RISK IS 'FEMA disaster declaration history aggregated by state and county for the last 10 years';
COMMENT ON COLUMN FEMA_COUNTY_RISK.state IS 'US state (2-letter code)';
COMMENT ON COLUMN FEMA_COUNTY_RISK.county IS 'County name';
COMMENT ON COLUMN FEMA_COUNTY_RISK.disaster_count_last_10y IS 'Total number of FEMA disaster declarations affecting this county in the last 10 years';
COMMENT ON COLUMN FEMA_COUNTY_RISK.flood_disaster_count_last_10y IS 'Number of flood/hurricane/water-related FEMA disaster declarations in the last 10 years';

-- ----------------------------------------------------------------------------
-- 2. CREATE ENRICHED STATE-LEVEL VIEW
-- ----------------------------------------------------------------------------

CREATE OR REPLACE VIEW ESCROW_RISK_STATE_SUMMARY_ENRICHED AS
SELECT
    ers.state,
    ers.loan_count,
    ers.loans_at_risk,
    ers.projected_shortage_total,
    ers.avg_shortage_per_risk_loan,
    COALESCE(SUM(fcr.disaster_count_last_10y), 0) AS fema_disaster_count_last_10y_state,
    COALESCE(SUM(fcr.flood_disaster_count_last_10y), 0) AS fema_flood_disaster_count_last_10y_state
FROM ESCROW_RISK_STATE_SUMMARY ers
LEFT JOIN FEMA_COUNTY_RISK fcr ON ers.state = fcr.state
GROUP BY 
    ers.state,
    ers.loan_count,
    ers.loans_at_risk,
    ers.projected_shortage_total,
    ers.avg_shortage_per_risk_loan
ORDER BY ers.projected_shortage_total DESC;

COMMENT ON VIEW ESCROW_RISK_STATE_SUMMARY_ENRICHED IS 'State-level escrow risk summary enriched with FEMA disaster history data';

-- ----------------------------------------------------------------------------
-- 3. CREATE ENRICHED COUNTY-LEVEL VIEW
-- ----------------------------------------------------------------------------

CREATE OR REPLACE VIEW ESCROW_RISK_COUNTY_SUMMARY_ENRICHED AS
SELECT
    erc.state,
    erc.county,
    erc.loan_count,
    erc.loans_at_risk,
    erc.projected_shortage_total,
    erc.avg_shortage_per_risk_loan,
    COALESCE(fcr.disaster_count_last_10y, 0) AS fema_disaster_count_last_10y,
    COALESCE(fcr.flood_disaster_count_last_10y, 0) AS fema_flood_disaster_count_last_10y
FROM ESCROW_RISK_COUNTY_SUMMARY erc
LEFT JOIN FEMA_COUNTY_RISK fcr 
    ON erc.state = fcr.state 
    AND erc.county = fcr.county
ORDER BY erc.projected_shortage_total DESC;

COMMENT ON VIEW ESCROW_RISK_COUNTY_SUMMARY_ENRICHED IS 'County-level escrow risk summary enriched with FEMA disaster history data';

-- ============================================================================
-- VERIFICATION QUERIES (optional - can be run separately)
-- ============================================================================

-- Uncomment these to verify the enriched data:
-- SELECT COUNT(*) AS fema_county_count FROM FEMA_COUNTY_RISK;
-- SELECT * FROM ESCROW_RISK_STATE_SUMMARY_ENRICHED ORDER BY fema_disaster_count_last_10y_state DESC LIMIT 10;
-- SELECT * FROM ESCROW_RISK_COUNTY_SUMMARY_ENRICHED WHERE fema_disaster_count_last_10y > 0 ORDER BY projected_shortage_total DESC LIMIT 20;

-- ============================================================================
-- END OF FEMA ENRICHMENT SCRIPT
-- ============================================================================

