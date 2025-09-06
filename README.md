# Recoverbit - Rehab Support Token System

## Overview

Recoverbit is a blockchain-based rehabilitation support system that incentivizes recovery progress through verified check-ins and token rewards. The platform helps individuals in recovery stay accountable while earning rewards for their consistent participation in rehabilitation activities.

## System Architecture

The Recoverbit system consists of two main smart contracts:

### 1. Recovery Token Contract (RBT)
- **Token Management**: Issues and manages Recovery Bit Tokens (RBT) 
- **Reward Distribution**: Automatically distributes tokens for verified check-ins
- **Supply Control**: Manages token minting and total supply
- **Balance Tracking**: Maintains user token balances and transaction history

### 2. Check-in Verification Contract
- **Daily Check-ins**: Records and verifies daily recovery check-ins
- **Verification System**: Validates check-in authenticity and timing
- **Streak Tracking**: Monitors consecutive check-in streaks for bonus rewards
- **Activity Logging**: Maintains comprehensive check-in history

## Key Features

### Token Rewards System
- **Base Reward**: 10 RBT tokens per verified daily check-in
- **Streak Bonuses**: Additional rewards for consecutive check-ins
- **Milestone Rewards**: Special bonuses for reaching recovery milestones
- **Transferable Tokens**: RBT tokens can be transferred between users

### Check-in Verification
- **Daily Verification**: Once-per-day check-in limit to prevent gaming
- **Timestamp Validation**: Ensures check-ins are recorded within valid time windows  
- **Streak Calculation**: Automatically calculates and rewards consistency streaks
- **Recovery Metrics**: Tracks total days in recovery and participation rates

### User Management
- **Registration**: Simple user onboarding with recovery start date
- **Profile Management**: Track recovery progress and token earnings
- **Privacy Protection**: Minimal personal data collection focused on recovery support

## Smart Contract Functions

### Recovery Token (RBT) Contract
- `transfer`: Send tokens between users
- `get-balance`: Check token balance for any user
- `mint-tokens`: Issue new tokens for verified activities
- `get-total-supply`: View total tokens in circulation

### Check-in Verification Contract  
- `daily-checkin`: Record a daily recovery check-in
- `get-checkin-status`: View user's check-in history and streaks
- `get-streak-count`: Check current consecutive check-in streak
- `verify-recovery-day`: Validate recovery progress

## Recovery Incentive Structure

### Daily Rewards
- Standard check-in: 10 RBT tokens
- Weekend check-in: 15 RBT tokens (higher reward for consistency)

### Streak Bonuses
- 7-day streak: +5 bonus RBT tokens  
- 30-day streak: +25 bonus RBT tokens
- 90-day streak: +100 bonus RBT tokens
- 365-day streak: +500 bonus RBT tokens

### Milestone Rewards
- 30 days clean: 100 RBT tokens
- 90 days clean: 500 RBT tokens  
- 1 year clean: 2000 RBT tokens

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity Smart Contract Language
- **Token Standard**: SIP-010 Fungible Token Standard

### Security Features
- **Access Control**: Role-based permissions for administrative functions
- **Validation**: Comprehensive input validation and error handling
- **Immutable Records**: Permanent, tamper-proof check-in history
- **Decentralized**: No single point of failure

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for interaction
- Node.js for running tests

### Installation
```bash
git clone [repository-url]
cd recoverbit
npm install
```

### Testing
```bash
clarinet check
npm test
```

### Deployment
```bash
clarinet deploy --testnet
```

## Use Cases

### Individual Recovery Support
- Daily accountability through check-ins
- Tangible rewards for consistent participation
- Progress tracking and milestone celebration
- Community support through token transfers

### Treatment Centers
- Patient engagement and retention tools
- Automated reward distribution
- Progress monitoring and analytics
- Integration with existing treatment programs

### Recovery Communities  
- Peer-to-peer support networks
- Community challenges and competitions
- Shared milestone celebrations
- Resource sharing through token economy

## Future Enhancements

### Phase 2 Features
- Mobile app integration for easy check-ins
- GPS verification for location-based check-ins
- Integration with wearable devices for biometric validation
- Marketplace for redeeming tokens for recovery resources

### Phase 3 Features
- Multi-addiction support (substance, behavioral, etc.)
- Counselor integration and reporting
- Family member involvement and updates
- Insurance integration for treatment cost coverage

## Support and Community

The Recoverbit project is committed to supporting recovery journeys through blockchain technology. For support, feature requests, or community involvement, please reach out through our official channels.

## Disclaimer

This system is designed to supplement, not replace, professional medical treatment and counseling. Always consult healthcare professionals for addiction recovery guidance.
