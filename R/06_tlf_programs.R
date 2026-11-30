# Phase 5, step 2: tables, listing and figure (TLFs) from the ADaM datasets.
# Run from the project root:  Rscript R/06_tlf_programs.R   (after 05_sdtm_to_adam.R)
# Base R only. Output goes to results/tlf/ and plots/.

adsl <- read.csv("data/adam/adsl.csv", stringsAsFactors = FALSE)
adae <- read.csv("data/adam/adae.csv", stringsAsFactors = FALSE)
adlb <- read.csv("data/adam/adlb.csv", stringsAsFactors = FALSE)
dir.create("results/tlf", recursive = TRUE, showWarnings = FALSE)
dir.create("plots", showWarnings = FALSE)

arms <- c("Placebo", "Drug 10 mg")
N <- table(factor(adsl$TRT01P, levels = arms))

npct  <- function(n, d) sprintf("%d (%.1f%%)", n, 100 * n / d)
pfmt  <- function(p) ifelse(p < 0.001, "<0.001", sprintf("%.3f", p))
row4  <- function(label, a, b, c = "", w = c(36, 18, 18, 14)) {
  sprintf("%-*s%-*s%-*s%-*s", w[1], label, w[2], a, w[3], b, w[4], c)
}
save_tlf <- function(lines, file) { writeLines(lines, file.path("results/tlf", file)); cat(lines, sep = "\n"); cat("\n") }

# ===== Table 14.1.1  Demographics =============================================
sets <- list(adsl[adsl$TRT01P == arms[1], ], adsl[adsl$TRT01P == arms[2], ], adsl)
header <- c(row4("", sprintf("%s (N=%d)", arms[1], N[1]), sprintf("%s (N=%d)", arms[2], N[2]), sprintf("Total (N=%d)", sum(N))))
t1 <- c("Table 14.1.1  Demographics and baseline characteristics (Safety population)", "", header, strrep("-", 86))

t1 <- c(t1, "Age (years)")
t1 <- c(t1, row4("  Mean (SD)", sprintf("%.1f (%.1f)", mean(sets[[1]]$AGE), sd(sets[[1]]$AGE)),
                 sprintf("%.1f (%.1f)", mean(sets[[2]]$AGE), sd(sets[[2]]$AGE)),
                 sprintf("%.1f (%.1f)", mean(sets[[3]]$AGE), sd(sets[[3]]$AGE))))
t1 <- c(t1, row4("  Median", sprintf("%.1f", median(sets[[1]]$AGE)), sprintf("%.1f", median(sets[[2]]$AGE)), sprintf("%.1f", median(sets[[3]]$AGE))))
t1 <- c(t1, row4("  Min, Max", sprintf("%d, %d", min(sets[[1]]$AGE), max(sets[[1]]$AGE)),
                 sprintf("%d, %d", min(sets[[2]]$AGE), max(sets[[2]]$AGE)),
                 sprintf("%d, %d", min(sets[[3]]$AGE), max(sets[[3]]$AGE))))

cat_block <- function(title, var) {
  out <- title
  for (lvl in sort(unique(adsl[[var]]))) {
    out <- c(out, row4(paste0("  ", lvl),
                       npct(sum(sets[[1]][[var]] == lvl), nrow(sets[[1]])),
                       npct(sum(sets[[2]][[var]] == lvl), nrow(sets[[2]])),
                       npct(sum(sets[[3]][[var]] == lvl), nrow(sets[[3]]))))
  }
  out
}
t1 <- c(t1, cat_block("Age group (years)", "AGEGR1"), cat_block("Sex", "SEX"), cat_block("Race", "RACE"))
save_tlf(t1, "table_14_1_1_demographics.txt")

# ===== Table 14.3.1  Adverse events ===========================================
teae <- adae[adae$TRTEMFL == "Y", ]
subj_n <- function(df, arm) length(unique(df$USUBJID[df$TRT01P == arm]))
overview <- list(
  "Any treatment-emergent AE" = teae,
  "Any related TEAE"          = teae[teae$AEREL == "RELATED", ],
  "Any serious TEAE"          = teae[teae$AESER == "Y", ],
  "Any severe TEAE"           = teae[teae$AESEV == "SEVERE", ]
)
t2 <- c("Table 14.3.1  Overview of treatment-emergent adverse events (TEAEs), Safety population",
        "Subjects with at least one event, n (%). P-value: Fisher's exact test.", "",
        row4("", sprintf("%s (N=%d)", arms[1], N[1]), sprintf("%s (N=%d)", arms[2], N[2]), "P-value"), strrep("-", 86))
for (nm in names(overview)) {
  a <- subj_n(overview[[nm]], arms[1]); b <- subj_n(overview[[nm]], arms[2])
  p <- fisher.test(matrix(c(a, N[1] - a, b, N[2] - b), nrow = 2))$p.value
  t2 <- c(t2, row4(nm, npct(a, N[1]), npct(b, N[2]), pfmt(p)))
}
t2 <- c(t2, "", "By preferred term (most frequent first)", strrep("-", 86))
pts <- names(sort(table(unique(teae[, c("USUBJID", "AEDECOD")])$AEDECOD), decreasing = TRUE))
for (pt in pts) {
  sub <- teae[teae$AEDECOD == pt, ]
  t2 <- c(t2, row4(paste0("  ", pt), npct(subj_n(sub, arms[1]), N[1]), npct(subj_n(sub, arms[2]), N[2])))
}
save_tlf(t2, "table_14_3_1_adverse_events.txt")

