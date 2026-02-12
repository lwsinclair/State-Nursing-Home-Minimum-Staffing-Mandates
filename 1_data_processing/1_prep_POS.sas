
/*******************************************************************************
** Purpose:    
	* create a candidate list of closed facilities: 2010-2023
*******************************************************************************/


/*****************************************************************************
**** POS data inventory
*****************************************************************************/
filename pos11	"%trim(&filepath)/POS_OTHER_DEC11.csv";
filename pos12	"%trim(&filepath)/POS_OTHER_DEC12.csv";
filename pos13	"%trim(&filepath)/POS_OTHER_DEC13.csv";
filename pos14	"%trim(&filepath)/POS_OTHER_DEC14.csv";
filename pos15	"%trim(&filepath)/POS_OTHER_DEC15.csv";
filename pos16	"%trim(&filepath)/POS_OTHER_DEC16.csv";
filename pos17	"%trim(&filepath)/POS_OTHER_DEC17.csv";
filename pos18	"%trim(&filepath)/POS_OTHER_DEC18.csv";
filename pos19	"%trim(&filepath)/POS_OTHER_DEC19.csv";
filename pos20	"%trim(&filepath)/POS_OTHER_DEC20.csv";
filename pos21	"%trim(&filepath)/POS_OTHER_DEC21.csv";
filename pos22	"%trim(&filepath)/POS_OTHER_DEC22.csv";
filename pos23	"%trim(&filepath)/POS_OTHER_DEC23.csv";


/*****************************************************************************
**** check 
*****************************************************************************/
%macro check_pos;
	%do year = 2011 %to 2023;
	
		title "year &&year.";
		
		proc contents data = pos.pos_&year. varnum;
		run;

	%end;
%mend check_pos;
%check_pos;


/*****************************************************************************
**** clean POS, keep PRVDR_CTGRY_SBTYP_CD == 02 | 03 | 04, get termination date
*****************************************************************************/
title;

%macro clean_pos;

	%do year = 2011 %to 2023;

	title "year &&year.";

		data pos_&year.;
			set pos.pos_&year.
			(keep = PRVDR_NUM PRVDR_CTGRY_CD PRVDR_CTGRY_SBTYP_CD 
					PGM_TRMNTN_CD TRMNTN_EXPRTN_DT STATE_CD CHOW_CNT 
					BED_CNT MLT_OWND_FAC_ORG_SW GNRL_CNTL_TYPE_CD HOSP_BSD_SW);
			subtype = input(PRVDR_CTGRY_SBTYP_CD, 12.);
			if PRVDR_CTGRY_CD in (2, 3, 4); /* nursing facility */
			year = &year.;
			drop PRVDR_CTGRY_SBTYP_CD;
			
			chow_count = input(CHOW_CNT, best32.);
			tot_bed = input(BED_CNT, best32.);
			
			if year < 2013 then do;
				termination_year = input(substr(TRMNTN_EXPRTN_DT, 1, 4), 12.);
				termination_month = input(substr(TRMNTN_EXPRTN_DT, 5, 2), 12.);
				termination_day = input(substr(TRMNTN_EXPRTN_DT, 7, 2), 12.);
				termination_date = mdy(termination_month, termination_day, termination_year);
			end;
			
			if year >= 2013 then do;
				termination_year = input(substr(put(TRMNTN_EXPRTN_DT, 8.), 1, 4), 12.);
				termination_month = input(substr(put(TRMNTN_EXPRTN_DT, 8.), 5, 2), 12.);
				termination_day = input(substr(put(TRMNTN_EXPRTN_DT, 8.), 7, 2), 12.);
				termination_date = mdy(termination_month, termination_day, termination_year);
			end;
			
			format termination_date yymmdd10.;
			drop termination_day termination_month TRMNTN_EXPRTN_DT CHOW_CNT BED_CNT;
			
		run;

		proc sql;
			select count(distinct prvdr_num) as n_&year. from pos_&year.;
		quit;
		
		proc freq data = pos_&year.;
			table PRVDR_CTGRY_CD MLT_OWND_FAC_ORG_SW GNRL_CNTL_TYPE_CD HOSP_BSD_SW;
		run;
		
		proc means data = pos_&year. n nmiss min mean max;
			var chow_count tot_bed;
		run;
		
		
	%end;

