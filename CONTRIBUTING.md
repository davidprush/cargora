# Contributing to Cargora

Thank you for your interest in Cargora. Issues and pull requests are welcome.

## Before you start

- Search existing issues before opening a new one, and describe the macOS version, the Cargora version and the steps to reproduce.
- For larger changes, open an issue first so the approach can be agreed before you write code.
- Keep changes small and focused. One pull request should do one thing.

## Development

Cargora is a native macOS app for Apple Silicon, written as a Swift Package Manager package.

```sh
git clone https://github.com/davidprush/cargora.git
cd cargora
swift test
scripts/build_dmg.sh        # Cargora.dmg in dist-<version>
scripts/launch_check.sh path/to/Cargora.app
```

- Every pull request must build cleanly and pass the full test suite.
- Add or update tests for behaviour you change.
- Keep the modular layout: each Swift target keeps one job, and lower modules do not depend on the window.
- Do not add code that needs `sudo` or an administrator password.

## Privacy rules

- Screenshots and fixtures must use the built-in demo data. Never include real file names from private folders, account names or home paths.
- Do not commit secrets, tokens, private keys, real IP addresses, private hostnames or personal data.
- Keep screenshots free of private details, and use Light and Dark views of the current interface.

## Style

- Follow the existing Swift style in the file you edit.
- Update `README.md` and `CHANGELOG.md` when a change affects users.
- Keep [NOTICE.md](NOTICE.md) and the license texts accurate when dependencies change.

## License

By contributing, you agree that your contributions are licensed under the MIT License in [LICENSE](LICENSE). Inherited third-party licenses stay in force.
