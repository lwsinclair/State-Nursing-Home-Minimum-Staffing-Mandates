
/*******************************************************************************
** Purpose:    
	* prepare LTCFocus data for facility characteristics
*****************************************************************************/


/*******************************************************************************
* import LTCFocus 2000-2021 (downloaded from website)
*******************************************************************************/

%macro import_ltcfocus;

	%do year = 2000 %to 2006;

	title "Year = &&year.";

	proc import datafile = "/project/Werner_NH_Staffing/origdata/LTCFocus/facility_&year..xlsx"
			out = ltcfocus.facility_&year.
			dbms = xlsx
			replace;
	quit;

	proc contents data = ltcfocus.facility_&year. varnum; run;

	%end;
	
	%do year = 2007 %to 2008;

	title "Year = &&year.";

	proc import datafile = "/project/Werner_NH_Staffing/origdata/LTCFocus/facility_&year..xls"
			out = ltcfocus.facility_&year.
			dbms = xls
			replace;
	quit;

	proc contents data = ltcfocus.facility_&year. varnum; run;

	%end;
	
	%do year = 2009 %to 2019;

	title "Year = &&year.";

	proc import datafile = "/project/Werner_NH_Staffing/origdata/LTCFocus/facility_&year..xlsx"
			out = ltcfocus.facility_&year.
			dbms = xlsx
			replace;
	quit;

	proc contents data = ltcfocus.facility_&year. varnum; run;

	%end;

	%do year = 2020 %to 2021;

	proc import datafile = "/project/Werner_NH_Staffing/origdata/LTCFocus/facility_&year..xls"
			out = ltcfocus.facility_&year.
			dbms = xls
			replace;
	quit;

	proc contents data = ltcfocus.facility_&year. varnum; run;
	
	%end;

%mend import_ltcfocus;
%import_ltcfocus;

title;

/*******************************************************************************
* keep useful vars
*******************************************************************************/

%macro prep_ltcfocus;

	%do year = 2000 %to 2010;

	data ltcfocus_&year.;
		set ltcfocus.facility_&year.
			(keep = prov1680 
					prov2720
					prov2905
					prov3225
					state
					county 
					paymcaid 
					paymcare
					hospbase
					totbeds
					profit
					multifac
					occpct
				rename = (prov1680 = ccn
						  prov2720 = address
						  prov2905 = zip
						  prov3225 = city
						  paymcaid  = paymcaid_char
						  paymcare  = paymcare_char
						  occpct = occpct_char));
		year = &year.;
		paymcaid  = input(paymcaid_char, best12.);
		paymcare  = input(paymcare_char, best12.);
		totbeds_num	 = input(totbeds, best12.);
		occpct = input(occpct_char, best32.);
		
		drop paymcaid_char paymcare_char totbeds occpct_char;
	run;

	%end;

	%do year = 2011 %to 2021;

	data ltcfocus_&year.;
		set ltcfocus.facility_&year.
			(keep = prov1680 
					prov2720
					prov2905
					prov3225
					state
					county 
					paymcaid 
					paymcare
					hospbase
					totbeds
					profit
					multifac
					occpct
					nhlat
					nhlong
				rename = (prov1680 = ccn
						  prov2720 = address
						  prov2905 = zip
						  prov3225 = city
						  paymcaid  = paymcaid_char
						  paymcare  = paymcare_char
						  occpct = occpct_char));
		year = &year.;
		paymcaid  = input(paymcaid_char, best12.);
		paymcare  = input(paymcare_char, best12.);
		totbeds_num	 = input(totbeds, best12.);
		occpct = input(occpct_char, best32.);
		
		drop paymcaid_char paymcare_char totbeds occpct_char;
	run;

	%end;


%mend prep_ltcfocus;
%prep_ltcfocus;


/*******************************************************************************
* append all year and create useful indicators
*******************************************************************************/

* append all data;
data ltcfocus_all;
	set ltcfocus_2000-ltcfocus_2021;

	county_fips = stfips(state) * 1000 + input(county, 8.);

	if multifac eq "Yes" then part_of_a_chain = 1;
		else if multifac eq "No" then part_of_a_chain = 0;
			
	if profit eq "Yes" then profit_yn = 1;
		else if profit eq "No" then profit_yn = 0;
		
	if hospbase eq "Yes" then hospital_based_ltc = 1;
		else if hospbase eq "No" then hospital_based_ltc = 0;
		
	* patient quantity;
	pat_quantity = occpct * totbeds_num * 365;

run;

proc sort data = ltcfocus_all nodup;
	by _all_;
run;

proc sort data = ltcfocus_all;
	by ccn year;
run;

data ltcfocus_all_nodups;
	set ltcfocus_all;
	by ccn year;
	if first.year;
run;


/*******************************************************************************
* find the last observed year for each facility
*******************************************************************************/

* custom appending;
%macro append_years(start_year, end_year);
    data ltcfocus_&start_year._&end_year.;
        set 
        %do year = &start_year %to &end_year;
            ltcfocus_&year
        %end;;
    run;
%mend append_years;
%append_years(2000, 2021);

* find the last observed year for each facility;
proc sql;
    create table ltcfocus_ccn_last_year as
    select ccn, max(year) as last_observed_year
    from ltcfocus_all
	where ccn ne ""
    group by ccn;
quit;

proc freq data = ltcfocus_ccn_last_year;
	tables last_observed_year;
run;

proc print data = ltcfocus_ccn_last_year (obs = 10);
run;



/*******************************************************************************
* find newly opened nursing home lat-long (LTCFocus does not have it pre-2011)
*******************************************************************************/
proc sql;
	create table ltcfocus_year_address as 
	select unique year, CCN, address, zip, city, state, nhlat, nhlong
	from ltcfocus_all;
quit;

proc sql;
	create table ltcfocus_year_new_lat_lon as 
	select nhlat, nhlong, min(year) as year
	from ltcfocus_year_address_geocoded
	where nhlat ne ""
	group by nhlat, nhlong;
quit;



/*******************************************************************************
* append lat-long to last observed year data for each facility
*******************************************************************************/
proc sql;
	create table ltcfocus_ccn_last_year_lat_lon as 
	select a.*, b.nhlat, b.nhlong
	from ltcfocus_ccn_last_year as a 
		left join ltcfocus_year_address_geocoded as b 
		on a.last_observed_year = b.year and a.CCN = b.CCN;
quit;



