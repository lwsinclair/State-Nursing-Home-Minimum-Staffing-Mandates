
/*******************************************************************************
** Purpose:    
	* import state HPRD status
*******************************************************************************/

/*******************************************************************************
* import 
*******************************************************************************/

proc import datafile = "%trim(&filepath)/HPRD_updated_250530.csv"
			out = hprd 
			dbms = csv
			replace;
			guessingrows = max;
quit;

%varlist(hprd);


data hprd;
	set hprd (rename = (
		_HPRD_2010 = HPRD_2010
		_HPRD_2011 = HPRD_2011
		_HPRD_2012 = HPRD_2012
		_HPRD_2013 = HPRD_2013
		_HPRD_2014 = HPRD_2014
		_HPRD_2015 = HPRD_2015
		_HPRD_2016 = HPRD_2016
		_HPRD_2017 = HPRD_2017
		_HPRD_2018 = HPRD_2018
		_HPRD_2019 = HPRD_2019
		_HPRD_2020 = HPRD_2020
		_HPRD_2021 = HPRD_2021
		_HPRD_2022 = HPRD_2022
		CHANGE__2023_2010_ = change
		EFFECTIVE_DATE__REFERS_TO_CURREN = EFFECTIVE_DATE  ));
run;

%varlist(hprd);

proc print data = hprd; run;

/*******************************************************************************
* create a state-level status data
*******************************************************************************/
%macro make_wide;

data state_hprd_status_updated;
	set hprd (keep = STATE MANDATE_CATEGORY HPRD_: EFFECTIVE_DATE);
	
	/* prepare the mandate level - since no state reverse the mandate, just keep 2022 */
		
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
	

	/* the effective year will always be the same as the year in the effective date */
	effective_year_real = effective_year;
		
	/* the effective quarter will always be the same as the quarter in the effective date */
	effective_qtr_real = (year(effective_dt) - 2010) * 4 + qtr(effective_dt);
		
	/* mandate category: no, pre-2010, post-2010 */
	if effective_year_real = . then mandate = 0; /* no mandate */
		else if effective_year_real < 2010 then mandate = 2; /* Mandate before 2010 */
		else if effective_year_real ge 2010 then mandate = 1; /* Mandate after 2010 */
		
	if effective_year_real ne . and effective_year_real ge 2017 then mandate_after_2017 = 1;
		else mandate_after_2017 = 0;

	/* years of mandate */
	years_mandate = 2024 - effective_year_real;
	if years_mandate = . then years_mandate = 0;
		
run;

proc print data = state_hprd_status_updated; run;

proc freq data = state_hprd_status_updated;
	tables MANDATE_CATEGORY mandate mandate_after_2017;
run;

proc freq data = state_hprd_status_updated;
	where MANDATE_CATEGORY in (2, 3);
	tables effective_year_real;
run;

proc freq data = state_hprd_status_updated;
	where MANDATE_CATEGORY = 1;
	tables effective_year_real;
run;

%mend make_wide;
%make_wide;
