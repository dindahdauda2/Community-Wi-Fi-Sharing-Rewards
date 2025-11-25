# 📶 Community Wi-Fi Sharing Rewards

A decentralized smart contract built on Stacks blockchain that enables community members to share their Wi-Fi networks and earn rewards for providing internet access to others.

## 🚀 Features

### 🏠 Access Point Management
- **Register Access Points**: Set up your Wi-Fi hotspot with location, bandwidth, and reward rate
- **Toggle Status**: Enable or disable your access point availability
- **Earnings Tracking**: Monitor total sessions hosted and earnings accumulated

### 👤 User Management
- **User Registration**: Create profiles with reputation scoring system
- **Reputation System**: Build trust through ratings and verified status
- **Session Tracking**: Keep track of hosted and consumed Wi-Fi sessions

### 🔄 Wi-Fi Session Management
- **Start Sessions**: Connect to available access points with estimated data usage
- **End Sessions**: Complete sessions with actual data consumption and automatic reward calculation
- **Session Rating**: Rate the quality of Wi-Fi service provided (1-5 stars)

### 💰 Reward System
- **Fungible Token**: Native `wifi-reward-token` for incentivizing participation
- **Dynamic Pricing**: Host-defined reward rates based on data consumption
- **Platform Fee**: Configurable fee structure (default 5%, max 20%)
- **Reputation Bonuses**: Earn reputation points for quality service

## 📋 Smart Contract Functions

### Read-Only Functions
- `get-access-point` - Retrieve access point information
- `get-user-profile` - Get user profile and statistics
- `get-wifi-session` - View session details
- `get-user-balance` - Check token balance
- `calculate-reward` - Estimate rewards for data usage

### Public Functions
- `register-access-point` - Register a new Wi-Fi access point
- `register-user` - Create a new user profile
- `toggle-access-point-status` - Enable/disable access point
- `start-wifi-session` - Begin a Wi-Fi sharing session
- `end-wifi-session` - Complete session and distribute rewards
- `rate-session` - Rate the quality of service
- `transfer-tokens` - Send tokens to other users
- `withdraw-rewards` - Convert tokens to withdrawable rewards

### Admin Functions (Contract Owner Only)
- `verify-user` - Verify user accounts for enhanced trust
- `update-platform-fee` - Adjust platform fee percentage
- `emergency-pause` - Emergency stop functionality

## 🛠 Installation & Setup

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) and npm (for testing)

### Quick Start

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd Community-Wi-Fi-Sharing-Rewards
   ```

2. **Verify contract compilation**
   ```bash
   clarinet check
   ```

3. **Run tests**
   ```bash
   npm install
   npm test
   ```

4. **Deploy locally**
   ```bash
   clarinet integrate
   ```

## 📖 Usage Examples

### Register as a Wi-Fi Host
```lisp
(contract-call? .Community-Wi-Fi-Sharing-Rewards register-user)
(contract-call? .Community-Wi-Fi-Sharing-Rewards register-access-point 
  "Downtown Coffee Shop" 
  u1000  ;; 1000 Mbps bandwidth
  u10    ;; 10 tokens per MB reward rate
)
```

### Start a Wi-Fi Session
```lisp
(contract-call? .Community-Wi-Fi-Sharing-Rewards register-user)
(contract-call? .Community-Wi-Fi-Sharing-Rewards start-wifi-session 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; host address
  u100  ;; estimated 100MB usage
)
```

### Complete and Rate a Session
```lisp
(contract-call? .Community-Wi-Fi-Sharing-Rewards end-wifi-session 
  u1   ;; session ID
  u85  ;; actual 85MB used
)
(contract-call? .Community-Wi-Fi-Sharing-Rewards rate-session 
  u1   ;; session ID
  u5   ;; 5-star rating
)
```

## 💡 Architecture

### Data Structures
- **Access Points**: Location, bandwidth, status, earnings, session count
- **User Profiles**: Reputation score, session history, verification status
- **Wi-Fi Sessions**: Host/user info, timing, data usage, ratings

### Token Economics
- Rewards calculated as `data_used * reward_rate`
- Platform fee deducted from host rewards (5% default)
- Reputation bonuses for highly-rated hosts
- Token burning mechanism for withdrawals

### Security Features
- Owner-only administrative functions
- Session validation and timing checks
- Input validation and bounds checking
- Emergency pause functionality

## 🔒 Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Function restricted to contract owner |
| u101 | `err-not-found` | Requested resource not found |
| u102 | `err-already-exists` | Resource already exists |
| u103 | `err-insufficient-funds` | Not enough tokens for operation |
| u104 | `err-invalid-amount` | Amount must be greater than zero |
| u105 | `err-access-point-inactive` | Access point is not active |
| u106 | `err-user-not-registered` | User must be registered first |
| u107 | `err-invalid-session` | Session is not valid or active |
| u108 | `err-session-expired` | Session duration exceeded limits |

## 🔮 Future Enhancements

- 📍 Location-based access point discovery
- 📊 Advanced analytics and reporting
- 🔐 Enhanced security with multi-signature support
- 🌐 Cross-chain token bridge integration
- 📱 Mobile app integration
- ⚡ Layer 2 scaling solutions

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- Built on [Stacks](https://www.stacks.co/) blockchain
- Powered by [Clarity](https://clarity-lang.org/) smart contract language
- Testing framework by [Clarinet](https://github.com/hirosystems/clarinet)

---

**Happy Wi-Fi Sharing!** 🌐✨
