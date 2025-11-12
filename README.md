# Drinking Water Lead Remediation Fund

A blockchain-based outcome payment system for verified reductions in lead service lines and lead (Pb) levels in drinking water.

## Overview

The Drinking Water Lead Remediation Fund leverages smart contracts on the Stacks blockchain to incentivize and verify lead remediation efforts in water infrastructure. The system provides transparent, automated payments based on verified outcomes, with enhanced rewards for high-risk areas such as schools and childcare facilities.

## Problem Statement

Lead contamination in drinking water poses serious health risks, particularly to children and vulnerable populations. Traditional remediation programs often lack:
- Transparent verification mechanisms
- Direct outcome-based incentives
- Real-time monitoring and payments
- Prioritization of high-risk facilities

This project addresses these challenges through blockchain-based smart contracts that ensure accountability and automate payments based on verified results.

## System Architecture

The system consists of three core smart contracts:

### 1. Lead Sampling Oracle
**Purpose**: Manages tiered LCR (Lead and Copper Rule) sampling with lab attestations and GIS chain-of-custody

**Key Features**:
- Multi-tiered sampling protocols
- Laboratory attestation verification
- GIS-based chain-of-custody tracking
- Tamper-proof sample tracking
- Time-stamped submission records

### 2. Inventory Verifier
**Purpose**: Provides proof-of-replacement for service lines with address hashing for privacy

**Key Features**:
- Cryptographic proof of service line replacement
- Privacy-preserving address hashing
- Verification of replacement materials
- Historical tracking of infrastructure changes
- Compliance validation

### 3. Payout Curve
**Purpose**: Calculates bonuses for high-risk schools/childcare facilities and percentile reductions

**Key Features**:
- Outcome-based payment calculations
- Enhanced rewards for school/childcare facilities
- Percentile-based reduction bonuses
- Graduated payment tiers
- Risk-adjusted incentives

## How It Works

1. **Sample Collection**: Water samples are collected following LCR protocols and registered through the lead-sampling-oracle contract
2. **Laboratory Analysis**: Certified labs analyze samples and provide attestations that are recorded on-chain
3. **Service Line Verification**: Replacement work is verified and recorded through the inventory-verifier contract
4. **Payment Calculation**: The payout-curve contract calculates appropriate payments based on verified reductions and facility risk levels
5. **Automated Distribution**: Payments are automatically distributed upon verification of outcomes

## Key Benefits

- **Transparency**: All data and transactions are recorded on the blockchain
- **Automation**: Smart contracts eliminate manual payment processing
- **Verification**: Multiple verification layers ensure data integrity
- **Incentivization**: Outcome-based payments drive real results
- **Priority Focus**: Enhanced rewards for high-risk facilities
- **Privacy**: Address hashing protects sensitive location data
- **Auditability**: Complete historical record of all activities

## Target Users

- **Water Utilities**: Organizations managing water infrastructure
- **Environmental Agencies**: Regulatory bodies overseeing water quality
- **Contractors**: Service line replacement specialists
- **Laboratory Services**: Certified water testing facilities
- **Community Organizations**: Advocates for safe drinking water
- **Schools and Childcare Facilities**: High-priority beneficiaries

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Smart contract development tool
- [Node.js](https://nodejs.org/) - JavaScript runtime
- [Git](https://git-scm.com/) - Version control

### Installation

```bash
# Clone the repository
git clone https://github.com/emmydon1030-tech/Drinking-Water-Lead-Remediation-Fund.git

# Navigate to project directory
cd Drinking-Water-Lead-Remediation-Fund

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Start local development console
clarinet console
```

## Contract Specifications

### Lead Sampling Oracle
- Manages sample registration and verification
- Tracks chain-of-custody with GIS coordinates
- Validates laboratory attestations
- Maintains sampling tier compliance

### Inventory Verifier
- Records service line replacement events
- Verifies material specifications
- Implements privacy-preserving address hashing
- Provides historical replacement audit trail

### Payout Curve
- Implements graduated payment formulas
- Applies multipliers for high-risk facilities
- Calculates percentile-based bonuses
- Ensures fair and transparent distributions

## Testing

The project includes comprehensive test coverage for all contracts:

```bash
# Run all tests
npm test

# Test specific contract
clarinet test tests/lead-sampling-oracle_test.ts
```

## Security Considerations

- All contracts undergo rigorous testing before deployment
- Privacy-preserving mechanisms protect sensitive data
- Multi-party verification prevents fraud
- Immutable audit trails ensure accountability
- Access controls limit sensitive operations

## Roadmap

- **Phase 1**: Core contract development and testing
- **Phase 2**: Integration with laboratory systems
- **Phase 3**: GIS mapping integration
- **Phase 4**: Pilot deployment with select utilities
- **Phase 5**: Full production deployment

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

## License

MIT License - See LICENSE file for details

## Contact

For questions or support, please open an issue in the GitHub repository.

## Acknowledgments

This project supports public health initiatives to eliminate lead exposure from drinking water, with a focus on protecting children and vulnerable populations in schools and childcare facilities.
