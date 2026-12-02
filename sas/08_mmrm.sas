/*====================================================================
  Phase 5, SAS version, step 4: MMRM for NT-proBNP with PROC MIXED.
  Same model as R/07_mmrm.R, so the two can be compared.

  Run 05_sdtm_to_adam.sas first (it creates sasadam.adlb).
  Change the %let root line to your project folder (forward slashes).

  Model (response = log NT-proBNP at Weeks 4, 12 and 24):
    treatment * visit + log(baseline) * visit,
    unstructured covariance between visits within each person.
====================================================================*/
%let root = C:/path/to/career-healthcare-intelligence;

options nodate nonumber;
libname sasadam "&root./data/sas_adam";

proc format;
  value visf 2="WEEK 4" 3="WEEK 12" 4="WEEK 24";
run;

/* post-baseline records only */
data work.mm;
  set sasadam.adlb;
  where AVISITN > 1;
  logaval = log(AVAL);
  logbase = log(BASE);
run;

proc sort data=work.mm; by USUBJID AVISITN; run;

/* ddfm=residual (observations minus fixed effects) is used so the
   degrees of freedom match R's nlme. A real analysis would normally
   use ddfm=kr (Kenward-Roger). */
title1 "Table 14.2.2 (SAS)  NT-proBNP: MMRM treatment effect by visit";
proc mixed data=work.mm method=reml;
  class USUBJID TRT01P AVISITN;
  model logaval = TRT01P AVISITN TRT01P*AVISITN logbase logbase*AVISITN
        / solution ddfm=residual;
  repeated AVISITN / subject=USUBJID type=un;
  lsmeans TRT01P*AVISITN / diff cl;
  ods output LSMeans=work.lsm Diffs=work.diffs CovParms=work.cp;
  format AVISITN visf.;
run;

/* Drug minus Placebo at each visit, back-transformed to a ratio */
data work.eff;
  set work.diffs;
  where AVISITN = _AVISITN and TRT01P = "Drug 10 mg" and _TRT01P = "Placebo";
  ratio = exp(Estimate);
  lcl   = exp(Lower);
  ucl   = exp(Upper);
run;

title2 "Drug minus Placebo, log scale and as a ratio";
proc print data=work.eff noobs;
  var AVISITN Estimate StdErr DF ratio lcl ucl Probt;
  format AVISITN visf. Estimate StdErr 8.5 ratio lcl ucl 6.3 Probt pvalue6.4;
run;

/* least-squares geometric means by arm and visit */
data work.lsm2;
  set work.lsm;
  gm = exp(Estimate);
run;

title2 "Least-squares geometric means (pg/mL)";
proc print data=work.lsm2 noobs;
  var TRT01P AVISITN gm;
  format AVISITN visf. gm 8.1;
run;

/* PROC MIXED orders class levels by their formatted labels, so the visits are
   Week 12, Week 24, Week 4. UN(1,1) is Week 12, UN(2,2) is Week 24, UN(3,3) is Week 4.
   (order=internal on the PROC MIXED line would give Week 4, 12, 24.) */
title2 "Covariance between visits (log scale): UN(i,j), visits in SAS order Week 12, Week 24, Week 4";
proc print data=work.cp noobs;
  var CovParm Estimate;
  format Estimate 8.4;
run;
title;
