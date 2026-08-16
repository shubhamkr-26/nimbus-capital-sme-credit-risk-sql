# Nimbus Capital: SME Lending Credit Risk Analysis

**A SQL-based credit risk analysis of a simulated UK SME digital-lending portfolio, built to demonstrate the analytical methodology a commercial credit risk function applies to grade validation, affordability assessment, vintage performance, and concentration monitoring.**

Author: Shubham Kumar. Credit Risk Professional | MBA, Cranfield University
[LinkedIn](https://www.linkedin.com/in/onlyshubham/) · [krshubham.in@gmail.com](mailto:krshubham.in@gmail.com)

---

## 1. Overview

This project simulates the loan book of a UK SME digital lender ("Nimbus Capital") and applies the analytical questions a credit risk function routinely asks of its own portfolio: does the internal risk grading actually separate good borrowers from bad ones? Which affordability signals carry real predictive weight? Where is the book concentrated, and does that concentration line up with where the losses actually are?

The analysis is written entirely in SQL, run against MySQL, and grounded in a synthetic but realistically structured dataset, built so the underlying relationships (grade, sector, affordability, tenure) behave the way a real portfolio would, without using any real customer data.

**This is a demonstration of methodology, not a real portfolio, and not real findings about actual UK SME lending.** Section 8 sets out exactly where that distinction matters.

---

## 2. Business context

Nimbus Capital is a fictional UK fintech lender providing working capital, equipment finance and expansion loans to SMEs, typically £5,000 to £500,000, across sectors including retail, hospitality, construction, manufacturing and professional services. Loans are risk-graded A (lowest risk) to E (highest risk) at origination.

The dataset covers:

| Table | Rows | What it represents |
|---|---|---|
| `customers` | 650 | SME borrowers: sector, region, legal structure, turnover, trading history |
| `loan_applications` | 950 | Every application received, including declines and withdrawals |
| `loans` | 604 | Originated loans: amount, term, rate, risk grade, current status |
| `repayments` | 7,676 | Monthly installment-level repayment history |

---

## 3. Data Dictionary

### `customers`

| Column Name | Description | Data Type |
|---|---|---|
| customer_id | Unique identifier for the business | Integer |
| business_name | Name of the business | Text |
| legal_structure | Sole Trader, Limited Company, Partnership, or LLP | Text |
| sector | Industry the business operates in | Text |
| region | UK region the business is based in | Text |
| incorporation_date | Date the business was legally formed | Date |
| years_trading | Number of years the business has been operating | Decimal |
| annual_turnover_gbp | Annual revenue of the business, in GBP | Integer |
| employee_count | Number of people employed by the business | Integer |

### `loan_applications`

| Column Name | Description | Data Type |
|---|---|---|
| application_id | Unique identifier for the application | Integer |
| customer_id | Links to the business that applied (`customers.customer_id`) | Integer |
| application_date | Date the application was submitted | Date |
| requested_amount_gbp | Amount of funding requested, in GBP | Integer |
| loan_purpose | Stated reason for the loan | Text |
| credit_score | Credit score at the time of application | Integer |
| dti_pct | Debt-to-income ratio at the time of application | Decimal |
| decision | Approved, Declined, or Withdrawn | Text |
| decision_date | Date the decision was made | Date |
| decline_reason | Reason for decline, where applicable | Text |

### `loans`

| Column Name | Description | Data Type |
|---|---|---|
| loan_id | Unique identifier for the loan | Integer |
| application_id | Links to the originating application (`loan_applications.application_id`) | Integer |
| customer_id | Links to the business holding the loan (`customers.customer_id`) | Integer |
| loan_amount_gbp | Amount lent, in GBP | Integer |
| term_months | Loan term, in months | Integer |
| interest_rate_pct | Annual interest rate charged | Decimal |
| risk_grade | Internal risk rating, A (lowest risk) to E (highest risk) | Text |
| origination_date | Date the loan was issued | Date |
| maturity_date | Scheduled final repayment date | Date |
| sector | Industry of the borrowing business | Text |
| status | Active, Closed, Fully Repaid, or Defaulted | Text |

### `repayments`

| Column Name | Description | Data Type |
|---|---|---|
| repayment_id | Unique identifier for the installment | Integer |
| loan_id | Links to the associated loan (`loans.loan_id`) | Integer |
| installment_number | Sequence number of the installment within the loan term | Integer |
| due_date | Date the installment was due | Date |
| due_amount_gbp | Amount due for this installment, in GBP | Decimal |
| paid_date | Date the installment was actually paid | Date |
| paid_amount_gbp | Amount actually paid | Decimal |
| days_late | Number of days after the due date the payment was made | Integer |
| status | Paid, Late, Missed, or Pending | Text |

---

## 4. Objective: the credit risk questions this analysis answers

A credit risk function doesn't ask one question of a portfolio, it asks several, from different angles, and triangulates. This analysis is structured the same way, across 15 queries grouped into four areas:

- **Portfolio composition and performance**: overall exposure, default rate, approval funnel, decline reasons
- **Grade and affordability validation**: does the risk grade rank-order default risk; do DTI and credit score bands behave as expected
- **Concentration and trend**: sector, geography, vintage cohort, legal structure, trading history
- **Early warning and monitoring**: arrears distribution, repeat-late-payment flagging, rolling default rate trend, and a champion-vs-challenger test of a simplified 2-variable risk rule against the full grading model

The full list of questions, each paired with its SQL query, is in [`sql/analysis_queries.sql`](sql/analysis_queries.sql).

---

## 5. Methodology

- **Data**: synthetically generated, with default probability deliberately correlated to risk grade, sector and borrower tenure, so the dataset behaves consistently with real credit intuition, and the analysis produces genuine, explainable patterns rather than random noise
- **Analysis**: exclusively SQL. Aggregate functions, CASE-based bucketing, multi-table joins, correlated subqueries, and window functions (rolling averages)
- **Environment**: built and tested in MySQL
- **Validation approach**: each finding is checked against raw query output before being reported. See the `outputs/` folder for the actual result of every query, not just the summarised conclusions below

---

## 6. Key findings

**Risk grading rank-orders default risk cleanly**, the fundamental test of whether a grading model is doing its job:

| Grade | Loans | Default rate |
|---|---|---|
| A | 219 | 2.74% |
| B | 217 | 9.68% |
| C | 127 | 16.54% |
| D | 39 | 48.72% |
| E | 2 | 50.0%* |

*\*Grade E has an insufficient sample size to draw a reliable conclusion, flagged rather than relied upon. See Section 9.*

**Credit score is a sharper standalone predictor than DTI.** Default rate spans 4.28% (720+ score) to 30% (580 to 649) across credit score bands, a materially steeper gradient than DTI bands alone (4.88% to 18.88%). Affordability and bureau-based risk are capturing different things, and a model over-weighted toward one will miss signal the other carries.

**Sector concentration and sector loss rates don't move together.** Hospitality carries the highest default rate in the book (26.56%) while being only the third-largest sector by exposure, a reminder that concentration limits and default-rate monitoring need to be tracked as separate disciplines, not assumed to correlate.

**A simplified 2-variable rule (credit score plus DTI) reproduces most of the grading model's risk separation.** Low Risk tier defaults at 3.7%, High Risk at 19.72%. This is a legitimate champion-vs-challenger exercise: it suggests these two variables carry the majority of the predictive signal in this dataset, with the fuller grading model adding refinement rather than a fundamentally different risk view.

**Vintage performance shows cohort-to-cohort volatility without a single deteriorating trend.** Quarterly default rates range from 0% to 21%. In a live portfolio, this is exactly the kind of variance that prompts a follow-up question: genuine cohort risk, or small-sample noise? The rolling 4-quarter average (Query 15) is the tool used here to separate a real trend from quarter-to-quarter wobble.

---

## 7. Tools

- **SQL** (MySQL): the sole analytical tool used for this project
- **MySQL Workbench**: query execution and validation

---

## 8. Repository structure

```
nimbus-capital-sme-credit-risk-sql/
├── README.md                     : this file
├── sql/
│   └── analysis_queries.sql      : all 15 questions and their queries
├── data/
│   └── mysql_full_dump.sql       : MySQL schema and data (run this first)
├── exports/                      : CSV export of all four tables
└── outputs/                      : results of each query, presented visually
```

**To run it:** run `mysql -u root -p < data/mysql_full_dump.sql` to build the database, then run `sql/analysis_queries.sql` against it in MySQL Workbench or the MySQL command line.

---

## 9. Limitations and scope

Stating these clearly is part of doing the analysis properly, not a disclaimer bolted on afterward.

- **Synthetic data.** Every relationship in this dataset, grade predicting default, sector risk, tenure effects, was built into the data generation logic. The analysis correctly recovers those relationships, but that is a test of the *methodology*, not a real-world finding. Real portfolios are messier, more correlated, and harder to read cleanly.
- **Univariate, not multivariate.** Every threshold query here (DTI band, score band, sector, tenure) tests one variable in isolation. It cannot tell you whether DTI predicts default independently of credit score, or whether the two are simply correlated with each other. A production-grade equivalent would use logistic regression or a similar multivariate approach, with proper significance testing.
- **No sample-size gating.** Grade E's 50% default rate is based on 2 loans. It's reported transparently rather than hidden, but it should not be read as a reliable finding, this is exactly the kind of small-sample result a real credit risk report would flag or suppress rather than present at face value.
- **No macro overlay, no PD/LGD/EAD modelling, no backtesting over multiple economic cycles.** This analysis describes what happened in a single simulated static dataset; it does not forecast, stress-test, or estimate loss under changed conditions.

---

## 10. Skills demonstrated

| Area | Applied in |
|---|---|
| Credit grading validation | Q4 |
| Affordability threshold analysis | Q5, Q6 |
| Vintage and cohort analysis | Q7, Q15 |
| Portfolio concentration risk | Q8, Q9 |
| Early warning monitoring | Q10, Q11 |
| Champion-vs-challenger model testing | Q12 |
| SQL: joins, subqueries, CASE bucketing, window functions | Throughout |

---

## 11. About

I'm a Credit Risk Professional with a background in credit risk assessment, currently based in the UK. This project was built to pair hands-on underwriting judgement with structured, SQL-based portfolio analysis, the two disciplines I'd want to bring together in a data-literate credit risk role.

Happy to walk through any part of this analysis, including the queries, methodology choices, or the limitations above, in more depth.
