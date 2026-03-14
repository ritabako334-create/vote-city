## Overview

VoteCity implements a comprehensive municipal voting infrastructure on the Stacks blockchain using Clarity smart contracts. This system facilitates the creation, management, and execution of city-wide referendums with cryptographic verification and permanent record-keeping.

## Core Features

### Referendum Management
- Create municipal referendums with configurable parameters
- Set voting periods with specific start and end blocks
- Define quorum requirements for valid outcomes
- Multiple referendum types: standard, emergency, budget allocation

### Voting Mechanism
- One vote per citizen per referendum
- Weighted voting based on civic participation score
- Anonymous ballot casting with public verification
- Real-time vote tallying and result tracking

### Citizen Registry
- Verified citizen registration system
- Civic participation scoring
- Voting history tracking
- Reputation-based voting power

### Administrative Controls
- Multi-signature admin actions
- Emergency pause functionality
- Referendum cancellation with justification
- Result certification process

## Technical Architecture

Built entirely in Clarity with no external dependencies or cross-contract calls. The contract maintains:
- Referendum state management
- Citizen registry and verification
- Vote storage and counting
- Administrative control structures

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for deployment

### Installation

```bash
git clone <repository-url>
cd vote-city
clarinet check
```

### Testing

```bash
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## Contract Functions

### Public Functions
- `register-citizen`: Register as verified city resident
- `create-referendum`: Propose new city referendum (admin)
- `cast-vote`: Submit vote on active referendum
- `finalize-referendum`: Lock results after voting period
- `claim-participation-reward`: Earn civic tokens for voting

### Read-Only Functions
- `get-referendum-info`: Retrieve referendum details
- `get-vote-status`: Check voting status
- `get-citizen-info`: View citizen profile
- `calculate-quorum`: Compute required participation
- `get-results`: View referendum outcomes

## Security Considerations

- Immutable vote records
- Block-height-based timing mechanisms
- Authorization checks on all state changes
- Protection against double voting
- Admin action logging

## License

MIT License

## Contributing

Contributions welcome. Please submit pull requests with comprehensive tests.

## Contact

For questions or support, open an issue in the repository.
