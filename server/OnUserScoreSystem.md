# User Score Accumulator System Design

## Problem Statement

The user score system must handle:
1. Users rating posts across 6 categories
2. Users editing their ratings (raising or lowering scores)
3. Real-time score calculation that stays synchronized
4. Score consistency across all posts owned by a creator
5. No double-counting or score inflation from edits

**The Core Problem**: If a user updates their rating from 42 → 31, we cannot treat the system as a blind accumulator that adds deltas forever. The system must track what changed and why, preventing drift and corruption.

---

## Architecture Overview

### The Three-Level System

User score correctness requires three distinct layers, each serving a specific purpose:

```
Level 1 (Source of Truth)
  post_ratings
  └─ One row per (postID, raterUserID)
  └─ Stores canonical rating values

        ↓ (pure transformation)

Level 2 (Per-Post Projection)
  post_rating_aggregates
  └─ One row per post
  └─ Sum of all ratings on that post

        ↓ (pure transformation)

Level 3 (Per-User Projection)
  user_score_projection
  └─ One row per creator
  └─ Sum of all eligible posts' aggregates
```

**Critical Principle**: A higher level should NEVER be treated as more authoritative than a lower level. If corruption occurs, you rebuild upward from source truth.

---

## Pure Function Architecture

Every transformation is deterministic and side-effect free.

### Layer 1: Rating Events → post_ratings

```swift
func applyRatingEvent(
    currentRatings: [PostRating],
    event: RatePostEvent
) -> [PostRating] {
    var newRatings = currentRatings
    
    if let existingIndex = newRatings.firstIndex(
        where: { $0.postID == event.postID && $0.raterUserID == event.raterUserID }
    ) {
        // Edit case: overwrite existing row
        newRatings[existingIndex] = PostRating(
            postID: event.postID,
            raterUserID: event.raterUserID,
            category1: event.category1,
            category2: event.category2,
            category3: event.category3,
            category4: event.category4,
            category5: event.category5,
            category6: event.category6,
            totalScore: event.computeTotal(),
            revision: newRatings[existingIndex].revision + 1,
            updatedAt: Date(),
            isActive: true
        )
    } else {
        // New rating case: insert
        newRatings.append(PostRating(
            postID: event.postID,
            raterUserID: event.raterUserID,
            category1: event.category1,
            category2: event.category2,
            category3: event.category3,
            category4: event.category4,
            category5: event.category5,
            category6: event.category6,
            totalScore: event.computeTotal(),
            revision: 1,
            updatedAt: Date(),
            isActive: true
        ))
    }
    
    return newRatings
}
```

**Property**: Given the same event, this function always returns the same state. Safe to replay.

### Layer 2: post_ratings → post_rating_aggregates

```swift
func computePostAggregate(
    postRatingsForPost: [PostRating]
) -> PostAggregate {
    let activeRatings = postRatingsForPost.filter { $0.isActive }
    
    let sumTotal = activeRatings.reduce(0) { $0 + $1.totalScore }
    let sumCategory1 = activeRatings.reduce(0) { $0 + $1.category1 }
    let sumCategory2 = activeRatings.reduce(0) { $0 + $1.category2 }
    let sumCategory3 = activeRatings.reduce(0) { $0 + $1.category3 }
    let sumCategory4 = activeRatings.reduce(0) { $0 + $1.category4 }
    let sumCategory5 = activeRatings.reduce(0) { $0 + $1.category5 }
    let sumCategory6 = activeRatings.reduce(0) { $0 + $1.category6 }
    let ratingCount = activeRatings.count
    let averageTotal = ratingCount > 0 ? sumTotal / ratingCount : 0
    
    return PostAggregate(
        postID: postRatingsForPost.first?.postID ?? 0,
        sumTotal: sumTotal,
        sumCategory1: sumCategory1,
        sumCategory2: sumCategory2,
        sumCategory3: sumCategory3,
        sumCategory4: sumCategory4,
        sumCategory5: sumCategory5,
        sumCategory6: sumCategory6,
        ratingCount: ratingCount,
        averageTotal: averageTotal,
        updatedAt: Date()
    )
}
```

**Property**: This is a pure aggregate operation (sum/count/average). Same input → same output.

### Layer 3: post_rating_aggregates → user_score_projection

