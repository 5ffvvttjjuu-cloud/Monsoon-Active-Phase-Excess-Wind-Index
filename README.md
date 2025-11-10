# Monsoon Active Phase Excess Wind Index

## Overview

The Monsoon Active Phase Excess Wind Index is a parametric insurance system designed to provide lodging risk cover for crops during high-wind events associated with active monsoon phases. This smart contract solution enables automated, transparent, and trustless payouts when wind conditions exceed predefined thresholds that pose risks to crop stability.

## Problem Statement

During active monsoon phases, sudden wind gusts, squalls, and convective storms can cause significant crop lodging—the permanent displacement of crop stems from their upright position. This damage is particularly severe during critical growth stages when crops are most vulnerable. Traditional insurance claims for wind-induced lodging are:

- **Time-consuming**: Require field assessments and lengthy claim processing
- **Subjective**: Dependent on manual damage evaluation
- **Expensive**: High administrative costs reduce farmer payouts
- **Delayed**: Farmers receive compensation weeks or months after damage occurs

## Solution

This parametric insurance system uses objective wind measurements and crop phenology data to trigger automatic payouts when predefined conditions are met. By leveraging blockchain smart contracts, the system ensures:

- **Transparency**: All trigger conditions and payouts are publicly verifiable
- **Speed**: Automatic execution when wind thresholds are exceeded
- **Objectivity**: Based on measurable meteorological data
- **Low Cost**: Reduced administrative overhead through automation

## System Architecture

The system consists of three interconnected smart contracts:

### 1. Wind Oracle Contract (`wind-oracle.clar`)

**Purpose**: Records and manages meteorological wind data including 10-meter gusts, squall occurrences, and convective wind proxies.

**Key Functions**:
- Register weather stations and their geographic coordinates
- Submit wind measurements with timestamps and location data
- Query historical wind data for specific locations and time periods
- Track maximum wind gusts within defined grid cells
- Maintain data integrity and source verification

### 2. Crop Lodging Sensitivity Contract (`crop-lodging-sensitivity.clar`)

**Purpose**: Manages crop vulnerability profiles based on growth stages (phenology) and creates weighted sensitivity curves.

**Key Functions**:
- Define crop types and their growth stages
- Set lodging vulnerability thresholds for each phenological stage
- Calculate weighted risk scores based on current crop development
- Store crop location and planting date information
- Determine critical wind speed thresholds for each crop and stage

### 3. Wind Payouts Contract (`wind-payouts.clar`)

**Purpose**: Executes parametric insurance policies by comparing wind oracle data against crop sensitivity thresholds and triggering payouts.

**Key Functions**:
- Register insurance policies with coverage parameters
- Monitor wind conditions against policy thresholds
- Automatically trigger payouts when conditions are met
- Track policy status and claim history
- Manage premium collection and payout disbursement

## How It Works

1. **Policy Registration**: Farmers register their crops with location, type, planting date, and coverage amount
2. **Data Collection**: Weather stations continuously submit wind measurements to the wind oracle
3. **Risk Assessment**: The lodging sensitivity contract evaluates crop vulnerability based on current growth stage
4. **Automated Monitoring**: The payout contract monitors wind data against dynamic thresholds
5. **Instant Payout**: When wind speeds exceed crop-specific thresholds, payouts are automatically triggered

## Use Cases

### Rice Cultivation During Monsoon Season

Rice crops are particularly vulnerable to lodging during the reproductive and ripening stages. Farmers can insure against:
- Wind gusts exceeding 15 m/s during flowering stage (high vulnerability)
- Sustained winds over 12 m/s during grain-filling stage (moderate vulnerability)
- Squall events during any stage (critical risk)

### Sugarcane Protection

Tall sugarcane crops face significant lodging risk from convective winds. Coverage includes:
- Gusts exceeding 18 m/s during elongation phase
- Convective wind proxies indicating thunderstorm activity
- Grid-based coverage for plantation areas

## Technical Specifications

- **Blockchain**: Stacks blockchain using Clarity smart contracts
- **Data Structure**: Grid-based wind measurements with temporal resolution
- **Wind Metrics**: 10-meter gust speeds, squall occurrence flags, convective indices
- **Phenology Stages**: Customizable per crop type (typically 5-8 stages)
- **Payout Triggers**: Threshold-based with no manual intervention required

## Project Structure

```
Monsoon-Active-Phase-Excess-Wind-Index/
├── contracts/
│   ├── wind-oracle.clar
│   ├── crop-lodging-sensitivity.clar
│   └── wind-payouts.clar
├── tests/
│   ├── wind-oracle.test.ts
│   ├── crop-lodging-sensitivity.test.ts
│   └── wind-payouts.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites

- Clarinet CLI installed ([Installation Guide](https://docs.hiro.so/clarinet/installation))
- Node.js 16+ for testing
- Stacks wallet for deployment

### Development

1. **Clone the repository**:
   ```bash
   git clone https://github.com/5ffvvttjjuu-cloud/Monsoon-Active-Phase-Excess-Wind-Index.git
   cd Monsoon-Active-Phase-Excess-Wind-Index
   ```

2. **Check contract syntax**:
   ```bash
   clarinet check
   ```

3. **Run tests**:
   ```bash
   npm test
   ```

4. **Start local development environment**:
   ```bash
   clarinet integrate
   ```

## Contract Interfaces

### Wind Oracle

```clarity
;; Submit wind measurement
(submit-wind-data (station-id uint) (grid-cell uint) (timestamp uint) 
                  (wind-gust uint) (squall bool) (convective-index uint))

;; Query wind data
(get-wind-data (grid-cell uint) (timestamp uint))
```

### Crop Lodging Sensitivity

```clarity
;; Register crop with phenology
(register-crop (crop-id uint) (crop-type uint) (planting-date uint) (grid-cell uint))

;; Get vulnerability threshold
(get-vulnerability-threshold (crop-id uint) (current-stage uint))
```

### Wind Payouts

```clarity
;; Create insurance policy
(create-policy (crop-id uint) (coverage-amount uint) (premium uint))

;; Check and trigger payout
(evaluate-payout (policy-id uint) (wind-data-ref uint))
```

## Security Considerations

- **Oracle Trust**: Wind data sources must be verified and reliable
- **Data Integrity**: All measurements include cryptographic verification
- **Access Control**: Only authorized weather stations can submit data
- **Payout Limits**: Maximum coverage amounts prevent system abuse
- **Time Locks**: Policies have activation periods to prevent gaming

## Future Enhancements

- **Machine Learning Integration**: Predict lodging risk using historical patterns
- **Multi-Peril Coverage**: Extend to hail, flooding, and drought
- **Dynamic Pricing**: Adjust premiums based on real-time risk assessment
- **Cross-Chain Oracle**: Integrate with Chainlink or similar oracle networks
- **Mobile App**: Farmer-facing application for policy management

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/improvement`)
3. Write tests for new functionality
4. Ensure all tests pass (`clarinet check` and `npm test`)
5. Submit a pull request with detailed description

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

For questions or collaboration opportunities, please open an issue on the GitHub repository.

## Acknowledgments

- **Stacks Foundation**: For the Clarity smart contract language and blockchain infrastructure
- **Hiro PBC**: For Clarinet development tools
- **Agricultural Research**: Crop lodging vulnerability research informing sensitivity models

---

**Disclaimer**: This is experimental software for research and development purposes. Consult with agricultural insurance professionals before deploying in production environments.
