-- ============================================================
-- NIMBUS CAPITAL — SME LENDING CREDIT RISK ANALYSIS (MySQL)
-- Author: Shubham Kumar
-- Run mysql_full_dump.sql first to create and populate the database.
-- ============================================================
 
USE nimbus_capital;

-- What does the overall loan portfolio look like — total loans, total exposure, average rate, and default rate?--

SELECT
	COUNT(*) AS total_loans,
    SUM(loan_amount_gbp) AS total_exposure_gbp,
    ROUND(AVG(loan_amount_gbp),2) AS avg_loan_amount_gbp,
    ROUND(AVG(interest_rate_pct),2) AS avg_interest_rate_pct,
    ROUND(100*SUM(CASE WHEN status = 'Defaulted' THEN 1 ELSE 0 END)/COUNT(*),2) AS porfolio_default_rate,    
    ROUND(100*SUM(CASE WHEN status = 'Active' THEN 1 ELSE 0 END)/COUNT(*),2) AS portfolio_active_rate
FROM loans;

-- Of all applications received, how many were approved, declined, or withdrawn?

SELECT
	decision,
    COUNT(*) AS no_applications,
    ROUND(100*COUNT(*)/(SELECT COUNT(*) FROM loan_applications),2) AS percent_of_total_applications 
FROM loan_applications
GROUP BY decision
ORDER BY no_applications DESC;

-- Of the declined applications, what were the main reasons for decline?

SELECT
    decline_reason,
    COUNT(*) AS no_declines,
    ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM loan_applications WHERE decision = 'Declined'), 2) AS percent_of_declines
FROM loan_applications
WHERE decision = 'Declined'
GROUP BY decline_reason
ORDER BY no_declines DESC;

-- Does our internal risk grade (A–E) actually rank-order default risk?

SELECT
	risk_grade,
    COUNT(*) AS no_loans,
    SUM(loan_amount_gbp) AS total_exposure_gbp,
	ROUND(AVG(interest_rate_pct),2) AS avg_interest_rate_pct,
    ROUND(100*SUM(CASE WHEN status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*),2) AS default_rate_percent
FROM loans
GROUP BY risk_grade
ORDER BY risk_grade;

-- Do borrowers with a higher debt-to-income (DTI) ratio default more often?

SELECT
	CASE
		WHEN la.dti_pct < 20 THEN '<20%'
        WHEN la.dti_pct BETWEEN 20 AND 34.99 THEN '20-34.99%'
        WHEN la.dti_pct BETWEEN 35 AND 49.99 THEN '35-49.99%'
        ELSE '50% +'
        END AS dti_band,
	COUNT(*) AS no_loans,
    ROUND(100*SUM(CASE WHEN ln.status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*),2) AS default_rate_percent
FROM loans AS ln
JOIN loan_applications AS la
on ln.application_id = la.application_id
GROUP BY dti_band
ORDER BY dti_band;

-- Do borrowers with a lower credit score default more often?

SELECT
	CASE
		WHEN la.credit_score < 580 THEN '<580'
        WHEN la.credit_score BETWEEN 580 AND 649 THEN '580-649'
        WHEN la.credit_score BETWEEN 650 AND 719 THEN '650-719'
        ELSE '720+'
        END credit_score_band,
	COUNT(*) AS no_loans,
    ROUND(100*SUM(CASE WHEN ln.status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*),2) AS default_rate_percent
FROM loan_applications la
JOIN loans ln 
ON la.application_id = ln.application_id
GROUP BY credit_score_band
ORDER BY credit_score_band; 

-- How has each quarterly batch ("vintage") of new loans performed over time?

SELECT
    ANY_VALUE(CONCAT(YEAR(origination_date), '-Q', QUARTER(origination_date))) AS vintage_quarter,
    COUNT(*) AS loans_originated,
    SUM(loan_amount_gbp) AS exposure_originated_gbp,
    ROUND(100 * SUM(CASE WHEN status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*), 2) AS default_rate_pct
FROM loans
GROUP BY YEAR(origination_date), QUARTER(origination_date)
ORDER BY YEAR(origination_date), QUARTER(origination_date);

-- Which sectors have the most exposure, and which sectors default most?

SELECT
	sector,
    COUNT(*) AS no_loans,
    SUM(loan_amount_gbp) AS exposure_gbp,
    ROUND(100*sum(loan_amount_gbp)/ (SELECT SUM(loan_amount_gbp) FROM loans),2) AS percent_total_exposure,
    ROUND(100*SUM(CASE WHEN status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*),2) AS default_rate_percent
FROM loans
GROUP BY sector
ORDER BY exposure_gbp DESC;

-- Which UK regions have the most exposure, and which regions default most?

