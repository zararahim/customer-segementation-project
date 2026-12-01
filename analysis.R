# PART 1: Setup and Time-Based Outcome
#--------------------------------------
# Load packages
library(completejourney)
library(tidyverse)
library(tidymodels)
library(factoextra)
library(car)

# Load the transaction, product, and demographic datasets
data(demographics)
data(transactions_sample)
data(products)

# Inspect the structure of each dataset before constructing features
glimpse(transactions_sample)
glimpse(demographics)
glimpse(products)

# Confirm that transaction data span the full 2017 calendar year
min(transactions_sample$transaction_timestamp)
max(transactions_sample$transaction_timestamp)

# Convert the timestamp to a date for the time-based split
transactions <- transactions_sample %>%
  mutate(transaction_date = as.Date(transaction_timestamp))

# Use Jan 1 - Sept 30 as the observation/feature period.
# Only information available during this period will be used
# to describe customers and predict future return behavior.
feature_transactions <- transactions %>%
  filter(transaction_date <= as.Date("2017-09-30"))

# Use Oct 1 - Dec 31 as the holdout period.
# Purchases during this period are used only to determine
# whether a customer returned.
holdout_transactions <- transactions %>%
  filter(transaction_date >= as.Date("2017-10-01"))

# Define retained = 1 if a household purchased at least once
# during the holdout period and retained = 0 otherwise.
retention <- transactions %>%
  distinct(household_id) %>%
  left_join(
    holdout_transactions %>%
      distinct(household_id) %>%
      mutate(retained = 1),
    by = "household_id"
  ) %>%
  mutate(retained = replace_na(retained, 0))

count(retention, retained)


# PART 2: Build Customer-level Dataset
#--------------------------------------

# Aggregate transaction-level data to one row per household.
# These behavioral features summarize customer activity during
# the Jan-Sept observation period only.

customer_features <- feature_transactions %>%
  group_by(household_id) %>%
  summarise(
    
    # Days since the household's most recent purchase.
    # Lower recency means the customer purchased more recently.
    recency = as.numeric(
      as.Date("2017-09-30") - max(transaction_date)
    ),
    
    # Number of distinct shopping trips rather than product rows
    frequency = n_distinct(basket_id),
    
    # Total spending during the observation period
    monetary = sum(sales_value, na.rm = TRUE),
    
    # Average spending per shopping trip
    avg_basket = monetary / frequency,
    
    # Breadth of product engagement
    product_diversity = n_distinct(product_id),
    .groups = "drop"
  )

# Inspect results
glimpse(customer_features)

# View first few customers
head(customer_features)

# Product category is stored in the products table, so join
# product information to calculate category breadth.
feature_with_products <- feature_transactions %>%
  left_join(
    products %>%
      select(product_id, department, brand, product_category),
    by = "product_id"
  )

# Calculate number of product categories per household
category_features <- feature_with_products %>%
  group_by(household_id) %>%
  summarise(
    category_count = n_distinct(product_category, na.rm = TRUE),
    .groups = "drop"
  )

# Combine behavioral features, category information,
# demographics, and the future retention outcome
customer_data <- customer_features %>%
  left_join(category_features, by = "household_id") %>%
  left_join(demographics, by = "household_id") %>%
  left_join(retention, by = "household_id")

# Inspect final customer-level dataset
glimpse(customer_data)
head(customer_data)

# Examine missing values before modeling.
# Demographic information is available for only a subset of
# households, while the behavioral variables are complete.
customer_data %>%
  summarise(across(everything(), ~ sum(is.na(.)))) %>%
  pivot_longer(
    everything(),
    names_to = "variable",
    values_to = "missing"
    
  )

# Investigate unusual zero-value customer records
customer_data %>%
  filter(
    monetary <= 0 |
      category_count == 0
  ) %>%
  select(
    household_id,
    monetary,
    frequency,
    product_diversity,
    category_count
  )

# Demographic information is missing for approximately two-thirds of households.
# Therefore, demographics are not mean-imputed; PCA and clustering use the
# complete behavioral variables, while demographics are retained for supplementary profiling.


# PART 3: PCA - Summarize Customer Behavior
#-------------------------------------------