```swift
func computeUserScore(
    eligiblePostAggregates: [PostAggregate]
) -> Int {
    return eligiblePostAggregates.reduce(0) { $0 + $1.sumTotal }
}
```

**Property**: User score is just the sum of eligible posts. Trivial to verify and rebuild.

---

## Database Schema

### post_ratings
Source of truth. One row per (postID, raterUserID).

```sql
CREATE TABLE post_ratings (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    post_id BIGINT NOT NULL,
    rater_user_id BIGINT NOT NULL,
    category_1_score DECIMAL(10,2) NOT NULL,
    category_2_score DECIMAL(10,2) NOT NULL,
    category_3_score DECIMAL(10,2) NOT NULL,
    category_4_score DECIMAL(10,2) NOT NULL,
    category_5_score DECIMAL(10,2) NOT NULL,
    category_6_score DECIMAL(10,2) NOT NULL,
    total_score DECIMAL(10,2) NOT NULL,
    revision INT NOT NULL DEFAULT 1,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    is_active BOOLEAN NOT NULL DEFAULT true,
    
    UNIQUE KEY unique_post_rater (post_id, rater_user_id),
    INDEX idx_post_id (post_id),
    INDEX idx_rater_user_id (rater_user_id),
    INDEX idx_updated_at (updated_at)
);
```

**Key Design Decisions**:
- `revision` field prevents stale overwrites from out-of-order requests
- `is_active` allows soft-delete without losing history
- Unique constraint ensures one rating per (post, rater) pair
- Indexes support efficient lookups

### post_rating_aggregates
Per-post projection. Rebuilds from post_ratings when posts marked dirty.

```sql
CREATE TABLE post_rating_aggregates (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    post_id BIGINT NOT NULL UNIQUE,
    owner_user_id BIGINT NOT NULL,
    sum_category_1 DECIMAL(10,2) NOT NULL DEFAULT 0,
    sum_category_2 DECIMAL(10,2) NOT NULL DEFAULT 0,
    sum_category_3 DECIMAL(10,2) NOT NULL DEFAULT 0,
    sum_category_4 DECIMAL(10,2) NOT NULL DEFAULT 0,
    sum_category_5 DECIMAL(10,2) NOT NULL DEFAULT 0,
    sum_category_6 DECIMAL(10,2) NOT NULL DEFAULT 0,
    sum_total DECIMAL(10,2) NOT NULL DEFAULT 0,
    rating_count INT NOT NULL DEFAULT 0,
    average_total DECIMAL(10,2) NOT NULL DEFAULT 0,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    FOREIGN KEY (post_id) REFERENCES posts(id),
    FOREIGN KEY (owner_user_id) REFERENCES users(id),
    INDEX idx_owner_user_id (owner_user_id),
    INDEX idx_updated_at (updated_at)
);
```

**Why owner_user_id here?** Makes it efficient to rebuild a creator's score without joining posts table.

### user_score_projection
Per-user projection. Derived from post_rating_aggregates.

```sql
CREATE TABLE user_score_projection (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    user_id BIGINT NOT NULL UNIQUE,
    score BIGINT NOT NULL DEFAULT 0,
    eligible_post_count INT NOT NULL DEFAULT 0,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    FOREIGN KEY (user_id) REFERENCES users(id),
    INDEX idx_updated_at (updated_at)
);
```

### Dirty Flags (for cascading updates)
Marks which entities need recomputation.

```sql
CREATE TABLE dirty_posts (
    post_id BIGINT PRIMARY KEY,
    reason VARCHAR(255),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (post_id) REFERENCES posts(id)
);

CREATE TABLE dirty_creators (
    user_id BIGINT PRIMARY KEY,
    reason VARCHAR(255),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (user_id) REFERENCES users(id)
);
```

---

## Write Path: Rating Submit/Edit

The critical transaction that maintains consistency.

