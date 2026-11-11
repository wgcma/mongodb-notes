# MongoDB Indexes: A Complete Guide

**Lecture Notes - Understanding MongoDB Indexes**

---

## Table of Contents
1. [What Are Indexes?](#1-what-are-indexes)
2. [B-Trees: The Engine Behind Indexes](#2-b-trees-the-engine-behind-indexes)
3. [Index Storage and Collections](#3-index-storage-and-collections)
4. [Types of Indexes](#4-types-of-indexes)
5. [Practical Examples](#5-practical-examples)
6. [Troubleshooting](#6-troubleshooting)

---

## 1. What Are Indexes?

### The Library Analogy

Imagine you're in a massive library with 10 million books, and I ask you to find a book titled "MongoDB for Beginners." You have two choices:

**Option A: No Index (Collection Scan)**
- Start at shelf 1, book 1
- Read every single title
- Check if it matches "MongoDB for Beginners"
- Move to the next book
- Repeat 10 million times... 😴

**Option B: Use the Library's Card Catalog (Index)**
- Go straight to the card catalog
- Look up "M" section
- Find "MongoDB for Beginners"
- Note the location: "Aisle 42, Shelf 7, Position 3"
- Walk directly there
- Done in seconds! ✨

**That's exactly what a MongoDB index does for your database.**

### The Formal Definition

> **An index is a specialized data structure that stores a small portion of your collection's data in an easy-to-traverse form.**

Instead of scanning every document in your collection (like reading every book), MongoDB can use the index to quickly locate the documents that match your query.

### Why Do We Need Indexes?

Without indexes:
```javascript
// Find a user by email in 10 million documents
db.users.find({ email: "john@example.com" })
// MongoDB scans ALL 10 million documents 😱
// Time: Could take seconds or even minutes
```

With an index on `email`:
```javascript
// Same query with an index
db.users.find({ email: "john@example.com" })
// MongoDB uses the index to jump directly to the document
// Time: Milliseconds! ⚡
```

### The Trade-off (There's Always a Catch!)

Indexes are powerful, but they come with costs:

| Benefit | Cost |
|---------|------|
| ⚡ Faster reads | 💾 Uses disk space |
| 🎯 Efficient queries | ⏱️ Slower writes (index must be updated) |
| 📊 Better sorting | 🧠 Uses memory (RAM) |

**Golden Rule:** Index the fields you query frequently, but don't index everything!

---

## 2. B-Trees: The Engine Behind Indexes

### What is a B-Tree?

B-Tree stands for "**Balanced Tree**" (not "Binary Tree" as many think!). It's the secret sauce that makes indexes so fast.

### How Does a B-Tree Work?

Let's use a simple example. Imagine we have a collection of users with ages:

```javascript
// Collection: users
{ _id: 1, name: "Alice", age: 25 }
{ _id: 2, name: "Bob", age: 30 }
{ _id: 3, name: "Charlie", age: 20 }
{ _id: 4, name: "Diana", age: 35 }
{ _id: 5, name: "Eve", age: 28 }
{ _id: 6, name: "Frank", age: 22 }
{ _id: 7, name: "Grace", age: 40 }
```

#### Without Index: Linear Scan

```
Query: Find age = 30

Step 1: Check _id: 1, age: 25 ❌
Step 2: Check _id: 2, age: 30 ✅ FOUND!
Result: Checked 2 documents
```

Bad case:
```
Query: Find age = 40

Step 1: Check _id: 1, age: 25 ❌
Step 2: Check _id: 2, age: 30 ❌
Step 3: Check _id: 3, age: 20 ❌
Step 4: Check _id: 4, age: 35 ❌
Step 5: Check _id: 5, age: 28 ❌
Step 6: Check _id: 6, age: 22 ❌
Step 7: Check _id: 7, age: 40 ✅ FOUND!
Result: Checked ALL 7 documents
```

#### With B-Tree Index

Now let's create an index on `age`:
```javascript
db.users.createIndex({ age: 1 })
```

MongoDB builds a B-Tree that looks like this:

```
                    [30]
                   /    \
                  /      \
              [22, 25]   [35, 40]
             /  |   \    /  |   \
           20  22  25  28  35  40
           |   |   |   |   |   |
          doc3 doc6 doc1 doc5 doc4 doc7
```

**How the B-Tree Search Works:**

```
Query: Find age = 35

Step 1: Start at root [30]
        35 > 30? YES → Go RIGHT

Step 2: Check [35, 40]
        35 == 35? YES → Found pointer to doc4!

Result: Only 2 comparisons instead of 7!
```

### B-Tree Properties (The Magic Rules)

1. **Always Balanced**: Every path from root to leaf has the same length
   - No matter how much data you add, search time stays consistent
   
2. **Sorted Order**: Keys are stored in sorted order
   - Makes range queries (`age > 25 AND age < 35`) extremely fast
   
3. **Multiple Keys Per Node**: Unlike binary trees, each node can hold many keys
   - Reduces tree height
   - Fewer disk reads (disk I/O is expensive!)

4. **Self-Balancing**: Automatically reorganizes when you insert/delete
   - You never have to worry about "unbalanced" trees

### Visual Example: Finding age = 28

```
Level 1 (Root):       [30]
                     /    \
                Is 28 < 30? YES, go LEFT

Level 2:          [22, 25]
                 /  |   \
              Is 28 > 25? YES, go RIGHT

Level 3:           [28]
                    |
                 FOUND! Points to doc5 (Eve)
```

**With millions of documents:**
- Without index: Check up to 1,000,000 documents
- With B-Tree index: Check about log₂(1,000,000) ≈ 20 nodes!

That's why indexes are so powerful! 🚀

### Why B-Trees Instead of Hash Tables?

You might wonder: "Why not use hash tables? They're O(1)!"

**Hash tables** are great for exact matches:
```javascript
db.users.find({ email: "john@example.com" }) // Hash table: Perfect!
```

But terrible for ranges:
```javascript
db.users.find({ age: { $gt: 25, $lt: 35 } }) // Hash table: Useless! 😞
```

**B-Trees** handle both:
- Exact matches: Very fast (O(log n))
- Range queries: Very fast (O(log n + k), where k = results)
- Sorting: Natural (data already sorted!)

---

## 3. Index Storage and Collections

### Where Are Indexes Stored?

When you create an index, MongoDB stores it in a special **index collection** alongside your data collection.

```
Your Database:
├── users (collection)           ← Your actual data
│   ├── document 1
│   ├── document 2
│   └── ...
│
└── users.$age_1 (index)         ← Index on age field
    └── B-Tree structure
```

### Index File Structure

```javascript
// When you create an index
db.users.createIndex({ email: 1 })

// MongoDB creates:
{
  name: "email_1",           // Index name
  key: { email: 1 },         // Indexed field (1 = ascending)
  ns: "mydb.users",          // Namespace (database.collection)
  v: 2,                      // Index version
  background: false          // Build mode
}
```

The actual index file stores:
```
email_1 Index (B-Tree):
┌─────────────────────┬──────────────┐
│ Index Key           │ Document Ref │
├─────────────────────┼──────────────┤
│ "alice@example.com" │ → _id: 1     │
│ "bob@example.com"   │ → _id: 2     │
│ "charlie@ex.com"    │ → _id: 3     │
└─────────────────────┴──────────────┘
```

### Memory and Disk Usage

**Indexes use TWO types of storage:**

#### 1. Disk Storage (Permanent)
- Index files are stored on disk
- Size depends on: field type, number of documents, cardinality

Example:
```javascript
// Collection stats
db.users.stats()

{
  size: 100000000,              // 100 MB of data
  indexSize: 20000000,          // 20 MB of indexes
  totalIndexSize: 20000000,
  indexes: 3                    // Number of indexes
}
```

#### 2. RAM (Working Set)
- MongoDB tries to keep frequently-used index portions in RAM
- This is THE key to performance!

```
RAM (8 GB available)
┌──────────────────────────────┐
│ Most Recently Used Indexes:  │
├──────────────────────────────┤
│ users.email_1    (5 MB)      │
│ orders.date_1    (10 MB)     │
│ products.sku_1   (3 MB)      │
├──────────────────────────────┤
│ Free RAM: 7.982 GB           │
└──────────────────────────────┘
```

**Golden Rule:** Your working set (active indexes + active data) should fit in RAM!

### How Much Space Does an Index Use?

Rough formula:
```
Index Size ≈ (Average Key Size + 8 bytes) × Number of Documents
```

Example:
```javascript
// 1 million users, email field averages 30 bytes
Index Size ≈ (30 + 8) × 1,000,000
         ≈ 38 MB

// Compound index on {lastName: 1, firstName: 1}
// lastName avg 15 bytes, firstName avg 12 bytes
Index Size ≈ (15 + 12 + 8) × 1,000,000
         ≈ 35 MB
```

### Checking Index Size

```javascript
// Get index sizes for a collection
db.users.stats().indexSizes

// Output:
{
  "_id_": 5242880,           // 5 MB (default _id index)
  "email_1": 10485760,       // 10 MB
  "age_1": 2097152           // 2 MB
}

// Total indexes for this collection: 17 MB
```

### The Default _id Index

**Every collection automatically gets one index:**

```javascript
db.users.getIndexes()

[
  {
    v: 2,
    key: { _id: 1 },
    name: "_id_"
  }
]
```

**Important facts about _id index:**
- ✅ Created automatically
- ✅ Unique by default
- ✅ Cannot be dropped
- ✅ Ensures fast lookups by _id

---

## 4. Types of Indexes

MongoDB offers many types of indexes for different use cases. Let's explore each one!

### 4.1 Single Field Index

**The most basic index type.**

```javascript
// Create index on a single field
db.users.createIndex({ email: 1 })
```

**Use case:** Fast lookups on one field
```javascript
// This query uses the email index
db.users.find({ email: "alice@example.com" })
// Fast! ⚡

// This query does NOT use the email index
db.users.find({ age: 25 })
// Slow (collection scan) 🐢
```

**Sort direction (1 vs -1):**
```javascript
// Ascending (1)
db.users.createIndex({ age: 1 })
// Sorted: 18, 20, 22, 25, 30, 35, 40

// Descending (-1)
db.users.createIndex({ age: -1 })
// Sorted: 40, 35, 30, 25, 22, 20, 18
```

**When sort direction matters:**
```javascript
// For single-field indexes, direction doesn't matter much
db.users.find().sort({ age: 1 })  // Uses age_1 index
db.users.find().sort({ age: -1 }) // Also uses age_1 index (reversed)
```

---

### 4.2 Compound Index

**Index on multiple fields in a specific order.**

```javascript
// Create compound index
db.users.createIndex({ lastName: 1, firstName: 1 })
```

**This index contains:**
```
Compound Index (lastName_1_firstName_1):
┌────────────┬───────────┬──────────────┐
│ lastName   │ firstName │ Document Ref │
├────────────┼───────────┼──────────────┤
│ "Anderson" │ "Alice"   │ → _id: 1     │
│ "Anderson" │ "Bob"     │ → _id: 2     │
│ "Brown"    │ "Charlie" │ → _id: 3     │
│ "Brown"    │ "Diana"   │ → _id: 4     │
└────────────┴───────────┴──────────────┘
```

**The ESR Rule (Equality, Sort, Range)**

This is the MOST important rule for compound indexes!

```
E = Equality filters    (field = value)
S = Sort fields         (sort by field)
R = Range filters       (field > value, field < value)

Optimal Order: E → S → R
```

**Example:**
```javascript
// Query: Find users named "Smith", aged 25-35, sorted by createdDate
db.users.find({
  lastName: "Smith",        // E: Equality
  age: { $gte: 25, $lte: 35 }  // R: Range
}).sort({ createdDate: 1 }) // S: Sort

// Optimal index (ESR order):
db.users.createIndex({
  lastName: 1,      // E: Equality first
  createdDate: 1,   // S: Sort second
  age: 1            // R: Range last
})
```

**Why ESR order matters:**

```javascript
// BAD: Range first
db.users.createIndex({ age: 1, lastName: 1, createdDate: 1 })
// Problem: After filtering age range, lastName is scattered!

// GOOD: ESR order
db.users.createIndex({ lastName: 1, createdDate: 1, age: 1 })
// After lastName filter, data is localized and sorted!
```

**Prefix Rule for Compound Indexes:**

A compound index can support queries on its **prefixes**:

```javascript
// Index created:
db.users.createIndex({ a: 1, b: 1, c: 1 })

// This index supports queries on:
✅ { a: 1 }                  // Prefix: a
✅ { a: 1, b: 1 }            // Prefix: a, b
✅ { a: 1, b: 1, c: 1 }      // Full index
❌ { b: 1 }                  // NOT a prefix
❌ { c: 1 }                  // NOT a prefix
❌ { b: 1, c: 1 }            // NOT a prefix
```

**Real example:**
```javascript
// One index to rule them all!
db.orders.createIndex({ 
  customerId: 1, 
  orderDate: 1, 
  status: 1 
})

// Supports these queries:
db.orders.find({ customerId: 123 })
db.orders.find({ customerId: 123, orderDate: { $gte: today } })
db.orders.find({ customerId: 123, orderDate: today, status: "shipped" })

// But NOT these:
db.orders.find({ orderDate: today })           // Needs orderDate_1
db.orders.find({ status: "shipped" })          // Needs status_1
```

---

### 4.3 Multikey Index

**Automatically created when you index an array field.**

```javascript
// Document with array
{
  _id: 1,
  name: "Alice",
  tags: ["mongodb", "databases", "nosql"]
}

// Create index on array field
db.articles.createIndex({ tags: 1 })
```

**MongoDB creates one index entry per array element:**

```
Multikey Index (tags_1):
┌────────────┬──────────────┐
│ Index Key  │ Document Ref │
├────────────┼──────────────┤
│ "mongodb"  │ → _id: 1     │  ← All three entries
│ "databases"│ → _id: 1     │  ← point to same
│ "nosql"    │ → _id: 1     │  ← document!
└────────────┴──────────────┘
```

**Queries that use multikey indexes:**

```javascript
// Find articles with "mongodb" tag
db.articles.find({ tags: "mongodb" })
// Uses index! Fast! ⚡

// Find articles with multiple tags
db.articles.find({ tags: { $in: ["mongodb", "databases"] } })
// Uses index! Fast! ⚡

// Find articles with all tags
db.articles.find({ tags: { $all: ["mongodb", "nosql"] } })
// Uses index, but slower (must check both)
```

**Important limitation:**

```javascript
// ❌ CANNOT have multiple array fields in compound index
db.articles.createIndex({ 
  tags: 1,      // Array field
  categories: 1 // Another array field
})
// Error: cannot index parallel arrays

// ✅ CAN mix array and non-array fields
db.articles.createIndex({ 
  author: 1,    // Not an array
  tags: 1       // Array field
})
// This works fine!
```

**Cost of multikey indexes:**

```javascript
// Document with 100 tags
{ _id: 1, tags: ["tag1", "tag2", ..., "tag100"] }

// Creates 100 index entries!
// More storage, slower inserts/updates
```

---

### 4.4 Partial Index

**Index only documents that match a filter.**

**Why use partial indexes?**
- Save disk space
- Save RAM
- Faster index builds
- Perfect for queries with common filters

```javascript
// Only index active users
db.users.createIndex(
  { email: 1 },
  { 
    partialFilterExpression: { 
      status: "active" 
    } 
  }
)
```

**What this does:**

```javascript
// Documents in collection:
{ _id: 1, email: "alice@ex.com", status: "active" }   // ✅ Indexed
{ _id: 2, email: "bob@ex.com", status: "active" }     // ✅ Indexed
{ _id: 3, email: "charlie@ex.com", status: "inactive" } // ❌ Not indexed
{ _id: 4, email: "diana@ex.com", status: "banned" }   // ❌ Not indexed

// Partial index only contains:
email_1 Partial Index:
┌──────────────────┬──────────────┐
│ "alice@ex.com"   │ → _id: 1     │
│ "bob@ex.com"     │ → _id: 2     │
└──────────────────┴──────────────┘
// Much smaller! Only 2 entries instead of 4
```

**Query must include filter to use partial index:**

```javascript
// ✅ Uses partial index (includes status: "active")
db.users.find({ 
  email: "alice@ex.com", 
  status: "active" 
})

// ❌ Does NOT use partial index (missing status filter)
db.users.find({ 
  email: "alice@ex.com" 
})
// Falls back to collection scan!
```

**Advanced partial filters:**

```javascript
// Index only users over 18
db.users.createIndex(
  { name: 1 },
  { partialFilterExpression: { age: { $gte: 18 } } }
)

// Index only premium orders over $100
db.orders.createIndex(
  { customerId: 1, orderDate: 1 },
  { 
    partialFilterExpression: { 
      status: "completed",
      total: { $gte: 100 }
    } 
  }
)

// Index only documents with specific field existing
db.products.createIndex(
  { sku: 1 },
  { partialFilterExpression: { discontinued: { $exists: false } } }
)
```

**Space savings example:**

```javascript
// 10 million users, only 100,000 are premium
// Without partial index:
//   Index size: ~380 MB (all 10M users)

// With partial index (premium only):
db.users.createIndex(
  { userId: 1, lastLogin: 1 },
  { partialFilterExpression: { accountType: "premium" } }
)
//   Index size: ~3.8 MB (only 100K premium users)
//   Savings: 99% reduction! 🎉
```

---

### 4.5 Unique Index

**Enforces uniqueness constraint on field(s).**

```javascript
// Ensure email is unique
db.users.createIndex({ email: 1 }, { unique: true })
```

**What happens:**

```javascript
// First insert: OK
db.users.insertOne({ name: "Alice", email: "alice@example.com" })
// Success! ✅

// Second insert with same email: FAILS
db.users.insertOne({ name: "Bob", email: "alice@example.com" })
// Error: E11000 duplicate key error
```

**Unique compound indexes:**

```javascript
// Combination must be unique
db.users.createIndex({ 
  firstName: 1, 
  lastName: 1 
}, { unique: true })

// These are OK (different combinations):
{ firstName: "John", lastName: "Smith" }   // ✅
{ firstName: "John", lastName: "Doe" }     // ✅ (different lastName)
{ firstName: "Jane", lastName: "Smith" }   // ✅ (different firstName)

// This FAILS (duplicate combination):
{ firstName: "John", lastName: "Smith" }   // ❌ Already exists!
```

**Handling null values:**

```javascript
db.users.createIndex({ phoneNumber: 1 }, { unique: true })

// First document without phoneNumber: OK
db.users.insertOne({ name: "Alice" })  // phoneNumber is null
// ✅ Success

// Second document without phoneNumber: FAILS!
db.users.insertOne({ name: "Bob" })    // phoneNumber is null again
// ❌ Error: null is considered a value, and it's not unique!
```

**Solution: Partial + Unique (Sparse-like behavior)**

```javascript
// Only enforce uniqueness when field exists
db.users.createIndex(
  { phoneNumber: 1 },
  { 
    unique: true,
    partialFilterExpression: { phoneNumber: { $exists: true } }
  }
)

// Now multiple documents can have missing phoneNumber
db.users.insertOne({ name: "Alice" })  // ✅ OK
db.users.insertOne({ name: "Bob" })    // ✅ OK
db.users.insertOne({ name: "Charlie" }) // ✅ OK

// But duplicate phoneNumbers still fail
db.users.insertOne({ name: "Diana", phoneNumber: "555-1234" })  // ✅ OK
db.users.insertOne({ name: "Eve", phoneNumber: "555-1234" })    // ❌ Duplicate!
```

---

### 4.6 TTL Index (Time To Live)

**Automatically delete documents after a specified time.**

```javascript
// Delete documents 24 hours after createdAt
db.sessions.createIndex(
  { createdAt: 1 },
  { expireAfterSeconds: 86400 }  // 24 hours = 86400 seconds
)
```

**How it works:**

```javascript
// Document inserted at 2026-10-01 10:00:00
db.sessions.insertOne({
  userId: 123,
  token: "abc123",
  createdAt: new Date()  // Must be a Date object!
})

// MongoDB's TTL monitor checks every 60 seconds
// At 2026-10-02 10:01:00 (after 24 hours + 1 minute):
//   → Document is automatically deleted! 🗑️
```

**Important TTL rules:**

1. **Field must be a Date or array of Dates**
```javascript
// ✅ WORKS
{ createdAt: new Date() }
{ createdAt: ISODate("2026-10-01T10:00:00Z") }

// ❌ DOESN'T WORK
{ createdAt: "2026-10-01" }        // String, not Date
{ createdAt: 1696156800000 }       // Timestamp number, not Date
```

2. **TTL monitor runs every 60 seconds**
```javascript
// Document expires at exactly 10:00:00
// But might not be deleted until 10:01:00
// Don't rely on exact timing!
```

3. **One TTL index per collection**
```javascript
// ❌ Can't have multiple TTL indexes on same collection
db.sessions.createIndex({ createdAt: 1 }, { expireAfterSeconds: 3600 })
db.sessions.createIndex({ lastAccess: 1 }, { expireAfterSeconds: 7200 })
// Only one will work as TTL!
```

**Use cases:**

```javascript
// Session cleanup (expire after 1 hour of inactivity)
db.sessions.createIndex(
  { lastAccess: 1 },
  { expireAfterSeconds: 3600 }
)

// Log rotation (keep logs for 7 days)
db.logs.createIndex(
  { timestamp: 1 },
  { expireAfterSeconds: 604800 }  // 7 days
)

// Verification codes (expire after 10 minutes)
db.verificationCodes.createIndex(
  { createdAt: 1 },
  { expireAfterSeconds: 600 }
)
```

---

### 4.7 Text Index

**Full-text search on string fields.**

```javascript
// Create text index
db.articles.createIndex({ title: "text", content: "text" })
```

**Search with text index:**

```javascript
// Search for "mongodb" anywhere in title or content
db.articles.find({ $text: { $search: "mongodb" } })

// Search for "mongodb" OR "database"
db.articles.find({ $text: { $search: "mongodb database" } })

// Search for exact phrase
db.articles.find({ $text: { $search: "\"replica set\"" } })

// Exclude words with minus sign
db.articles.find({ $text: { $search: "mongodb -atlas" } })
// Finds "mongodb" but NOT "atlas"
```

**Text score (relevance ranking):**

```javascript
db.articles.find(
  { $text: { $search: "mongodb database" } },
  { score: { $meta: "textScore" } }
).sort({ score: { $meta: "textScore" } })

// Returns results sorted by relevance!
```

**Limitations:**
- Only one text index per collection
- Can't combine with other index types in same index
- Slower than regular indexes
- Not suitable for exact matches (use regular index instead)

---

### 4.8 Geospatial Indexes

**For location-based queries.**

#### 2dsphere Index (Earth-like sphere)

```javascript
// Create geospatial index
db.places.createIndex({ location: "2dsphere" })

// Document format (GeoJSON)
db.places.insertOne({
  name: "Statue of Liberty",
  location: {
    type: "Point",
    coordinates: [-74.0445, 40.6892]  // [longitude, latitude]
  }
})
```

**Geospatial queries:**

```javascript
// Find places within 5000 meters of a point
db.places.find({
  location: {
    $near: {
      $geometry: {
        type: "Point",
        coordinates: [-74.0060, 40.7128]  // Times Square
      },
      $maxDistance: 5000  // 5 km
    }
  }
})

// Find places within a polygon
db.places.find({
  location: {
    $geoWithin: {
      $geometry: {
        type: "Polygon",
        coordinates: [[
          [-74.1, 40.7],
          [-73.9, 40.7],
          [-73.9, 40.8],
          [-74.1, 40.8],
          [-74.1, 40.7]
        ]]
      }
    }
  }
})
```

---

### 4.9 Hashed Index

**Hash the field value for even distribution (used in sharding).**

```javascript
// Create hashed index
db.users.createIndex({ _id: "hashed" })
```

**What happens:**

```javascript
// Regular index stores actual values:
_id: 1  → 1
_id: 2  → 2
_id: 3  → 3

// Hashed index stores hash values:
_id: 1  → hash(1) = 0x7a3b2c1d
_id: 2  → hash(2) = 0x9f4e3a2b
_id: 3  → hash(3) = 0x1c8d7e5f
```

**Use cases:**
- ✅ Sharding (distribute data evenly across shards)
- ❌ NOT for range queries ($gt, $lt)
- ❌ NOT for sorting

---

## 5. Practical Examples

### Example 1: E-commerce Product Search

**Scenario:** Online store with 1 million products

```javascript
// Sample document
{
  _id: ObjectId("..."),
  sku: "LAPTOP-001",
  name: "Dell XPS 13",
  category: "Electronics",
  price: 999.99,
  inStock: true,
  tags: ["laptop", "dell", "ultrabook"],
  createdAt: ISODate("2026-01-15"),
  rating: 4.5
}
```

**Common queries:**

**Query 1: Find by SKU**
```javascript
// Query
db.products.find({ sku: "LAPTOP-001" })

// Index
db.products.createIndex({ sku: 1 }, { unique: true })
// Why: Unique lookups, should be fast
```

**Query 2: Browse category, sorted by price**
```javascript
// Query
db.products.find({ 
  category: "Electronics",
  inStock: true 
}).sort({ price: 1 })

// Index (ESR rule!)
db.products.createIndex({ 
  category: 1,    // E: Equality
  inStock: 1,     // E: Equality
  price: 1        // S: Sort
})
```

**Query 3: Search by tags**
```javascript
// Query
db.products.find({ tags: "laptop" })

// Index
db.products.createIndex({ tags: 1 })
// Automatically becomes multikey index
```

**Query 4: Recently added products**
```javascript
// Query
db.products.find({ 
  createdAt: { $gte: lastWeek } 
}).sort({ createdAt: -1 })

// Index
db.products.createIndex({ createdAt: -1 })
// -1 for descending (newest first)
```

---

### Example 2: Social Media Posts

**Scenario:** Twitter-like feed

```javascript
// Sample document
{
  _id: ObjectId("..."),
  userId: 12345,
  content: "Loving MongoDB indexes!",
  timestamp: ISODate("2026-10-01T14:30:00Z"),
  likes: 42,
  hashtags: ["mongodb", "databases"],
  isPublic: true
}
```

**Query: User's timeline (most common query)**
```javascript
// Get user's posts, newest first
db.posts.find({ 
  userId: 12345,
  isPublic: true 
}).sort({ timestamp: -1 }).limit(20)

// Optimal index
db.posts.createIndex({ 
  userId: 1,      // E: Equality
  isPublic: 1,    // E: Equality
  timestamp: -1   // S: Sort (descending for newest first)
})
```

**Query: Trending posts (high engagement)**
```javascript
// Get posts from last 24 hours with most likes
db.posts.find({
  timestamp: { $gte: yesterday },
  likes: { $gte: 100 }
}).sort({ likes: -1 })

// Optimal index
db.posts.createIndex({
  timestamp: 1,   // R: Range (even though it comes first, it's a time window)
  likes: -1       // S: Sort by engagement
})
```

---

### Example 3: User Authentication

**Scenario:** User login system

```javascript
// Sample document
{
  _id: ObjectId("..."),
  email: "alice@example.com",
  passwordHash: "...",
  status: "active",
  lastLogin: ISODate("2026-10-01T10:00:00Z"),
  createdAt: ISODate("2026-01-01T00:00:00Z")
}
```

**Indexes needed:**

```javascript
// 1. Email lookup (login)
db.users.createIndex({ email: 1 }, { unique: true })

// 2. Only index active users (partial index)
db.users.createIndex(
  { email: 1 },
  { 
    unique: true,
    partialFilterExpression: { status: "active" }
  }
)
// Smaller index, faster queries on active users
```

---

## 6. Troubleshooting

### Problem 1: Query is Slow

**Step 1: Check if index is being used**

```javascript
// Add .explain("executionStats") to your query
db.users.find({ email: "alice@example.com" }).explain("executionStats")
```

**Look for:**
```javascript
{
  executionStats: {
    executionSuccess: true,
    executionTimeMillis: 1250,  // ⚠️ Slow! > 100ms
    totalDocsExamined: 1000000, // ⚠️ Scanned 1M docs!
    totalKeysExamined: 0,       // ⚠️ No index used!
    stage: "COLLSCAN"           // ⚠️ Collection scan = bad!
  }
}
```

**Good query (using index):**
```javascript
{
  executionStats: {
    executionTimeMillis: 5,     // ✅ Fast!
    totalDocsExamined: 1,       // ✅ Only 1 doc examined
    totalKeysExamined: 1,       // ✅ Used index
    stage: "IXSCAN"             // ✅ Index scan = good!
  }
}
```

**Step 2: Create the missing index**

```javascript
// If COLLSCAN appears, create index on queried field
db.users.createIndex({ email: 1 })
```

---

### Problem 2: Index Exists But Not Being Used

**Common reasons:**

**Reason 1: Query doesn't match index prefix**

```javascript
// Index exists:
db.users.createIndex({ lastName: 1, firstName: 1 })

// This query CANNOT use the index:
db.users.find({ firstName: "John" })
// ❌ firstName is not a prefix!

// Solution: Create separate index
db.users.createIndex({ firstName: 1 })
```

**Reason 2: Using negation or inequality**

```javascript
// Index exists:
db.users.createIndex({ status: 1 })

// This query might not use index efficiently:
db.users.find({ status: { $ne: "active" } })
// Problem: $ne, $nin often cause collection scan

// Solution: Reverse the logic
db.users.find({ status: { $in: ["inactive", "banned", "deleted"] } })
```

**Reason 3: Data type mismatch**

```javascript
// Index on numeric field:
db.products.createIndex({ price: 1 })

// Query with string:
db.products.find({ price: "99.99" })
// ❌ Won't use index! "99.99" (string) ≠ 99.99 (number)

// Solution: Use correct type
db.products.find({ price: 99.99 })
```

---

### Problem 3: Too Many Indexes

**Symptoms:**
- Slow writes
- High disk usage
- High memory usage

**Check how many indexes you have:**

```javascript
db.users.getIndexes()
// If you see > 5 indexes, review them!
```

**Solution: Remove unused indexes**

```javascript
// 1. Find unused indexes (requires MongoDB 4.4+)
db.users.aggregate([
  { $indexStats: {} }
])
// Look at "accesses.ops" field
// If ops = 0, index is never used!

// 2. Drop unused index
db.users.dropIndex("unusedIndex_1")
```

**Guidelines:**
- ✅ Keep: 3-5 well-designed indexes per collection
- ⚠️ Review: 6-10 indexes
- ❌ Too many: > 10 indexes

---

### Problem 4: Writes are Slow After Adding Index

**Why?** Every write must update all indexes.

**Example:**
```javascript
// Collection with 10 indexes
db.users.insertOne({ name: "Alice", email: "alice@ex.com" })

// Behind the scenes:
// 1. Insert document         (1 write)
// 2. Update _id index         (1 write)
// 3. Update email index       (1 write)
// 4. Update name index        (1 write)
// 5. Update index 4-10        (7 writes)
// Total: 10 writes for 1 insert!
```

**Solution:**
- Remove unnecessary indexes
- Use partial indexes (fewer documents = fewer updates)
- Consider write-heavy vs read-heavy workload

---

### Problem 5: Index Size Grows Too Large

**Check index size:**

```javascript
db.users.stats().indexSizes

// Output:
{
  "_id_": 5242880,           // 5 MB
  "email_1": 15728640,       // 15 MB
  "profile_text": 104857600  // ⚠️ 100 MB! Too large!
}
```

**Solutions:**

**Solution 1: Use partial index**
```javascript
// Only index active users (reduce by 90%)
db.users.createIndex(
  { profile: "text" },
  { partialFilterExpression: { status: "active" } }
)
```

**Solution 2: Index only necessary fields**
```javascript
// Instead of full compound index:
db.orders.createIndex({ 
  customerId: 1, 
  productId: 1, 
  orderDate: 1, 
  status: 1,
  total: 1 
})  // 5 fields = large!

// Analyze queries and create targeted index:
db.orders.createIndex({ 
  customerId: 1, 
  orderDate: 1 
})  // 2 fields = smaller!
```

---

### Problem 6: Cannot Create Index (Out of Memory)

**Error:**
```
Executor error during createIndexes :: caused by :: 
Sort operation used more than the maximum allowed memory
```

**Why?** Building index requires sorting, which uses RAM.

**Solution 1: Background index build**
```javascript
// Build index in background (slower, but doesn't block)
db.users.createIndex(
  { email: 1 },
  { background: true }
)
```

**Solution 2: Increase sort memory limit**
```javascript
// MongoDB 4.4+ (use server parameter)
db.adminCommand({
  setParameter: 1,
  internalQueryMaxBlockingSortMemoryUsageBytes: 335544320  // 320 MB
})
```

**Solution 3: Build index on secondary, then promote**
```
1. Build index on secondary replica
2. Wait for completion
3. Step down primary
4. New primary already has index!
```

---

### Problem 7: Index Cardinality Too Low

**Cardinality** = number of unique values

```javascript
// Low cardinality (BAD for indexing)
db.users.distinct("gender").length  // Returns: 3 (male, female, other)
// Index doesn't help much! Too few unique values

// High cardinality (GOOD for indexing)
db.users.distinct("email").length   // Returns: 1,000,000 (all unique)
// Index helps a lot!
```

**Rule of thumb:**
- High cardinality (> 1000 unique values): ✅ Good for indexing
- Low cardinality (< 100 unique values): ⚠️ Questionable
- Very low cardinality (< 10 values): ❌ Probably not worth indexing

**Solution for low cardinality fields:**

Use compound index with high-cardinality field first:

```javascript
// Instead of:
db.users.createIndex({ gender: 1 })  // ❌ Low cardinality

// Do this:
db.users.createIndex({ country: 1, gender: 1 })  // ✅ Better
// country has higher cardinality (195 countries)
```

---

### Debugging Commands Cheat Sheet

```javascript
// 1. List all indexes
db.collection.getIndexes()

// 2. Explain query execution
db.collection.find({ field: value }).explain("executionStats")

// 3. Index usage statistics
db.collection.aggregate([{ $indexStats: {} }])

// 4. Collection statistics (includes index sizes)
db.collection.stats()

// 5. Validate indexes (check for corruption)
db.collection.validate({ full: true })

// 6. Drop index
db.collection.dropIndex("indexName")

// 7. Rebuild all indexes (if corrupted)
db.collection.reIndex()  // ⚠️ Blocks writes! Use carefully

// 8. Hide index (test removal without actually dropping)
db.collection.hideIndex("indexName")

// 9. Unhide index
db.collection.unhideIndex("indexName")
```

---

## Summary: The Golden Rules of Indexing

1. **Index fields you query frequently** 📊
   - Especially equality and sort fields

2. **Use compound indexes wisely** 🎯
   - Follow ESR rule: Equality, Sort, Range
   - Remember prefix rule

3. **Don't over-index** ⚖️
   - Each index slows writes
   - Aim for 3-5 indexes per collection

4. **Use partial indexes to save space** 💾
   - Index only what you need

5. **Monitor query performance** 📈
   - Use `.explain()` regularly
   - Check `$indexStats` for unused indexes

6. **Consider cardinality** 🎲
   - High cardinality fields = better indexes
   - Low cardinality fields = questionable indexes

7. **Unique indexes for constraints** 🔒
   - Email, username, SKU, etc.

8. **TTL indexes for auto-cleanup** ⏰
   - Sessions, logs, temporary data

9. **Test before production** 🧪
   - Build index on test data first
   - Monitor impact on writes

10. **Working set must fit in RAM** 🧠
    - Indexes + active data should fit in available memory

---

## Quiz Yourself! 🎓

1. What's the time complexity of B-Tree search?
   - **Answer:** O(log n)

2. What's the ESR rule?
   - **Answer:** Equality, Sort, Range

3. Can you have two TTL indexes on one collection?
   - **Answer:** No, only one TTL index per collection

4. What index type is automatically created for array fields?
   - **Answer:** Multikey index

5. Which query uses an index on `{lastName: 1, firstName: 1}`?
   - a) `find({firstName: "John"})`
   - b) `find({lastName: "Smith"})`
   - c) `find({age: 30})`
   - **Answer:** b (must start with prefix)

---

**End of Lecture** 🎉

You now understand MongoDB indexes from the ground up! Practice creating indexes on your own collections and use `.explain()` to see them in action.

**Next steps:**
- Create indexes for your queries
- Use `explain()` to verify they're being used
- Monitor index size and usage
- Optimize based on your workload

Happy indexing! 🚀
