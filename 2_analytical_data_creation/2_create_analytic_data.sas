/*******************************************************************************
** Purpose:    
	* create analytical data by merging all pre-processed data together
*******************************************************************************/

/*******************************************************************************
* STEP 1: start from the data structure, created in prep_MDS.sas
		  merge state mandate status
*******************************************************************************/

proc sql;
	select count(*), count(distinct ccnnum) from nh_staffing_denom_yr;
quit;

* merge in state mandate status (prep_HPRD.sas);
proc sql;
	create table nh_staffing_prep1 as 
	select a.*, b.*
	from nh_staffing_denom_yr as a 
		left join state_hprd_status_updated as b 
		on a.state = b.state;
	
	select count(*), count(distinct ccnnum) from nh_staffing_prep1;
quit;

%checkmiss(nh_staffing_prep1);

/*******************************************************************************
* STEP 2: merge in closure date
*******************************************************************************/

proc sql;
	create table nh_staffing_prep2 as 
	select a.*, b.*
	from nh_staffing_prep1 as a 
		left join nh_closure_nodup as b 
		on a.ccnnum = b.ccnnum;
		
	select count(*), count(distinct ccnnum) from nh_staffing_prep2;
quit;

* set closure indicators;
data nh_staffing_prep3;
	set nh_staffing_prep2;
	
	if year < first_mds_year then closed_yr = .;
		else if year >= first_mds_year then closed_yr = 0;
	if closed_yr = 0 and termination_year_final ne . and year GE termination_year_final then closed_yr = 1;
run;

proc sql;
	select count(*), count(distinct ccnnum) from nh_staffing_prep3;
quit;



/*******************************************************************************
* STEP 3: merge in cost report data (NEW, used new allocated-to-calendar-year data)
*******************************************************************************/

proc sql;
	create table nh_staffing_prep4 as 
	select a.*, b.NREPORTS, 
		   case when b.NREPORTS = . then 0 else 1 end as nomiss_hcris,
		   b.NETPATREV/1000 as NETPATREV,
		   b.OTHINC/1000 as OTHINC,
		   b.INCOME/1000 as INCOME,
		   b.OPEXP/1000 as OPEXP,
		   b.OTHEXP/1000 as OTHEXP,
		   b.TOTCOST/1000 as TOTCOST,
		   b.MARGIN, 
		   b.total_fte_per_bed,
		   b.exp_labor/1000 as exp_labor,
		   b.exp_capital/1000 as exp_capital
	from nh_staffing_prep3 as a 
		left join hcris_merged_snfyear_2000_2023 as b 
		on a.ccnnum = b.ccnnum and a.year = b.year;
		
	select count(*), count(distinct ccnnum) from nh_staffing_prep4;
quit;


* report number of sample for each year;
proc sql;
	select count(distinct ccnnum) as n 
	from nh_staffing_prep4
	where closed_yr ne .; 

	select count(distinct ccnnum) as n 
	from nh_staffing_prep4
	where nomiss_hcris = 1;
	
	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep4
	where closed_yr ne .
	group by year;

	
	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep4
	where nomiss_hcris = 1
	group by year;

quit;

* count the frequency of imputation;
proc sql;
	select count(distinct ccnnum) as n_ind1	from nh_staffing_prep4 where nomiss_hcris = 1 and ind_check1 = 1;
	select count(distinct ccnnum) as n_ind2	from nh_staffing_prep4 where nomiss_hcris = 1 and ind_check2 = 1;
	select count(distinct ccnnum) as n_ind3	from nh_staffing_prep4 where nomiss_hcris = 1 and ind_check3 = 1;
quit;


/*******************************************************************************
* STEP 3B: flag the NHs that have >50% study period covered in cost report data
*******************************************************************************/
proc sql;
	create table subset as 
	select *
	from nh_staffing_prep4
	where ccnnum in (
		select distinct ccnnum
		from nh_staffing_prep4
		where NOMISS_HCRIS = 1);
		
	select count(distinct ccnnum) as n 
	from subset;
quit;

data check;
	set subset
		(keep = ccnnum year state_cd mandate closed_yr NOMISS_HCRIS);
	/* keep only elig period - years after opening until closed - note closed is set to 1 in the year after closing so this works */		
	if closed_yr = 0; 
	if year > 2021 then delete;
run;