# PCA is performed on the six complete behavioral variables.
# Variables are standardized because they use different units
# (days, dollars, transaction counts, product counts, etc.).
pca_data <- customer_data %>%
  select(
    recency,
    frequency,
    monetary,
    avg_basket,
    product_diversity,
    category_count
  )

# Examine the variables
summary(pca_data)

# Run PCA using standardized variables
pca_model <- prcomp(
  pca_data,
  center = TRUE,
  scale. = TRUE
)

# View explained variance
summary(pca_model)

# View PCA loadings
pca_model$rotation

# PCA interpretation:
# PC1 explains 67.73% of variance and loads strongly on frequency, monetary value, product diversity, and category count.
# PC2 explains 16.76% of variance and is dominated by avg_basket, so it represents avg basket size.
# PC3 explains 12.40% of variance and is dominated by recency, so it represents purchase recency.
# Together PC1-PC3 explain 96.88% of total variance, so these three components are kept for clustering.


# Scree plot of explained variance
fviz_eig(
  pca_model,
  addlabels = TRUE
)

# PCA variable plot
fviz_pca_var(
  pca_model,
  col.var = "contrib",
  repel = TRUE
)

# PART 4: K-Means Clustering and Selection of K
#-----------------------------------------------
  
# Use PC1-PC3 for clustering because together they explain 96.88% of the
# variation in the original behavioral variables.
  
  
# Extract first 3 PCA scores for clustering
pca_scores <- as.data.frame(pca_model$x[, 1:3])

# Check the PCA scores
head(pca_scores) 

# Elbow method for choosing number of clusters
set.seed(123)

fviz_nbclust(
  pca_scores,
  kmeans,
  method = "wss",
  k.max = 6
)

# Silhouette method for choosing number of clusters
set.seed(123)

fviz_nbclust(
  pca_scores,
  kmeans,
  method = "silhouette",
  k.max = 6
)

# Compare cluster sizes for k = 2 through k = 6
set.seed(123)

for (k in 2:6) {
  
  km <- kmeans(
    pca_scores,
    centers = k,
    nstart = 25
  )
  
  cat("\nK =", k, "\n")
  print(table(km$cluster))
}

# Compare total within-cluster variation across random seeds
for (k in 2:6) {
  
  results <- numeric(10)
  
  for (s in 1:10) {
    set.seed(s)
    
    km <- kmeans(
      pca_scores,
      centers = k,
      nstart = 25
    )
    
    results[s] <- km$tot.withinss
  }
  
  cat(
    "\nK =", k,
    "| Mean WSS =", round(mean(results), 2),
    "| SD =", round(sd(results), 2),
    "\n"
  )
}

# Final k-means model using k = 4
# Selected k = 4 based on the elbow and silhouette diagnostics, stability,
# cluster sizes, and the business actionability of the resulting groups.
set.seed(123)

kmeans_final <- kmeans(
  pca_scores,
  centers = 4,
  nstart = 25
)


# PART 5: From Clusters to Business Segments
#--------------------------------------------
  
# Add the final k=4 cluster membership to each household
# Cluster #'s are arbitrary mathematical labels, so the clusters must be profiled before assigning business meaning.

# Add cluster membership to customer data
customer_data$cluster <- factor(kmeans_final$cluster)

# Check cluster sizes
table(customer_data$cluster)

# The final clusters are interpreted using original behavior variables

cluster_profile <- customer_data %>%
  group_by(cluster) %>%
  summarise(
    customers = n(),
    percent = n() / nrow(customer_data) * 100,
    mean_recency = mean(recency),
    mean_frequency = mean(frequency),
    mean_monetary = mean(monetary),
    mean_avg_basket = mean(avg_basket),
    mean_product_diversity = mean(product_diversity),
    mean_category_count = mean(category_count),
    return_rate = mean(retained) * 100
  )

print(cluster_profile, width = Inf)

# Add PCA scores to customer data
customer_data <- customer_data %>%
  mutate(
    PC1 = pca_scores$PC1,
    PC2 = pca_scores$PC2,
    PC3 = pca_scores$PC3
  )

# Mean PCA scores by cluster
pca_cluster_profile <- customer_data %>%
  group_by(cluster) %>%
  summarise(
    mean_PC1 = mean(PC1),
    mean_PC2 = mean(PC2),
    mean_PC3 = mean(PC3)
  )

