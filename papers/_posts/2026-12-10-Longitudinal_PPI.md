---
layout: paper
title: "Longitudinal Prediction-Powered Inference"
image: /assets/images/papers/longitudinal_PPI.png
authors: Kexin Li, Xingran Chen, Zhenke Wu
year: 2026
shortref: Li et al.
journal: submitted
pdf:
slides:
supplement:
poster: 
github:
doi: 
external_link: https://arxiv.org/abs/2612.15781
video_link: 
type: statistical
projects:
    - pcori-rl
tags:
    - AI/ML and Statistics
    - missing data
    - longitudinal data
 
---

# Abstract

Machine learning models trained on external data increasingly impute intermittently missing longitudinal outcomes. Treating predictions of unknown quality as observed outcomes can invalidate inference. Existing prediction-based methods, designed to gain precision from predictions while preserving validity, treat visits or subjects as units of analysis: the first ignores within-subject dependence and history-dependent missingness; the second relies on complete trajectories. We turn this dichotomy into a spectrum. Under sequential missingness at random, we exploit visit-set additivity in general Z-estimation, keeping subjects as independent units but weighting data and using predictions on visit sets. At one end, single-visit analysis, when feasible, uses every observed outcome; at the other, whole-trajectory analysis recovers existing subject-level methods. We show that weights formed from products of per-visit observation probabilities along the realized history recover full-data expectations, so incomplete trajectories contribute. Prediction contrasts, centered for any prediction quality, augment a prediction-free base estimator. The resulting estimator is asymptotically normal and, with optimal augmentation, never less efficient than the base estimator. We provide its augmented inverse-probability-weighted representation and a doubly robust extension. Simulations show near-nominal coverage and shorter intervals with better predictions and finer visit sets. An application examines depressive symptom changes in US first-year physicians.

**Keywords**: Longitudinal data; Machine learning predictions; Nonmonotone missingness; Sequential missingness at random; Z-estimation