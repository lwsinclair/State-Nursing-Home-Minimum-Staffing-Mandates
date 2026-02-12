
/*******************************************************************************
** Purpose:    
	* use MDS data to combine all facilities and find first and last assessment
		dates for each facility 
*******************************************************************************/


/*******************************************************************************
* STEP 1: MDS 2000-2023: extract and append useful variables
*******************************************************************************/

/* variable to keep */

%LET varlist20 = STATE_ID FAC_INT_ID TARGET_DATE;
%LET varlist30 = STATE_CD FAC_PRVDR_INTRNL_ID A0100B_CMS_CRTFCTN_NUM TRGT_DT;

/* append same year data */

%macro prep1(year, filenm, varlist);

data mds_&year.;
	set &filenm.(keep = &varlist.);
run;

%mend prep1;

%prep1(2010, mds.mds2010, &varlist20.);
%prep1(2011, mds.mds28557_2011, &varlist30.);
%prep1(2012, mds.mds28557_2012, &varlist30.);
%prep1(2013, mds.mds28557_2013, &varlist30.);
%prep1(2015, mds.mds51953_2015, &varlist30.);
%prep1(2016, mds.mds51953_2016, &varlist30.);


%macro prep2(year, filenm1, filenm2, varlist);

data mds_&year.;
	set &filenm1.(keep = &varlist.)
		&filenm2.(keep = &varlist.);
run;

%mend prep2;
%prep2(2014, mds.mds28557_jan_jun_2014, mds.mds28557_jul_dec_2014, &varlist30.);
%prep2(2017, mds.mds51953_q1q2_2017, mds.mds51953_q3q4_2017, &varlist30.);
%prep2(2018, mds.mds51953_q1q2_2018, mds.mds51953_q3q4_2018, &varlist30.);
%prep2(2021, mds21.dua58524_mds_2021_1, mds21.dua58524_mds_2021_2, &varlist30.);


%macro prep3(year, filenm1, filenm2, filenm3, varlist);

data mds_&year.;
	set &filenm1.(keep = &varlist.)
		&filenm2.(keep = &varlist.)
		&filenm3.(keep = &varlist.);
run;

%mend prep3;
%prep3(2001, mds.dm1619_2001, mds.dm1621_2001, mds.dm1623_2001, &varlist20.);
%prep3(2002, mds.dm1624_2002, mds.dm1626_2002, mds.dm1627_2002, &varlist20.);
%prep3(2003, mds.dm1651_2003, mds.dm1654_2003, mds.dm1655_2003, &varlist20.);
%prep3(2004, mds.dm1583_2004, mds.dm1585_2004, mds.dm1586_2004, &varlist20.);
%prep3(2005, mds.dm1656_2005, mds.dm1659_2005, mds.dm1660_2005, &varlist20.);



%macro prep4(year, filenm1, filenm2, filenm3, filenm4, varlist);

data mds_&year.;
	set &filenm1.(keep = &varlist.)
		&filenm2.(keep = &varlist.)
		&filenm3.(keep = &varlist.)
		&filenm4.(keep = &varlist.);
run;

%mend prep4;
%prep4(2000, mds.dm1090700_2000, mds.dm1090701_2000, mds.dm1090702_2000, mds.dm1090703_2000, &varlist20.);
%prep4(2006, mds.j43339_2006_f1, mds.j43339_2006_f2, mds.j43339_2006_f3, mds.j43339_2006_f, &varlist20.);
%prep4(2007, mds.j43340_2007_f1, mds.j43340_2007_f2, mds.j43340_2007_f3, mds.j43340_2007_f, &varlist20.);
%prep4(2008, mds.j43355_2008_f1, mds.j43355_2008_f2, mds.j43355_2008_f3, mds.j43355_2008_f, &varlist20.);
%prep4(2009, mds.j43356_2009_f1, mds.j43356_2009_f2, mds.j43356_2009_f3, mds.j43356_2009_f, &varlist20.);
%prep4(2019, mds19.mds56725_q1_2019, mds19.mds56725_q2_2019, mds19.mds56725_q3_2019, mds19.mds56725_q4_2019, &varlist30.);
%prep4(2020, mds20.mds56761_q1_2020, mds20.mds56761_q2_2020, mds20.mds56761_q3_2020, mds20.mds56761_q4_2020, &varlist30.);
%prep4(2022, mds22.mds58524_2022_qtr1, mds22.mds58524_2022_qtr2, mds22.mds58524_2022_qtr3, mds22.mds58524_2022_qtr4, &varlist30.);
%prep4(2023, mds23.mds71013_q1_2023, mds23.mds71013_q2_2023, mds23.mds71013_q3_2023, mds23.mds71013_q4_2023, &varlist30.);


