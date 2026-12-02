/*====================================================================
  Phase 5, SAS version, step 2: tables, listing and figure (TLFs)
  Same questions as R/06_tlf_programs.R. Run 05_sdtm_to_adam.sas first.

  Change the %let root line to your project folder (forward slashes).
====================================================================*/
%let root = C:/path/to/career-healthcare-intelligence;

options dlcreatedir nodate nonumber;
libname sasadam "&root./data/sas_adam";
libname sasres  "&root./results";              /* these two lines only exist to create the folders */
libname sasout  "&root./results/sas";

proc format;
  value visf 1="BASELINE" 2="WEEK 4" 3="WEEK 12" 4="WEEK 24";
run;

/* denominators = all subjects in each arm */
proc sql noprint;
  select count(*) into :n0 trimmed from sasadam.adsl where TRT01P = "Placebo";
  select count(*) into :n1 trimmed from sasadam.adsl where TRT01P = "Drug 10 mg";
quit;

ods rtf file="&root./results/sas/tlf_tables.rtf" style=journal;

/*===== Table 14.1.1  Demographics =================================*/
title1 "Table 14.1.1  Demographics and baseline characteristics (Safety population)";
title2 "Placebo N=&n0, Drug 10 mg N=&n1";

proc means data=sasadam.adsl n mean std median min max maxdec=1;
  class TRT01P;
  var AGE;
run;

proc means data=sasadam.adsl n mean std median min max maxdec=1;
  var AGE;                                       /* all subjects together */
run;

/* counts and column percentages (percent of the arm total) */
proc freq data=sasadam.adsl;
  tables (AGEGR1 SEX RACE) * TRT01P / nopercent norow;
run;

/*===== Table 14.3.1  Adverse events ===============================*/
data work.teae;
  set sasadam.adae;
  where TRTEMFL = "Y";
run;

/* one row per subject with 0/1 flags (people with no AEs get zeros) */
proc sql;
  create table work.subjflags as
  select s.USUBJID, s.TRT01P,
         max(t.TRTEMFL = "Y")  as any_teae,
         max(t.AEREL = "RELATED") as rel_teae,
         max(t.AESER = "Y")    as ser_teae,
         max(t.AESEV = "SEVERE") as sev_teae
  from sasadam.adsl s
  left join work.teae t on s.USUBJID = t.USUBJID
  group by s.USUBJID, s.TRT01P;
quit;

title1 "Table 14.3.1  Overview of treatment-emergent adverse events (Safety population)";
title2 "Subjects with at least one event. P-value: Fisher's exact test (two-sided).";

%macro overview(flag, label);
  title3 "&label";
  proc freq data=work.subjflags;
    tables &flag * TRT01P / fisher nopercent norow;
  run;
%mend overview;

%overview(any_teae, Any treatment-emergent AE);
%overview(rel_teae, Any related TEAE);
%overview(ser_teae, Any serious TEAE);
%overview(sev_teae, Any severe TEAE);

title3;
title2 "By preferred term, most frequent first. n (% of all subjects in the arm).";

proc sort data=work.teae(keep=USUBJID TRT01P AEDECOD) out=work.pt nodupkey;
  by USUBJID AEDECOD;
run;

proc sql;
  create table work.pt_counts as
  select AEDECOD,
         sum(TRT01P = "Placebo")    as n_pbo,
         sum(TRT01P = "Drug 10 mg") as n_drg,
         count(*)                   as n_tot
  from work.pt
  group by AEDECOD
  order by calculated n_tot desc, AEDECOD;
quit;

data work.pt_counts;
  set work.pt_counts;
  pct_pbo = 100 * n_pbo / &n0;
  pct_drg = 100 * n_drg / &n1;
  format pct_pbo pct_drg 5.1;
run;

proc print data=work.pt_counts noobs label;
  var AEDECOD n_pbo pct_pbo n_drg pct_drg;
  label AEDECOD="Preferred term" n_pbo="Placebo n" pct_pbo="Placebo %"
        n_drg="Drug n" pct_drg="Drug %";
run;

/*===== Table 14.2.1  NT-proBNP =====================================*/
data work.adlb2;
  set sasadam.adlb;
  logaval = log(AVAL);
  logbase = log(BASE);
run;

title1 "Table 14.2.1  NT-proBNP (pg/mL): change from baseline by visit";
title2 "Mean change from baseline";
proc means data=work.adlb2(where=(AVISITN > 1)) n mean std maxdec=0;
  class AVISITN TRT01P;
  var CHG;
  format AVISITN visf.;
run;

title2 "Mean percent change from baseline";
proc means data=work.adlb2(where=(AVISITN > 1)) n mean maxdec=1;
  class AVISITN TRT01P;
  var PCHG;
  format AVISITN visf.;
run;

/* Primary analysis at Week 24: ANCOVA on the log scale.
   regress log(AVAL) on treatment (0/1) and log(baseline). */
data work.w24;
  set work.adlb2;
  where AVISITN = 4;
  trt = (TRT01P = "Drug 10 mg");
run;

title2 "Primary analysis, Week 24: ANCOVA on log scale, adjusted for log baseline";
proc reg data=work.w24 plots=none;
  model logaval = trt logbase / clb;
  ods output ParameterEstimates=work.pe;
run;
quit;

data work.gmr;
  set work.pe;
  where Variable = "trt";
  GMR         = exp(Estimate);                   /* geometric mean ratio */
  GMR_LCL     = exp(LowerCL);
  GMR_UCL     = exp(UpperCL);
  pct_lower   = 100 * (1 - GMR);
run;

title2 "Geometric mean ratio, Drug vs Placebo (95% CI), and percent lower on the drug";
proc print data=work.gmr noobs;
  var GMR GMR_LCL GMR_UCL Probt pct_lower;
  format GMR GMR_LCL GMR_UCL 6.3 Probt pvalue6.4 pct_lower 5.1;
run;

proc sql;
  title2 "Subjects analysed at Week 24";
  select TRT01P, count(*) as n from work.w24 group by TRT01P;
quit;

/*===== Listing 16.2.7  Serious TEAEs ===============================*/
title1 "Listing 16.2.7  Serious treatment-emergent adverse events";
title2;
proc print data=work.teae noobs;
  where AESER = "Y";
  var USUBJID TRT01P AEDECOD AESEV AEREL ASTDT ASTDY;
run;

ods rtf close;
title;

/*===== Figure 14.2.1  Geometric mean NT-proBNP over time ===========*/
proc means data=work.adlb2 noprint nway;
  class TRT01P AVISITN;
  var logaval;
  output out=work.lm n=n mean=m stderr=se;
run;

data work.lm;
  set work.lm;
  tq   = tinv(0.975, n - 1);
  gm   = exp(m);
  lo   = exp(m - tq * se);
  hi   = exp(m + tq * se);
  week = choosen(AVISITN, 0, 4, 12, 24);
  xpos = week + ifn(TRT01P = "Drug 10 mg", 0.3, -0.3);   /* small offset so bars don't overlap */
run;

ods listing gpath="&root./results/sas" image_dpi=150;
ods graphics on / imagename="fig_14_2_1_ntprobnp_sas" imagefmt=png width=8in height=5.5in;

title "NT-proBNP over time by treatment (synthetic data)";
proc sgplot data=work.lm;
  scatter x=xpos y=gm / group=TRT01P yerrorlower=lo yerrorupper=hi
          markerattrs=(symbol=circlefilled size=9);
  series  x=xpos y=gm / group=TRT01P;
  xaxis label="Week" values=(0 4 12 24);
  yaxis label="Geometric mean NT-proBNP (pg/mL), 95% CI";
run;
title;
