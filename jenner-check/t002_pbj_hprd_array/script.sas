/*******************************************************************************
** Purpose:
	* convert PBJ variables to numeric and derive RN/LPN/CNA HPRD
**   (from 1_data_processing/6_prep_PBJ.sas, %convert_pbj)
**
** Adapted for a self-contained Jenner run:
**   - the per-quarter imported PBJ table (pbj.pbj&year._q&quarter.) is built
**     inline with a small DATALINES sample, so the bundle runs with no
**     external files; the hrs_* fields are character (as in the CMS CSVs)
**     so the author's input(...,best32.) conversions are exercised
**   - the macro %do-loop over year/quarter is unrolled to a single quarter
**   The hours/HPRD derivation (sum-of-input, array, do-loop, totals,
**   pbj_zero_denom) is the author's, unchanged.
*******************************************************************************/

/*******************************************************************************
* sample CMS PBJ nurse-staffing input (provider-day rows; one zero-census row)
*******************************************************************************/
data pbj_in;
	length provnum $8 state $2 CY_Qtr $7
		   hrs_rndon hrs_rnadmin hrs_rn hrs_lpnadmin hrs_lpn
		   hrs_cna hrs_natrn hrs_medaide $10 mdscensus 8;
	infile datalines dsd truncover;
	input provnum $ state $ CY_Qtr $ mdscensus
		  hrs_rndon $ hrs_rnadmin $ hrs_rn $ hrs_lpnadmin $ hrs_lpn $
		  hrs_cna $ hrs_natrn $ hrs_medaide $;
	datalines;
015009,AL,2019Q1,92.3,4.0,8.0,180.5,6.0,120.0,540.0,30.0,12.0
015010,AL,2019Q1,64.1,2.0,8.0,96.0,4.0,88.0,360.0,18.0,0.0
035012,AZ,2019Q1,110.5,8.0,8.0,220.0,8.0,150.0,640.0,40.0,20.0
035013,AZ,2019Q1,48.7,0.0,8.0,72.0,4.0,64.0,288.0,12.0,0.0
055021,CA,2019Q1,150.0,8.0,16.0,300.0,12.0,200.0,820.0,60.0,30.0
055022,CA,2019Q1,0.0,0.0,0.0,40.0,0.0,30.0,90.0,0.0,0.0
075030,CO,2019Q1,88.2,4.0,8.0,160.0,6.0,110.0,500.0,24.0,10.0
075031,CO,2019Q1,72.6,2.0,8.0,120.0,4.0,96.0,420.0,18.0,6.0
;
run;

data pbj_converted;
	set pbj_in;

	/* generate RN, LPN, and CNA HPRD */

	hours_rn  = sum(input(hrs_rndon, best32.), input(hrs_rnadmin, best32.), input(hrs_rn, best32.));
	hours_lpn = sum(input(hrs_lpnadmin, best32.), input(hrs_lpn, best32.));
	hours_cna = sum(input(hrs_cna, best32.), input(hrs_natrn, best32.), input(hrs_medaide, best32.));


	array hours[3] hours_rn hours_lpn hours_cna;
	array hprd[3] hprd_rn hprd_lpn hprd_cna;

	do i = 1 to 3;
		hprd(i) = hours(i) / mdscensus;
	end;
	drop i;

	total_hprd = sum(hprd_rn, hprd_lpn, hprd_cna);
	total_hours = sum(hours_rn, hours_lpn, hours_cna);

	pbj_zero_denom = (mdscensus = 0);

	keep provnum state CY_Qtr hours: hprd: total_hprd total_hours pbj_zero_denom;

run;

proc print data = pbj_converted;
run;

proc means data = pbj_converted n nmiss mean min max;
	var total_hprd total_hours pbj_zero_denom;
run;