%mend clean_pos;
%clean_pos;


/*******************************************************************************
* append to a single list, keep only terminated ones
*******************************************************************************/

%macro get_termination;

data pos_termination_after2010;
	set pos_2011
		pos_2012
		pos_2013
		pos_2014
		pos_2015
		pos_2016
		pos_2017
		pos_2018
		pos_2019
		pos_2020
		pos_2021
		pos_2022
		pos_2023
		;
	if termination_date ne . and termination_year >= 2010 and termination_year <= 2023;   
run;

* deduplicate;
proc sql;
	create table pos_termination_after2010 as 
	select distinct prvdr_num, PRVDR_CTGRY_CD, termination_year, termination_date, PGM_TRMNTN_CD, STATE_CD
	from pos_termination_after2010
	order by prvdr_num, termination_date desc;

	select count(distinct prvdr_num) as n_ccn from pos_termination_after2010;
quit;

/* noticed some CCN has multiple termination date and termination code 
- keep the last termination date */
data pos_termination_after2010_dedup;
	set pos_termination_after2010;
	by prvdr_num descending termination_date;
	if first.prvdr_num;
	ccnnum = input(prvdr_num, best32.);
run;


proc freq data = pos_termination_after2010_dedup;
	table termination_year * PRVDR_CTGRY_CD / norow nocol nopercent missing;
run;

proc freq data = pos_termination_after2010_dedup;
	table PGM_TRMNTN_CD termination_year / norow nocol nopercent missing;
run;

proc print data = pos_termination_after2010_dedup (obs = 100);
run;

%mend get_termination;
%get_termination;



/*******************************************************************************
* get CHOW variable for each CCN
*******************************************************************************/

%macro get_unique;

data pos_unique_ccn;
	set pos_2011-pos_2023 (keep = prvdr_num chow_count);
	ccnnum = input(prvdr_num, best32.);
run;

proc sql;
	create table pos_unique_ccn as 
	select ccnnum, max(chow_count) as chow_count
	from pos_unique_ccn
	group by ccnnum;
quit;

%mend get_unique;
%get_unique;


/*******************************************************************************
* get NH characteristics variable for imputing missing ones in LTCFocus
*******************************************************************************/

* for each NH, keep the mode value across the years;
%macro get_nh_characteristics;

data pos_characteristics_prep;
	set pos_2011-pos_2023 (keep = prvdr_num tot_bed MLT_OWND_FAC_ORG_SW GNRL_CNTL_TYPE_CD HOSP_BSD_SW);
	ccnnum = input(prvdr_num, best32.);
	
	part_of_a_chain = (MLT_OWND_FAC_ORG_SW eq "Y");
	profit = (GNRL_CNTL_TYPE_CD in ("01", "02", "03", "13"));
	hospbase = (HOSP_BSD_SW ne "N");
	
	keep ccnnum part_of_a_chain profit hospbase tot_bed;
	
run;

%checkmiss(pos_characteristics_prep);

proc sql;
	create table pos_characteristics_prep2 as 
	select ccnnum, 
		avg(tot_bed) as tot_bed,
		avg(part_of_a_chain) as avg_part_of_a_chain,
		avg(profit) as avg_profit,
		avg(hospbase) as avg_hospbase
	from pos_characteristics_prep
	group by ccnnum;
quit;

proc means data = pos_characteristics_prep2 n nmiss min max mean;
run;

data pos_characteristics;
	set pos_characteristics_prep2;
	part_of_a_chain = (avg_part_of_a_chain > 0.5);
	profit = (avg_profit > 0.5);
	hospbase = (avg_hospbase > 0.5);
run;

proc freq data = pos_characteristics;
	tables part_of_a_chain profit hospbase;
run;

%mend get_nh_characteristics;
%get_nh_characteristics;
