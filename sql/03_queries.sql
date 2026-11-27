.headers on
.mode column

.print '--- 1. Job postings by role family ---'
SELECT role_family, COUNT(*) AS postings, ROUND(AVG(salary_lpa),1) AS avg_salary_lpa
FROM jobs GROUP BY role_family ORDER BY postings DESC;

.print ''
.print '--- 2. Top 10 most demanded skills ---'
SELECT s.name, s.category, COUNT(*) AS jobs_requiring
FROM job_skills js JOIN skills s ON s.skill_id = js.skill_id
GROUP BY s.skill_id ORDER BY jobs_requiring DESC LIMIT 10;

.print ''
.print '--- 3. Skill demand within Statistical Programming ---'
SELECT s.name, COUNT(*) AS jobs_requiring,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM jobs WHERE role_family='Statistical Programming'),1) AS pct_of_jobs
FROM jobs j
JOIN job_skills js ON js.job_id = j.job_id
JOIN skills s ON s.skill_id = js.skill_id
WHERE j.role_family = 'Statistical Programming'
GROUP BY s.skill_id ORDER BY jobs_requiring DESC;

.print ''
.print '--- 4. Average salary by experience band ---'
SELECT CASE WHEN min_experience <= 1 THEN '0-1 yrs'
            WHEN min_experience <= 4 THEN '2-4 yrs'
            ELSE '5+ yrs' END AS exp_band,
       COUNT(*) AS postings, ROUND(AVG(salary_lpa),1) AS avg_salary_lpa
FROM jobs GROUP BY exp_band ORDER BY MIN(min_experience);

.print ''
.print '--- 5. Hiring by industry and work mode ---'
SELECT c.industry, j.work_mode, COUNT(*) AS postings
FROM jobs j JOIN companies c ON c.company_id = j.company_id
GROUP BY c.industry, j.work_mode ORDER BY c.industry, postings DESC;

.print ''
.print '--- 6. Monthly posting trend ---'
SELECT strftime('%Y-%m', posted_date) AS month, COUNT(*) AS postings
FROM jobs GROUP BY month ORDER BY month;

.print ''
.print '--- 7. Skills that most often appear together with R (co-occurrence) ---'
SELECT s.name, COUNT(*) AS together_with_R
FROM job_skills r
JOIN skills rs ON rs.skill_id = r.skill_id AND rs.name = 'R'
JOIN job_skills o ON o.job_id = r.job_id AND o.skill_id <> r.skill_id
JOIN skills s ON s.skill_id = o.skill_id
GROUP BY s.skill_id ORDER BY together_with_R DESC LIMIT 5;

.print ''
.print '--- 8. Top-paying companies (min 8 postings) ---'
SELECT c.name, c.industry, COUNT(*) AS postings, ROUND(AVG(j.salary_lpa),1) AS avg_salary_lpa
FROM jobs j JOIN companies c ON c.company_id = j.company_id
GROUP BY c.company_id HAVING COUNT(*) >= 8
ORDER BY avg_salary_lpa DESC LIMIT 5;
