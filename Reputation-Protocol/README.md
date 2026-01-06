# Decentralized Content Curation Protocol

A community-driven content discovery platform built on the Stacks blockchain with reputation-based voting, curator assignments, and automated reward distribution for quality content submission and curation.

## Overview

This smart contract implements a decentralized content curation system where users can submit content, vote on submissions, and earn rewards based on content quality and community engagement. The protocol features a reputation system, curator roles, and automated reward distribution mechanisms.

## Core Features

### Content Submission
- Submit content with title, description, IPFS hash, category, and tags
- Pay submission fee in STX (1 STX default)
- Automatic content ID assignment
- Support for 10 pre-approved categories
- Custom metadata tagging (up to 10 tags per content)

### Reputation System
- Users earn reputation through participation
- Reputation affects voting weight (1x, 3x, 5x, or 10x multipliers)
- Maximum reputation cap of 10,000 points
- Reputation increases for positive actions (submissions, voting, curation)
- Reputation decreases for flagged content

### Voting Mechanism
- Time-bound voting period (144 blocks, approximately 24 hours)
- Weighted voting based on user reputation
- Prevention of duplicate votes
- Support for upvotes and downvotes
- Automatic vote recording with timestamps

### Curator System
- Minimum reputation threshold of 10 required
- Curators can be assigned to content submissions
- Track curator assignments per user
- Curators receive 20% of content rewards
- Authority to flag inappropriate content

### Reward Distribution
- Automated reward calculation based on weighted scores
- Author receives 60% of rewards
- Curator receives 20% of rewards
- Voter pool receives 20% of rewards
- Category-based score multipliers
- Withdrawable balance system

### Content Management
- Multiple content states: pending, approved, rejected, flagged
- Content finalization after voting period
- Flagging system for inappropriate content
- Category-based content organization
- User preference settings for content discovery

## Contract Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS` (401): Insufficient permissions
- `ERR-INSUFFICIENT-FUNDS` (402): Insufficient balance for withdrawal
- `ERR-INVALID-CURATOR` (403): User does not meet curator requirements
- `ERR-CONTENT-NOT-FOUND` (404): Content ID does not exist
- `ERR-DUPLICATE-VOTE` (409): User has already voted on content
- `ERR-CONTENT-ALREADY-EXISTS` (410): Duplicate content or category
- `ERR-VOTING-CLOSED` (411): Voting period has ended
- `ERR-INACTIVE-CONTENT` (412): Content is not in pending state
- `ERR-INVALID-PARAMETER` (413): Input validation failed
- `ERR-EMPTY-STRING-VALUE` (414): Required string is empty
- `ERR-INVALID-CATEGORY` (415): Category not in approved list
- `ERR-INVALID-INPUT-VALUE` (400): General input validation error

### System Parameters
- `voting-period-blocks`: 144 blocks (approximately 24 hours)
- `minimum-curator-reputation-threshold`: 10 reputation points
- `content-submission-fee-microstx`: 1,000,000 micro-STX (1 STX)
- `curator-reward-share-percent`: 20%
- `author-reward-share-percent`: 60%
- `voter-reward-pool-percent`: 20%
- `maximum-category-weight-value`: 1,000
- `maximum-reputation-score`: 10,000
- `platform-fee-rate-percent`: 5% (adjustable by owner)

### Content Status Values
- `content-status-pending` (0): Awaiting votes
- `content-status-approved` (1): Approved by community
- `content-status-rejected` (2): Rejected by community
- `content-status-flagged` (3): Flagged for review

### Default Categories
The contract initializes with 10 approved categories, each with default scoring weights:
- technology (weight: 100)
- science (weight: 100)
- education (weight: 100)
- health (weight: 95)
- news (weight: 90)
- business (weight: 85)
- art (weight: 80)
- politics (weight: 75)
- sports (weight: 70)
- entertainment (weight: 60)

## Public Functions

### submit-content
Submit new content to the platform.

**Parameters:**
- `title` (string-ascii 100): Content title (1-100 characters)
- `description` (string-ascii 500): Content description (1-500 characters)
- `content-hash` (string-ascii 64): IPFS hash (41-64 characters)
- `category` (string-ascii 50): Must be from approved categories
- `tags` (list 10 (string-ascii 20)): Metadata tags (max 10, each 1-20 characters)

**Returns:** Content ID (uint)

**Requirements:**
- Valid title, description, and IPFS hash format
- Category must exist in approved list
- Payment of submission fee (1 STX)
- Valid tag list format

**Effects:**
- Creates new content entry
- Transfers submission fee to contract
- Increments submitter reputation by 1
- Sets voting deadline

### assign-curator
Assign a curator to a content submission.

**Parameters:**
- `content-identifier` (uint): Content ID
- `curator-principal` (principal): Curator's address

**Returns:** Boolean success

**Requirements:**
- Caller must be contract owner or have curator authorization
- Target curator must meet minimum reputation threshold (10)
- Content must exist and be in pending state

**Effects:**
- Sets assigned curator for content
- Adds content to curator's assignment list

### vote-on-content
Cast a vote on pending content.

**Parameters:**
- `content-identifier` (uint): Content ID
- `is-positive-vote` (bool): True for upvote, false for downvote

**Returns:** Boolean success

**Requirements:**
- Content must exist and be in pending state
- Current block must be before voting deadline
- User must not have already voted on this content
- Content must not be finalized

**Effects:**
- Records vote with weight based on voter reputation
- Updates content vote counts
- Increments voter reputation by 1

**Vote Weight Calculation:**
- Reputation >= 100: 10x weight
- Reputation >= 50: 5x weight
- Reputation >= 20: 3x weight
- Reputation < 20: 1x weight

