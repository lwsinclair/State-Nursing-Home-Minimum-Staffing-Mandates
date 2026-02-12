
/*******************************************************************************
** Purpose:    
	* import PBJ 2017-2024
*******************************************************************************/

/*****************************************************************************
**** import PBJ
*****************************************************************************/

%let path = <path>;

filename p2017Q1  "%trim(&path)/PBJ_Nurse_2017_Q1_afnb-m6tn.csv";  
filename p2017Q2  "%trim(&path)/PBJ_Nurse_2017_Q2_utrm-5phx.csv";
filename p2017Q3  "%trim(&path)/PBJ_Nurse_2017_Q3_bpnu-uej3.csv";
filename p2017Q4  "%trim(&path)/PBJ_Nurse_2017_Q4_4z4g-bf8w.csv";
filename p2018Q1  "%trim(&path)/PBJ_dailynursestaffing_CY2018Q1.csv";    
filename p2018Q2  "%trim(&path)/PBJ_dailynursestaffing_CY2018Q2.csv";    
filename p2018Q3  "%trim(&path)/PBJ_dailynursestaffing_CY2018Q3.csv"; 
filename p2018Q4  "%trim(&path)/PBJ_Nurse_2018_Q4_kiqr-gzba.csv";
filename p2019Q1  "%trim(&path)/PBJ_Nurse_2019_Q1_aayb-gfzp.csv";
filename p2019Q2  "%trim(&path)/PBJ_Nurse_2019_Q2_4juw-fxcf.csv";
filename p2019Q3  "%trim(&path)/PBJ_Nurse_2019_Q3_rqet-pmzi.csv";
filename p2019Q4  "%trim(&path)/PBJ_Nurse_2019_Q4_iwq5-t3v2.csv";
filename p2020Q1  "%trim(&path)/PBJ_dailynursestaffing_CY2020Q1.csv";    
filename p2020Q2  "%trim(&path)/PBJ_Nurse_Q2_2020_ym5d-ceq8.csv";
filename p2020Q3  "%trim(&path)/PBJ_Nurse_Q3_2020_ym5d-ceq8.csv";  
filename p2020Q4  "%trim(&path)/pbj_daily_nurse_staffing_cy_2020q4.csv"; 
filename p2021Q1  "%trim(&path)/PBJ_dailynursestaffing_CY2021Q1.csv";    
filename p2021Q2  "%trim(&path)/PBJ_dailynursestaffing_CY2021Q2.csv";    
filename p2021Q3  "%trim(&path)/PBJ_dailynursestaffing_CY2021Q3.csv";    
filename p2021Q4  "%trim(&path)/PBJ_dailynursestaffing_CY2021Q4.csv";    
filename p2022Q1  "%trim(&path)/PBJ_dailynursestaffing_CY2022Q1.csv";    
filename p2022Q2  "%trim(&path)/PBJ_dailynursestaffing_CY2022Q2.csv";
filename p2022Q3  "%trim(&path)/PBJ_dailynursestaffing_CY2022Q3.csv";
filename p2022Q4  "%trim(&path)/PBJ_dailynursestaffing_CY2022Q4.csv";
filename p2023Q1  "%trim(&path)/PBJ_dailynursestaffing_CY2023Q1.csv";
filename p2023Q2  "%trim(&path)/PBJ_dailynursestaffing_CY2023Q2.csv";
filename p2023Q3  "%trim(&path)/PBJ_dailynursestaffing_CY2023Q3.csv";
filename p2023Q4  "%trim(&path)/PBJ_dailynursestaffing_CY2023Q4.csv";
filename p2024Q1  "%trim(&path)/PBJ_dailynursestaffing_CY2024Q1.csv";
filename p2024Q2  "%trim(&path)/PBJ_dailynursestaffing_CY2024Q2.csv";


