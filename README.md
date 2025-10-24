# Fitness Plan Spreadsheet Theater

## Overview

Fitness Plan Spreadsheet Theater is a blockchain-based fitness tracking system that models optimal workouts exclusively in Excel-like spreadsheet functionality, running indefinitely on the Stacks blockchain. This project combines the power of smart contracts with fitness planning and tracking capabilities.

## Description

This system models optimal workouts exclusively in Excel, indefinitely - bringing spreadsheet-based fitness planning to the blockchain with smart contract automation and data integrity.

## Architecture

The project consists of two main smart contracts:

### 1. Macro-Driven Rep Simulator (`macro-driven-rep-simulator`)
- **Purpose**: Calculates hypothetical PRs using confidence intervals instead of dumbbells
- **Features**:
  - Statistical analysis of workout performance
  - Confidence interval calculations for strength predictions
  - Macro-driven rep counting and progression tracking
  - Hypothetical personal record (PR) simulations

### 2. Gym Bag Stasis Monitor (`gym-bag-stasis-monitor`)
- **Purpose**: Confirms your shoes haven't moved since last quarter
- **Features**:
  - Equipment tracking and location monitoring
  - Quarterly status checks for gym equipment
  - Stasis detection for gym bag contents
  - Motivational accountability through blockchain verification

## Technology Stack

- **Blockchain**: Stacks blockchain
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest with Clarinet SDK
- **Package Management**: npm

## Project Structure

```
Fitness-Plan-Spreadsheet-Theater/
├── contracts/
│   ├── macro-driven-rep-simulator.clar
│   └── gym-bag-stasis-monitor.clar
├── tests/
│   ├── macro-driven-rep-simulator.test.ts
│   └── gym-bag-stasis-monitor.test.ts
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

- [Clarinet](https://docs.hiro.so/clarinet) installed
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Installation

1. Clone the repository:
```bash
git clone https://github.com/sadeeqmohammed032-tech/Fitness-Plan-Spreadsheet-Theater.git
cd Fitness-Plan-Spreadsheet-Theater
```

2. Install dependencies:
```bash
npm install
```

3. Check contracts:
```bash
clarinet check
```

## Development

### Running Tests

Execute the test suite:
```bash
npm test
```

### Contract Development

1. Create new contracts:
```bash
clarinet contract new <contract-name>
```

2. Check syntax:
```bash
clarinet check
```

3. Deploy to local devnet:
```bash
clarinet integrate
```

## Contract Features

### Macro-Driven Rep Simulator Features:
- Advanced statistical modeling for fitness progress
- Confidence interval calculations for strength predictions
- Macro nutrient tracking integration with workout performance
- Hypothetical PR calculations based on historical data
- Progressive overload planning and tracking

### Gym Bag Stasis Monitor Features:
- Equipment location and status tracking
- Quarterly accountability checks
- Blockchain-verified equipment maintenance logs
- Motivational reminders for consistent gym attendance
- Stasis detection algorithms for equipment usage patterns

## Usage Examples

### Tracking Workout Progress
The macro-driven rep simulator allows users to input workout data and receive statistical analysis of their progress, including confidence intervals for future performance predictions.

### Equipment Accountability
The gym bag stasis monitor helps maintain accountability by tracking whether gym equipment has been used regularly, providing quarterly reports on equipment activity.

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Testing Strategy

The project includes comprehensive test coverage for both smart contracts:
- Unit tests for individual contract functions
- Integration tests for contract interactions
- Statistical validation for fitness calculations
- Edge case testing for data validation

## Security Considerations

- Input validation for all user data
- Protection against integer overflow in calculations
- Proper access control for sensitive functions
- Data integrity checks for fitness metrics

## Roadmap

- [ ] Advanced analytics dashboard
- [ ] Mobile app integration
- [ ] Social fitness challenges
- [ ] Integration with fitness wearables
- [ ] Multi-chain deployment support

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support, please create an issue in the GitHub repository or contact the development team.

## Disclaimer

This is a fitness tracking system built on blockchain technology. Results from the macro-driven rep simulator are for informational purposes only and should not replace professional fitness advice.