print(pca_cluster_profile, width = Inf)

# Visualize the final k-means clusters
fviz_cluster(
  kmeans_final,
  data = pca_scores,
  geom = "point",
  ellipse.type = "convex",
  stand = FALSE
)



# Create business segment labels
customer_data <- customer_data %>%
  mutate(
    segment = case_when(
      # Largest group with moderate recency, but low spending & product breadth
      cluster == "1" ~ "Occasional Customers",
      
      # Most recent, frequent, and highest-spending customers with the broadest product engagement
      cluster == "2" ~ "VIP Loyal Customers",
      
      # Highest recency, lowest frequency, and spending
      cluster == "3" ~ "Lapsed Low-Engagement Customers",
      
      # Recent, frequent, relatively high-value customers who fall below extreme VIP level, may have additional growth potential
      cluster == "4" ~ "High-Engagement Growth Customers"
    )
  )

# Final segmentation summary
segment_summary <- customer_data %>%
  group_by(cluster, segment) %>%
  summarise(
    customers = n(),
    percent = n() / nrow(customer_data) * 100,
    mean_recency = mean(recency),
    mean_frequency = mean(frequency),
    mean_monetary = mean(monetary),
    mean_avg_basket = mean(avg_basket),
    mean_product_diversity = mean(product_diversity),
    mean_category_count = mean(category_count),
    return_rate = mean(retained) * 100,
    .groups = "drop"
  )

print(segment_summary, width = Inf)

# Supplementary demographic profiling
# Household size was suggested as a possible customer feature, but demographic coverage is incomplete and differs substantially across segments.

# Check household size categories
levels(customer_data$household_size)

# Check demographic availability by segment
customer_data %>%
  group_by(segment) %>%
  summarise(
    total_customers = n(),
    customers_with_household_size = sum(!is.na(household_size)),
    percent_with_household_size =
      mean(!is.na(household_size)) * 100
  )

# PART 6: Logistic Regression --> Predict Future Return
#-----------------------------------------------------

# Create modeling dataset
model_data_final <- customer_data %>%
  select(
    household_id,
    retained,
    segment,
    recency,
    frequency,
    monetary,
    avg_basket,
    product_diversity,
    category_count
  ) %>%
  mutate(
    retained = factor(
      retained,
      levels = c(0, 1),
      labels = c("No", "Yes")
    )
  )

# Create one stratified 75/25 train/test split so the retained/non-retained
# proportions remain similar in both sets.

set.seed(123)

final_split <- initial_split(
  model_data_final,
  prop = 0.75,
  strata = retained
)

train_final <- training(final_split)
test_final <- testing(final_split)

# Check split
nrow(train_final)
nrow(test_final)

prop.table(table(train_final$retained))
prop.table(table(test_final$retained))

# Baseline logistic regression using original variables
baseline_model <- glm(
  retained ~ recency + frequency + monetary +
    avg_basket + product_diversity + category_count,
  data = train_final,
  family = binomial
)

summary(baseline_model)

# Odds ratios for interpretation
broom::tidy(
  baseline_model,
  exponentiate = TRUE,
  conf.int = TRUE
)

# Check multicollinearity among the original predictors
vif(baseline_model)


# PCA-based logistic regression
# Re-estimate PCA using training data only to avoid test-set leakage.
# Variables used for PCA
behavior_vars <- c(
  "recency",
  "frequency",
  "monetary",
  "avg_basket",
  "product_diversity",
  "category_count"
)

# Fit PCA using TRAINING DATA ONLY
pca_train_model <- prcomp(
  train_final %>% select(all_of(behavior_vars)),
  center = TRUE,
  scale. = TRUE
)

# Examine PCA
summary(pca_train_model)
pca_train_model$rotation

# PCA scores for training data
train_pca_scores <- predict(
  pca_train_model,
  newdata = train_final %>% select(all_of(behavior_vars))
)

# PCA scores for test data
test_pca_scores <- predict(
  pca_train_model,
  newdata = test_final %>% select(all_of(behavior_vars))
)

train_pca <- train_final %>%
  mutate(
    PC1 = train_pca_scores[, "PC1"],
    PC2 = train_pca_scores[, "PC2"],
    PC3 = train_pca_scores[, "PC3"]
  )