/* append ALL years, and take care of difference in date format and variable names */

%macro align_date;

%do year = 2000 %to 2010;

	data mds_&year.;
		set mds_&year. (rename = (STATE_ID = STATE_CD));
		target_dt = mdy(substr(TARGET_DATE, 5, 2), substr(TARGET_DATE, 7, 2), substr(TARGET_DATE, 1, 4));
		year = year(target_dt);
		format target_dt mmddyy10.;
		drop TARGET_DATE;
	run;

%end;

%do year = 2011 %to 2016;

	data mds_&year.;
		set mds_&year. (drop = FAC_PRVDR_INTRNL_ID rename = (A0100B_CMS_CRTFCTN_NUM = CCN));
		target_dt = mdy(substr(TRGT_DT, 5, 2), substr(TRGT_DT, 7, 2), substr(TRGT_DT, 1, 4));
		year = year(target_dt);
		format target_dt mmddyy10.;
		drop TRGT_DT;

		%if &year = 2011 %then %do;
			if substr(CCN, 1, 6) = "000000" then CCN = substr(CCN,length(CCN)-5,6);
		%end;
	run;

%end;

%do year = 2017 %to 2023;

	data mds_&year.;
		set mds_&year. (drop = FAC_PRVDR_INTRNL_ID rename = (A0100B_CMS_CRTFCTN_NUM = CCN));
		TARGET_DATE = put(TRGT_DT, $8.);
		target_dt = mdy(substr(TARGET_DATE, 5, 2), substr(TARGET_DATE, 7, 2), substr(TARGET_DATE, 1, 4));
		year = year(target_dt);
		format target_dt mmddyy10.;
		drop TARGET_DATE TRGT_DT;

		%if &year = 2021 %then %do;
			CCN_char = put(CCN, z6.);
			drop CCN;
			rename CCN_char = CCN;
		%end;
	run;

%end;

%mend align_date;
%align_date;


%macro combine;

data mds_all_date_00_10;
	set 
	%do year = 2000 %to 2010;
		mds_&year. 
	%end;;
run;

data mds_all_date_11_23;
	length CCN $12.;
	set 
	%do year = 2011 %to 2023;
		mds_&year. 
	%end;;
run;

%mend combine;
%combine;


/*******************************************************************************
* STEP 2: Crosswalk facility ID to CCN (2001-2010)
*******************************************************************************/

%macro xwalk;

* create a crosswalk file;
proc sql;
	create table mds_facility_xwalk as 
	select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2000 as year from mds.dm_10888_facility
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2001 as year from mds.dm1643_facility)
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2002 as year from mds.dm1643_facility)
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2003 as year from mds.dm1643_facility)
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2004 as year from mds.dm1643_facility)
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2005 as year from mds.dm1643_facility)
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2006 as year from mds.j43357_facility)
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2007 as year from mds.j43357_facility)
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2008 as year from mds.j43357_facility)
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2009 as year from mds.j43357_facility)
	UNION (select STATE_ID, FACILITY_INTERNAL_ID, MCARE_ID, 2010 as year from mds.mds2010_fac);
quit;

* crosswalk;
proc sql;
	create table mds_all_date_00_10_xwalked as 
	select a.STATE_CD, a.year, a.target_dt, b.MCARE_ID as CCN 
	from mds_all_date_00_10 as a 
		join mds_facility_xwalk as b 
		on a.year = b.year and a.STATE_CD = b.STATE_ID and a.FAC_INT_ID = b.FACILITY_INTERNAL_ID;
quit;

proc contents data = mds_all_date_00_10; run;
proc contents data = mds_all_date_00_10_xwalked; run;

%mend xwalk;
%xwalk;


/*******************************************************************************
* STEP 3: Append all facilities & Check
*******************************************************************************/

* APPEND;
%macro append_all;

* combine all year;
data mds_all_date_00_23;
	set mds_all_date_00_10_xwalked
			mds_all_date_11_23;
	format CCN $12.;
	CCNNUM = input(CCN, best32.);
	if CCNNUM = 0 or CCNNUM = . or CCNNUM > 999999 then delete; /* remove some CCNs that are obviously errors */
	if CCNNUM in (1, 3, 11111, 111111, 123456, 999999) then delete; /* remove some CCNs after validating with POS */
