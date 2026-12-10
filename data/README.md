# Data

The raw files aren't committed: two of them exceed GitHub's 100 MB file limit, and all of them are free from CMS.

**Source:** [CMS 2008–2010 Data Entrepreneurs' Synthetic Public Use File (DE-SynPUF)](https://www.cms.gov/Research-Statistics-Data-and-Systems/Downloadable-Public-Use-Files/SynPUFs/DE_Syn_PUF), **Sample 1**.

Download these five files, unzip them into `data/raw/`, and load each one as the table shown:

| File | Table name used in the SQL |
|---|---|
| `DE1_0_2008_Beneficiary_Summary_File_Sample_1.csv` | `2008_beneficiary_fixed` |
| `DE1_0_2009_Beneficiary_Summary_File_Sample_1.csv` | `2009_beneficiary` |
| `DE1_0_2008_to_2010_Inpatient_Claims_Sample_1.csv` | `inpatient_claims` |
| `DE1_0_2008_to_2010_Outpatient_Claims_Sample_1.csv` | `outpatient_claims` |
| `DE1_0_2008_to_2010_Prescription_Drug_Events_Sample_1.csv` | `prescription_drug_events` |

Expected row counts: 116,352 (2008 beneficiaries), 114,538 (2009 beneficiaries), 66,773 (inpatient), 790,790 (outpatient), 5,552,421 (prescription events).

The carrier claims and 2010 beneficiary files aren't used. Claims dated 2010 are ignored by the year filters.
