# Match-Score Filtering Logic

This document describes how skilled workers are scored and sorted when the homeowner applies filters (e.g. from Search Results or Service Details). The goal is to surface workers that matter most to the user: **nearby**, **available**, **well-rated**, and **matching experience**.

---

## Overview

- **Match score** is a weighted combination of four sub-scores, each 0–100.
- Weights sum to **1.0**. Higher weight = that factor matters more in the final score.
- Workers are sorted by match score (or by distance first when “Nearest” is on).

---

## Weights (What Matters to the User)

| Factor        | Weight | Rationale |
|---------------|--------|-----------|
| **Distance**  | **0.40** | Primary factor. Homeowners typically want someone close: faster service, lower travel cost, easier coordination. |
| **Availability** | **0.25** | Must be available to book. Unavailable workers get 0 here. |
| **Rating**    | **0.25** | Trust and quality. 5 stars = 100, 0 stars = 0. |
| **Experience**| **0.10** | Nice to have; user can filter by level. When no level is selected, everyone gets 100. |

**Formula:**  
`matchScore = 0.40×distanceScore + 0.25×availabilityScore + 0.25×ratingScore + 0.10×experienceScore`  
(clamped to 0–100)

---

## Sub-Score Logic

### 1. Distance score (0–100)

- **Input:** `distanceKm` (user ↔ worker).
- **Unknown distance** (null or invalid): **0** (no bonus; workers without distance don’t get a distance advantage).
- **Known distance:** closer = higher score, by bands:

| Distance (km) | Score | Notes |
|---------------|--------|--------|
| ≤ 1           | 100   | Very close, best. |
| 1–5           | 100 → 80 | Linear decay. |
| 5–10          | 80 → 60  | Linear decay. |
| 10–20         | 60 → 40  | Linear decay. |
| 20–50         | 40 → 10  | Linear decay. |
| > 50          | 10   | Far; still a small contribution. |

This curve strongly rewards workers within a few km and gradually reduces score as distance increases.

---

### 2. Availability score (0–100)

- **Available:** 100.
- **Not available:** 0.
- **Unknown:** 50 (neutral).

Combined with the “Available only” filter: when that filter is on, unavailable workers are removed before scoring.

---

### 3. Rating score (0–100)

- **Input:** star rating (0–5).
- **Formula:** `(rating / 5) × 100` (clamped to 0–5).
- **Missing/invalid:** 0.

So 5 stars = 100, 0 stars = 0.

---

### 4. Experience score (0–100)

- **No experience filter selected:** everyone gets **100** (no penalty).
- **Experience filter selected:** **100** if worker’s experience matches any selected level, else **0**.

Experience is a secondary signal; the main differentiators are distance, availability, and rating.

---

## Sorting

- **“Nearest” on:**  
  1. Sort by **distance** (ascending; null distance last).  
  2. Tie-break by **match score** (descending).

- **“Nearest” off:**  
  Sort by **match score** only (descending).

---

## Implementation Notes

- **Location:** User location comes from GPS or stored homeowner profile; worker distance is computed with `DistanceUtils.distanceInKm` (Haversine).
- **Filter order:** Apply availability → min rating → experience filters, then compute match score, then sort.
- **Persistence:** Last filter state (sort by nearby, available only, min rating, experience) is stored and reapplied when reopening the filter.

---

## Summary

- **Distance** has the highest weight (0.40) so “find someone near me” is the main driver.
- **Availability** and **rating** share the next priority (0.25 each) so bookable, trusted workers rank well.
- **Experience** has a smaller weight (0.10) but still helps when the user filters by level.
- Unknown distance gets 0 for distance score so workers with no location data don’t get an artificial boost.
