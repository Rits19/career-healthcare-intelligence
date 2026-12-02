# Phase 5, step 3: MMRM for NT-proBNP, using everyone's available data.
# Run from the project root:  Rscript R/07_mmrm.R   (after 05_sdtm_to_adam.R)
#
# Why: the Week 24 ANCOVA in Table 14.2.1 only uses the 102 people who finished.
# MMRM (mixed model for repeated measures) uses every post-baseline result,
# so people who dropped out after Week 4 or Week 12 still contribute.
#
# Model (response = log NT-proBNP at Weeks 4, 12 and 24):
#   treatment * visit + log(baseline) * visit, with an unstructured covariance
#   between visits within each person. nlme ships with R, so nothing to install.

suppressMessages(library(nlme))
dir.create("results/tlf", recursive = TRUE, showWarnings = FALSE)

adlb <- read.csv("data/adam/adlb.csv", stringsAsFactors = FALSE)
arms <- c("Placebo", "Drug 10 mg")

mm <- adlb[adlb$AVISITN > 1, ]                             # post-baseline records only
mm$TRT      <- factor(mm$TRT01P, levels = arms)
mm$VISIT    <- factor(mm$AVISIT, levels = c("WEEK 4", "WEEK 12", "WEEK 24"))
mm$VISITIDX <- as.integer(mm$VISIT)                        # 1, 2, 3
mm$logaval  <- log(mm$AVAL)
mm$logbase  <- log(mm$BASE)
mm <- mm[order(mm$USUBJID, mm$VISITIDX), ]

fit <- gls(logaval ~ TRT * VISIT + logbase * VISIT, data = mm,
           correlation = corSymm(form = ~ VISITIDX | USUBJID),   # unstructured correlation
           weights     = varIdent(form = ~ 1 | VISIT),           # a separate variance per visit
           method = "REML")

# ---- Treatment effect at each visit ---------------------------------------
# Least-squares means are predicted at the average baseline value, then
# contrasted between the two arms. df = observations minus fixed effects.
b   <- coef(fit)
V   <- vcov(fit)
dfr <- fit$dims$N - fit$dims$p
bl  <- mean(mm$logbase)                                     # mean over the records used

out <- list()
for (v in levels(mm$VISIT)) {
  grid <- data.frame(TRT = factor(arms, levels = arms),
                     VISIT = factor(v, levels = levels(mm$VISIT)),
                     logbase = bl)
  X <- model.matrix(~ TRT * VISIT + logbase * VISIT, data = grid)
  stopifnot(all(colnames(X) == names(b)))
  L   <- X[2, ] - X[1, ]                                    # Drug minus Placebo
  est <- sum(L * b); se <- sqrt(as.numeric(t(L) %*% V %*% L))
  tq  <- qt(0.975, dfr)
  out[[v]] <- data.frame(
    visit = v,
    n_pbo = sum(mm$VISIT == v & mm$TRT == arms[1]), n_drg = sum(mm$VISIT == v & mm$TRT == arms[2]),
    gm_pbo = exp(sum(X[1, ] * b)), gm_drg = exp(sum(X[2, ] * b)),
    est = est, se = se, ratio = exp(est), lcl = exp(est - tq * se), ucl = exp(est + tq * se),
    p = 2 * pt(-abs(est / se), dfr))
}
res <- do.call(rbind, out)

# ---- Same Week 24 question, completers only (Table 14.2.1) -----------------
w24 <- mm[mm$VISIT == "WEEK 24", ]
anc <- lm(logaval ~ TRT + logbase, data = w24)
a_est <- coef(anc)["TRTDrug 10 mg"]; a_ci <- confint(anc)["TRTDrug 10 mg", ]

pfmt <- function(p) ifelse(p < 0.001, "<0.001", sprintf("%.3f", p))
lines <- c(
  "Table 14.2.2  NT-proBNP: MMRM treatment effect by visit (Safety population)", "",
  sprintf("Subjects in the model: %d | post-baseline observations: %d", length(unique(mm$USUBJID)), nrow(mm)),
  "Model: log(NT-proBNP) ~ treatment*visit + log(baseline)*visit, unstructured covariance, REML",
  sprintf("Degrees of freedom: %d (observations minus fixed effects)", dfr), "",
  sprintf("%-9s%-8s%-8s%-14s%-14s%-26s%-8s", "Visit", "n Pbo", "n Drug", "LS GM Pbo", "LS GM Drug", "Ratio Drug/Pbo (95% CI)", "P"),
  strrep("-", 87))
for (i in seq_len(nrow(res))) {
  r <- res[i, ]
  lines <- c(lines, sprintf("%-9s%-8d%-8d%-14.1f%-14.1f%-26s%-8s", r$visit, r$n_pbo, r$n_drg, r$gm_pbo, r$gm_drg,
                            sprintf("%.3f (%.3f to %.3f)", r$ratio, r$lcl, r$ucl), pfmt(r$p)))
}
lines <- c(lines, "", "Log-scale contrast (Drug minus Placebo), for checking against SAS:",
           sprintf("  %-9s estimate %.5f   std error %.5f", res$visit, res$est, res$se),
           "", "Week 24, same question two ways:",
           sprintf("  MMRM (everyone's data, %d at Week 24):  ratio %.3f (%.3f to %.3f)",
                   res$n_pbo[3] + res$n_drg[3], res$ratio[3], res$lcl[3], res$ucl[3]),
           sprintf("  Completers ANCOVA (Table 14.2.1):       ratio %.3f (%.3f to %.3f)",
                   exp(a_est), exp(a_ci[1]), exp(a_ci[2])), "",
           "Estimated covariance between visits (log scale), one person with all three visits:")
full <- names(which(table(mm$USUBJID) == 3))[1]
cv <- getVarCov(fit, individual = full)
lines <- c(lines, capture.output(print(round(unclass(cv), 4))))
writeLines(lines, "results/tlf/table_14_2_2_mmrm.txt")
cat(lines, sep = "\n")
