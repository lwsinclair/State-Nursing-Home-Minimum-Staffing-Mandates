/*******************************************************************************
** Purpose:
	* import state HPRD status  (from 1_data_processing/4_prep_HPRD_mandate.sas)
**
** Adapted for a self-contained Jenner run:
**   - the imported `hprd` table is built inline with a small DATALINES sample
**     in place of PROC IMPORT of "%trim(&filepath)/HPRD_state_mandate.csv",
**     so the bundle runs with no external files
**   - the %varlist(hprd) helper call (an external autoexec macro) is omitted
**   The %make_wide effective-date cleaning logic is the author's, unchanged.
*******************************************************************************/

/*******************************************************************************
* sample HPRD state-mandate input (column shape matches HPRD_state_mandate.xlsx)
*   EFFECTIVE_DATE is character: either a 4-digit year or an mm/dd/yyyy date
*******************************************************************************/
data hprd;
	length STATE $20 MANDATE_CATEGORY 8 EFFECTIVE_DATE $10 HPRD_before HPRD_after HPRD_direct_care 8;
	infile datalines dsd truncover;
	input STATE $ MANDATE_CATEGORY EFFECTIVE_DATE $ HPRD_before HPRD_after HPRD_direct_care;
	datalines;
Alabama,1,,,,
Alaska,1,,,,
Arizona,2,01/01/2014,0.30,0.54,0.48
Arkansas,3,07/01/2019,0.38,0.50,0.48
California,4,2010,0.40,0.40,3.20
Colorado,2,08/15/2021,0.20,0.45,0.45
Connecticut,3,2016,1.90,3.00,3.00
Delaware,2,06/30/2022,0.25,0.36,0.36
Florida,4,2010,2.50,2.50,2.50
Georgia,1,,,,
Hawaii,2,03/01/2018,0.30,0.40,0.40
Idaho,1,,,,
Illinois,3,01/01/2020,3.40,3.80,3.80
;
run;

/*******************************************************************************
* create a state-level status data
*******************************************************************************/
%macro make_wide;

data state_hprd_status_updated;
	set hprd (keep = STATE MANDATE_CATEGORY HPRD_: EFFECTIVE_DATE);

	/* clean effective date */
	if length(Effective_date) = 4 then
		do;
			effective_year = input(substr(Effective_date, 1, 4), 4.);
			effective_dt = mdy(1, 1, effective_year);
			effective_quarter = qtr(effective_dt);
		end;
		else
			do;
				effective_dt = input(Effective_date, mmddyy10.);
				effective_year = year(effective_dt);
				effective_quarter = qtr(effective_dt);
			end;
	format effective_dt mmddyy10.;

	effective_qtr = (year(effective_dt) - 2010) * 4 + qtr(effective_dt);

run;

%mend make_wide;
%make_wide;

proc print data = state_hprd_status_updated;
	var STATE MANDATE_CATEGORY effective_dt effective_year effective_quarter effective_qtr;
run;