test_pca <- test_final %>%
  mutate(
    PC1 = test_pca_scores[, "PC1"],
    PC2 = test_pca_scores[, "PC2"],
    PC3 = test_pca_scores[, "PC3"]
  )

# PCA-based logistic regression
pca_model_final <- glm(
  retained ~ PC1 + PC2 + PC3,
  data = train_pca,
  family = binomial
)

# Compare models that include customer segment
train_pca$segment <- factor(train_pca$segment)
test_pca$segment <- factor(
  test_pca$segment,
  levels = levels(train_pca$segment)
)

# Segment-only logistic regression
segment_model <- glm(
  retained ~ segment,
  data = train_pca,
  family = binomial
)

# PCA + segment logistic regression
pca_segment_model <- glm(
  retained ~ PC1 + PC2 + PC3 + segment,
  data = train_pca,
  family = binomial
)

# Compare held-out ROC-AUC
segment_predictions <- test_pca %>%
  mutate(
    pred_prob = predict(
      segment_model,
      newdata = test_pca,
      type = "response"
    )
  )

pca_segment_predictions <- test_pca %>%
  mutate(
    pred_prob = predict(
      pca_segment_model,
      newdata = test_pca,
      type = "response"
    )
  )

roc_auc(
  segment_predictions,
  truth = retained,
  pred_prob,
  event_level = "second"
)

roc_auc(
  pca_segment_predictions,
  truth = retained,
  pred_prob,
  event_level = "second"
)

summary(pca_model_final)

# Check multicollinearity
vif(pca_model_final)

# Baseline model predictions
baseline_predictions <- test_final %>%
  mutate(
    pred_prob = predict(
      baseline_model,
      newdata = test_final,
      type = "response"
    )
  )

# PCA model predictions
pca_predictions_final <- test_pca %>%
  mutate(
    pred_prob = predict(
      pca_model_final,
      newdata = test_pca,
      type = "response"
    )
  )

# Baseline AUC
roc_auc(
  baseline_predictions,
  truth = retained,
  pred_prob,
  event_level = "second"
)

# PCA model AUC
roc_auc(
  pca_predictions_final,
  truth = retained,
  pred_prob,
  event_level = "second"
)

# Compare probability cutoffs for the final PCA model.
# A 0.70 cutoff is selected to improve specificity while retaining high sensitivity.
cutoffs <- c(0.50, 0.60, 0.70, 0.75, 0.80, 0.85)

pca_cutoff_results <- map_dfr(cutoffs, function(cutoff) {
  
  temp <- pca_predictions_final %>%
    mutate(
      pred_class = factor(
        if_else(pred_prob >= cutoff, "Yes", "No"),
        levels = c("No", "Yes")
      )
    )
  
  tibble(
    cutoff = cutoff,
    accuracy = accuracy(
      temp, retained, pred_class
    )$.estimate,
    sensitivity = sens(
      temp, retained, pred_class,
      event_level = "second"
    )$.estimate,
    specificity = spec(
      temp, retained, pred_class,
      event_level = "second"
    )$.estimate,
    precision = ppv(
      temp, retained, pred_class,
      event_level = "second"
    )$.estimate
  )
})

pca_cutoff_results

# Create calibration data to compare predicted probabilities with observed return rates.
calibration_data <- pca_predictions_final %>%
  mutate(
    prob_group = ntile(pred_prob, 10),
    actual = if_else(retained == "Yes", 1, 0)
  ) %>%
  group_by(prob_group) %>%
  summarise(
    mean_predicted = mean(pred_prob),
    actual_return_rate = mean(actual),
    customers = n(),
    .groups = "drop"
  )

calibration_data

# Calibration plot
ggplot(
  calibration_data,
  aes(x = mean_predicted, y = actual_return_rate)
) +
  geom_point(size = 3) +
  geom_line() +
  geom_abline(
    intercept = 0,
    slope = 1,
    linetype = "dashed"
  ) +
  labs(
    title = "Calibration of PCA Logistic Regression Model",
    x = "Mean Predicted Probability",
    y = "Observed Return Rate"
  ) +
  theme_minimal()

