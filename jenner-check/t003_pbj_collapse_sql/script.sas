/*******************************************************************************
** Purpose:
	* collapse PBJ to provider-quarter level
**   (from 1_data_processing/6_prep_PBJ.sas, %collapse_pbj)
**
** Adapted for a self-contained Jenner run:
**   - the converted-PBJ source (pbj_2017q1_2024q2) is built inline with a
**     small DATALINES sample, so the bundle runs with no external files
**   - the GROUP BY references the underlying columns (provnum, CY_Qtr)
**     rather than the ccn alias -- the SAS-documented portable form
**     (alias references in GROUP BY are not guaranteed; CALCULATED or the
**      base column is the supported way)
**   The PROC SQL collapse (rename provnum->ccn, substr/input of CY_Qtr into
**   year and qtr, AVG of the hours/HPRD measures) and the distinct-count
**   diagnostic are the author's, unchanged.
*******************************************************************************/

/*******************************************************************************
* sample converted-PBJ rows (multiple per provider+quarter so AVG collapses)
*******************************************************************************/
data pbj_2017q1_2024q2;
	length provnum $8 state $2 CY_Qtr $7
		   hours_rn hours_lpn hours_cna hprd_rn hprd_lpn hprd_cna total_hprd total_hours 8;
	infile datalines dsd truncover;
	input provnum $ state $ CY_Qtr $ hours_rn hours_lpn hours_cna
		  hprd_rn hprd_lpn hprd_cna total_hprd total_hours;
	datalines;
015009,AL,2019Q1,192.5,126,582,2.0856,1.3651,6.3055,9.7562,900.5
015009,AL,2019Q1,180.0,118,560,2.0100,1.3200,6.1500,9.4800,858.0
015009,AL,2019Q2,200.0,130,600,2.1500,1.4000,6.4000,9.9500,930.0
035012,AZ,2019Q1,236.0,158,700,2.1357,1.4299,6.3348,9.9005,1094.0
035012,AZ,2019Q1,228.0,150,690,2.0900,1.3900,6.2500,9.7300,1068.0
035012,AZ,2019Q2,240.0,160,710,2.1700,1.4400,6.4200,10.0300,1110.0
055021,CA,2019Q1,324.0,212,910,2.1600,1.4133,6.0667,9.6400,1446.0
055021,CA,2019Q2,330.0,220,930,2.2000,1.4500,6.2000,9.8500,1480.0
;
run;

proc sql;
	create table pbj_ccn_qtr as
	select provnum as ccn, CY_Qtr,
		input(substr(CY_Qtr, 1, 4), 4.) as year,
		input(substr(CY_Qtr, 6, 1), 1.) as qtr,
		avg(hours_rn) as hours_rn,
		avg(hours_lpn) as hours_lpn,
		avg(hours_cna) as hours_cna,
		avg(hprd_rn) as hprd_rn,
		avg(hprd_lpn) as hprd_lpn,
		avg(hprd_cna) as hprd_cna,
		avg(total_hprd) as total_hprd,
		avg(total_hours) as total_hours
	from pbj_2017q1_2024q2
	where CY_Qtr ne ""
	group by provnum, CY_Qtr;

	select count(distinct ccn) as n_ccn from pbj_ccn_qtr;

quit;

proc print data = pbj_ccn_qtr;
run;