```swift
func applyRatingUpdate(
    postID: Int,
    raterUserID: Int,
    newScores: RatingScores,
    expectedRevision: Int,
    db: Database
) throws -> PostRating {
    try db.transaction { transaction in
        // Step 1: Load and lock the old row
        let oldRating = try transaction.query(PostRating.self)
            .where(\.$postID == postID && \.$raterUserID == raterUserID)
            .withLocked()
            .first()
        
        let oldTotal = oldRating?.totalScore ?? 0
        let newTotal = newScores.computeTotal()
        
        // Step 2: Validate concurrency
        if let old = oldRating, old.revision != expectedRevision {
            throw ConcurrencyError.revisionMismatch
        }
        
        // Step 3: Overwrite or insert the rating
        let updatedRating: PostRating
        if let old = oldRating {
            updatedRating = PostRating(
                postID: postID,
                raterUserID: raterUserID,
                category1: newScores.category1,
                category2: newScores.category2,
                category3: newScores.category3,
                category4: newScores.category4,
                category5: newScores.category5,
                category6: newScores.category6,
                totalScore: newTotal,
                revision: old.revision + 1,
                isActive: true
            )
            try updatedRating.save(on: transaction)
        } else {
            updatedRating = PostRating(
                postID: postID,
                raterUserID: raterUserID,
                category1: newScores.category1,
                category2: newScores.category2,
                category3: newScores.category3,
                category4: newScores.category4,
                category5: newScores.category5,
                category6: newScores.category6,
                totalScore: newTotal,
                revision: 1,
                isActive: true
            )
            try updatedRating.save(on: transaction)
        }
        
        // Step 4: Mark post as dirty
        try transaction.query(DirtyPosts.self)
            .where(\.$postID == postID)
            .delete()
        
        let dirtyPost = DirtyPosts(
            postID: postID,
            reason: "Rating updated by user"
        )
        try dirtyPost.save(on: transaction)
        
        return updatedRating
    }
}
```

**Transaction Guarantees**:
- All-or-nothing: if anything fails, entire transaction rolls back
- No partial state: post_ratings updates atomically with dirty flag
- Locks old row: prevents concurrent edits from racing

---

## Aggregation Pipeline: The "Dirty Chain"

Driven by dirty flags. Simple, testable, separates concerns.

### Step 1: Post Aggregation

```swift
func aggregateDirtyPosts(db: Database) throws {
    let dirtyPostIDs = try db.query(DirtyPosts.self).map { $0.postID }
    
    for postID in dirtyPostIDs {
        let ratings = try db.query(PostRating.self)
            .where(\.$postID == postID && \.$isActive == true)
            .all()
        
        let aggregate = computePostAggregate(postRatingsForPost: ratings)
        
        try db.transaction { transaction in
            try aggregate.save(on: transaction)
            
            // Mark creator as dirty
            let post = try transaction.query(Post.self)
                .where(\.$id == postID)
                .first()!
            
            let dirtyCreator = DirtyCreators(
                userID: post.ownerUserID,
                reason: "Post aggregate updated"
            )
            try dirtyCreator.save(on: transaction)
            
            // Clear dirty post flag
            try transaction.query(DirtyPosts.self)
                .where(\.$postID == postID)
                .delete()
        }
    }
}
```

### Step 2: User Score Aggregation

```swift
func aggregateDirtyCreators(db: Database) throws {
    let dirtyCreatorIDs = try db.query(DirtyCreators.self).map { $0.userID }
    
    for creatorID in dirtyCreatorIDs {
        // Get all eligible post aggregates for this creator
        let postAggregates = try db.query(PostAggregate.self)
            .join(Post.self, on: \PostAggregate.$postID == \Post.$id)
            .where(\Post.$ownerUserID == creatorID)
            .where(\Post.$status == .official)
            .where(\Post.$deletedAt == nil)
            .all()
        
        let newScore = computeUserScore(eligiblePostAggregates: postAggregates)
        
        try db.transaction { transaction in
            let projection = try transaction.query(UserScoreProjection.self)
                .where(\.$userID == creatorID)
                .first() ?? UserScoreProjection(userID: creatorID)
            
            projection.score = newScore
            projection.eligiblePostCount = postAggregates.count
            try projection.save(on: transaction)
            
            // Clear dirty creator flag
            try transaction.query(DirtyCreators.self)
                .where(\.$userID == creatorID)
                .delete()
        }
    }
}
```

**Pipeline Flow**:
```
User edits rating
  ↓
applyRatingUpdate (writes post_ratings, marks post dirty)
  ↓
aggregateDirtyPosts (recomputes post aggregate, marks creator dirty)
  ↓
aggregateDirtyCreators (recomputes user score)
```

---

## Reconciliation Job: The Safety Net

Runs periodically (every 5-10 minutes). Detects and repairs drift.

