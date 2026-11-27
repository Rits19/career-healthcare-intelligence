# Phase 2: Statistical analysis of the (synthetic) job-market data
# Run from the project root:  Rscript R/02_analysis.R
# Uses base R only.

dir.create("plots", showWarnings = FALSE)
dir.create("results", showWarnings = FALSE)
sink("results/analysis_results.txt", split = TRUE)

# ---- 1. Load data ----------------------------------------------------------
jobs      <- read.csv("data/jobs.csv", stringsAsFactors = FALSE)
companies <- read.csv("data/companies.csv", stringsAsFactors = FALSE)
skills    <- read.csv("data/skills.csv", stringsAsFactors = FALSE)
job_skills <- read.csv("data/job_skills.csv")

jobs <- merge(jobs, companies, by = "company_id", suffixes = c("", "_company"))
names(jobs)[names(jobs) == "name"] <- "company"
jobs$posted_date <- as.Date(jobs$posted_date)
jobs$role_family <- factor(jobs$role_family)
jobs$work_mode   <- factor(jobs$work_mode, levels = c("Onsite", "Hybrid", "Remote"))

cat("=== DATA OVERVIEW ===\n")
cat("Jobs:", nrow(jobs), "| Companies:", nrow(companies), "| Skills:", nrow(skills), "\n\n")
print(summary(jobs[, c("min_experience", "salary_lpa")]))

# ---- 2. Salary by role family ---------------------------------------------
cat("\n=== SALARY BY ROLE FAMILY (LPA) ===\n")
print(aggregate(salary_lpa ~ role_family, data = jobs,
                FUN = function(x) c(n = length(x), mean = round(mean(x), 1),
                                    median = round(median(x), 1), sd = round(sd(x), 1))))

cat("\n--- One-way ANOVA: does mean salary differ across role families? ---\n")
aov_fit <- aov(salary_lpa ~ role_family, data = jobs)
print(summary(aov_fit))
cat("\n--- Kruskal-Wallis (non-parametric check) ---\n")
print(kruskal.test(salary_lpa ~ role_family, data = jobs))
cat("\n--- Tukey HSD post-hoc: which pairs differ? ---\n")
print(TukeyHSD(aov_fit))

png("plots/salary_by_role_family.png", width = 900, height = 600, res = 110)
par(mar = c(5, 12, 4, 2))
boxplot(salary_lpa ~ role_family, data = jobs, horizontal = TRUE, las = 1,
        col = c("#4C78A8", "#F58518", "#54A24B", "#B279A2"),
        xlab = "Salary (LPA)", ylab = "", main = "Salary by role family (synthetic data)")
dev.off()

# ---- 3. Work mode: remote vs onsite ---------------------------------------
cat("\n=== WELCH T-TEST: Remote vs Onsite salary ===\n")
sub <- droplevels(subset(jobs, work_mode %in% c("Remote", "Onsite")))
print(t.test(salary_lpa ~ work_mode, data = sub))
cat("(Synthetic data assigns work mode at random, so no real effect is expected.)\n")

# ---- 4. Does industry matter? chi-square: industry x work mode ------------
cat("\n=== CHI-SQUARE: industry vs work mode ===\n")
tab <- table(jobs$industry, jobs$work_mode)
print(tab)
print(suppressWarnings(chisq.test(tab)))

# ---- 5. Regression: salary ~ experience + role family + work mode ---------
cat("\n=== LINEAR REGRESSION: salary_lpa ~ min_experience + role_family + work_mode ===\n")
fit <- lm(salary_lpa ~ min_experience + role_family + work_mode, data = jobs)
print(summary(fit))
cat("\nApprox. 95% confidence intervals:\n")
print(round(confint(fit), 2))

png("plots/regression_diagnostics.png", width = 1000, height = 800, res = 110)
par(mfrow = c(2, 2)); plot(fit); dev.off()

png("plots/salary_vs_experience.png", width = 900, height = 600, res = 110)
cols <- c("#4C78A8", "#F58518", "#54A24B", "#B279A2")
plot(jobs$min_experience, jobs$salary_lpa, pch = 19, col = cols[as.integer(jobs$role_family)],
     xlab = "Minimum experience (years)", ylab = "Salary (LPA)",
     main = "Salary vs experience by role family (synthetic data)")
legend("topleft", legend = levels(jobs$role_family), col = cols, pch = 19, cex = 0.8)
abline(lm(salary_lpa ~ min_experience, data = jobs), lwd = 2)
dev.off()

# ---- 6. Skill demand -------------------------------------------------------
cat("\n=== TOP SKILLS BY DEMAND ===\n")
demand <- merge(job_skills, skills, by = "skill_id")
skill_counts <- sort(table(demand$name), decreasing = TRUE)
print(head(skill_counts, 10))

png("plots/top_skills.png", width = 900, height = 650, res = 110)
par(mar = c(5, 11, 4, 2))
barplot(rev(skill_counts), horiz = TRUE, las = 1, col = "#4C78A8",
        xlab = "Number of job postings", main = "Skill demand (synthetic data)")
dev.off()

# ---- 7. Monthly posting trend ---------------------------------------------
cat("\n=== MONTHLY POSTINGS ===\n")
jobs$month <- format(jobs$posted_date, "%Y-%m")
monthly <- table(jobs$month)
print(monthly)

png("plots/monthly_postings.png", width = 900, height = 550, res = 110)
plot(seq_along(monthly), as.numeric(monthly), type = "b", pch = 19, col = "#E45756",
     xaxt = "n", xlab = "Month", ylab = "Postings", main = "Postings per month (synthetic data)")
axis(1, at = seq_along(monthly), labels = names(monthly))
dev.off()

sink()
cat("\nDone. Results in results/analysis_results.txt, plots in plots/\n")
