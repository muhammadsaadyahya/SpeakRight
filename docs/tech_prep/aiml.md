# Technical prep: AI / ML

_Generated from `backend/app/learn/tech/aiml/` (edit the JSON, then re-run `scripts/tech_bank_md.py`)._

Source: Drafted for SpeakRight (owner review pending): classic machine learning, deep learning and MLOps, interview depth.

12 topics, 143 questions. Each question: depth, type, and the points a good answer covers (the judge's checklist).

## Contents

- **1. ML foundations**: ML-1 Machine learning basics, ML-2 Overfitting, bias-variance and regularisation, ML-3 Linear and logistic regression
- **2. Models and evaluation**: ML-4 Decision trees and ensembles, ML-5 Model evaluation metrics, ML-6 Data preparation and feature engineering, ML-7 Unsupervised learning: clustering and PCA
- **3. Deep learning**: ML-8 Neural network fundamentals, ML-9 CNNs and computer vision, ML-10 Sequence models, attention and transformers
- **4. ML in production**: ML-11 MLOps: deploying and monitoring models, ML-12 Responsible AI: bias, fairness and explainability

---

## 1. ML foundations

### ML-1 · Machine learning basics

_Supervised, unsupervised, reinforcement learning; features and labels; train/validation/test; the ML workflow_  
File: `ml_basics.json`

**Key points**

- ML learns patterns from data instead of hand-written rules.
- Supervised: labelled examples (classification, regression). Unsupervised: no labels (clustering, dimensionality reduction). Reinforcement: an agent learns from rewards.
- Split data into train (fit), validation (tune), test (final, untouched) sets; never leak test data into training.
- Workflow: define the problem and metric -> collect/clean data -> features -> baseline -> train -> evaluate -> deploy -> monitor.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is machine learning, and how is it different from traditional programming? | learns rules from data; traditional: humans write rules; ML: data + answers -> model; useful when rules are too complex to write |
| 2 | Fundamentals | Theory | Explain supervised, unsupervised and reinforcement learning with one example each. | supervised: labelled data, e.g. spam detection; unsupervised: find structure, e.g. customer segments; reinforcement: learn from rewards, e.g. game playing; different data needs |
| 3 | Fundamentals | Daily life | Give a daily-life example of supervised learning. | a child learning fruit names from a parent pointing and naming; examples with correct labels; later recognises new fruits; mistakes are corrected (loss) |
| 4 | Fundamentals | Theory | Why split data into training, validation and test sets? | train: fit the model; validation: tune hyperparameters and choose models; test: final unbiased estimate; prevents fooling yourself |
| 5 | Intermediate | Theory | What is data leakage? Give an example. | information from outside training (or the future) leaks into features; e.g. scaling with statistics from the whole dataset including test; or a feature that's only known after the outcome; results look great but fail in production |
| 6 | Intermediate | Theory | Classification vs regression: what's the difference? | classification predicts a category; regression predicts a number; different losses and metrics; e.g. spam/not spam vs house price |
| 7 | Intermediate | Scenario | You need to predict which customers will cancel their subscription. Walk through the ML workflow. | define churn and the metric (recall/precision); gather features: usage, payments, support tickets; baseline (logistic regression), then better models; evaluate, deploy, monitor and retrain |
| 8 | Intermediate | Theory | Why should you always start with a simple baseline? | sets a reference score; tells if complex models are worth it; fast to build and debug; sometimes good enough |
| 9 | Intermediate | Theory | What is cross-validation, and when do you use it? | split data into k folds, train k times holding out each fold; average the scores; better estimate with small data; costs k times the training |
| 10 | Advanced | Scenario | Your model is 99% accurate at detecting fraud, but useless. How is that possible? | fraud is rare (e.g. 1%); predicting 'not fraud' always gives 99% accuracy; use precision, recall, PR-AUC; handle imbalance: resampling, class weights, thresholds |
| 11 | Advanced | Theory | When should you NOT use machine learning? | simple rules work; no or too little data; errors are unacceptable and unexplainable; cost of building and maintaining is higher than the benefit |
| 12 | Advanced | Theory | What is the difference between a parameter and a hyperparameter? | parameters are learned from data (weights); hyperparameters are set before training (learning rate, depth); tuned on validation data; grid/random/Bayesian search |

### ML-2 · Overfitting, bias-variance and regularisation

_Underfitting vs overfitting, bias-variance trade-off, L1/L2 regularisation, dropout, early stopping, more data_  
File: `ml_bias_variance.json`

**Key points**

- Underfitting: model too simple, high error on train and test (high bias). Overfitting: memorises training data, low train error but high test error (high variance).
- Bias-variance trade-off: more complex models reduce bias but increase variance.
- Fixes for overfitting: more data, simpler model, regularisation (L1 lasso -> sparse weights, L2 ridge -> small weights), dropout, early stopping, data augmentation.
- Learning curves (train vs validation error over data size/epochs) diagnose which problem you have.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is overfitting, and how do you detect it? | model memorises training data including noise; great training score, poor validation/test score; gap between train and validation curves; fails on new data |
| 2 | Fundamentals | Theory | What is underfitting? | model too simple to capture the pattern; poor on both training and test; high bias; fix with a richer model or better features |
| 3 | Fundamentals | Daily life | Explain overfitting with a daily-life example. | a student who memorises past papers word for word; scores full marks on those papers; fails when questions are worded differently; understanding generalises, memorising doesn't |
| 4 | Fundamentals | Theory | Name ways to reduce overfitting. | more training data; simpler model or fewer features; regularisation (L1/L2), dropout; early stopping, cross-validation, augmentation |
| 5 | Intermediate | Theory | Explain the bias-variance trade-off. | bias: error from wrong assumptions (too simple); variance: error from sensitivity to training data (too complex); reducing one usually increases the other; aim for the sweet spot with lowest total error |
| 6 | Intermediate | Theory | What is the difference between L1 and L2 regularisation? | both add a penalty on weights to the loss; L1 (lasso): absolute values, pushes some weights to zero (feature selection); L2 (ridge): squares, shrinks all weights smoothly; strength set by lambda |
| 7 | Intermediate | Theory | What is early stopping? | monitor validation loss during training; stop when it stops improving; keep the best checkpoint; cheap regularisation |
| 8 | Intermediate | Scenario | Training accuracy 98%, validation 70%. What do you try, in order? | confirm no leakage or split issues; regularise / simplify the model; get more data or augment; tune hyperparameters with cross-validation |
| 9 | Intermediate | Theory | How do learning curves help diagnose a model? | plot train and validation error vs data size or epochs; both high and close: underfitting; large gap: overfitting; more data helps only when there's a gap |
| 10 | Advanced | Theory | How does dropout work, and why does it reduce overfitting? | randomly turns off neurons during training; network can't rely on single neurons; acts like averaging many smaller networks; disabled at inference |
| 11 | Advanced | Scenario | Your model works on last year's data but degrades on new data. Is this overfitting? | could be distribution/data drift, not overfitting; the world changed (seasonality, user behaviour); monitor input distributions; retrain on recent data, time-based validation |
| 12 | Advanced | Theory | Why can't you just keep increasing model size to fix everything? | more variance and overfitting with limited data; more compute and latency; harder to deploy; deep learning's 'double descent' is the exception with huge data and regularisation |

### ML-3 · Linear and logistic regression

_Linear regression, loss (MSE), gradient descent, logistic regression and the sigmoid, decision threshold, interpretability_  
File: `ml_regression_classification.json`

**Key points**

- Linear regression fits y = w x + b by minimising mean squared error; assumes a roughly linear relationship.
- Gradient descent: repeatedly move weights opposite to the gradient of the loss; learning rate controls step size.
- Logistic regression is for classification: a linear score passed through the sigmoid gives a probability; trained with log loss (cross-entropy).
- A threshold (often 0.5) turns probabilities into classes; move it to trade precision for recall.
- Both are fast, interpretable baselines; scale features and watch for multicollinearity and outliers.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What does linear regression do? | fits a straight line (or plane) to predict a number; minimises squared errors; weights show each feature's effect; assumes a linear relationship |
| 2 | Fundamentals | Theory | What is gradient descent? | optimisation that minimises a loss; compute the gradient (slope); step opposite to it; repeat until it converges |
| 3 | Fundamentals | Daily life | Explain gradient descent with a daily-life example. | walking down a foggy hill to the lowest point; feel the slope under your feet; take a step downhill; step size = learning rate: too big you overshoot, too small takes forever |
| 4 | Fundamentals | Theory | Why is it called logistic 'regression' if it's used for classification? | it regresses a linear score; sigmoid squashes it into a probability between 0 and 1; threshold gives the class; trained with log loss |
| 5 | Intermediate | Theory | What happens if the learning rate is too high or too low? | too high: overshoots, may diverge; too low: very slow, may get stuck; use schedules or adaptive optimisers; plot the loss to check |
| 6 | Intermediate | Theory | Why use log loss (cross-entropy) instead of MSE for logistic regression? | MSE with sigmoid gives a non-convex, slow loss; log loss is convex for logistic regression; punishes confident wrong predictions strongly; matches probability modelling |
| 7 | Intermediate | Scenario | A medical test model: should the threshold stay at 0.5? Explain. | missing a disease (false negative) is costly; lower the threshold to raise recall; more false positives, followed by a second test; choose the threshold from the cost of errors |
| 8 | Intermediate | Theory | Why should features be scaled for gradient descent? | features on different scales make the loss surface stretched; gradient descent zigzags and converges slowly; standardise to mean 0, std 1; also matters for regularisation fairness |
| 9 | Intermediate | Scenario | House price prediction: what features and pitfalls would you consider? | size, location, rooms, age; outliers (mansions) distort MSE; non-linear effects: transform or use trees; log-transform skewed prices |
| 10 | Advanced | Theory | What is multicollinearity, and why is it a problem? | features strongly correlated with each other; weights become unstable and hard to interpret; predictions may still be fine; fix: remove features, regularise (ridge), PCA |
| 11 | Advanced | Theory | Batch vs stochastic vs mini-batch gradient descent? | batch: whole dataset per step, stable but slow; stochastic: one example, noisy but fast; mini-batch: small batches, the standard; noise can help escape bad regions |
| 12 | Advanced | Theory | How would you use logistic regression for more than two classes? | one-vs-rest: one classifier per class; or softmax (multinomial) regression; softmax gives probabilities summing to 1; cross-entropy loss |

---

## 2. Models and evaluation

### ML-4 · Decision trees and ensembles

_Decision trees, splitting (Gini/entropy), random forests (bagging), gradient boosting (XGBoost/LightGBM), feature importance_  
File: `ml_trees_ensembles.json`

**Key points**

- A decision tree splits data with if/else questions on features, choosing splits that make groups purer (Gini impurity or entropy / information gain).
- Single trees overfit easily; limit depth or prune.
- Random forest: many trees on bootstrapped samples and random feature subsets (bagging), averaged: lower variance.
- Gradient boosting: trees added one after another, each fixing the previous errors: very accurate on tabular data (XGBoost, LightGBM, CatBoost).
- Trees need no feature scaling and handle non-linear relationships; tree ensembles are the go-to for tabular data.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | How does a decision tree make predictions? | series of if/else questions on features; each leaf gives a class or value; learned splits make groups purer; easy to interpret |
| 2 | Fundamentals | Daily life | Explain a decision tree with a daily-life example. | deciding whether to play cricket: is it raining? is the ground wet?; each question narrows the decision; ends in a yes/no; like a flowchart |
| 3 | Fundamentals | Theory | Why do single decision trees overfit? | can keep splitting until each leaf has one example; memorises noise; high variance; fix with max depth, min samples, pruning |
| 4 | Fundamentals | Theory | What is a random forest? | many decision trees; each on a random sample of data and features; predictions averaged/voted; more stable and accurate than one tree |
| 5 | Intermediate | Theory | Bagging vs boosting: what's the difference? | bagging: independent models in parallel, averaged (reduces variance); boosting: models in sequence, each fixing previous errors (reduces bias); random forest = bagging, XGBoost = boosting; boosting is often more accurate but easier to overfit |
| 6 | Intermediate | Theory | What are Gini impurity and entropy used for? | measure how mixed the classes are in a node; choose splits that reduce impurity the most; information gain = entropy reduction; similar results in practice |
| 7 | Intermediate | Scenario | For a tabular dataset (customer data) with 50 columns, which model would you try first and why? | gradient boosting (LightGBM/XGBoost) or random forest; strong performance on tabular data; handles mixed features, little preprocessing; logistic regression as a baseline |
| 8 | Intermediate | Theory | How is feature importance computed in tree models, and what's its weakness? | sum of impurity reduction from splits on the feature; or permutation importance; impurity-based favours high-cardinality features; use permutation or SHAP for reliability |
| 9 | Intermediate | Theory | Why don't tree models need feature scaling? | splits compare values with thresholds; scale doesn't change the order; unlike distance or gradient-based models; one less preprocessing step |
| 10 | Advanced | Theory | What are the important hyperparameters of gradient boosting? | number of trees and learning rate (trade-off); max depth / leaves; subsampling of rows and columns; regularisation and early stopping on validation |
| 11 | Advanced | Theory | What is SHAP, and why is it useful? | explains a single prediction by each feature's contribution; based on Shapley values from game theory; works for complex models; helps debugging and trust |
| 12 | Advanced | Scenario | When would deep learning beat gradient boosting, and when not? | images, audio, text: deep learning; tabular data: boosting usually wins or ties; very large data with complex patterns favours deep learning; boosting is cheaper and easier to tune |

### ML-5 · Model evaluation metrics

_Confusion matrix, accuracy, precision, recall, F1, ROC-AUC vs PR-AUC, regression metrics (MAE, RMSE, R^2), choosing metrics_  
File: `ml_metrics.json`

**Key points**

- Confusion matrix: true positives, false positives, true negatives, false negatives.
- Precision = TP / (TP + FP): of predicted positives, how many are right. Recall = TP / (TP + FN): of actual positives, how many we found. F1 = their harmonic mean.
- Accuracy misleads on imbalanced data. ROC-AUC measures ranking across thresholds; PR-AUC is better when positives are rare.
- Regression: MAE (average absolute error, robust), RMSE (punishes big errors), R^2 (variance explained).
- Pick the metric from the business cost of each error type.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a confusion matrix? | table of predicted vs actual classes; TP, FP, TN, FN; basis for precision, recall, accuracy; shows which mistakes the model makes |
| 2 | Fundamentals | Theory | Define precision and recall. | precision: TP / (TP + FP), how many predicted positives are correct; recall: TP / (TP + FN), how many actual positives were found; trade-off via the threshold; F1 combines both |
| 3 | Fundamentals | Daily life | Explain precision vs recall with a daily-life example. | a fishing net; recall: how many of the fish in the lake you caught; precision: how much of your catch is actually fish (not boots); a huge net raises recall but catches junk |
| 4 | Fundamentals | Theory | Why is accuracy a bad metric for imbalanced data? | predicting the majority class gives high accuracy; model can miss every rare case; use precision/recall/F1/PR-AUC; balanced accuracy also helps |
| 5 | Intermediate | Scenario | For spam filtering and for cancer screening, would you favour precision or recall? Why? | spam: precision, don't lose real emails; cancer screening: recall, don't miss patients; depends on the cost of each error; tune the threshold accordingly |
| 6 | Intermediate | Theory | What is ROC-AUC, intuitively? | plots true positive rate vs false positive rate over thresholds; AUC = probability a random positive is ranked above a random negative; 0.5 random, 1.0 perfect; threshold-independent |
| 7 | Intermediate | Theory | When is PR-AUC better than ROC-AUC? | when positives are rare; ROC can look good because true negatives are huge; PR focuses on the positive class; fraud, rare disease detection |
| 8 | Intermediate | Theory | Compare MAE and RMSE. | MAE: average absolute error, easy to explain, robust to outliers; RMSE: squares errors, punishes big mistakes; RMSE >= MAE; pick by whether big errors are especially bad |
| 9 | Intermediate | Theory | What is F1 score, and why harmonic mean? | 2PR / (P + R); harmonic mean is low if either is low; balances precision and recall; F-beta weights recall more or less |
| 10 | Advanced | Theory | What does R^2 tell you, and what are its pitfalls? | share of variance explained by the model; 1 perfect, 0 = predicting the mean; can be negative on test data; rises with more features: use adjusted R^2 or validation |
| 11 | Advanced | Scenario | A model for loan approval: which metrics would you report to the business? | precision/recall at the chosen threshold; expected cost/profit of decisions; calibration of probabilities; fairness metrics across groups |
| 12 | Advanced | Theory | What is model calibration? | predicted probabilities match real frequencies; 70% predictions should be right 70% of the time; check with reliability curves; fix with Platt scaling or isotonic regression |

### ML-6 · Data preparation and feature engineering

_Missing values, outliers, encoding categoricals, scaling, feature creation, imbalanced data, pipelines_  
File: `ml_features_data.json`

**Key points**

- Garbage in, garbage out: most ML work is data cleaning and features.
- Missing values: drop, impute (mean/median/mode, model-based), or add a 'missing' flag.
- Categoricals: one-hot (few categories), target/ordinal encoding, embeddings (many categories). Scale numeric features for distance/gradient models.
- Feature engineering: ratios, dates (day of week), aggregations, text features, domain knowledge.
- Imbalanced classes: class weights, resampling (SMOTE/undersampling), threshold tuning. Fit preprocessing on training data only (pipelines).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | How do you handle missing values? | drop rows/columns if few or useless; impute with mean/median/mode; model-based imputation; add a 'was missing' indicator |
| 2 | Fundamentals | Theory | What is one-hot encoding, and when is it a bad idea? | one binary column per category; fine for few categories; explodes with many categories (e.g. city names); use target encoding or embeddings then |
| 3 | Fundamentals | Daily life | Give a daily-life example of feature engineering. | predicting traffic: raw timestamp is less useful than 'is rush hour' or 'is Friday'; you create meaningful signals from raw data; domain knowledge matters; better features beat fancier models |
| 4 | Fundamentals | Theory | Normalisation vs standardisation? | normalisation: scale to 0-1 (min-max); standardisation: mean 0, std 1; standardisation is robust for most models; needed for KNN, SVM, neural nets, not for trees |
| 5 | Intermediate | Theory | Why must preprocessing be fit only on the training data? | fitting on all data leaks test information; e.g. mean used for scaling includes test rows; overly optimistic scores; use pipelines fitted on train, applied to test |
| 6 | Intermediate | Theory | How do you handle outliers? | check if they are errors or real rare events; remove errors; cap/winsorise or log-transform; use robust models/metrics |
| 7 | Intermediate | Scenario | Only 2% of your examples are positive. What can you do? | class weights in the loss; oversample positives (SMOTE) or undersample negatives; tune the decision threshold; evaluate with PR-AUC/recall |
| 8 | Intermediate | Scenario | What features would you build to predict food delivery time? | distance and route time; restaurant prep time history; time of day, weather, order size; current rider availability |
| 9 | Intermediate | Theory | What is target encoding, and its risk? | replace a category with the average target for it; handles many categories; leaks target information if not done with folds; use out-of-fold encoding and smoothing |
| 10 | Advanced | Theory | What is feature selection, and why do it? | keep only useful features; reduces overfitting and cost; filter methods (correlation), wrapper (RFE), embedded (L1, tree importance); simpler, faster models |
| 11 | Advanced | Scenario | Your training data comes from one city; you'll deploy nationwide. What data risks do you see? | distribution shift between cities; missing categories at inference; biased model behaviour; collect representative data, monitor per region |
| 12 | Advanced | Theory | Why use ML pipelines (e.g. scikit-learn Pipeline)? | same preprocessing in training and serving; prevents leakage in cross-validation; reproducible; easy to deploy as one object |

### ML-7 · Unsupervised learning: clustering and PCA

_K-means, choosing k, DBSCAN, hierarchical clustering, PCA and dimensionality reduction, anomaly detection_  
File: `ml_unsupervised.json`

**Key points**

- Unsupervised learning finds structure without labels.
- K-means: assign points to the nearest of k centroids, move centroids to the mean, repeat. Needs k, scaled features, works for round clusters.
- Choose k with the elbow method or silhouette score. DBSCAN finds clusters of any shape by density and marks outliers; hierarchical builds a tree of clusters.
- PCA projects data onto directions of maximum variance: compress features, remove noise, visualise. t-SNE/UMAP are for visualisation.
- Uses: customer segmentation, anomaly detection, topic grouping, compression.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is clustering? | grouping similar items without labels; similarity by distance; examples: customer segments, grouping news; results need human interpretation |
| 2 | Fundamentals | Theory | How does k-means work? | choose k centroids; assign each point to the nearest centroid; move centroids to the mean of their points; repeat until stable |
| 3 | Fundamentals | Daily life | Give a daily-life example of clustering. | sorting a pile of laundry into groups without being told the categories; you group by colour/type naturally; no labels needed; grouping depends on what similarity you use |
| 4 | Fundamentals | Theory | What is dimensionality reduction, and why do it? | reduce the number of features; faster training, less noise; visualise high-dimensional data; avoid the curse of dimensionality |
| 5 | Intermediate | Theory | How do you choose k in k-means? | elbow method: plot inertia vs k; silhouette score; domain knowledge (how many segments are useful); try several and compare |
| 6 | Intermediate | Theory | What are k-means' weaknesses, and when would you use DBSCAN? | needs k in advance; assumes round, similar-size clusters; sensitive to scaling and outliers; DBSCAN: any shape, finds outliers, no k needed |
| 7 | Intermediate | Theory | What does PCA do, intuitively? | finds new axes in directions of maximum variance; projects data onto the top few; keeps most information with fewer features; components are combinations of original features |
| 8 | Intermediate | Scenario | An e-commerce company wants customer segments for marketing. How would you approach it? | features: spend, frequency, recency, categories (RFM); scale features; cluster (k-means), choose k; describe and name segments with the business |
| 9 | Intermediate | Scenario | How would you detect unusual transactions without labelled fraud data? | anomaly detection: isolation forest, DBSCAN outliers, autoencoders; model normal behaviour; flag points far from normal; review flagged cases, add labels over time |
| 10 | Advanced | Theory | What is the curse of dimensionality? | in high dimensions, points become far apart and distances similar; distance-based methods weaken; need much more data; reduce dimensions or use better features |
| 11 | Advanced | Theory | PCA vs t-SNE/UMAP: when do you use each? | PCA: linear, fast, for compression/preprocessing; t-SNE/UMAP: non-linear, for 2D visualisation of clusters; t-SNE distances between clusters aren't meaningful; don't use t-SNE outputs as model features casually |
| 12 | Advanced | Theory | How do you evaluate clustering without labels? | silhouette score (cohesion vs separation); Davies-Bouldin index; stability across runs; usefulness to the business |

---

## 3. Deep learning

### ML-8 · Neural network fundamentals

_Neurons, layers, activations, forward pass, loss, backpropagation, optimisers, batch size and epochs_  
File: `ml_neural_nets.json`

**Key points**

- A neural network stacks layers of neurons: each computes a weighted sum + bias, then a non-linear activation (ReLU, sigmoid, softmax).
- Training: forward pass -> loss -> backpropagation computes gradients via the chain rule -> optimiser (SGD, Adam) updates weights.
- Without non-linear activations, many layers collapse into one linear model.
- Epoch = one pass over the data; batch size = examples per update. Learning rate is the most important hyperparameter.
- Problems: vanishing/exploding gradients (fix with ReLU, normalisation, residual connections, good initialisation), overfitting (dropout, augmentation).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a neural network? | layers of connected neurons; each computes a weighted sum and an activation; learns weights from data; can model complex non-linear patterns |
| 2 | Fundamentals | Theory | Why do we need activation functions? | add non-linearity; without them, stacked layers are just one linear function; ReLU, sigmoid, tanh, softmax; choice affects training |
| 3 | Fundamentals | Daily life | Explain how a neural network learns with a daily-life example. | learning to throw darts; throw (forward pass), see how far you missed (loss); adjust your arm a little (gradient update); repeat many times |
| 4 | Fundamentals | Theory | What are epochs, batch size and learning rate? | epoch: one full pass over the training data; batch size: examples per weight update; learning rate: step size of updates; all affect speed and quality of training |
| 5 | Intermediate | Theory | Explain backpropagation in simple words. | compute the loss after the forward pass; use the chain rule to find each weight's contribution to the error; from the output layer back to the input; optimiser updates weights using these gradients |
| 6 | Intermediate | Theory | Why is ReLU popular? | simple: max(0, x); doesn't saturate for positive values: less vanishing gradient; fast to compute; can 'die' (always 0): leaky ReLU fixes that |
| 7 | Intermediate | Theory | What is the vanishing gradient problem? | gradients shrink through many layers; early layers barely learn; caused by sigmoid/tanh saturation and deep stacks; fixes: ReLU, batch/layer norm, residual connections |
| 8 | Intermediate | Theory | SGD vs Adam: what's the difference? | SGD: same learning rate for all weights (+ momentum); Adam: adapts learning rate per weight using gradient history; Adam converges faster with less tuning; SGD sometimes generalises better |
| 9 | Intermediate | Scenario | Your training loss isn't going down at all. What do you check? | learning rate too high/low; bugs in data/labels; can it overfit a tiny batch?; gradients, activations and normalisation |
| 10 | Advanced | Theory | What does batch normalisation (or layer normalisation) do? | normalises activations within a batch/layer; stabilises and speeds up training; allows higher learning rates; layer norm is used in transformers |
| 11 | Advanced | Theory | What are residual (skip) connections, and why do they help? | add the layer's input to its output; gradients flow directly through the shortcut; enables very deep networks (ResNet, transformers); layers learn small corrections |
| 12 | Advanced | Theory | Softmax + cross-entropy: why are they used together for classification? | softmax turns scores into probabilities summing to 1; cross-entropy compares with the true class; simple, stable gradients together; standard for multi-class output |

### ML-9 · CNNs and computer vision

_Convolutions, filters, pooling, feature hierarchies, transfer learning, augmentation, detection vs classification_  
File: `ml_cnn_vision.json`

**Key points**

- A convolutional layer slides small filters over an image to detect local patterns (edges -> textures -> parts -> objects).
- Weight sharing makes CNNs far more efficient than fully connected layers on images; pooling reduces size and adds small translation tolerance.
- Transfer learning: start from a model pre-trained on ImageNet and fine-tune on your small dataset.
- Data augmentation (flips, crops, colour changes) multiplies training data.
- Tasks: classification (what), detection (what + where boxes, e.g. YOLO), segmentation (pixel labels). Vision transformers now compete with CNNs.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a convolution in a CNN? | a small filter slides over the image; computes a weighted sum at each position; detects a local pattern like an edge; many filters -> many feature maps |
| 2 | Fundamentals | Theory | Why are CNNs better than plain fully connected networks for images? | weight sharing: far fewer parameters; use local spatial structure; detect patterns anywhere in the image; scale to big images |
| 3 | Fundamentals | Daily life | Explain how a CNN 'sees' with a daily-life example. | recognising a friend's face in a crowd; first notice edges and shapes, then eyes and nose, then the whole face; small details combine into bigger patterns; same eye detector works anywhere in the picture |
| 4 | Fundamentals | Theory | What does pooling do? | downsamples feature maps (e.g. max pooling); reduces computation; keeps the strongest signals; small tolerance to shifts |
| 5 | Intermediate | Theory | What is transfer learning, and why is it so useful in vision? | reuse a model trained on a large dataset; replace/fine-tune the last layers on your data; needs far less data and compute; early layers' features (edges, textures) are general |
| 6 | Intermediate | Theory | What is data augmentation? | create modified copies of training images; flips, rotations, crops, brightness; reduces overfitting; augmentations must keep the label valid |
| 7 | Intermediate | Scenario | You have 800 images of plant diseases. How would you build a classifier? | transfer learning from a pre-trained CNN/ViT; augmentation; train/validation split by plant/photo source; evaluate per class, check confusion |
| 8 | Intermediate | Theory | Classification vs object detection vs segmentation? | classification: one label per image; detection: boxes + labels for each object; segmentation: label every pixel; increasing annotation cost |
| 9 | Intermediate | Scenario | How would you run an image model on a phone? | small architecture (MobileNet, EfficientNet-lite); quantisation and pruning; TFLite/Core ML formats; measure latency and battery |
| 10 | Advanced | Theory | How do vision transformers differ from CNNs? | split the image into patches treated like tokens; self-attention relates all patches; less built-in locality bias, needs more data; state of the art at scale |
| 11 | Advanced | Theory | What are receptive field and stride? | receptive field: input area a neuron 'sees'; grows with depth; stride: how far the filter moves each step; larger stride shrinks outputs |
| 12 | Advanced | Scenario | Your model classifies cows well but fails on cows on a beach. What's happening? | spurious correlation: learned grass background, not cows; dataset bias; more diverse data, augmentation; check with explanations (saliency maps) |

### ML-10 · Sequence models, attention and transformers

_Text representation, RNN/LSTM limits, attention, self-attention, transformer architecture, BERT vs GPT, pre-training_  
File: `ml_transformers_nlp.json`

**Key points**

- Text becomes tokens and then embeddings (vectors). Early models used bag-of-words/TF-IDF, then word2vec.
- RNNs/LSTMs read sequences step by step: slow to train, struggle with long-range dependencies.
- Attention lets each token look at all others and weigh their relevance; self-attention computes queries, keys and values.
- Transformers stack self-attention + feed-forward layers with residuals and layer norm; positional encodings give word order. Fully parallel training.
- BERT (encoder, bidirectional, good for understanding/classification) vs GPT (decoder, left-to-right, good for generation). Pre-train on huge text, then fine-tune/instruct-tune.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | How do computers represent text for ML? | split into tokens; map tokens to numbers / embeddings; older: bag-of-words, TF-IDF; modern: learned contextual embeddings |
| 2 | Fundamentals | Theory | What is attention, in simple words? | each word decides which other words matter for it; weights based on relevance; combines information from relevant words; handles long-range relationships |
| 3 | Fundamentals | Daily life | Explain attention with a daily-life example. | reading 'The animal didn't cross the street because it was tired'; to understand 'it' you look back at 'animal'; you focus on the relevant words, not all equally; attention does this with weights |
| 4 | Fundamentals | Theory | Why did transformers replace RNNs? | RNNs process one step at a time: slow; transformers process all tokens in parallel; better at long-range dependencies; scale to huge data and models |
| 5 | Intermediate | Theory | Explain queries, keys and values in self-attention. | each token produces a query, key and value vector; score = query of one token . key of another; softmax of scores gives attention weights; output = weighted sum of values |
| 6 | Intermediate | Theory | What is multi-head attention? | several attention operations in parallel; each head can focus on different relationships; outputs concatenated and projected; richer representations |
| 7 | Intermediate | Theory | Why do transformers need positional encodings? | attention alone ignores word order; positional information added to embeddings; sinusoidal, learned or rotary (RoPE); so 'dog bites man' differs from 'man bites dog' |
| 8 | Intermediate | Theory | BERT vs GPT: what's the difference? | BERT: encoder, sees both directions, masked language modelling; GPT: decoder, predicts the next token left to right; BERT for classification/search embeddings; GPT for generation |
| 9 | Intermediate | Scenario | You need to classify customer reviews as positive/negative. Would you use a fine-tuned BERT or an LLM API? | small fine-tuned encoder: cheap, fast, accurate with labelled data; LLM API: no training, flexible, higher cost per call; volume and latency decide; try zero-shot LLM first, distil later |
| 10 | Advanced | Theory | Why is attention O(n^2) in sequence length, and why does it matter? | every token attends to every other; memory and compute grow quadratically; limits context windows; efficient attention variants, KV cache, chunking |
| 11 | Advanced | Theory | How are LLMs trained from scratch to chat assistants? | pre-training: next-token prediction on huge text; supervised fine-tuning on instructions; preference tuning (RLHF/DPO) for helpfulness and safety; evaluation and red teaming |
| 12 | Advanced | Theory | What is an encoder-decoder transformer, and where is it used? | encoder reads the input, decoder generates output attending to it; translation, summarisation (T5, original Transformer); speech recognition (Whisper); decoder-only models now dominate general use |

---

## 4. ML in production

### ML-11 · MLOps: deploying and monitoring models

_Model serving, batch vs real-time inference, versioning, experiment tracking, data and concept drift, retraining, A/B tests_  
File: `ml_mlops.json`

**Key points**

- A model is only useful in production: package it with its preprocessing and serve it (REST/gRPC endpoint, batch jobs, or on-device).
- Batch inference (precompute nightly) vs real-time (per request, latency matters).
- Track experiments, data and model versions (MLflow, Weights & Biases, DVC) for reproducibility.
- Monitor: latency, errors, input distributions (data drift), prediction distributions, and real accuracy when labels arrive (concept drift).
- Retrain on schedule or on drift; roll out with shadow/canary/A-B tests and keep rollback.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is MLOps? | practices to deploy, monitor and maintain ML models; like DevOps for models + data; versioning, automation, monitoring; models degrade without it |
| 2 | Fundamentals | Theory | Batch vs real-time inference: when do you use each? | batch: predictions computed in bulk on a schedule (recommendations overnight); real-time: per request with low latency (fraud check at payment); batch is cheaper and simpler; real-time needs serving infrastructure |
| 3 | Fundamentals | Daily life | Explain model drift with a daily-life example. | a weather rule of thumb that worked for years stops working due to climate change; the world changed, not the rule; you notice from wrong predictions; you update your rule with recent experience |
| 4 | Fundamentals | Theory | Why version data and models, not just code? | results depend on data and model too; reproduce any past model; roll back bad models; audit what was deployed when |
| 5 | Intermediate | Theory | What is the difference between data drift and concept drift? | data drift: input distribution changes; concept drift: relationship between inputs and the target changes; both reduce accuracy; monitor inputs, predictions and outcomes |
| 6 | Intermediate | Scenario | How would you deploy a scikit-learn model as an API? | save the whole pipeline (preprocessing + model); FastAPI endpoint loading it at startup; validate inputs with Pydantic; Docker, health checks, logging |
| 7 | Intermediate | Theory | What is training-serving skew? | features computed differently in training and serving; model sees different data in production; silent accuracy drop; share feature code / feature store |
| 8 | Intermediate | Theory | How do you safely roll out a new model? | offline evaluation first; shadow mode: run alongside without affecting users; canary or A/B test on a small share; monitor and roll back |
| 9 | Intermediate | Theory | What should you monitor for a model in production? | latency, errors, throughput; input feature distributions; prediction distribution; real accuracy when labels arrive |
| 10 | Advanced | Theory | What is a feature store? | central place to compute and serve features; same features for training and serving; online (low latency) and offline (training) stores; reduces skew and duplicated work |
| 11 | Advanced | Scenario | Your fraud model's precision dropped over three months. Investigate. | check data drift in key features; fraudsters changed behaviour (concept drift); label delays and quality; retrain on recent data, add new features |
| 12 | Advanced | Theory | How do you decide when to retrain a model? | scheduled retraining (e.g. monthly); triggered by drift or performance drop; cost of retraining vs benefit; always evaluate the new model before swapping |

### ML-12 · Responsible AI: bias, fairness and explainability

_Sources of bias, fairness metrics, explainability (SHAP, LIME), privacy, human oversight_  
File: `ml_responsible_ai.json`

**Key points**

- ML models learn biases present in data (historical, sampling, labelling bias) and can amplify them.
- Fairness checks compare error rates and outcomes across groups (demographic parity, equal opportunity); different definitions can conflict.
- Explainability: global (feature importance) and local (SHAP, LIME) explanations; needed for trust, debugging and regulation.
- Privacy: minimise personal data, anonymise, consider differential privacy and federated learning.
- Keep humans in the loop for high-stakes decisions (loans, hiring, medical).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | How can a machine learning model become biased? | trained on biased historical data; unrepresentative samples; biased labels; proxies for protected attributes (postcode for ethnicity) |
| 2 | Fundamentals | Daily life | Give a daily-life example of biased data leading to unfair results. | a hiring model trained on past hires that were mostly men; learns to prefer male candidates; not because they're better, but because of history; the model repeats past unfairness |
| 3 | Fundamentals | Theory | Why does explainability matter? | users and regulators need reasons for decisions; helps debug models; builds trust; required in high-stakes domains |
| 4 | Fundamentals | Theory | What is a human-in-the-loop system? | humans review or approve model decisions; especially for uncertain or high-impact cases; catches errors; model assists rather than decides alone |
| 5 | Intermediate | Theory | What are SHAP and LIME? | methods to explain individual predictions; SHAP: fair contribution of each feature (Shapley values); LIME: fits a simple local model around the prediction; model-agnostic |
| 6 | Intermediate | Theory | Name two fairness definitions and why they can conflict. | demographic parity: equal positive rates across groups; equal opportunity: equal true positive rates; base rates differ between groups; you can't satisfy all definitions at once |
| 7 | Intermediate | Scenario | Your loan approval model rejects one region far more often. What do you do? | check data and labels for bias; measure fairness metrics by group; remove or adjust proxy features, reweight data; human review and documentation |
| 8 | Intermediate | Theory | How can you protect privacy when training on user data? | collect only what's needed; anonymise/pseudonymise; access control and retention limits; differential privacy, federated learning for advanced cases |
| 9 | Advanced | Theory | Why isn't removing the sensitive attribute (e.g. gender) enough to make a model fair? | other features act as proxies; model can still infer it; need to measure outcomes by group; fairness needs testing, not just removal |
| 10 | Advanced | Theory | What are model cards / datasheets? | documentation of a model's purpose, data, metrics and limitations; performance across groups; intended and out-of-scope uses; transparency for users and reviewers |
| 11 | Advanced | Scenario | An AI interview-scoring app might disadvantage speakers with strong accents. How would you check and reduce this? | test transcription accuracy and scores across accents; don't penalise pronunciation as wrong content; calibrate with diverse human ratings; clear disclaimers and human judgement for decisions |
