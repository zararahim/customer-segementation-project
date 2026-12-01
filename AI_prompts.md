# Appendix: AI Assistance and Prompting

Generative AI was used as a support tool during the development of this project. I used ChatGPT primarily to help troubleshoot R code, interpret statistical results, improve the organization of the analysis, and think through how to translate the statistical findings into defensible customer segments and marketing recommendations.

I did not treat the first AI response as automatically correct. When suggestions did not fit the project requirements, raised methodological concerns, or required additional evidence, I provided my actual R output and reprompted the model. I then verified the suggested approach using the project data and results produced in R.

## Example 1: Handling Missing Demographic Data

**Initial prompt:**

> A large portion of the demographic variables are missing. Should I use something like mean imputation so I can include demographics in the customer segmentation?

After checking the missing values, I found that demographic information was unavailable for a large portion of the 2,328 households. For example, household size was missing for 1,527 customers. The initial discussion considered possible ways to handle the missing values, but I was concerned that imputing such a large proportion of the demographic data could create artificial customer characteristics.

**Reprompt:**

> Based on the project instructions, do I actually need to impute these variables, or would it make more sense to build the main segmentation using the complete behavioral variables and explain why demographics were not used?

This led to the approach used in the final analysis. I retained the demographic variables in the customer-level dataset but did not use them as primary PCA or clustering inputs. The segmentation instead uses complete behavioral measures such as recency, frequency, spending, average basket size, product diversity, and category count. The missingness was documented as a limitation rather than filled with potentially misleading values.

## Example 2: Selecting the Number of Customer Clusters

**Initial prompt:**

> The silhouette method favors k = 2, but the elbow plot looks like around 3 or 4 clusters. How should I decide which number of clusters to use?

The diagnostics did not point to one unambiguous answer. A two-cluster solution had the strongest silhouette score, but it produced customer groups that were too broad to support the type of differentiated marketing strategy required by the project.

**Reprompt:**

> Can we compare k = 2 through k = 6 using the silhouette results, elbow plot, actual cluster sizes, stability across random seeds, and whether the groups create meaningfully different customer profiles instead of choosing k from only one plot?

I compared the candidate solutions using multiple criteria. I also examined cluster sizes and repeated the k-means procedure across different random seeds. The final k = 4 solution produced groups of 1,212, 144, 305, and 667 customers, and its within-cluster sum of squares was stable across the tested seeds. I also compared it with k = 5, which created additional smaller groups without enough additional business differentiation to justify the added complexity. This led me to select k = 4 as a balance between statistical diagnostics and business actionability.

## Example 3: Addressing Multicollinearity in the Retention Model

**Initial prompt:**

> My logistic regression predicts customer return pretty well, but frequency, monetary value, product diversity, and category count seem strongly related. How do I check whether multicollinearity is affecting the model?

I calculated variance inflation factors for the original behavioral predictors. Product diversity and category count had particularly high VIF values, approximately 38.8 and 30.3, confirming substantial multicollinearity.

**Reprompt:**

> Since I already used PCA for segmentation, can I build a second logistic regression using PC1, PC2, and PC3 and compare its held-out performance with the original model instead of automatically dropping correlated variables?

I fit both models using the same held-out evaluation framework. The original behavioral-variable model achieved a ROC-AUC of approximately 0.847, while the PCA model achieved approximately 0.845. However, the PCA model reduced the maximum VIF from approximately 38.8 to 1.6.

I then tested whether the customer segments added additional predictive information. The segment-only model achieved an AUC of 0.787, while the PCA-plus-segment model achieved 0.844. Because neither improved on the PCA-only model, I retained the PCA model as the final model. This allowed me to preserve nearly the same predictive performance while reducing the multicollinearity problem.

## Example 4: Turning Model Results Into a $1 Million Marketing Strategy

**Initial prompt:**

> How should I allocate the $1 million marketing budget across the four segments based on their value and predicted probability of returning?

An initial approach could have placed the most money on the customers with the highest predicted return probability. However, that did not make business sense because the VIP and High-Engagement Growth customers were already extremely likely to return even without additional marketing.

**Reprompt:**

> Instead of just ranking the segments by predicted return, can we consider segment size, historical spending, churn risk, growth opportunity, and whether the marketing is likely to create an incremental purchase? Also, what specific marketing actions would actually make sense for each group?

This changed the recommendation from a simple probability-based allocation to an incremental-opportunity strategy. Occasional Customers received the largest allocation because they represent more than half of the customer base and have meaningful retention but relatively low frequency and spending. High-Engagement Growth Customers received the second-largest allocation because they are already valuable but have room to develop toward VIP-level behavior. VIP customers received a smaller loyalty-focused allocation because their predicted return probability was already approximately 99.9%, while Lapsed Low-Engagement Customers received a smaller, low-cost win-back allocation because of their lower historical value and higher churn risk.

I also used AI-assisted research to identify examples of retail tactics such as personalized category offers, cross-category recommendations, loyalty recognition, and controlled win-back campaigns. These examples were used to support the type of marketing action proposed; the actual allocation amounts remained based on my project results and business judgment.

## Verification

AI suggestions were treated as starting points rather than final results. I verified the analysis by running the code in R, inspecting intermediate datasets and model outputs, comparing alternative methods, and checking the final results against the project requirements.

Examples of verification included checking missing-value counts before deciding not to impute demographics, reviewing PCA loadings before interpreting the components, comparing multiple values of k rather than relying on a single clustering diagnostic, testing cluster stability across random seeds, calculating VIF values before changing the logistic regression approach, comparing multiple models on the same held-out data, testing several probability cutoffs, examining calibration and segment-level performance, and checking unusual observations before deciding whether to remove them.

When an AI suggestion required additional evidence or did not fully address the project requirements, I revised the approach rather than automatically using the initial response.