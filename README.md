# on/off

Remote power control for your Windows PC from an iPhone, anywhere in the world.

- **iOS app** (SwiftUI, dark glowing UI) with a big power button and quick actions for Wake / Shutdown / Restart / Sleep / Lock.
- **PC Agent** (Python, Windows) that runs on login and listens for signed commands.
- **Cloud relay** via free [ntfy.sh](https://ntfy.sh) — no port forwarding, works on mobile data.
- **HMAC-SHA256** signed commands with replay protection.

See [docs/SETUP.md](docs/SETUP.md) for full install & build instructions.

```
on-off-system/
├── ios-app/              SwiftUI source + XcodeGen project
├── pc-agent/             Python agent + Windows installer
├── .github/workflows/    GitHub Actions workflow that builds the IPA for you
└── docs/SETUP.md         Step-by-step guide
```
