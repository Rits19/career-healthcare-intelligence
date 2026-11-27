-- Phase 1: Job market database (synthetic data)
PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS job_skills;
DROP TABLE IF EXISTS jobs;
DROP TABLE IF EXISTS skills;
DROP TABLE IF EXISTS companies;

CREATE TABLE companies (
    company_id INTEGER PRIMARY KEY,
    name       TEXT NOT NULL UNIQUE,
    industry   TEXT NOT NULL CHECK (industry IN ('Pharma','CRO','Healthcare','Tech'))
);

CREATE TABLE jobs (
    job_id           INTEGER PRIMARY KEY,
    company_id       INTEGER NOT NULL REFERENCES companies(company_id),
    title            TEXT NOT NULL,
    role_family      TEXT NOT NULL,   -- e.g. Statistical Programming, Data Analytics
    city             TEXT NOT NULL,
    work_mode        TEXT NOT NULL CHECK (work_mode IN ('Onsite','Hybrid','Remote')),
    min_experience   INTEGER NOT NULL CHECK (min_experience >= 0),
    salary_lpa       REAL NOT NULL CHECK (salary_lpa > 0),  -- INR lakhs per annum
    posted_date      DATE NOT NULL,
    description      TEXT NOT NULL
);

CREATE TABLE skills (
    skill_id INTEGER PRIMARY KEY,
    name     TEXT NOT NULL UNIQUE,
    category TEXT NOT NULL   -- Programming, Statistics, Clinical, BI, AI
);

CREATE TABLE job_skills (
    job_id   INTEGER NOT NULL REFERENCES jobs(job_id),
    skill_id INTEGER NOT NULL REFERENCES skills(skill_id),
    PRIMARY KEY (job_id, skill_id)
);

CREATE INDEX idx_jobs_family ON jobs(role_family);
CREATE INDEX idx_jobs_posted ON jobs(posted_date);
