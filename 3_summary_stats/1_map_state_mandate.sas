
/*******************************************************************************
** Purpose:    
	* create a state-level US map with mandate status
*******************************************************************************/

/*******************************************************************************
* create a US state map
*******************************************************************************/

* select an empty pattern (v=e) and a title;
pattern v=e;

* use a SAS-supplied map data set (US) as both the map and response data sets;
proc gmap map = maps.us data=maps.us (obs=1)
		all;
		id state;
		choro state / nolegend;
run;
quit;

data usmap;
	set maps.us;
	if statecode not in ("PR");
run;

/*******************************************************************************
* prepare input data (state mandate status)
*******************************************************************************/

proc print data = state_hprd_status_updated;
run;

data state_mandate;
	set state_hprd_status_updated (keep = state effective_year_real mandate_category);
	rename state = statename;
run;

* merge in statecode for mapping;
proc sql;
	create table st_name_abbr as 
	select distinct statename, statecode
	from maps.us2;
quit;

proc sql;
	create table state_mandate2 as 
	select a.*, b.statecode
	from state_mandate  as a 
		left join st_name_abbr as b 
		on a.statename = b.statename;
quit;

proc print; run;

proc format;
	value mandate
		0 = 'No mandate'
		1 = 'Mandate after 2010'
		2 = 'Mandate before 2010';

	value mandate_category
		1 = 'Never treated'
		2 = 'New mandate'
		3 = 'Updated mandate'
		4 = 'Always treated'
		5 = 'Repealed mandate';
quit;


/*******************************************************************************
* create an annotation data (state names)
*******************************************************************************/

*create a data set containing the names of the counties;
data stnames;
   set maps.us;
run;

*make the anotote macro variables;
%annomac;
 /* Use the MAPLABEL annotate macro to create an annotate data set    */
 /* to label the counties.                                            */
 /* The macro parameters are:                                         */
 /*     Input Map data set.                                           */
 /*     Attribute data set that contains variable for the label.      */
 /*     Resulting output data set for use in ANNO= in GMAP.           */
 /*     Variable for label on.  Can be text or numeric.               */
 /*     Space-separated list of IDs that the map and attribute        */
 /*         data sets are sorted on.                                  */
 /*     FONT=      Font for the label.                                */
 /*     COLOR=     Color of the label.  Default is BLACK.             */
 /*     SIZE=      Size of the label.  Default is 1.                  */
 /*     HSYS=      UNIT system for SIZE=.  Default is 3 (PERCENT).    */

%maplabel(usmap, usmap, anno_stnames, statecode, state,
         font='Albany AMT/Bold', color = GREY, size = 2);

* add effective year to statename;
proc sql;
	create table anno_stnames_w_mandate_year as 
	select a.*, b.effective_year_real
	from anno_stnames as a
		join State_hprd_status as b 
		on a.statecode = b.statecode;
quit;

data anno_stnames_w_mandate_year2;
	set anno_stnames_w_mandate_year;
	if effective_year_real ne . then text2 = catx('', text, put(effective_year_real, $4.));
	if effective_year_real eq . then text2 = text;
	drop text;
	rename text2 = text;
run;

data anno_stnames2;
	set anno_stnames;
	length function $8 color $8;
	color='grayff'; style='mempty'; when='a'; xsys='2';
	ysys='2'; size=2;
run;


/*******************************************************************************
* final maps
*******************************************************************************/
goptions reset=all cback=white;

legend1
position=(bottom center)
across=3
mode=share
label= ("mandate adoption")
value=(h=1 j=l c='CX003461')
shape=bar(3,2) pct;

	pattern1 v=s c = WHITE;
	pattern2 v=s c = BIGB;
	pattern3 v=s c = VIGB;
	pattern4 v=m5n0  c = grey;
	pattern5 v=M1N90 c = BLACK;


title 'State-Level Mandate Adoption';
proc gmap map = usmap data = state_mandate2 
		all;
		id statecode;
		choro mandate_category / legend = legend1 cempty = black coutline = black 
			anno = maplabel;
		format mandate_category mandate_category.;
run;
quit;

data maplabel;
   length function $ 8;
   retain flag 0 xsys ysys '2' hsys '3' when 'a' style "'Albany AMT/Bold'";
   set maps.uscenter(drop=long lat);

   where fipstate(state) ne 'DC' and  fipstate(state) ne 'PR'; 

   function='label'; text=fipstate(state); size=2; position='5';
   color = 'black';
     /* The FIPSTATE function creates the label   */
     /* text by converting the FIPS codes from    */
     /* MAPS.USCENTER to two-letter postal codes. */

   if ocean='Y' then               
      do;                          
         position='6'; output;    
         function='move';                                                      
         flag=1;
      end;
      
  /* If the labeling coordinates are outside the state (OCEAN='Y'), Annotate    */
  /* adds the label and prepares to draw the leader line. Note: OCEAN is a      */
  /* character variable and is therefore case sensitive. OCEAN='Y' must specify */
  /* an uppercase Y.                                                            */
      
  /* When external labeling is in effect, Annotate */
  /* draws the leader line and resets the flag.    */                                            
   else if flag=1 then            
      do;                                                                   
         function='draw'; size=.2;
         flag=0;
      end;
   output;
run;