run;

%mend append_all;
%append_all;


%macro filter;
* study period: 2010-2023;

data mds_all_date_10_23;
	set mds_all_date_00_23;
	if 2010 <= year <= 2023;
run;

%mend filter;
%filter;



* CHECK; 
%macro check_all_fac;

* get initial counts by year;
proc sql;
	select year, count(distinct CCNNUM) as n_CCN_initial
	from mds_all_date_10_23
	group by year;
quit;


*For each facility, 1) find the first and last date of MDS assessment, 2) count #assessment;
proc sql;
	create table mds_fac_first_last_date as 
	select CCNNUM, count(*) as n_assessment,
		min(target_dt) as first_target_dt,
		max(target_dt) as last_target_dt,
		year(calculated first_target_dt) as first_mds_year,
		year(calculated last_target_dt) as last_mds_year,
		qtr(calculated first_target_dt) as first_mds_year_qtr,
		qtr(calculated last_target_dt) as last_mds_year_qtr
	from mds_all_date_10_23
	where target_dt ne .
	group by CCNNUM;
quit;


* check # of assessments per year;
data mds_fac_first_last_date;
	set mds_fac_first_last_date;
	year_of_mds = floor((last_target_dt - first_target_dt) / 364.25) + 1;
	n_assessment_per_year = ceil(n_assessment/year_of_mds);
run;
	
proc print data = mds_fac_first_last_date (obs = 20); 
	format first_target_dt last_target_dt mmddyy10.;
run;
	
proc univariate data = mds_fac_first_last_date noprint;
	var n_assessment_per_year;
	histogram n_assessment_per_year / odstitle = "# MDS assessment per year";
	inset n mean std min p1 p5 p10 P25 median p75 p90 p95 p99 max/ pos = ne;
quit;


%mend check_all_fac;
%check_all_fac;


	
/*******************************************************************************
* STEP 4: Extract all ACTIVE facility IDs in MDS for each year
* - remove facility if #assessment/year < 5 
*******************************************************************************/

%macro mds_sample_filter;

* remove some CCNs that are obviously errors *;
data mds_fac_first_last_date2;
	set mds_fac_first_last_date;
	if first_target_dt = last_target_dt then delete;
	if n_assessment_per_year <= 5 then delete;
run;

proc print data = mds_fac_first_last_date2 (obs = 20); 
	format first_target_dt last_target_dt mmddyy10.;
run;

proc sql;
	select count(*) as n1, count(distinct ccnnum) as n_ccn1 from mds_fac_first_last_date;
	select count(*) as n2, count(distinct ccnnum) as n_ccn2 from mds_fac_first_last_date2;
quit;

* get counts by year;
proc sql;
	select year, count(distinct CCNNUM) as n_CCN_cleaned
	from mds_all_date_10_23
	where ccnnum in (
			select distinct ccnnum from mds_fac_first_last_date2)
	group by year;
quit;
	
	
%mend mds_sample_filter;
%mds_sample_filter;



/*******************************************************************************
* STEP 5: given conflicts of states in MDS, 
		use POS to validate and assign the right state for each CCN
*******************************************************************************/

/***************************************/
* get state for each facility, from POS;
%macro get_info_pos;

data ccn_state_prep_pos;
	set pos.pos_2011-pos.pos_2023 (keep = PRVDR_NUM STATE_CD);
	ccnnum = input(prvdr_num, best32.);
	if ccnnum = . then delete;
run;

proc sql;
	create table ccn_state_prep_pos as 
	select ccnnum, STATE_CD, count(*) as n 
	from ccn_state_prep_pos
	group by ccnnum, STATE_CD
	order by ccnnum, n desc;

	select count(*), count(distinct ccnnum) from ccn_state_prep_pos;
quit;

proc sql;
	create table check1 as 
	select ccnnum, STATE_CD, count(*) as n_state,
		(case when calculated n_state = 1 then 1 else 0 end) as state_good
	from ccn_state_prep_pos
	group by ccnnum;

	select count(*), count(distinct ccnnum) from check1;
	select count(*), count(distinct ccnnum) from check1 where state_good = 1;
	
	create table pos_ccn_good_state as 
	select *
	from check1
	where state_good = 1;
quit;