# Final classification using selected 0.70 cutoff
pca_predictions_final <- pca_predictions_final %>%
  mutate(
    pred_class = factor(
      if_else(pred_prob >= 0.70, "Yes", "No"),
      levels = c("No", "Yes")
    )
  )

# Final confusion matrix and overall classification metrics
conf_mat(
  pca_predictions_final,
  truth = retained,
  estimate = pred_class
)

accuracy(
  pca_predictions_final,
  truth = retained,
  estimate = pred_class
)

sens(
  pca_predictions_final,
  truth = retained,
  estimate = pred_class,
  event_level = "second"
)

spec(
  pca_predictions_final,
  truth = retained,
  estimate = pred_class,
  event_level = "second"
)

ppv(
  pca_predictions_final,
  truth = retained,
  estimate = pred_class,
  event_level = "second"
)

# Evaluate model performance separately by customer segment.
segment_performance <- pca_predictions_final %>%
  group_by(segment) %>%
  summarise(
    customers = n(),
    actual_return_rate = mean(retained == "Yes"),
    mean_predicted_probability = mean(pred_prob),
    
    accuracy = mean(pred_class == retained),
    
    sensitivity = sum(
      pred_class == "Yes" & retained == "Yes"
    ) / sum(retained == "Yes"),
    
    specificity = sum(
      pred_class == "No" & retained == "No"
    ) / sum(retained == "No"),
    
    .groups = "drop"
  )

print(segment_performance, width = Inf)

# ROC-AUC within each segment
segment_auc <- pca_predictions_final %>%
  group_by(segment) %>%
  roc_auc(
    truth = retained,
    pred_prob,
    event_level = "second"
  )

segment_auc

# PART 7: $1,000,000 Marketing Budget Allocation

# Generate predicted return probabilities for all customers using
# the final PCA logistic model.
all_behavior_data <- customer_data %>%
  select(all_of(behavior_vars))

all_pca_scores <- predict(
  pca_train_model,
  newdata = all_behavior_data
)

customer_budget_data <- customer_data %>%
  mutate(
    PC1_model = all_pca_scores[, "PC1"],
    PC2_model = all_pca_scores[, "PC2"],
    PC3_model = all_pca_scores[, "PC3"],
    predicted_return = predict(
      pca_model_final,
      newdata = tibble(
        PC1 = PC1_model,
        PC2 = PC2_model,
        PC3 = PC3_model
      ),
      type = "response"
    )
  )


# Summarize predicted return probability and customer value
# for each business segment.


budget_profile <- customer_budget_data %>%
  group_by(segment) %>%
  summarise(
    customers = n(),
    predicted_return_rate = mean(predicted_return),
    mean_monetary = mean(monetary),
    mean_frequency = mean(frequency),
    mean_recency = mean(recency),
    .groups = "drop"
  )

print(budget_profile, width = Inf)

# Create the final $1,000,000 marketing allocation
budget_allocation <- budget_profile %>%
  mutate(
    marketing_action = case_when(
      segment == "VIP Loyal Customers" ~
        "Loyalty rewards, recognition, and exclusive offers",
      
      segment == "High-Engagement Growth Customers" ~
        "Targeted cross-selling and personalized growth offers",
      
      segment == "Occasional Customers" ~
        "Targeted reminders, personalized offers, and frequency-building campaigns",
      
      segment == "Lapsed Low-Engagement Customers" ~
        "Low-cost win-back and automated re-engagement campaigns"
    ),
    
    allocation = case_when(
      segment == "VIP Loyal Customers" ~ 150000,
      segment == "High-Engagement Growth Customers" ~ 350000,
      segment == "Occasional Customers" ~ 400000,
      segment == "Lapsed Low-Engagement Customers" ~ 100000
    ),
    
    percent_budget = allocation / 1000000 * 100
  )

print(budget_allocation, width = Inf)

# Verify that the complete budget is allocated
sum(budget_allocation$allocation)
sum(budget_allocation$percent_budget) 

# Additional budget context
budget_allocation <- budget_allocation %>%
  mutate(
    budget_per_customer = allocation / customers,
    expected_nonreturners =
      customers * (1 - predicted_return_rate)
  )

print(budget_allocation, width = Inf)

# Total historical spending in the observation period
sum(customer_data$monetary)