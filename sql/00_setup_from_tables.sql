-- 00_setup_from_tables.sql
-- Purpose: create consistent temporary view names for already-loaded tables.
-- Run this first. No data is copied by these views.

USE ban586.default;

CREATE OR REPLACE TEMP VIEW beneficiary_2008 AS
SELECT * FROM ban586.default.`2008_beneficiary_fixed`;

CREATE OR REPLACE TEMP VIEW beneficiary_2009 AS
SELECT * FROM ban586.default.`2009_beneficiary`;

CREATE OR REPLACE TEMP VIEW inpatient AS
SELECT * FROM ban586.default.inpatient_claims;

CREATE OR REPLACE TEMP VIEW outpatient AS
SELECT * FROM ban586.default.outpatient_claims;

CREATE OR REPLACE TEMP VIEW pde AS
SELECT * FROM ban586.default.prescription_drug_events;

-- Sanity check: expected counts from the current workspace.
SELECT
  (SELECT COUNT(*) FROM beneficiary_2008) AS bene_2008,
  (SELECT COUNT(*) FROM beneficiary_2009) AS bene_2009,
  (SELECT COUNT(*) FROM inpatient) AS inpatient_rows,
  (SELECT COUNT(*) FROM outpatient) AS outpatient_rows,
  (SELECT COUNT(*) FROM pde) AS prescription_rows;
