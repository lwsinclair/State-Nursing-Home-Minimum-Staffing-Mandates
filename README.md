# State-Nursing-Home-Minimum-Staffing-Mandates
This repository includes code for reproducing the datasets and output in our paper on state nursing home minimum staffing mandates.

**Please find the article using link:**

https://www.healthaffairs.org/doi/full/10.1377/hlthaff.2025.01223

**Citation:**

State Nursing Home Minimum Staffing Mandates: Increased Staff Levels, Minimal Impact On Finances And Closures, 2010–23
Rachel M. Werner, Xinwei Chen, Norma B. Coe, and Andrew R. Olenski
Health Affairs 2026 45:3, 269-277

## Data sources

* [LTCFocus](https://ltcfocus.org/data)

* [Provider of Service file (POS)](https://data.cms.gov/provider-characteristics/hospitals-and-other-facilities/provider-of-services-file-hospital-non-hospital-facilities)

* Minimum Data Set (MDS) 3.0

* [SNF Cost Report](https://www.cms.gov/data-research/statistics-trends-and-reports/cost-reports/cost-reports-fiscal-year)
  
* [Staffing Data Submission Payroll Based Journal (PBJ)](https://www.cms.gov/medicare/quality/nursing-home-improvement/staffing-data-submission)

* [State nursing home staffing mandate policies](https://github.com/rwerner-upenn/State-Nursing-Home-Minimum-Staffing-Mandates/blob/main/HPRD_state_mandate.xlsx)
  
The dataset compiles state-level nursing home staffing mandate policies from 2010–2023, including mandate timing and required staffing levels by staff type, and categorizes states based on mandate adoption or update status. Please cite this repository before use.
  

## Steps of recreating the analytic dataset and analysis output

1. Download the required data files

2. Modify the file paths to the data files

3. Run the code in each code folder (The authors use SAS version 9.4 and Stata version 18).
