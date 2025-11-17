
A blockchain-based governance system enabling parents and teachers to collaboratively make decisions about school resource allocation through transparent voting mechanisms.

## Overview

This smart contract provides a decentralized autonomous organization (DAO) framework for community school governance. Parents and teachers can propose resource allocation initiatives, vote on proposals, and track the execution of approved budgets.

## Core Features

- **Member Management**: Register parents and teachers as voting members with role-based voting power
- **Proposal System**: Create detailed resource allocation proposals with budget requirements
- **Voting Mechanism**: Democratic voting with configurable quorum and approval thresholds
- **Budget Tracking**: Monitor allocated resources and spending across approved proposals
- **Transparency**: All decisions and allocations are recorded on-chain for public accountability

## Key Functions

- Register members (parents/teachers)
- Submit resource allocation proposals
- Cast votes on active proposals
- Execute approved proposals
- Query proposal status and voting results
- Track budget allocations

## Use Cases

- Classroom supply budgets
- Technology equipment purchases
- Field trip funding
- Facility improvements
- Educational program development
- Teacher training resources

## Technical Details

Built with Clarity smart contract language for Stacks blockchain, ensuring security and immutability of governance decisions.

## Getting Started

```bash
clarinet check
clarinet test
clarinet console
```

## Security

All voting actions are verified on-chain with proper authorization checks to prevent unauthorized access or manipulation.
