
/*******************************************************************************
** Purpose:    
	* import derive ccn-calendar year level cost report data 

** Input data:
	* Adam Sacarny (GitHub username asacarny) maintains a popular GitHub repository 
	  dedicated to processing HCRIS data.
	* We adapted Adam Sacarny's work to create a facility-calendar year level data
	* hcris_merged_snfyear.csv
	* link: https://github.com/asacarny/hospital-cost-reports
** Note:
*******************************************************************************/


/*****************************************************************************
**** import derived file, check and rename
*****************************************************************************/

proc import datafile = "%trim(&filepath)/hcris_merged_snfyear.csv"
			out = hcris_merged_snfyear
			dbms = csv 
			replace;
			guessingrows = max;
			
run;

proc freq data = hcris_merged_snfyear;
	tables year;
run;

data hcris_merged_snfyear_2000_2023;
	set hcris_merged_snfyear
		(rename = (
			pn = ccnnum
			)
		);
	if year ge 2000 and year le 2023;
	
	total_fte_per_bed = sum(fte_rn_wtd, fte_lpn_wtd, fte_cna_wtd, con_rn_wtd, con_lpn_wtd, con_cna_wtd)/beds_total_wtd;
	exp_labor = sum(exp_fte_rn, exp_fte_lpn, exp_fte_cna, exp_con_rn, exp_con_lpn, exp_con_cna);

run;	
	
proc means data = hcris_merged_snfyear_2000_2023 n nmiss mean min p5 p10 max;
	var total_fte_per_bed exp_labor exp_capital;
run;


/*****************************************************************************
**** Before Winsorize, create histogram
*****************************************************************************/

proc univariate data = nh_staffing_analytic_qtr_lvl noprint;
	var margin;
	histogram margin / odstitle = "Margin";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = nw;
quit;

proc univariate data = hcris_merged_snfyear_2000_2023; noprint;
	var pct_hcris;
	histogram pct_hcris / odstitle = "Ratio: years with cost report / years of operation";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max / pos = nw;
quit;
