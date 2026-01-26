# Security Policy

## Supported Versions

| Version | Supported          |
| ------- | ------------------ |
| 5.0.x   | :white_check_mark: |
| < 5.0   | :x:                |

## Reporting a Vulnerability

If you discover a security vulnerability within TGF Tuning Pack, please follow these steps:

1. **Do NOT** open a public GitHub issue
2. Send a private report to: security@thegeekfreaks.de
3. Include:
   - Description of the vulnerability
   - Steps to reproduce
   - Potential impact
   - Suggested fix (if any)

## Response Timeline

- **Initial Response**: Within 48 hours
- **Status Update**: Within 7 days
- **Resolution**: Depends on severity

## Security Considerations

### System Modifications

TGF Tuning Pack modifies Windows system settings. While we take great care to ensure safety:

- Always create a System Restore Point before applying tweaks
- Review tweaks before applying (use Dry Run mode)
- Some tweaks require admin privileges by design
- Experimental tweaks are clearly marked with risk levels

### Anti-Virus Alerts

Some anti-virus software may flag TGF Tuning Pack due to:

- Registry modifications
- Service configuration changes
- Scheduled task management

These are **false positives**. The source code is fully open for review.

### Safe Practices

1. Download only from official sources (GitHub releases)
2. Verify file checksums when available
3. Run in a VM for testing if unsure
4. Keep backups of important data

## Scope

The following are **in scope** for security reports:

- Code execution vulnerabilities
- Privilege escalation issues
- Data exposure risks
- Malicious tweak definitions

The following are **out of scope**:

- Issues requiring physical access
- Social engineering attacks
- Denial of service on local machine
- Known Windows security issues

## Acknowledgments

We appreciate responsible disclosure and will acknowledge security researchers who help improve TGF Tuning Pack.
