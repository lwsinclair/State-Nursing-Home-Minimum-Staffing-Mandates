
/*******************************************************************************
** Purpose:    
	* summarize facility characteristics at facility and state level
*******************************************************************************/


/*******************************************************************************
*  Start from the denominator - all NHs in MDS 2010-2023 
*******************************************************************************/
proc sql;
	create table nh_denom as 
	select distinct ccnnum, STATE_CD, mandate_category, mandate, mandate_after_2017, effective_year_real
	from nh_staffing_analytic_yr_lvl;

	select count(distinct ccnnum) from nh_denom;
quit;

/*******************************************************************************
*  Merge with LTCFocus to get baseline NH characteristics
*******************************************************************************/

proc sql;
	create table nh_denom_characteristics as 
	select a.*,
		b.paymcaid, b.paymcare, b.occpct, b.totbeds_num, b.part_of_a_chain, b.profit_yn, b.hospital_based_ltc,
		b.year as actual_ltcfocus_year, 
		a.ltcfocus_year - b.year as real_gap,
		(case when b.year = . then 999
			  when a.ltcfocus_year >= b.year then a.ltcfocus_year - b.year 
		      when a.ltcfocus_year < b.year then b.year - a.ltcfocus_year
			  else . end) as abs_gap
	from nh_denom as a 
		left join ltcfocus_all as b
		on a.ccnnum = input(b.ccn, 32.)
	order by ccnnum, abs_gap, actual_ltcfocus_year DESC;
quit;

proc freq data = nh_denom_characteristics;
	tables real_gap * abs_gap / missing nocol norow nopercent;
run;


data nh_denom_characteristics_2;
	set nh_denom_characteristics;
	by ccnnum abs_gap DESCENDING actual_ltcfocus_year;
	if first.ccnnum;
	missing_ltcfocus = (actual_ltcfocus_year = .);
run;

proc freq data = nh_denom_characteristics_2;
	tables mandate * (real_gap abs_gap) / missing nocol norow nopercent;
run;


proc freq data = nh_denom_characteristics_2;
	tables actual_ltcfocus_year mandate_category part_of_a_chain profit_yn hospital_based_ltc actual_ltcfocus_year missing_ltcfocus;
run;

proc means data = nh_denom_characteristics_2;
	var paymcaid paymcare totbeds_num;
run;



/*******************************************************************************
*  Impute missing values with POS
*******************************************************************************/
proc sql;
	create table nh_denom_characteristics_2b as 
	select a.*, 
			b.tot_bed as tot_bed_pos,
			b.part_of_a_chain as part_of_a_chain_pos,
			b.profit as profit_pos,
			b.hospbase as hospbase_pos
	from nh_denom_characteristics_2 as a 
		left join pos_characteristics as b
		on a.ccnnum = b.ccnnum;
quit;

proc means data = nh_denom_characteristics_2b n nmiss min max mean;
	var totbeds_num part_of_a_chain profit_yn hospital_based_ltc;
run;

data nh_denom_characteristics_2c;
	set nh_denom_characteristics_2b;
	if totbeds_num = . then totbeds_num = tot_bed_pos;
	if part_of_a_chain = . then part_of_a_chain = part_of_a_chain_pos;
	if profit_yn = . then profit_yn = profit_pos;
	if hospital_based_ltc = . then hospital_based_ltc = hospbase_pos;		
run;

proc means data = nh_denom_characteristics_2c n nmiss min max mean;
	var totbeds_num part_of_a_chain profit_yn hospital_based_ltc;
run;


/*******************************************************************************
*  Merge with PBJ to baseline HPRD variables
*  Further classify NH in mandate states by their distance to mandate level
*******************************************************************************/

proc sql;
	create table nh_denom_characteristics_3 as 
	select a.*,
		b.hprd_cna, b.hprd_lpn, b.hprd_rn, b.total_hprd,
		case when total_hprd eq . then 1 else 0 end as missing_pbj,
		b.year as actual_pbj_year, 
		(case when b.year = . then 999
			  else b.year - 2017 end) as gap
	from nh_denom_characteristics_2c as a 
		left join pbj_ccn_yr as b
		on a.ccnnum = input(b.ccn, best32.)
	order by ccnnum, gap;
quit;

proc freq data = nh_denom_characteristics_3;
	tables actual_pbj_year * gap / missing nocol norow nopercent;
run;

data nh_denom_characteristics_4;
	set nh_denom_characteristics_3;
	by ccnnum gap;
	if first.ccnnum;
run;

proc freq data = nh_denom_characteristics_4;
	tables mandate mandate_distance;
quit;

/*******************************************************************************
*  Merge with Cost report data 
*******************************************************************************/