%macro import_pbj;

	%do year = 2017 %to 2023;
		%do quarter = 1 %to 4;

			proc import datafile = p&year.Q&quarter.
			out = pbj.pbj&year._q&quarter.
			dbms = csv
			replace;
			guessingrows = max;

		%end;
	%end;

	%do yr = 2024 %to 2024;
		%do q = 1 %to 2;

			proc import datafile = p&yr.Q&q.
			out = pbj.pbj&yr._q&q.
			dbms = csv
			replace;
			guessingrows = max;

		%end;
	%end;

%mend import_pbj;
%import_pbj;



/*****************************************************************************
**** convert PBJ variables to numeric 
*****************************************************************************/
%macro convert_pbj;

	%do year = 2017 %to 2023;
		%do quarter = 1 %to 4;

			title "&&year. Q &&quarter.";
	
			data pbj&year._q&quarter.;
				set pbj.pbj&year._q&quarter.;
				
				/* unify format */
				%if &year = 2020 and &quarter = 4 %then
					%do;
						CY_Qtr2 = compress(put(year(CY_Qtr), 4.) || "Q" || put(qtr(CY_Qtr), 1.));
					%end;
					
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
				
				keep provnum state CY_Qtr: hours: hprd: total_hprd total_hours pbj_zero_denom;

			run;
			
			proc print data = pbj&year._q&quarter. (obs = 5); run;
			proc means; run;

		%end;
	%end;
	
	%do yr = 2024 %to 2024;
		%do q = 1 %to 2;
		
			title "&&yr. Q &&q.";
			
			data pbj&yr._q&q.;
				set pbj.pbj&yr._q&q.;
				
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
			
			proc print data = pbj&yr._q&q. (obs = 5); run;
			proc means; run;

		%end;
	%end;

%mend convert_pbj;
%convert_pbj;


/*****************************************************************************
**** append PBJ
*****************************************************************************/

%macro append_pbj;

	data pbj_2017q1_2024q2;
		set pbj2017_q1-pbj2017_q4 
			pbj2018_q1-pbj2018_q4
			pbj2019_q1-pbj2019_q4
			pbj2020_q1-pbj2020_q3
			pbj2020_q4 (drop = CY_Qtr rename = (CY_Qtr2 = CY_Qtr))
			pbj2021_q1-pbj2021_q4
			pbj2022_q1-pbj2022_q4
			pbj2023_q1-pbj2023_q4
			pbj2024_q1-pbj2024_q2;
	run;

%mend append_pbj;
%append_pbj;


/*****************************************************************************
**** collapse PBJ to provider-quarter level
*****************************************************************************/
proc freq data = pbj_2017q1_2024q2;
	tables CY_Qtr;
quit;


%macro collapse_pbj;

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
		group by ccn, CY_Qtr;
		
		select count(distinct ccn) from pbj_ccn_qtr;
		
	quit;
	
	proc print data = pbj_ccn_qtr (obs = 10); run;

	%checkmiss(pbj_ccn_qtr);
	
%mend collapse_pbj;
%collapse_pbj;




/*****************************************************************************
**** collapse PBJ to provider-year level
*****************************************************************************/

%macro collapse_pbj_year;

	proc sql;
		create table pbj_ccn_yr as 
		select ccn, year, 
			avg(hours_rn) as hours_rn, 
			avg(hours_lpn) as hours_lpn,
			avg(hours_cna) as hours_cna,
			avg(hprd_rn) as hprd_rn, 
			avg(hprd_lpn) as hprd_lpn,
			avg(hprd_cna) as hprd_cna,
			avg(total_hprd) as total_hprd,
			avg(total_hours) as total_hours
		from pbj_ccn_qtr
		group by ccn, year;
		
		select count(distinct ccn) from pbj_ccn_yr;
		
	quit;
	
	proc print data = pbj_ccn_yr (obs = 10); run;

	%checkmiss(pbj_ccn_yr);
	
%mend collapse_pbj_year;
%collapse_pbj_year;