SELECT
	c.region,
    COUNT(*) AS no_loans,
    SUM(ln.loan_amount_gbp) AS exposure_gbp,
    ROUND(100*sum(ln.loan_amount_gbp)/ (SELECT SUM(loan_amount_gbp) FROM loans),2) AS percent_total_exposure,
    ROUND(100*SUM(CASE WHEN status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*),2) AS default_rate_percent   
FROM loans ln
JOIN customers c
ON ln.customer_id = c.customer_id
GROUP BY c.region
ORDER BY exposure_gbp DESC;

-- Right now, what proportion of monthly payments are on time, late, or missed?

SELECT 
	CASE
		WHEN days_late IS NULL THEN 'Not yet due / pending'
        WHEN days_late = 0 THEN 'On Time'
        WHEN days_late BETWEEN 1 AND 30 THEN '1-30 days late'
		WHEN days_late BETWEEN 31 AND 60 THEN '31-60 days late'
        ELSE '60+ days late'
	END AS arrears_bucket,
    COUNT(*) AS no_installments,
    ROUND(SUM(due_amount_gbp),2) AS total_due_gbp
FROM repayments
GROUP BY arrears_bucket
ORDER BY no_installments DESC;

-- Which live loans should be flagged for proactive review, based on repeated late payments?

SELECT
	l.loan_id,
    l.risk_grade,
    l.sector,
    c.business_name,
    COUNT(*) AS late_payment_count
FROM repayments r
JOIN loans l
on r.loan_id = l.loan_id
JOIN customers c
ON l.customer_id = c.customer_id
WHERE r.status = 'Late'
GROUP BY l.loan_id
HAVING late_payment_count >= 2
ORDER BY late_payment_count DESC
LIMIT 20;

-- Would a simple 2-variable rule (credit score + DTI) perform nearly as well as the full risk-grading model?
-- How well do borrower risk tiers based on credit score and DTI predict actual loan defaults?

SELECT
	borrower_risk_tier,
    COUNT(*) AS no_loans,
    ROUND(100 * SUM(CASE WHEN status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*), 2) AS default_rate_percent
FROM (
	SELECT
		ln.*,
        la.credit_score,
        la.dti_pct,
		CASE
			WHEN la.credit_score >= 700 AND la.dti_pct < 30 THEN 'Low Risk'
            WHEN la.credit_score >= 620 AND la.dti_pct < 45 THEN 'Medium Risk'
            ELSE 'High Risk'
		END AS borrower_risk_tier
	FROM loans ln
    JOIN loan_applications la
	ON ln.application_id = la.application_id
) t
GROUP BY borrower_risk_tier
ORDER BY default_rate_percent;

-- Does legal structure (sole trader vs limited company vs partnership) affect default rate?

SELECT
	c.legal_structure,
    COUNT(*) AS no_loans,
    SUM(loan_amount_gbp) AS exposure_gbp,
    ROUND(100*SUM(CASE WHEN ln.status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*),2) AS default_percent    
FROM loans ln
JOIN customers c
ON c.customer_id = ln.customer_id
GROUP BY c.legal_structure
ORDER BY default_percent DESC;

-- Does how long a business has been trading affect default rate?

SELECT
	CASE
		WHEN c.years_trading < 2 THEN '< 2 years'
        WHEN c.years_trading BETWEEN 2 AND 4.99 THEN '2-5 years'
        WHEN c.years_trading BETWEEN 5 and 9.99 THEN '5-10 years'
        ELSE '10+ years'
	END AS trading_history_band,
    COUNT(*) AS no_loan,
    ROUND(100*SUM(CASE WHEN ln.status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*),2) AS default_percentage
FROM loans ln
JOIN customers c
ON ln.customer_id = c.customer_id
GROUP BY trading_history_band
ORDER BY default_percentage DESC;

-- What's the underlying trend in default rate, smoothed over the last 4 quarters?

WITH vintage AS (
    SELECT
        YEAR(origination_date)    AS yr,
        QUARTER(origination_date) AS qtr,
        ANY_VALUE(CONCAT(YEAR(origination_date), '-Q', QUARTER(origination_date))) AS vintage_quarter,
        COUNT(*) AS loans_originated,
        ROUND(100 * SUM(CASE WHEN status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*), 2) AS default_rate_pct
    FROM loans
    GROUP BY YEAR(origination_date), QUARTER(origination_date)
)
SELECT
    vintage_quarter,
    loans_originated,
    default_rate_pct,
    ROUND(AVG(default_rate_pct) OVER (
        ORDER BY yr, qtr
        ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
    ), 2) AS rolling_4q_avg_default_rate
FROM vintage
ORDER BY yr, qtr;