# ===== Table 14.2.1  NT-proBNP over time + primary analysis ====================
t3 <- c("Table 14.2.1  NT-proBNP (pg/mL): change from baseline by visit, Safety population", "",
        row4("Visit / statistic", arms[1], arms[2]), strrep("-", 72))
for (v in c("WEEK 4", "WEEK 12", "WEEK 24")) {
  d <- adlb[adlb$AVISIT == v, ]
  s <- lapply(arms, function(a) d[d$TRT01P == a, ])
  t3 <- c(t3, v,
          row4("  n", length(s[[1]]$CHG), length(s[[2]]$CHG)),
          row4("  Mean change (SD)", sprintf("%.0f (%.0f)", mean(s[[1]]$CHG), sd(s[[1]]$CHG)),
                                      sprintf("%.0f (%.0f)", mean(s[[2]]$CHG), sd(s[[2]]$CHG))),
          row4("  Mean % change", sprintf("%.1f%%", mean(s[[1]]$PCHG)), sprintf("%.1f%%", mean(s[[2]]$PCHG))))
}

w24 <- adlb[adlb$AVISIT == "WEEK 24", ]
w24$TRT <- factor(w24$TRT01P, levels = arms)
fit <- lm(log(AVAL) ~ TRT + log(BASE), data = w24)
est <- coef(fit)["TRTDrug 10 mg"]
ci  <- confint(fit)["TRTDrug 10 mg", ]
pv  <- summary(fit)$coefficients["TRTDrug 10 mg", 4]
t3 <- c(t3, "", "Primary analysis at Week 24 (ANCOVA on log scale, adjusted for log baseline)", strrep("-", 72),
        sprintf("Subjects analysed: %d (Placebo %d, Drug %d)", nrow(w24), sum(w24$TRT == arms[1]), sum(w24$TRT == arms[2])),
        sprintf("Geometric mean ratio, Drug vs Placebo: %.2f (95%% CI %.2f to %.2f), p %s",
                exp(est), exp(ci[1]), exp(ci[2]), ifelse(pv < 0.001, "< 0.001", sprintf("= %.3f", pv))),
        sprintf("That is a %.0f%% lower NT-proBNP on the drug (95%% CI %.0f%% to %.0f%%).",
                100 * (1 - exp(est)), 100 * (1 - exp(ci[2])), 100 * (1 - exp(ci[1]))),
        "Note: patients who dropped out before Week 24 are not in this analysis (completers only).")
save_tlf(t3, "table_14_2_1_ntprobnp.txt")

# ===== Listing 16.2.7  Serious TEAEs ==========================================
ser <- teae[teae$AESER == "Y", c("USUBJID", "TRT01P", "AEDECOD", "AESEV", "AEREL", "ASTDT", "ASTDY")]
lst <- c("Listing 16.2.7  Serious treatment-emergent adverse events", "")
options(width = 140)
lst <- c(lst, if (nrow(ser) == 0) "No serious TEAEs." else capture.output(print(ser, row.names = FALSE)))
save_tlf(lst, "listing_16_2_7_serious_ae.txt")

# ===== Figure 14.2.1  Geometric mean NT-proBNP over time ======================
visits <- data.frame(AVISIT = c("BASELINE", "WEEK 4", "WEEK 12", "WEEK 24"), week = c(0, 4, 12, 24))
gm <- do.call(rbind, lapply(arms, function(a) {
  do.call(rbind, lapply(seq_len(nrow(visits)), function(i) {
    x <- log(adlb$AVAL[adlb$TRT01P == a & adlb$AVISIT == visits$AVISIT[i]])
    se <- sd(x) / sqrt(length(x)); tq <- qt(0.975, length(x) - 1)
    data.frame(arm = a, week = visits$week[i], gm = exp(mean(x)),
               lo = exp(mean(x) - tq * se), hi = exp(mean(x) + tq * se), n = length(x))
  }))
}))
cols <- c("Placebo" = "#4C78A8", "Drug 10 mg" = "#E45756")
png("plots/fig_14_2_1_ntprobnp.png", width = 900, height = 600, res = 110)
plot(NA, xlim = c(-1, 25), ylim = range(gm$lo, gm$hi), xaxt = "n",
     xlab = "Week", ylab = "Geometric mean NT-proBNP (pg/mL), 95% CI",
     main = "NT-proBNP over time by treatment (synthetic data)")
axis(1, at = visits$week)
for (a in arms) {
  d <- gm[gm$arm == a, ]; off <- ifelse(a == "Placebo", -0.3, 0.3)
  arrows(d$week + off, d$lo, d$week + off, d$hi, angle = 90, code = 3, length = 0.04, col = cols[a])
  lines(d$week + off, d$gm, type = "b", pch = 19, lwd = 2, col = cols[a])
}
legend("bottomleft", legend = arms, col = cols[arms], pch = 19, lwd = 2, bty = "n")
invisible(dev.off())

cat("Figure saved to plots/fig_14_2_1_ntprobnp.png\n")