%mend get_info_pos;
%get_info_pos;


/***************************************/
* START;
* get state for each facility, from MDS;

%macro get_info_mds;

proc sql;
	create table ccn_state_prep_mds as 
	select ccnnum, STATE_CD, count(*) as n 
	from mds_all_date_00_23
	group by ccnnum, STATE_CD
	order by ccnnum, n desc;
	
	select count(*), count(distinct ccnnum) from ccn_state_prep_mds;
quit;

* restrict to facilities that are in the denominator;
proc sql;
	create table ccn_state_prep_mds as 
	select a.*
	from ccn_state_prep_mds as a 
	join mds_fac_first_last_date2 as b
		on a.ccnnum = b.ccnnum;
		
	select count(*), count(distinct ccnnum) from ccn_state_prep_mds;

quit;


* check how many CCN-state are unique;
proc sql;
	create table check2 as 
	select ccnnum, STATE_CD, n, count(*) as n_state,
		(case when calculated n_state = 1 then 1 else 0 end) as state_good
	from ccn_state_prep_mds
	group by ccnnum;

	select count(*), count(distinct ccnnum) from check2;
	select count(*), count(distinct ccnnum) from check2 where state_good = 1;

quit;

* set good CCN-state pair aside;
data mds_good_state;
	set check2;
	if state_good = 1;
run;

* pick uncertain CCN-state pairs, compare with POS;
data mds_bad_state;
	set check2;
	if state_good = 0;
run;

%mend get_info_mds;
%get_info_mds;

/***************************************/
* FIX;

proc print data = mds_bad_state; run;

* validate with POS;
proc sql;
	create table check3 as 
	select a.*, b.STATE_CD as STATE_CD_POS,
		(case when b.STATE_CD = a.STATE_CD then 1 else 0 end) as valid
	from mds_bad_state as a 
		left join pos_ccn_good_state as b 
		on a.ccnnum = b.ccnnum;
		
	select count(distinct ccnnum) from check3;
	select count(distinct ccnnum) from check3 where valid = 1;

	select distinct ccnnum  
	from check3 
	except (
		select distinct ccnnum 
		from check3 
		where valid = 1);
		
quit;

proc print data = check3; run;


/***************************************/
* FINAL DICTIONARY;
data ccn_state_dict;
	set mds_good_state (keep = ccnnum STATE_CD)
		check3 (keep = ccnnum STATE_CD valid where = (valid = 1));
run;

proc sql;
	select count(*), count(distinct ccnnum) from ccn_state_dict;
quit;



/***************************************/
* CREATE FINAL MDS SAMPLE;
proc sql;
	create table nh_staffing_denom_prep as 
	select a.*, b.STATE_CD, stnamel(STATE_CD) as state
	from mds_fac_first_last_date2 as a 
		left join ccn_state_dict as b 
		on a.ccnnum = b.ccnnum;
	
	select count(*), count(distinct ccnnum) from nh_staffing_denom_prep;
quit;

data nh_staffing_denom;
		set nh_staffing_denom_prep;
		*if STATE_CD not in ("PR", "VI", "DC", "HI", "AK");
		if STATE_CD not in ("PR", "VI");
run;

proc sql;
	select count(*), count(distinct ccnnum) from nh_staffing_denom;

	* get counts by year;
	select year, count(distinct CCNNUM) as n_CCN_final
	from mds_all_date_10_23
	where ccnnum in (
			select distinct ccnnum from nh_staffing_denom)
	group by year;
quit;
	

/*******************************************************************************
* STEP 6: use the denominator to create the structure for the analytic data
* UPDATE: NOW 2010-2023

1) for each provider, expand to 13 rows for each year
2) for each provider, expand to 13*4 rows for each quarter

add indicator for whether the practice was operating 
*******************************************************************************/

%macro expand;

	data nh_staffing_denom_yr;
		set nh_staffing_denom;

		%do i = 2010 %to 2023;
			year = &i.;
			
			* indicator for whether the facility if operating in that year;
			if first_mds_year <= year <= last_mds_year then operating_year = 1;
				else operating_year = 0;
			output;
		%end;

	run;

	* get initial counts by year;
	proc sql;
		select count(*), count(distinct ccnnum) from nh_staffing_denom_yr;
		
		select year, count(distinct CCNNUM) as n_CCN
		from nh_staffing_denom_yr
		where operating_year = 1
		group by year;
	quit;
	

%mend expand;
%expand;









































