A blockchain-powered automobile insurance platform that calculates premiums based on actual driving behavior and mileage consumption rather than fixed monthly rates.

## Overview

This smart contract system manages vehicle insurance policies where drivers pay proportionally to their road usage and maintain lower premiums through safe driving records. The platform tracks mileage, evaluates driving patterns, processes claims, and adjusts pricing dynamically.

## Core Features

### Policy Management
- Register vehicles with owner verification
- Activate coverage with initial stake deposits
- Deactivate policies and process refunds
- Track policy status and coverage periods

### Usage Tracking
- Record trip distances in miles
- Calculate accumulated mileage per policy
- Charge micro-payments per mile driven
- Maintain transparent usage logs

### Safety Scoring
- Track incident reports per driver
- Calculate safety multipliers affecting rates
- Reward accident-free driving with discounts
- Penalize risky behavior with surcharges

### Claims Processing
- Submit damage claims with estimated costs
- Admin review and approval workflow
- Automatic payout disbursement
- Claim history tracking per policy

### Dynamic Pricing
- Base rate per mile configuration
- Safety score multipliers (0.5x to 2.0x)
- Real-time premium calculations
- Balance tracking and automated charging

## How It Works

1. **Registration**: Vehicle owners create policies by providing vehicle details and depositing initial funds
2. **Activation**: Admin approves and activates coverage after verification
3. **Usage Logging**: Each trip records mileage and charges the account accordingly
4. **Safety Tracking**: Driving incidents adjust the safety score and pricing multiplier
5. **Claims**: Drivers submit claims which admin reviews and processes
6. **Settlement**: Low-balance accounts get warnings; policies deactivate when funds deplete

## Technical Architecture

- **Data Storage**: Maps for policies, usage logs, claims, and configuration
- **Access Control**: Admin-only functions for critical operations
- **Error Handling**: Comprehensive validation with specific error codes
- **Read Functions**: Public getters for transparency

## Contract Functions

### Public Functions
- `create-policy`: Register new vehicle coverage
- `record-trip`: Log mileage and process charges
- `report-incident`: Record driving safety events
- `submit-claim`: Request damage compensation
- `add-balance`: Top up policy funds
- `deactivate-policy`: Cancel coverage and withdraw remaining balance

### Admin Functions
- `activate-policy`: Enable coverage after approval
- `approve-claim`: Process and pay valid claims
- `reject-claim`: Deny fraudulent or invalid claims
- `update-base-rate`: Adjust per-mile pricing
- `set-safety-score`: Override calculated safety multipliers

### Read-Only Functions
- `get-policy`: Retrieve policy details
- `get-usage-total`: Check accumulated mileage
- `get-claim-info`: View claim status
- `calculate-trip-cost`: Estimate charges before driving
- `get-policy-balance`: Check remaining funds

## Pricing Model

**Base Rate**: Configurable micro-STX per mile (default: 100)

**Safety Multiplier**: 
- Excellent (0 incidents): 0.5x discount
- Good (1-2 incidents): 0.75x discount
- Average (3-4 incidents): 1.0x standard rate
- Poor (5-6 incidents): 1.5x surcharge
- High-risk (7+ incidents): 2.0x surcharge

**Trip Cost Formula**: `miles × base-rate × safety-multiplier`

## Security Features

- Owner-only policy modifications
- Admin-controlled activations and claims
- Balance validation before charging
- Duplicate prevention via counters
- Status checks on all operations

## Use Cases

- Individual drivers reducing premiums through limited usage
- City commuters paying less than highway drivers
- Safe drivers earning substantial discounts
- Fleet management with per-vehicle tracking
- Seasonal vehicle owners avoiding off-season charges

