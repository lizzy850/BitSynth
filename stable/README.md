# BitSynth 

**A Decentralized Stablecoin Backed by Bitcoin**

BitSynth is a synthetic USD stablecoin protocol built on Stacks, backed by sBTC (Bitcoin on Stacks). Users can lock their Bitcoin as collateral and mint BitSynth tokens that maintain a stable peg to the US Dollar.

##  Overview

BitSynth brings DeFi-style stablecoin minting to the Bitcoin ecosystem, leveraging Stacks' smart contract capabilities and sBTC's trustless Bitcoin bridge. The protocol maintains stability through over-collateralization and a liquidation mechanism.

### Key Features

- **Bitcoin-Backed Stability**: Every BitSynth token is backed by sBTC collateral at a minimum 150% ratio
- **Decentralized Minting**: Users mint BitSynth directly against their Bitcoin holdings
- **Liquidation Protection**: Automated liquidation system keeps the protocol solvent
- **Native Bitcoin Integration**: Built specifically for the Stacks ecosystem and sBTC
- **Transparent & Auditable**: All operations recorded on-chain

##  Architecture

### Core Components

1. **Collateral Vaults**: User-owned vaults that hold sBTC collateral
2. **Minting Mechanism**: Over-collateralized BitSynth token issuance
3. **Liquidation Engine**: Maintains protocol health by liquidating under-collateralized vaults
4. **Price Oracle**: (Integration point for Redstone/Pyth/Pragma oracles)

### Technical Specifications

- **Minimum Collateral Ratio**: 150%
- **Liquidation Penalty**: 10%
- **Token Standard**: SIP-010 (Fungible Token)
- **Smart Contract Language**: Clarity
- **Network**: Stacks Blockchain

##  Getting Started

### Prerequisites

```bash
# Install Clarinet
curl -L https://github.com/hirosystems/clarinet/releases/download/v1.8.0/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin/

# Verify installation
clarinet --version
```

### Installation

```bash
# Clone the repository
git clone https://github.com/lizzy850/BitSynth.git
cd bitsynth

# Initialize Clarinet project (if not already done)
clarinet integrate

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

### Project Structure

```
bitsynth/
├── contracts/
│   └── bitsynth.clar          # Main BitSynth contract
├── tests/
│   └── bitsynth_test.ts       # Contract tests
├── settings/
│   └── Devnet.toml           # Network configuration
├── Clarinet.toml             # Project configuration
└── README.md
```

##  Usage

### Minting BitSynth

Users mint BitSynth by depositing sBTC collateral:

```clarity
;; Mint 1000 BitSynth (in cents) with 0.01 BTC collateral (1,000,000 sats)
(contract-call? .bitsynth mint-bitsynth u1000000 u100000)
```

### Burning BitSynth

Reduce debt and unlock collateral:

```clarity
;; Burn 500 BitSynth to reduce debt
(contract-call? .bitsynth burn-bitsynth u50000)
```

### Withdrawing Collateral

After reducing debt, withdraw excess collateral:

```clarity
;; Withdraw 500,000 sats of sBTC
(contract-call? .bitsynth withdraw-collateral u500000)
```

### Checking Vault Status

```clarity
;; Get your vault information
(contract-call? .bitsynth get-vault tx-sender)

;; Check collateral ratio
(contract-call? .bitsynth get-vault-collateral-ratio tx-sender)

;; Check if vault is safe from liquidation
(contract-call? .bitsynth is-vault-safe tx-sender)
```

##  Example Scenarios

### Scenario 1: Opening a Position

1. User has 0.1 sBTC (10,000,000 sats)
2. BTC price is $43,000
3. Collateral value: $4,300
4. User can mint up to: $4,300 / 1.5 = $2,866 worth of BitSynth
5. User mints 2,500 BitSynth ($25.00)
6. Collateral ratio: 172% (Safe )

### Scenario 2: Liquidation Risk

1. User's vault has collateral ratio of 148%
2. BTC price drops, ratio falls to 145%
3. Vault becomes eligible for liquidation
4. Liquidator repays user's debt and receives collateral + 10% bonus
5. Protocol remains solvent

##  Security Features

- **Over-collateralization**: 150% minimum ratio prevents insolvency
- **Liquidation Mechanism**: Incentivized liquidators maintain protocol health
- **Oracle Integration Points**: Ready for production oracle integration
- **Immutable Logic**: Core contract logic cannot be changed post-deployment

##  Roadmap

### Phase 1: MVP (Current)
- [ ] Core vault mechanics
- [ ] Minting and burning functionality
- [ ] Basic liquidation system
- [ ] Comprehensive test suite

### Phase 2: Production Ready
- [ ] Production oracle integration (Redstone/Pyth)
- [ ] sBTC bridge integration
- [ ] Governance system
- [ ] Frontend dApp
- [ ] Security audit

### Phase 3: Advanced Features
- [ ] Interest rates on debt
- [ ] Stability pool for liquidations
- [ ] Multi-collateral support
- [ ] Cross-chain bridges
- [ ] Institutional features