```swift
func reconcileUserScores(db: Database) throws {
    let allCreators = try db.query(User.self).all()
    
    for creator in allCreators {
        // Recompute score from source truth
        let postAggregates = try db.query(PostAggregate.self)
            .join(Post.self, on: \PostAggregate.$postID == \Post.$id)
            .where(\Post.$ownerUserID == creator.id)
            .where(\Post.$status == .official)
            .where(\Post.$deletedAt == nil)
            .all()
        
        let recomputedScore = computeUserScore(eligiblePostAggregates: postAggregates)
        
        // Load current projection
        let currentProjection = try db.query(UserScoreProjection.self)
            .where(\.$userID == creator.id)
            .first()
        
        let currentScore = currentProjection?.score ?? 0
        
        // Detect drift
        if recomputedScore != currentScore {
            logger.warning(
                "Score drift detected",
                metadata: [
                    "user_id": .stringConvertible(creator.id),
                    "current_score": .stringConvertible(currentScore),
                    "recomputed_score": .stringConvertible(recomputedScore),
                    "drift": .stringConvertible(recomputedScore - currentScore)
                ]
            )
            
            // Repair projection
            let projection = currentProjection ?? UserScoreProjection(userID: creator.id)
            projection.score = recomputedScore
            projection.eligiblePostCount = postAggregates.count
            try projection.save(on: db)
        }
    }
}
```

**What This Catches**:
- Race condition in the write path
- Bug in aggregation logic
- Deleted posts that weren't cleaned up
- Eligibility rule changes
- Database corruption

---

## Concurrency & Idempotency

### Revision Numbers Prevent Stale Overwrites

Client sends:
```json
{
  "postID": 123,
  "raterUserID": 456,
  "newScores": { ... },
  "expectedRevision": 2
}
```

If revision doesn't match, request is rejected. Client retries and gets fresh revision.

### Idempotency Tokens (Optional but Recommended)

```swift
func applyRatingUpdate(
  postID: Int,
  raterUserID: Int,
  newScores: RatingScores,
  expectedRevision: Int,
  idempotencyToken: String,
  db: Database
) throws {
    // Check if we've already processed this token
    if let existingResult = try db.query(IdempotencyLog.self)
        .where(\.$idempotencyToken == idempotencyToken)
        .first() {
        return existingResult.result
    }
    
    let result = try applyRatingUpdate(...)
    
    try IdempotencyLog(
        idempotencyToken: idempotencyToken,
        result: result
    ).save(on: db)
    
    return result
}
```

**Prevents**:
- Duplicate requests from network retries
- Replayed requests from client-side issues

---

## Invariant: The Single Source of Truth

The system maintains one critical invariant:

```
For any creator C:
creatorUserScore(C)
=
sum(postAggregate(p).sumTotal for all official posts p owned by C)
=
sum(postRating.totalScore for all active ratings on official posts owned by C)
```

If this invariant fails, reconciliation repairs it.

---

## Example: Editing a Rating

### Initial State
```
Post P1 (owned by Creator U1):
  - Rating from User U2: totalScore = 42
  - Rating from User U3: totalScore = 30

Post P1 Aggregate:
  - sumTotal = 72
  - ratingCount = 2

Creator U1 Score Projection:
  - score = 72
```

### Event: User U2 Changes Rating 42 → 31

```
Step 1: applyRatingUpdate
  - Load POST_RATINGS row for (P1, U2)
  - Overwrite: totalScore 42 → 31
  - Increment revision: 1 → 2
  - Mark P1 dirty

Step 2: aggregateDirtyPosts
  - Load all ratings for P1: [31 (U2), 30 (U3)]
  - Compute aggregate: sumTotal = 61, ratingCount = 2
  - Save to POST_RATING_AGGREGATES
  - Mark Creator U1 dirty

Step 3: aggregateDirtyCreators
  - Load all official posts by U1: [P1]
  - Load aggregates: [P1 = 61]
  - Compute user score: 61
  - Save to USER_SCORE_PROJECTION
  - Update Creator U1 score: 72 → 61

Final State:
  - Post P1 Aggregate: sumTotal = 61 ✓
  - Creator U1 Score: 61 ✓
  - No double-counting, no inflation ✓
```

---

## Testing Strategy

### Unit Tests (Pure Functions)

