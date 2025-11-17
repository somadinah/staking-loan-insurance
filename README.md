
A decentralized loan insurance protocol where stakers pool capital to cover defaults from vetted borrowers, earning premiums in return.

## Overview

This smart contract creates a peer-to-peer loan insurance marketplace where:
- **Stakers** deposit STX tokens into insurance pools and earn premium income
- **Borrowers** purchase insurance coverage for their loans by paying premiums
- **Claims** are automatically processed when borrowers default on loans
- **Risk Management** is handled through borrower vetting, coverage limits, and pool diversification

## Core Features

### For Stakers
- Deposit STX to provide insurance coverage capacity
- Earn premium income proportional to stake amount
- Withdraw funds when not actively covering loans
- Share in the collective risk across all insured loans

### For Borrowers
- Apply for insurance coverage with loan details
- Pay premiums to activate coverage
- File claims when unable to repay loans
- Receive payout to cover defaulted loan amounts

### System Administration
- Contract owner vets and approves borrowers
- Sets risk parameters and coverage limits
- Manages premium rates based on risk profiles
- Can pause the system in emergencies

## Key Mechanisms

**Staking Pool**: All stakers contribute to a shared pool that backs all active insurance policies. Returns are distributed proportionally based on stake size.

**Premium Calculation**: Borrowers pay upfront premiums based on loan amount, duration, and risk score. Premiums flow directly to stakers.

**Claims Processing**: When a borrower defaults, they submit a claim. After verification, the pool pays out up to the insured loan amount.

**Vetting System**: Only borrowers approved by administrators can purchase coverage, ensuring quality control and risk management.

## Financial Model

- **Minimum Stake**: 1,000 STX per staker
- **Premium Rate**: 5-15% of loan value (based on risk)
- **Coverage Limit**: Up to 80% of loan principal
- **Claim Period**: 30-day window after loan maturity
- **Withdrawal Lock**: 90 days minimum staking period

## Risk Considerations

- Stakers assume default risk in exchange for premium income
- Multiple simultaneous defaults could deplete the pool
- Proper borrower vetting is critical to system sustainability
- Geographic and sector diversification reduces correlation risk

## Smart Contract Architecture

The contract maintains:
- **Staker Registry**: Tracks deposits, earnings, and withdrawal eligibility
- **Borrower Registry**: Stores approval status and risk scores
- **Policy Ledger**: Records active coverage amounts and terms
- **Claims Queue**: Manages pending and processed claims

## Usage Guide

### Staking Process
1. Call `stake-funds` with desired STX amount (minimum 1,000)
2. Funds are locked for minimum 90 days
3. Earn proportional share of all premium payments
4. Request withdrawal after lock period expires

### Insurance Purchase
1. Submit borrower application (admin approval required)
2. Once vetted, call `purchase-coverage` with loan details
3. Pay calculated premium upfront
4. Coverage activates immediately upon payment

### Claim Submission
1. Default on loan and enter claim period
2. Call `file-claim` with loan and default documentation
3. Admin verifies claim legitimacy
4. Approved claims receive payout within 48 hours

## Development Setup

```bash
# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run test suite
clarinet test

# Open console for interactive testing
clarinet console
```

## Security Features

- Reentrancy protection on all fund transfers
- Time-locked withdrawals prevent flash-loan attacks
- Multi-signature admin controls for critical functions
- Maximum coverage caps prevent pool depletion
- Borrower cooldown periods between claims

## Future Enhancements

- Dynamic premium pricing based on pool utilization
- Tiered risk categories with varying coverage terms
- Secondary market for trading insurance positions
- Oracle integration for automated default verification
- Gradual decentralization of admin functions

## License

MIT License - See LICENSE file for details

## Contact

For questions, partnerships, or security concerns, please open an issue in this repository.
