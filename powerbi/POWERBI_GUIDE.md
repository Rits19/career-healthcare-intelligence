# Building the Power BI report

This folder has three clean tables ready to load. The steps below are how I'd build the report from them. Power BI Desktop only runs on Windows. If you're on a Mac, you can use a Windows machine, a virtual machine, or Power BI in the browser (app.powerbi.com), which has fewer modelling options.

## The data

| File | What it is | Key columns |
|---|---|---|
| `jobs_flat.csv` | One row per job posting, company details already joined in | job_id, title, role_family, company, industry, city, work_mode, min_experience, experience_band, salary_lpa, posted_date |
| `job_skills_flat.csv` | One row per skill required by a job | job_id, skill, skill_category |
| `cv_matches.csv` | Match score of the sample CV against each job | job_id, match_pct, matched, missing |

All data is synthetic.

## Step 1: Load the data
1. Open Power BI Desktop and click **Get data → Text/CSV**.
2. Pick `jobs_flat.csv`, then click **Transform Data**.
3. In Power Query check the types: `salary_lpa` is Decimal number, `min_experience` is Whole number, `posted_date` is Date. Fix any that were guessed wrong.
4. Click **Close & Apply**.
5. Repeat for `job_skills_flat.csv` and `cv_matches.csv`.

## Step 2: Set up the model
1. Open **Model view** (the third icon on the left).
2. Check that these relationships exist, and create them by dragging if not:
   - `jobs_flat[job_id]` to `job_skills_flat[job_id]` (one to many, filter direction single, from jobs to skills)
   - `jobs_flat[job_id]` to `cv_matches[job_id]` (one to one)
3. Select the `experience_band` column, then in **Column tools** choose **Sort by column → experience_band_order**, so the bands show in the right order.

## Step 3: Create the measures
Right-click `jobs_flat` in the Data pane, choose **New measure**, and add these one at a time:

```DAX
Total Postings = COUNTROWS(jobs_flat)

Avg Salary (LPA) = AVERAGE(jobs_flat[salary_lpa])

Median Salary (LPA) = MEDIAN(jobs_flat[salary_lpa])

Companies Hiring = DISTINCTCOUNT(jobs_flat[company])

Skill Demand % =
DIVIDE(
    DISTINCTCOUNT(job_skills_flat[job_id]),
    [Total Postings]
)

Avg CV Match % = AVERAGE(cv_matches[match_pct])
```

`Skill Demand %` works because filters flow from `jobs_flat` down to `job_skills_flat` but not back up. So with a skill on the axis, `[Total Postings]` still counts all jobs in the current slicer selection, which is the right denominator.

## Step 4: Build four pages

**Page 1: Overview**
- Four **Card** visuals: Total Postings, Avg Salary (LPA), Median Salary (LPA), Companies Hiring
- **Clustered bar chart:** role_family on the axis, Total Postings as the value
- **Line chart:** posted_date (by month) on the axis, Total Postings as the value
- **Donut chart:** work_mode as the legend, Total Postings as the value

**Page 2: Salary**
- **Clustered bar chart:** role_family on the axis, Avg Salary (LPA) as the value
- **Scatter chart:** min_experience on X, salary_lpa on Y, role_family as the legend (turn off aggregation on the X and Y fields by choosing "Don't summarize")
- **Matrix or table:** company, Total Postings, Avg Salary (LPA)

**Page 3: Skills**
- **Bar chart:** skill from `job_skills_flat` on the axis, Skill Demand % as the value, sorted descending
- **Slicer** on skill_category

**Page 4: CV match**
- **Card:** Avg CV Match %
- **Bar chart:** role_family on the axis, Avg CV Match % as the value
- **Table:** title, company, city, match_pct, missing, sorted by match_pct descending, with a Top N filter of 10

## Step 5: Add slicers
On every page (or sync them across pages with **View → Sync slicers**), add slicers for **role_family**, **industry**, **work_mode** and **experience_band**.

## Step 6: Polish
- Give each page a clear title text box.
- Use one colour per role family everywhere.
- Add a small text box on every page: "Synthetic data, for portfolio use."
- Align and resize visuals using **Format → Align**.

## Step 7: Save and share your work
1. Save the file as `career_healthcare_dashboard.pbix`.
2. Take a screenshot of each page (Windows key + Shift + S) and save them in a `screenshots` folder.
3. Upload the screenshots and the `.pbix` file to this `powerbi/` folder on GitHub. Reference the screenshots in the main README so people can see the report without opening Power BI.

You don't need a paid account for any of this. Publishing to the Power BI web service needs a work or school account, so screenshots are the easiest way to show it.
