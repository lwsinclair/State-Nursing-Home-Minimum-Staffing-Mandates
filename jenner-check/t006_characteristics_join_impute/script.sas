/*******************************************************************************
** Purpose:
	* merge NH baseline characteristics and impute missing values from POS
**   (from 3_summary_stats/2_summarize_nh_characteristics.sas)
**
** Adapted for a self-contained Jenner run:
**   - the nh_denom and pos_characteristics source tables (built upstream) are
**     created inline with small DATALINES samples, named jc_nh_denom /
**     jc_pos_char in this self-contained bundle, so it runs with no files
**   The PROC SQL left join (with a CASE expression deriving the mandate
**   adoption flag), the PROC MEANS missing-value audits, and the
**   missing-value imputation DATA step (replace . with the POS value)
**   are the author's, unchanged.
*******************************************************************************/

/*******************************************************************************
* sample NH denominator (several NHs carry missing baseline characteristics)
*******************************************************************************/
data jc_nh_denom;
	length ccnnum 8 STATE_CD $2 mandate_category 8 ltcfocus_year 8
		   paymcaid paymcare totbeds_num part_of_a_chain profit_yn hospital_based_ltc 8;
	infile datalines dsd truncover;
	input ccnnum STATE_CD $ mandate_category ltcfocus_year paymcaid paymcare
		  totbeds_num part_of_a_chain profit_yn hospital_based_ltc;
	datalines;
15009,AL,2,2019,0.62,0.14,120,1,1,0
15010,AL,1,2019,0.55,0.18,.,0,1,0
35012,AZ,2,2018,0.48,0.22,90,1,.,0
35013,AZ,4,2020,0.70,0.10,.,.,.,.
55021,CA,3,2017,0.58,0.16,150,1,0,0
55022,CA,1,2019,0.66,0.12,.,.,1,.
75030,CO,2,2022,0.50,0.20,88,0,1,0
75031,CO,1,2015,0.61,0.15,72,1,.,1
;
run;

/*******************************************************************************
* sample POS characteristics (the imputation source)
*******************************************************************************/
data jc_pos_char;
	length ccnnum 8 tot_bed 8 part_of_a_chain 8 profit 8 hospbase 8;
	infile datalines dsd truncover;
	input ccnnum tot_bed part_of_a_chain profit hospbase;
	datalines;
15009,118,1,1,0
15010,104,0,1,0
35012,92,1,0,0
35013,140,1,1,1
55021,148,1,0,0
55022,96,0,1,0
75030,90,0,1,0
75031,74,1,0,1
;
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
			b.hospbase as hospbase_pos,
			(case when a.mandate_category in (2, 3) then 1 else 0 end) as mandate
	from jc_nh_denom as a
		left join jc_pos_char as b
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

proc print data = nh_denom_characteristics_2c;
	var ccnnum STATE_CD mandate_category mandate totbeds_num part_of_a_chain profit_yn hospital_based_ltc;
run;
