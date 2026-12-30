# Contributing to TGF Tuning Pack 5.0

We love your input! We want to make contributing to TGF Tuning Pack as easy and transparent as possible, whether it's:

- Reporting a bug
- Discussing the current state of the code
- Submitting a fix
- Proposing new features
- Adding new tweaks
- Improving documentation
- Translating to other languages

## Development Process

We use GitHub to host code, to track issues and feature requests, as well as accept pull requests.

### Pull Requests

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Add your changes and commit them (`git commit -m 'Add some amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### PowerShell Style Guide

When contributing code, please follow these PowerShell style guidelines:

- Use `PascalCase` for function names (e.g., `Get-TGFTweakCatalog`)
- Use `camelCase` for local variables
- Use 4 spaces for indentation (not tabs)
- Use approved PowerShell verbs (Get, Set, New, Remove, etc.)
- Add comments for complex functionality
- Keep functions under 100 lines when possible
- Use explicit parameter declarations with types

### Tweak Contribution Guidelines

When adding new tweaks to the catalog:

1. **Use JSON format** - All tweaks are defined in `src/catalog/*.json`
2. **Include all required fields**:
   ```json
   {
     "id": "unique_tweak_id",
     "name": "Tweak Display Name",
     "description": "What this tweak does",
     "category": "Category Name",
     "risk": "safe|fast|experimental",
     "tags": ["gaming", "privacy", "etc"],
     "apply": { ... },
     "revert": { ... }
   }
   ```
3. **Test thoroughly** - Test apply AND revert operations
4. **Document incompatibilities** - Add to compatibility rules if needed
5. **Set appropriate risk level**:
   - `safe` - No risk, easily reversible
   - `fast` - Minor risk, may need verification
   - `experimental` - High risk, experts only

### Testing

Before submitting your code, please test it thoroughly:

- Test on both Windows 10 and Windows 11 if possible
- Verify both apply and revert operations work correctly
- Check for any error messages in the console
- Test in both Beginner and Pro modes
- Ensure no regressions in existing functionality

## Bug Reports and Feature Requests

We use GitHub issues to track public bugs and feature requests. Report a bug or suggest a feature by opening a new issue.

### Bug Reports

When reporting bugs, please include:

- A clear description of the issue
- Steps to reproduce the behavior
- Expected behavior vs actual behavior
- Screenshots if applicable
- Your environment:
  - Windows version (10/11/LTSC, build number)
  - PowerShell version
  - Any relevant installed software

### Feature Requests

When suggesting features, please include:

- A clear description of what you want to happen
- Justification for why this would be useful to most users
- Any relevant examples from other software

## Plugin Development

If you'd like to contribute plugins:

1. Follow the Plugin Developer Guide in `src/docs/PLUGIN_GUIDE.md`
2. Use the plugin template as a starting point
3. Test your plugin thoroughly before submitting
4. Include clear documentation in your plugin

### Plugin Structure

```
MyPlugin/
├── plugin.json    # Manifest with metadata
├── main.ps1       # Main plugin code
├── README.md      # Plugin documentation
└── icon.png       # Optional icon (64x64)
```

## Localization Contributions

If you'd like to contribute translations:

1. Add the new language to `src/lang/` folder
2. Copy an existing language file as a template
3. Translate all strings maintaining the same keys
4. Test the new language in both GUI and CLI modes
5. Follow existing naming conventions (e.g., `strings_fr.json`)

## Code of Conduct

- Be respectful and inclusive
- Focus on constructive feedback
- Help others learn and grow
- No harassment or discrimination

## License

By contributing, you agree that your contributions will be licensed under the project's GPLv3 License.

---

## Quick Links

- **Discord**: [discord.gg/thegeekfreaks](https://tgf.click/discord)
- **Issues**: [GitHub Issues](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues)
- [Report a bug or suggest a tweak](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues/new/choose)
- [Linux and macOS development](desktop/README.md) · [Package tests](desktop/vm/README.md) · [Share graphics](docs/README.md)

Thank you for contributing! 💜