* check #years of having cost report data;
proc sql;
	create table hcris_years as 
	select ccnnum, count(*) as n_elig_year, 
		sum(NOMISS_HCRIS) as n_hcris_year,
		(calculated n_hcris_year * 100 / calculated n_elig_year) as pct_hcris,
		(case when calculated pct_hcris > 50 then 1 else 0 end) as hcris_at_least_half
	from check
	group by ccnnum;
quit;

proc print data = hcris_years (obs = 100); run;

proc univariate data = hcris_years noprint;
	var pct_hcris;
	histogram pct_hcris / odstitle = "Ratio: years with cost report / years of operation";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;

* merge the pct and flag NH with >50% cost report;
proc sql;
	create table nh_staffing_prep4b as 
	select a.*, b.pct_hcris, b.hcris_at_least_half
	from nh_staffing_prep4 as a 
		left join hcris_years as b 
		on a.ccnnum = b.ccnnum
	order by year, state, ccnnum;
		
	select count(*), count(distinct ccnnum) from nh_staffing_prep4b;
quit;

data nh_staffing_prep4c;
	set nh_staffing_prep4b;
	if hcris_at_least_half = 1;
run;


proc sql;
	select count(distinct ccnnum) as n 
	from nh_staffing_prep4c;
	
	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep4c
	where nomiss_hcris = 1
	group by year;

quit;

/*******************************************************************************
* STEP 3C: Winsorize financial variables - by year and by state
*******************************************************************************/

%macro get_pct(varname);

	proc univariate data=nh_staffing_prep4c noprint;
		by year state;
		var &varname.;
		output out=pct_&varname 
			p1=p1_&varname  p99=p99_&varname
			p5=p5_&varname  p95=p95_&varname
			p10=p10_&varname p90=p90_&varname;
	run;


%mend get_pct;
%get_pct(NETPATREV);
%get_pct(OTHINC);
%get_pct(INCOME);
%get_pct(OPEXP);
%get_pct(OTHEXP);
%get_pct(TOTCOST);
%get_pct(MARGIN);
%get_pct(exp_labor);
%get_pct(exp_capital);


data percentiles_all;
    merge 
		pct_NETPATREV
		pct_OTHINC
		pct_INCOME
		pct_OPEXP
		pct_OTHEXP
		pct_TOTCOST
		pct_MARGIN
		pct_exp_labor
		pct_exp_capital
		;
run;



proc sql;
	create table nh_staffing_prep4d_prep as 
	select a.*, b.*
	from nh_staffing_prep4c as a 
		join percentiles_all as b 
		on a.year = b.year and a.state = b.state;
quit;


%macro winsorize(vars);
    data nh_staffing_prep4d;
        set nh_staffing_prep4d_prep;

        %let i = 1;
        %do %while(%scan(&vars, &i) ne );
            %let var = %scan(&vars, &i);
            
			if &var = . then &var._w1 = .;
			else if &var < p1_&var then &var._w1 = p1_&var;
            else if &var > p99_&var then &var._w1 = p99_&var;
            else &var._w1 = &var;
			
			if &var = . then &var._w5 = .;
			else if &var < p5_&var then &var._w5 = p5_&var;
            else if &var > p95_&var then &var._w5 = p95_&var;
	        else &var._w5 = &var;
		
			if &var = . then &var._w10 = .;
			else if &var < p10_&var then &var._w10 = p10_&var;
            else if &var > p90_&var then &var._w10 = p90_&var;
	        else &var._w10 = &var;
			
            %let i = %eval(&i + 1);
        %end;
		
		/* positive net margin indicator */
		positive_margin = (margin_w5 > 0);		
		pos_capital_exp = (exp_capital_w5 > 0);
		pos_labor_exp = (exp_labor_w5 > 0);
		
		if margin_w5 = . then positive_margin = . ;
		if exp_capital_w5 = . then pos_capital_exp = . ;
		if exp_labor_w5 = . then pos_labor_exp = . ;
		
		/* log transformed */
		ln_capital_exp = log(exp_capital_w5);
			if exp_capital_w5 = 0 then ln_capital_exp = log(1);
		ln_labor_exp = log(exp_labor_w5);
			if exp_labor_w5 = 0 then ln_labor_exp = log(1);
		
		drop p1_: p5_: p10_: p90_: p95_: p99_: ;
    run;
%mend;

