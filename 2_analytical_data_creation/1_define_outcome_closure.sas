
/*******************************************************************************
** Purpose: define primary outcome: nursing home closure   
*******************************************************************************/


/*******************************************************************************
* STEP 1: start from the POS candidate list, created in prep_POS.sas
  		  validate with MDS denominator
*******************************************************************************/

* initial count;
proc sql;
	select termination_year, count(*) as n_pos_dual_closed  
	from pos_termination_after2010_dedup 
	group by termination_year;
quit;

* restrict to MDS denominator;
proc sql;
	create table prep1 as 
	select a.*, b.last_target_dt, b.last_mds_year
	from pos_termination_after2010_dedup as a 
		JOIN nh_staffing_denom as b 
		on a.ccnnum = b.ccnnum;
quit;

proc sql;
	select termination_year, count(*) as n_mds_closed
	from prep1 
	group by termination_year;
quit;


/*******************************************************************************
* STEP 2: Validate with MDS date: 
		  last MDS target date cannot pass beyond termination date + 365 days 
*******************************************************************************/

data prep2;
	set prep1;
	if last_target_dt ne . and last_target_dt > termination_date + 365 then delete;
run; 

proc sql;
	select termination_year, count(*) as n_mds_closed2
	from prep2
	group by termination_year;
quit;



/*******************************************************************************
* STEP 3A: check for the needs to impute termination date
*******************************************************************************/

* start from the denom data;
* merge in closure;
proc sql;
	create table check_termination_gap as 
	select a.*, b.termination_date, b.termination_year, b.PGM_TRMNTN_CD, b.PRVDR_CTGRY_CD,
		(termination_date - a.last_target_dt) as gap,
		(case when calculated gap > 0 then calculated gap else calculated gap * -1 end) as abs_gap
	from nh_staffing_denom as a 
		left join prep2 as b 
		on a.ccnnum = b.ccnnum;
		
	select count(*), count(distinct ccnnum) from check_termination_gap;
quit;


* check the gap between the termination date and last MDS date;
%macro check;

proc univariate data = check_termination_gap noprint;
	where gap > 0 and gap ne .;
	var abs_gap;
	histogram abs_gap / odstitle = "gap = termination date - last MDS date";
	inset n mean std min max p10 P25 median p75 p90 p95 p99 / pos = ne;
quit;

proc univariate data = check_termination_gap noprint;
	where gap < 0 and gap ne .;
	var abs_gap;
	histogram abs_gap / odstitle = "gap = last MDS date - termination date";;
	inset n mean std min max p10 P25 median p75 p90 p95 p99 / pos = ne;
quit;		

* check how many termination date are beyond 365 days of last MDS days;
proc sql;
	select count(*)
	from check_termination_gap
	where gap > 365;
quit;

* check how many with last MDS days in each year but no termination;
proc sql;
	create table check as 
	select distinct ccnnum, last_mds_year, termination_date
	from check_termination_gap
	where termination_date = .;
quit;

proc sql;
	select last_mds_year, count(*)
	from check
	where termination_date eq .
	group by last_mds_year;
quit;

%mend check;
%check;


/*******************************************************************************
* STEP 3B: impute the termination date when the dates are too apart (i.e. >6mos)

1) If the MDS assessments continue for more than 6 months after the POS termination date, impute the termination date
For this, we may also want to make sure that the # and cadence of assessments is reasonable. That is, there is not just 1 or 2 random assessment after the termination date, which could be an error. This is related to question #2 below.
2) If the MDS assessments stop more than 6 months before the POS termination date (or there is not termination date in POS), impute the termination date
3) If the MDS assessments stop in a certain year before 2023 but there was a CHOW (which is ~60%) then assume they are open for the entire period (this would be the exception for case #2)
*******************************************************************************/

* merge with CHOW variables (see prep_POS.sas);

proc sql;
	create table check_termination_gap2 as 
	select a.*, b.chow_count
	from check_termination_gap as a 
		left join pos_unique_ccn as b 
		on a.ccnnum = b.ccnnum;
quit;

* impute the termination dates, flag the ones that need further check;

