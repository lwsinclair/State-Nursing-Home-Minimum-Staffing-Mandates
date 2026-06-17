/*******************************************************************************
** Purpose:
	* deduplicate the POS termination list - some CCNs have multiple
	  termination dates / codes; keep the last termination date
**   (from 1_data_processing/1_prep_POS.sas, %get_termination)
**
** Adapted for a self-contained Jenner run:
**   - the appended POS termination list (pos_2011-pos_2023) is built inline
**     with a small DATALINES sample, so the bundle runs with no external files
**   The dedup logic -- PROC SQL DISTINCT + order, then the
**   by-group first. selection keeping the latest termination_date,
**   and the verification PROC FREQ -- is the author's, unchanged.
*******************************************************************************/

/*******************************************************************************
* sample POS terminations (some CCNs carry multiple termination dates / dups)
*   termination_date is a SAS date value (days since 1960-01-01)
*******************************************************************************/
data pos_termination_after2010;
	length prvdr_num $8 PRVDR_CTGRY_CD 8 termination_year 8 termination_date 8 PGM_TRMNTN_CD 8 STATE_CD $2;
	infile datalines dsd truncover;
	input prvdr_num $ PRVDR_CTGRY_CD termination_year termination_date PGM_TRMNTN_CD STATE_CD $;
	datalines;
015009,2,2014,19723,1,AL
015009,2,2016,20454,8,AL
015010,3,2019,21915,1,AL
035012,2,2018,21185,1,AZ
035012,2,2018,21185,1,AZ
035013,4,2020,22281,5,AZ
055021,2,2013,19450,1,CA
055021,2,2021,22646,8,CA
055021,2,2017,20820,1,CA
075030,3,2022,23011,1,CO
075031,2,2015,20089,4,CO
095040,2,2023,23376,1,CT
;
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

proc print data = pos_termination_after2010_dedup;
run;
