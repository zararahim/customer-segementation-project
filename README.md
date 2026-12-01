# Customer Segmentation, Retention Modeling, and Marketing Allocation

## Project Overview

This project analyzes retail customer behavior to identify meaningful customer segments, predict future customer return, and recommend how to allocate a fixed $1 million marketing budget.

The analysis uses the `completejourney` R package. Customer behavior from January through September 2017 is used to construct household-level features, while October through December is used as a holdout period to determine whether customers return.

The project uses:

- Principal Component Analysis (PCA) to summarize correlated customer behaviors
- K-means clustering to identify customer groups
- Business segmentation to translate clusters into actionable customer segments
- Logistic regression to predict future customer return
- Segment profiles and predicted probabilities to develop a marketing budget recommendation

## Where to Start

For the complete analysis, [`report_proj3.qmd`](report_proj3.qmd) contains the source code, methodology, statistical analysis, visualizations, and conclusions.

The rendered version of the full report is available here:

[Read the full Customer Segmentation, Retention Modeling, and Marketing Allocation Report]([https://zararahim.github.io/customer-segmentation-project/report_proj3.html](https://zararahim.github.io/customer-segmentation-project/report_proj3.html))

The complete analysis code is also available in [`analysis.R`](analysis.R).

## Key Findings

The analysis identified four customer segments:

1. **Occasional Customers**
2. **VIP Loyal Customers**
3. **Lapsed Low-Engagement Customers**
4. **High-Engagement Growth Customers**

The first three principal components explain 96.88% of the variation in the behavioral variables. A four-cluster solution was selected based on clustering diagnostics, stability, cluster size, and business actionability.

The final PCA-based logistic regression achieved a held-out ROC-AUC of approximately 0.845 while reducing the multicollinearity present in the original behavioral variables.

The recommended $1 million marketing allocation is:

| Segment | Allocation |
|---|---:|
| Occasional Customers | $400,000 |
| High-Engagement Growth Customers | $350,000 |
| VIP Loyal Customers | $150,000 |
| Lapsed Low-Engagement Customers | $100,000 |
| **Total** | **$1,000,000** |

See `report_proj3.html` for the complete analysis, interpretation, and marketing strategy.

## Repository Structure

```text
Project3/
├── analysis.R
├── report_proj3.qmd
├── report_proj3.html
├── report-style.css
├── README.md
├── AI_prompts.md
└── Project3.Rproj
```

### Files

- `analysis.R` — complete data preparation and statistical analysis
- `report_proj3.qmd` — Quarto source for the final report
- `report_proj3.html` — rendered final report
- `report-style.css` — styling for the HTML report
- `README.md` — project overview and reproduction instructions
- `AI_ASSISTANCE.md` — examples of AI prompting, reprompting, and verification used during the project
- `Project3.Rproj` — RStudio project file

## Reproducing the Analysis

1. Clone or download this repository.
2. Open `Project3.Rproj` in RStudio.
3. Install the required packages if necessary:

```r
install.packages(c(
  "completejourney",
  "tidyverse",
  "tidymodels",
  "factoextra",
  "car"
))
```

4. Run `analysis.R` from top to bottom to reproduce the analysis.
5. Open `report_proj3.qmd` and click **Render** to reproduce `report_proj3.html`.

The datasets are loaded directly from the `completejourney` package, so no external data files are required.

## Git Structure

Git was used for version control throughout the project. The repository keeps the analysis code, Quarto source, rendered report, styling, and documentation together so that the project can be reproduced from a single repository.

The main analysis is contained in `analysis.R`, while `report_proj3.qmd` uses the results of the analysis to produce the final `report_proj3.html`. Supporting documentation is provided in `README.md` and `AI_ASSISTANCE.md`.

Changes to the analysis and report were tracked through Git commits as the project developed.