%winsorize(NETPATREV OTHINC INCOME OPEXP OTHEXP TOTCOST MARGIN exp_labor exp_capital);


proc sql;
	select count(*), count(distinct ccnnum) from nh_staffing_prep4d;
quit;

proc means data = nh_staffing_prep4d;
	var NETPATREV: OTHINC: INCOME: OPEXP: OTHEXP: TOTCOST: MARGIN: 
		exp_labor: exp_capital:;
run;



/*******************************************************************************
* STEP NEW: exclude states based on their mandate status
*******************************************************************************/

* remove always mandate states;
data nh_staffing_prep4e;
	set nh_staffing_prep4d;
	if hcris_at_least_half = 1;
	if mandate_category ne 4;
run;

data nh_staffing_prep4f;
	set nh_staffing_prep4e;
	if mandate_category ne 5;
run;

data nh_staffing_prep4g;
	set nh_staffing_prep4f;
	if STATE_CD not in ("HI", "AK", "DC");
run;


proc sql;
	select count(distinct ccnnum) as n 
	from nh_staffing_prep4e;
	
	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep4e
	where nomiss_hcris = 1
	group by year;

	
	select count(distinct ccnnum) as n 
	from nh_staffing_prep4f;
	*6224;
	
	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep4f
	where nomiss_hcris = 1
	group by year;
	
	select count(distinct ccnnum) as n 
	from nh_staffing_prep4g;
	*6180;
	
	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep4g
	where nomiss_hcris = 1
	group by year;

quit;


/*******************************************************************************
* STEP NEW: merge in PBJ data
*******************************************************************************/

proc sql;
	create table nh_staffing_prep4h as 
	select a.*, b.hprd_cna, b.hprd_lpn, b.hprd_rn, b.total_hprd, b.total_hours,
		case when total_hprd ne . then 1 else 0 end as nomiss_pbj
	from nh_staffing_prep4g as a 
		left join pbj_ccn_yr as b 
		on a.ccnnum = input(b.ccn, best32.) and a.year = b.year;
quit;

* report number of sample for each year;

proc sql;
	select count(distinct ccnnum) as n 
	from nh_staffing_prep4h
	where closed_yr ne .;
	
	select count(distinct ccnnum) as n 
	from nh_staffing_prep4h
	where nomiss_hcris = 1 and hcris_at_least_half = 1 and nomiss_pbj = 1;

	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep4h
	where closed_yr ne .
	group by year;
	
	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep4h
	where nomiss_hcris = 1 and hcris_at_least_half = 1 and nomiss_pbj = 1
	group by year;
			
	select count(distinct ccnnum) as n 
	from nh_staffing_prep4h
	where 
		(mandate_category = 1 or (mandate_category > 1 and mandate_after_2017 = 1));
	
	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep4h
	where nomiss_pbj = 1 and 
		(mandate_category = 1 or (mandate_category > 1 and mandate_after_2017 = 1))
	group by year;
	

quit;



/*******************************************************************************
* STEP NEW: merge in patient quantity from LTCFocus
*******************************************************************************/

proc sql;
	create table nh_staffing_prep4i as 
	select a.*, b.occpct, b.totbeds_num, b.pat_quantity/1000 as pat_quantity
	from nh_staffing_prep4h as a 
		left join ltcfocus_all_nodups as b 
		on a.ccnnum = input(b.ccn, best32.) and a.year = b.year;
quit;

proc means data = nh_staffing_prep4i n nmiss min mean max;
	var pat_quantity occpct totbeds_num pat_quantity;
run;

* report number of sample for each year;

proc sql;
	select count(distinct ccnnum) as n 
	from nh_staffing_prep4i
	where closed_yr ne .;
quit;





/*******************************************************************************
* STEP 4: expand to quarter data
*******************************************************************************/
%macro expand;

data nh_staffing_prep5;
		set nh_staffing_prep4i 
			(drop = hprd_cna hprd_lpn hprd_rn total_hprd nomiss_pbj);
		
		first_mds_qtr_since = (first_mds_year-2010)*4 + first_mds_year_qtr;
		termination_qtr_since = (termination_year_final-2010)*4 + qtr(termination_date_final);
		
		%do i = 1 %to 4;
			qtr = &i.;
			qtr_since = (year-2010)*4 + qtr;
					
			* indicator for whether the facility is closed in that quarter;
			if qtr_since < first_mds_qtr_since then closed_qtr = .;
				else if qtr_since >= first_mds_qtr_since then closed_qtr = 0;
			
			if closed_qtr = 0 and termination_year_final ne . 
				and qtr_since GE termination_qtr_since then closed_qtr = 1;
			output;
		%end;