data check_termination_gap3;
	set check_termination_gap2;

	* case 1;
	if gap < -180 and gap ne . then 
		do;
		ind_check1 = 1;
		termination_date_imputed = last_target_dt + 14;
		end;

	* case 2;
	else if gap > 180 and gap ne . then 
		do;
		ind_check2 = 1;
		termination_date_imputed = last_target_dt + 14;
		end;

	* case 3;
	else if gap eq . and last_mds_year < 2022 then 
		do;
		if chow_count = 0 then 
			do;
			ind_check3 = 1;
			termination_date_imputed = last_target_dt + 14;
			end;
			else if chow_count > 0 then last_target_dt = 23375 /*12/31/2023*/;
		end;
		
	gap_new = termination_date_imputed - last_target_dt;
run;

proc means data = check_termination_gap3 n nmiss min mean max;
	var gap: chow_count ind_check: termination_date_imputed;
run;


* compile a new list of closures;
data prep3;
	set check_termination_gap3;
	if termination_date ne . or termination_date_imputed ne .;

	termination_date_final = termination_date;
	if termination_date_imputed ne . then termination_date_final = termination_date_imputed;
	
	termination_year_final = year(termination_date_final);
run; 

proc sql;
	select termination_year_final, count(*) as n_mds_closed2
	from prep3
	group by termination_year_final;
quit;

proc sql;
	select count(*), count(distinct ccnnum)
	from prep3;
quit;

/*******************************************************************************
* STEP 4: Validate with lat-lon data
*******************************************************************************/

* merge the last observed year location in LTCFocus (see prep_LTCFocus.sas);
proc sql;
	create table prep4 as 
	select a.*, b.last_observed_year, b.nhlat, b.nhlong
	from prep3 as a 
		left join ltcfocus_ccn_last_year_lat_lon as b 
		on a.ccnnum = input(b.ccn, best32.);
quit;

%checkmiss(prep4);


* merge all newly-opened NH coords, in the year after the termination year;
proc sql;
	create table cartesian as 
	select a.*, b.nhlat as lat, b.nhlong as long
	from prep4 as a 
		left join ltcfocus_year_new_lat_lon as b 
		on a.termination_year_final + 1 = b.year;
quit;

* check the distance between the closed and the newly-opened NHs;
data cartesian_prep;
	set cartesian;
	distance_km = geodist(nhlat, nhlong, lat, long);
run;

proc means data = cartesian_prep n nmiss mean min max median;
	var distance_km;
run;

* keep that does not have newly-opened within 0.1km and other distances;
proc sql;
	create table nh_closure as 
	select distinct ccnnum, termination_date, termination_year, PRVDR_CTGRY_CD, PGM_TRMNTN_CD,
		termination_date_final, termination_year_final, ind_check1, ind_check2, ind_check3
	from cartesian_prep
	where ccnnum not in (
		select distinct ccnnum
		from cartesian_prep
		where distance_km <= 0.1 and distance_km ne .);
quit;

proc sql;
	select count(*), count(distinct ccnnum)
	from nh_closure;
quit;

proc sql;
    create table new_table as
    select *, count(*) as n
    from nh_closure
    group by ccnnum;
quit;

proc print data = new_table;
	where n > 1;
run;

proc sort data = nh_closure;
	by ccnnum descending termination_date;
run;

data nh_closure_nodup;
	set nh_closure;
	by ccnnum;
	if first.ccnnum;
run;

proc sql;
	select count(*), count(distinct ccnnum)
	from nh_closure_nodup;
quit; 


proc sql;
	select termination_year_final, count(*) as n_closure_final
	from nh_closure_nodup
	group by termination_year_final;
quit;


/*******************************************************************************
* count closure within the study sample, as requested by reviewers
*******************************************************************************/
* 1919 -> restricted to 571;
proc sql;
	select count(*), count(distinct ccnnum)
	from prep3;
quit;

proc sql;
	select count(distinct a.ccnnum)
	from prep3 as a
	join (
		select distinct ccnnum 
		from nh_staffing_analytic_qtr_lvl
		where mandate_category in (1, 2, 3)
		) as b
		on a.ccnnum = b.ccnnum;
quit;


* 1894 -> restricted to 569;
proc sql;
	select count(*), count(distinct ccnnum)
	from nh_closure_nodup;
quit; 

proc sql;
	select count(distinct a.ccnnum)
	from nh_closure_nodup as a
	join (
		select distinct ccnnum 
		from nh_staffing_analytic_qtr_lvl
		where mandate_category in (1, 2, 3)
		) as b
		on a.ccnnum = b.ccnnum;
quit;



