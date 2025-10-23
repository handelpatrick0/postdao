
## Overview

PostDAO is a community-driven delivery funding system built on the Stacks blockchain using Clarity smart contracts. It enables communities to create, fund, and manage postal delivery services through decentralized governance.

## Features

- **Delivery Proposals**: Community members can create delivery service proposals
- **Funding Mechanism**: Members can fund proposals with STX tokens
- **Voting System**: Token-weighted voting on delivery proposals
- **Reputation System**: Track delivery provider performance
- **Fund Distribution**: Automated fund release upon delivery completion
- **Governance**: Community-driven decision making for delivery priorities

## Smart Contract

The main contract `postal-dao.clar` includes:

- Proposal creation and management
- Funding pool management
- Voting mechanisms
- Delivery verification system
- Provider reputation tracking
- Fund distribution logic

## How It Works

1. **Create Proposal**: Any member can propose a delivery route/service
2. **Community Funding**: Members contribute STX to fund the proposal
3. **Voting**: Community votes on which proposals to activate
4. **Provider Assignment**: Approved providers can claim delivery tasks
5. **Delivery Execution**: Providers complete deliveries
6. **Verification**: Community verifies delivery completion
7. **Fund Release**: Automated payment to providers upon verification

## Data Structures

- **Proposals**: Delivery service proposals with funding goals
- **Votes**: Community voting records
- **Providers**: Registered delivery service providers
- **Deliveries**: Individual delivery tasks and their status
- **Funds**: Pooled community funds for delivery services

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
cd postdao
npm install
```

### Testing

```bash
clarinet check
clarinet test
```

### Deployment

```bash
clarinet integrate
```

## Contract Functions

### Public Functions

- `create-proposal`: Create a new delivery proposal
- `fund-proposal`: Contribute funds to a proposal
- `vote-on-proposal`: Vote on an active proposal
- `register-provider`: Register as a delivery provider
- `claim-delivery`: Provider claims a delivery task
- `verify-delivery`: Community verifies delivery completion
- `complete-delivery`: Mark delivery as completed and release funds

### Read-Only Functions

- `get-proposal`: Get proposal details
- `get-provider-info`: Get provider reputation and stats
- `get-delivery-status`: Check delivery status
- `get-vote-count`: Get vote count for a proposal

## License

MIT License

## Contributing

Community contributions are welcome! Please submit pull requests or create issues for improvements.
