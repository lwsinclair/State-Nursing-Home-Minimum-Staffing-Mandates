
/*******************************************************************************
** Purpose:    
	* import state HPRD status
*******************************************************************************/

/*******************************************************************************
* import 
*******************************************************************************/

proc import datafile = "%trim(&filepath)/HPRD_state_mandate.csv"
			out = hprd 
			dbms = csv
			replace;
			guessingrows = max;
quit;

%varlist(hprd);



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