```swift
func testComputeUserScore() {
    let aggregates = [
        PostAggregate(postID: 1, sumTotal: 50),
        PostAggregate(postID: 2, sumTotal: 30)
    ]
    
    let score = computeUserScore(eligiblePostAggregates: aggregates)
    XCTAssertEqual(score, 80)
}

func testComputePostAggregate() {
    let ratings = [
        PostRating(postID: 1, totalScore: 25),
        PostRating(postID: 1, totalScore: 15)
    ]
    
    let agg = computePostAggregate(postRatingsForPost: ratings)
    XCTAssertEqual(agg.sumTotal, 40)
    XCTAssertEqual(agg.ratingCount, 2)
}
```

### Integration Tests (Write Path)

```swift
func testRatingEditUpdatesCreatorScore() {
    // Setup
    let creator = User(...)
    let post = Post(ownerUserID: creator.id, status: .official)
    let rating = PostRating(postID: post.id, raterUserID: 999, totalScore: 50)
    
    // Initial state
    XCTAssertEqual(creator.score, 50)
    
    // Edit rating
    try applyRatingUpdate(
        postID: post.id,
        raterUserID: 999,
        newScores: RatingScores(totalScore: 30),
        expectedRevision: 1
    )
    
    // Verify
    let updatedScore = try creator.getScore()
    XCTAssertEqual(updatedScore, 30)
}
```

### Reconciliation Tests

```swift
func testReconciliationRepairsDrift() {
    // Manually corrupt score
    creator.score = 999
    
    // Run reconciliation
    try reconcileUserScores(db: db)
    
    // Verify repaired
    let repaired = try creator.getScore()
    XCTAssertEqual(repaired, 50) // Correct value
}
```

---

## Performance & Scaling

### Will Pure Functions Scale?

**Yes**, with these caveats:

1. **At small scale (< 1M posts)**
   - Pure recomputation is perfectly fine
   - No optimization needed
   - Aggregation jobs run in seconds

2. **At medium scale (1M - 10M posts)**
   - Per-post aggregation stays fast (few seconds)
   - Per-creator aggregation needs indexing on owner_user_id
   - Reconciliation may take minutes but runs in background
   - Dirty flags prevent recomputing all posts

3. **At large scale (> 10M posts)**
   - Batch dirty posts in chunks
   - Use parallel aggregation jobs
   - Consider read replicas for reconciliation
   - Archive old posts to separate table

**Optimization Path** (if needed later):
```swift
// Instead of recompute, apply deltas
delta = newTotal - oldTotal
postAggregate.sumTotal += delta
postAggregate.ratingCount += deltaCount
```

But only optimize if reconciliation shows this is bottleneck. Pure approach is correct.

### Query Optimization

```sql
-- Index for finding dirty posts
CREATE INDEX idx_dirty_posts_created_at ON dirty_posts(created_at);

-- Index for creator score rebuild
CREATE INDEX idx_post_rating_aggregates_owner_user_id 
  ON post_rating_aggregates(owner_user_id);

-- Index for rating updates
CREATE INDEX idx_post_ratings_updated_at 
  ON post_ratings(updated_at);
```

---

## Monitoring & Observability

### Metrics to Track

```swift
// Drift detection
histogram("score_drift_magnitude", delta)
counter("reconciliation_repairs", count)

// Latency
timer("rating_update_duration")
timer("post_aggregation_duration")
timer("creator_aggregation_duration")

// Volume
counter("ratings_submitted")
counter("ratings_edited")
gauge("dirty_posts_pending")
gauge("dirty_creators_pending")
```

### Alerts

```
if reconciliation_repairs > 0 per hour:
  page on-call (indicates bugs or race conditions)

if score_drift_magnitude > 100:
  page on-call (indicates corruption)

if dirty_posts_pending > 10000:
  page on-call (aggregation job falling behind)
```

---

## Summary: Design Principles

1. **Source of truth is atomic**: `post_ratings` is the only truth. Everything else is derived.
2. **Pure transformations**: No side effects, deterministic, testable.
3. **Eventual consistency**: Writes mark dirty, aggregation catches up, reconciliation ensures invariant.
4. **Idempotent operations**: Safe to replay, safe to retry, safe to run multiple times.
5. **Monitored**: Drift detection and repair are first-class concerns, not afterthoughts.

This design prevents the accumulation bug you worried about. Users can edit ratings up and down, and the system will always converge to the correct value.