run;

proc sort data = nh_staffing_prep5;
	by ccnnum year qtr;
run;

%mend expand;
%expand;



/*******************************************************************************
* STEP 5: merge in PBJ data
*******************************************************************************/

proc sql;
	create table nh_staffing_prep6 as 
	select a.*, b.hprd_cna, b.hprd_lpn, b.hprd_rn, b.total_hprd, b.total_hours,
		case when total_hprd ne . then 1 else 0 end as nomiss_pbj
	from nh_staffing_prep5 as a 
		left join pbj_ccn_qtr as b 
		on a.ccnnum = input(b.ccn, best32.) and a.year = b.year and a.qtr = b.qtr;
quit;

* report number of sample for each year;

proc sql;
	select count(distinct ccnnum) as n 
	from nh_staffing_prep6
	where closed_qtr ne .;
	
	select count(distinct ccnnum) as n 
	from nh_staffing_prep6
	where nomiss_hcris = 1 and hcris_at_least_half = 1 and nomiss_pbj = 1;

	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep6
	where closed_qtr ne .
	group by year;

	
	select year, count(distinct ccnnum) as n 
	from nh_staffing_prep6
	where nomiss_hcris = 1 and hcris_at_least_half = 1 and nomiss_pbj = 1
	group by year;
	

quit;


* report number of imputation;
proc sql;
	select count(distinct ccnnum)
	from nh_staffing_prep4
	where ind_check1 = 1 and nomiss_hcris = 1;
	
	select count(distinct ccnnum)
	from nh_staffing_prep4
	where ind_check2 = 1 and nomiss_hcris = 1;

	select count(distinct ccnnum)
	from nh_staffing_prep4
	where ind_check3 = 1 and nomiss_hcris = 1;
quit;


/*******************************************************************************
* STEP 5: organize & export
*******************************************************************************/

* year-level;
data nh_staffing_analytic_yr_lvl;
	retain ccnnum year;
	set nh_staffing_prep4i;
	format first_target_dt last_target_dt termination_date mmddyy10.;
run;

proc export data = nh_staffing_analytic_yr_lvl
			outfile =  "nh_staffing_yr_lvl_new.dta"
			dbms = stata 
			replace;
quit;


* quarter level;
data nh_staffing_analytic_qtr_lvl;
	retain ccnnum year qtr;
	set nh_staffing_prep6;
	format first_target_dt last_target_dt termination_date mmddyy10.;
run;

proc export data = nh_staffing_analytic_qtr_lvl
			outfile =  "nh_staffing_qtr_lvl_new.dta"
			dbms = stata 
			replace;
quit;



/*******************************************************************************
* STEP 6: histogram
*******************************************************************************/


proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var margin_w1;
	histogram margin_w1 / odstitle = "Margin (winsorized at 1/99)";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;


proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var margin_w5;
	histogram margin_w5 / odstitle = "Margin (winsorized at 5/95)";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;


proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var margin_w10;
	histogram margin_w10 / odstitle = "Margin (winsorized at 10/90)";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;




proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var exp_capital_w1;
	histogram exp_capital_w1 / odstitle = "Capital Expenses ($ thousand, winsorized at 1/99)";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;



proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var exp_labor_w1;
	histogram exp_labor_w1 / odstitle = "Labor Expenses ($ thousand, winsorized at 1/99)";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;



proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var exp_capital_w5;
	histogram exp_capital_w5 / odstitle = "Capital Expenses ($ thousand, winsorized at 5/95)";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;



proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var exp_labor_w5;
	histogram exp_labor_w5 / odstitle = "Labor Expenses ($ thousand, winsorized at 5/95)";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;



proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var exp_capital_w10;
	histogram exp_capital_w10 / odstitle = "Capital Expenses ($ thousand, winsorized at 10/90)";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;



proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var exp_labor_w10;
	histogram exp_labor_w10 / odstitle = "Labor Expenses ($ thousand, winsorized at 10/90)";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = ne;
quit;