### finalize-content
Finalize content after voting period ends.

**Parameters:**
- `content-identifier` (uint): Content ID

**Returns:** Boolean success

**Requirements:**
- Current block must be at or after voting deadline
- Content must be in pending state

**Effects:**
- Sets final status (approved if upvotes > downvotes, otherwise rejected)
- Distributes rewards if approved
- Updates author and curator reputation

### flag-content
Flag content as inappropriate or violating guidelines.

**Parameters:**
- `content-identifier` (uint): Content ID
- `flag-reason` (string-ascii 200): Reason for flagging

**Returns:** Boolean success

**Requirements:**
- Caller must be contract owner or authorized curator
- Flag reason must not be empty
- Content must exist

**Effects:**
- Sets content status to flagged
- Decreases author reputation by 5

### set-user-preferences
Set user preferences for content curation.

**Parameters:**
- `preferred-categories` (list 10 (string-ascii 50)): Preferred content categories
- `minimum-reputation` (uint): Minimum reputation filter

**Returns:** Boolean success

**Requirements:**
- All categories must exist in approved list
- Reputation value must be within bounds (0-10000)

**Effects:**
- Stores user preferences for content filtering

### withdraw-balance
Withdraw accumulated rewards.

**Parameters:**
- `withdrawal-amount` (uint): Amount in micro-STX

**Returns:** Result of transfer

**Requirements:**
- Amount must be positive and within valid range
- User balance must be sufficient

**Effects:**
- Decreases user reward balance
- Transfers STX to user

### update-category-weight
Update scoring weight for a category (owner only).

**Parameters:**
- `category-name` (string-ascii 50): Category to update
- `new-weight` (uint): New weight value (0-1000)

**Returns:** Boolean success

**Requirements:**
- Caller must be contract owner
- Category must exist
- Weight must be within bounds

**Effects:**
- Updates category scoring weight

### update-platform-fee
Update platform fee percentage (owner only).

**Parameters:**
- `new-fee-percentage` (uint): New fee percentage (0-50)

**Returns:** Boolean success

**Requirements:**
- Caller must be contract owner
- Fee must be 50% or less

**Effects:**
- Updates platform fee rate

### add-approved-category
Add a new category to approved list (owner only).

**Parameters:**
- `new-category` (string-ascii 50): Category name

**Returns:** Boolean success

**Requirements:**
- Caller must be contract owner
- Category name must not be empty
- Category must not already exist
- Category list must not exceed 20 entries

**Effects:**
- Adds category to approved list
- Initializes category weight to 50

## Read-Only Functions

### get-content
Retrieve content details by ID.

**Parameters:**
- `content-identifier` (uint): Content ID

**Returns:** Content record or none

### get-reputation
Get user's reputation score.

**Parameters:**
- `user-principal` (principal): User address

**Returns:** Reputation value (uint)

### get-balance
Get user's withdrawable reward balance.

**Parameters:**
- `user-principal` (principal): User address

**Returns:** Balance in micro-STX (uint)

### get-vote
Retrieve vote record for specific content and voter.

**Parameters:**
- `content-identifier` (uint): Content ID
- `voter-principal` (principal): Voter address

**Returns:** Vote record or none

### get-content-tags
Get metadata tags for content.

**Parameters:**
- `content-identifier` (uint): Content ID

**Returns:** List of tags

### get-category-weight
Get scoring weight for category.

**Parameters:**
- `category-name` (string-ascii 50): Category name

**Returns:** Weight value (uint), default 50 if not set

### get-user-preferences
Get user's curation preferences.

**Parameters:**
- `user-principal` (principal): User address

**Returns:** Preference record or none

### get-curator-assignments
Get list of content IDs assigned to curator.

**Parameters:**
- `curator-principal` (principal): Curator address

**Returns:** List of content IDs

### get-content-score
Calculate weighted score for content.

**Parameters:**
- `content-identifier` (uint): Content ID

**Returns:** Calculated score (uint)

**Calculation:** (upvotes - downvotes) * category-weight

### get-current-content-id
Get the current content ID counter.

**Returns:** Next content ID to be assigned (uint)

### get-rewards-pool
Get total accumulated rewards pool.

**Returns:** Total pool in micro-STX (uint)

### get-approved-categories
Get list of approved categories.

**Returns:** List of category names

### can-user-vote
Check if user can vote on content.

**Parameters:**
- `content-identifier` (uint): Content ID
- `user-principal` (principal): User address

**Returns:** Boolean indicating eligibility

**Checks:**
- User has minimum reputation (1)
- Content is in pending state
- Voting deadline has not passed
- User has not already voted

### is-content-status
Check if content has specific status.

**Parameters:**
- `content-identifier` (uint): Content ID
- `status-value` (uint): Status to check

**Returns:** Boolean indicating match

## Data Structures

### Content Registry
```clarity
{
    content-author: principal,
    content-title: (string-ascii 100),
    content-description: (string-ascii 500),
    ipfs-content-hash: (string-ascii 64),
    content-category: (string-ascii 50),
    submission-block-height: uint,
    voting-deadline-block: uint,
    curation-status: uint,
    positive-vote-count: uint,
    negative-vote-count: uint,
    distributed-rewards-total: uint,
    assigned-curator: (optional principal)
}
```

### Vote Records
```clarity
{
    is-upvote: bool,
    vote-weight-value: uint,
    vote-timestamp: uint
}
```

### User Preferences
```clarity
{
    preferred-categories: (list 10 (string-ascii 50)),
    minimum-reputation-filter: uint
}
```