proc sql;
	create table nh_denom_characteristics_5 as 
	select a.*,
		   case when b.MARGIN_w5 = . then 1 else 0 end as missing_hcris,
		   b.NETPATREV_w5 as NETPATREV,
		   b.OTHINC_w5 as OTHINC, 
		   b.INCOME_w5 as INCOME, 
		   b.OPEXP_w5 as OPEXP, 
		   b.OTHEXP_w5 as OTHEXP, 
		   b.TOTCOST_w5 as TOTCOST, 
		   b.MARGIN_w5 as MARGIN,
		   b.positive_margin,
		   b.year as actual_hcris_year, 
		   a.ltcfocus_year - b.year as real_gap,
		   (case when a.ltcfocus_year >= b.year then a.ltcfocus_year - b.year else b.year - a.ltcfocus_year end) as abs_gap
	from nh_denom_characteristics_4 (drop = real_gap abs_gap) as a 
		left join nh_staffing_analytic_yr_lvl as b
		on a.ccnnum = b.ccnnum
	order by ccnnum, abs_gap, actual_hcris_year DESC;
quit;


proc freq data = nh_denom_characteristics5;
	tables mandate * (real_gap abs_gap) / missing nocol norow nopercent;
run;


data nh_denom_characteristics_6;
	set nh_denom_characteristics_5;
	by ccnnum abs_gap DESCENDING actual_hcris_year;
	if first.ccnnum;
run;

proc freq data = nh_denom_characteristics_6;
	tables missing_hcris;
run;

proc means data = nh_denom_characteristics_6 n nmiss min mean max;
run;


proc sql;
	create table nh_denom_characteristics_6b as 
	select a.*,
		   b.exp_labor_w5 as exp_labor,
		   b.exp_capital_w5 as exp_capital,
		   b.ln_capital_exp,
		   b.ln_labor_exp,
		   b.year as actual_hcris_year2, 
		   (case when a.ltcfocus_year2 >= b.year then a.ltcfocus_year2 - b.year else b.year - a.ltcfocus_year2 end) as abs_gap2
	from nh_denom_characteristics_6 as a 
		left join nh_staffing_analytic_yr_lvl as b
		on a.ccnnum = b.ccnnum
	order by ccnnum, abs_gap2, actual_hcris_year2 DESC;
quit;

data nh_denom_characteristics_6c;
	set nh_denom_characteristics_6b;
	by ccnnum abs_gap2 DESCENDING actual_hcris_year2;
	if first.ccnnum;
run;

/*******************************************************************************
*  Add an indicator for whether the NH closed during the time period
*******************************************************************************/
proc sql;
	create table nh_denom_characteristics_7 as 
	select a.*, 
		(case when b.closed = 1 then 1 else 0 end) as closed
	from nh_denom_characteristics_6c as a 
		left join (
			select distinct ccnnum, 1 as closed
			from nh_staffing_analytic_yr_lvl
			where closed_yr = 1 ) as b 
			on a.ccnnum = b.ccnnum;
quit;


proc sql;
	create table nh_denom_characteristics_8 as 
	select a.*, 
		(case when b.opened_after_2017 = 1 then 1 else 0 end) as opened_after_2017,
		(case when c.closed_before_2017 = 1 then 1 else 0 end) as closed_before_2017
	from nh_denom_characteristics_7 as a 
		left join (
			select distinct ccnnum, 1 as opened_after_2017
			from nh_staffing_analytic_yr_lvl
			where first_mds_year ge 2017) as b 
			on a.ccnnum = b.ccnnum
		left join (
			select distinct ccnnum, 1 as closed_before_2017
			from nh_staffing_analytic_yr_lvl
			where termination_year ne . and termination_year lt 2017) as c
			on a.ccnnum = c.ccnnum;
		
quit;


/*******************************************************************************
*  Export for reporting
*******************************************************************************/

proc export data = nh_denom_characteristics_8
			outfile = "nh_denom_characteristics_updated.csv"
			dbms = csv 
			replace;
quit;


proc export data = xtemp.nh_denom_characteristics_8
			outfile =  "nh_denom_characteristics_updated.dta"
			dbms = stata 
			replace;
quit;


/*******************************************************************************
*  Collapse to state level
*******************************************************************************/

proc sql;
	create table state_characteristics as 
	select state_cd, 
		avg(PAYMCAID) as PAYMCAID,
		avg(PAYMCARE) as PAYMCARE,
		avg(OCCPCT) as OCCPCT,
		avg(TOTBEDS_NUM) as TOTBEDS_NUM,
		avg(PART_OF_A_CHAIN) as PART_OF_A_CHAIN,
		avg(PROFIT_YN) as PROFIT_YN,
		avg(HOSPITAL_BASED_LTC) as HOSPITAL_BASED_LTC
	from nh_denom_characteristics_8
	group by state_cd;
quit;

proc means data = state_characteristics;
run;

* export to Stata;
proc export data = state_characteristics
			outfile =  "state_characteristics.dta"
			dbms = stata 
			replace;
quit;