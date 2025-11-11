# Cyclone Landfall Intensity Index

A parametric insurance smart contract system for tropical cyclone coverage, triggered by landfall intensity and maximum wind radius metrics.

## Overview

This project implements a blockchain-based parametric insurance solution that automatically triggers payouts based on tropical cyclone characteristics at landfall. The system eliminates traditional claims processing by using objective meteorological data to determine coverage activation.

## System Architecture

### Core Components

The system consists of two primary smart contracts that work sequentially to process cyclone data and compute wind impacts:

1. **tc-track-oracle** - Tropical Cyclone Track Data Oracle
2. **windfield-reconstruction** - Wind Field Computation Engine

### Data Flow

```
Meteorological Data (JTWC/IMD) 
    → tc-track-oracle (ingest & validate)
    → windfield-reconstruction (compute wind fields)
    → payout-schedule (evaluate coverage triggers)
```

## Features

### Parametric Coverage Model

- **Trigger Mechanism**: Automatic activation based on wind speed thresholds
- **Objective Assessment**: Uses standardized meteorological data sources
- **Transparent Execution**: On-chain verification of all calculations
- **Tiered Payouts**: Multiple coverage levels based on wind intensity

### Data Sources

- **JTWC**: Joint Typhoon Warning Center best-track data
- **IMD**: India Meteorological Department cyclone records
- **Parameters Tracked**:
  - Maximum sustained wind speed (1-minute average)
  - Radius of maximum winds (RMW)
  - Forward speed of cyclone
  - Wind radii for multiple intensity thresholds

## Smart Contracts

### tc-track-oracle

Ingests and validates tropical cyclone tracking data from authoritative meteorological sources.

**Responsibilities:**
- Receive cyclone position and intensity reports
- Store best-track data on-chain
- Validate data integrity and source authenticity
- Record wind radii measurements
- Track forward speed vectors

**Key Data Structures:**
- Cyclone identification and classification
- Temporal position records
- Intensity measurements (wind speed, pressure)
- Structural parameters (RMW, wind radii)

### windfield-reconstruction

Computes local wind speed estimates across geographical grids using parametric wind models.

**Responsibilities:**
- Calculate maximum 1-minute sustained winds by grid cell
- Apply distance decay functions from cyclone center
- Account for storm forward motion asymmetry
- Generate spatial wind field for impact assessment
- Store computed maximum winds at insured locations

**Computational Model:**
- Holland or Rankine vortex wind profile
- Grid-based spatial resolution
- Time-series maximum wind extraction
- Coordinate-specific wind speed lookup

## Use Cases

### Agricultural Insurance

Protect crop yields against tropical cyclone damage through parametric coverage based on local wind speeds.

### Property Coverage

Automate building damage payouts using wind intensity thresholds at insured property coordinates.

### Business Interruption

Trigger coverage for operational disruptions when cyclone winds exceed contractual thresholds.

### Infrastructure Protection

Provide rapid liquidity for storm damage repairs based on objective wind measurements.

## Technical Specifications

### Blockchain Platform

- **Language**: Clarity
- **Platform**: Stacks blockchain
- **Consensus**: Proof of Transfer (PoX)

### Data Precision

- Wind speeds: 1-knot resolution
- Coordinates: 0.1-degree resolution
- Temporal: 6-hour intervals (standard best-track)
- Distance: Nautical miles

### Coverage Parameters

- **Wind Thresholds**: 34, 50, 64, 100+ knots
- **Spatial Resolution**: Configurable grid size
- **Payout Structure**: Tiered based on wind speed exceedance
- **Settlement**: Automatic upon data verification

## Development

### Prerequisites

```bash
clarinet --version  # Clarinet CLI for Clarity development
```

### Project Structure

```
Cyclone-Landfall-Intensity-Index/
├── contracts/
│   ├── tc-track-oracle.clar
│   └── windfield-reconstruction.clar
├── tests/
│   ├── tc-track-oracle_test.ts
│   └── windfield-reconstruction_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
└── README.md
```

### Testing

```bash
clarinet test           # Run all contract tests
clarinet check          # Validate contract syntax
clarinet console        # Interactive REPL for testing
```

## Deployment

### Network Configuration

The project includes configuration files for three deployment environments:

- **Devnet**: Local development and testing
- **Testnet**: Pre-production validation
- **Mainnet**: Production deployment

### Contract Deployment Sequence

1. Deploy `tc-track-oracle` contract
2. Deploy `windfield-reconstruction` contract
3. Configure data source authorities
4. Initialize payout schedule parameters

## Security Considerations

### Data Integrity

- Oracle data sources require authorization
- Multi-signature validation for critical updates
- Immutable historical records
- Cryptographic verification of data provenance

### Access Control

- Admin functions restricted to contract owner
- Oracle updates limited to authorized addresses
- Read-only public access to historical data
- Payout execution requires multi-party verification

## Advantages of Parametric Model

### Speed

Automatic payout triggers eliminate lengthy claims processing, providing rapid disaster recovery funding.

### Objectivity

Coverage determination based on independently verifiable meteorological data removes subjectivity and disputes.

### Transparency

On-chain execution and data storage provide complete audit trail and stakeholder visibility.

### Cost Efficiency

Reduced administrative overhead from eliminated claims assessment and processing infrastructure.

### Basis Risk Consideration

Parametric triggers may not perfectly correlate with actual losses; careful threshold calibration is essential.

## Future Enhancements

- Integration with satellite-based wind measurements
- Real-time data feeds from multiple meteorological agencies
- Machine learning models for improved wind field reconstruction
- Multi-peril coverage expansion (storm surge, precipitation)
- Dynamic pricing based on seasonal forecasts

## License

MIT License

## Contributing

Contributions are welcome! Please submit pull requests with clear descriptions of changes and comprehensive test coverage.

## Contact

For questions or support regarding the Cyclone Landfall Intensity Index system, please open an issue in the project repository.

---

**Disclaimer**: This parametric insurance system is provided for educational and research purposes. Actual deployment for insurance applications requires regulatory compliance, actuarial validation, and comprehensive risk assessment.
