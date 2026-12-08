=
                         CERTKIT-BLACKFORGE
=
<img width="1217" height="998" alt="imagen" src="https://github.com/user-attachments/assets/055831d1-4cf7-4262-be53-4116bb21e853" />
Certkit-Blackforge is an all-in-one tool for managing SSL/TLS
certificates on Linux systems.

It is designed for system administrators, DevOps, SREs, and security
teams who need to create, sign, convert, and install certificates in a
simple, guided, and portable way.


---------------------------------------------------------------------
MAIN FEATURES
---------------------------------------------------------------------

- Interactive menu-driven interface
- Multilingual support (Spanish / English)
- Compatible with multiple Linux distributions
- Full SSL/TLS certificate lifecycle management
- Let’s Encrypt (ACME) support
- Internal CA (Root / signed certificates)
- Client certificates (mTLS)
- Wildcard certificates (*.domain.com)
- Self-signed certificates
- Java Keystore (cacerts) support
- Post-quantum hybrid certificates (ML-DSA + ECDSA dual-stack, hybrid
  X25519MLKEM768 TLS 1.3) - requires OpenSSL >= 3.5
- Automatic dependency detection and installation
- Hacker-style green Matrix banner
- Clean, portable Bash code with minimal dependencies


---------------------------------------------------------------------
SUPPORTED DISTRIBUTIONS
---------------------------------------------------------------------

- Debian / Ubuntu
- Red Hat Enterprise Linux
- Rocky Linux
- AlmaLinux
- Arch Linux
- SUSE / openSUSE

The script automatically detects the distribution and installs the
required dependencies.


---------------------------------------------------------------------
REQUIREMENTS
---------------------------------------------------------------------

- Bash 4 or newer
- Root access
- OpenSSL
- curl
- netcat

Optional:
- Java (keytool) - only installed when you open the Keytool menu
- certbot (for Let’s Encrypt)
- acme.sh (for DNS-01 and wildcard certificates)

Missing dependencies are installed automatically when possible.


---------------------------------------------------------------------
INSTALLATION
---------------------------------------------------------------------

1. *Clone the repository:*

   `git clone https://github.com/StealthByte0/certkit-blackforge.git`

2. *Enter the directory:*

   `cd certkit-blackforge`

3. *Grant execution permissions:*

   `chmod +x Certkit-Blackforge-i18n.sh`

4. *Run as root:*

   `sudo ./Certkit-Blackforge-i18n.sh`


---------------------------------------------------------------------
GENERAL USAGE
---------------------------------------------------------------------

When starting the tool:

1. Select the language
2. Navigate through the interactive menu
3. Choose the certificate type
4. Enter the requested information when prompted

No need to memorize OpenSSL commands or manually edit config files.


---------------------------------------------------------------------
SUPPORTED CERTIFICATE TYPES
---------------------------------------------------------------------

- SSL certificates via Let’s Encrypt
- Wildcard certificates (*.domain.com)
- Self-signed certificates
- Local Root CA
- Certificates signed by an internal CA
- Client certificates (mTLS)
- Export to PEM and PFX formats
- Import certificates into Java cacerts
- Post-quantum hybrid (dual-stack): ECDSA P-384 chain + ML-DSA-44/65/87
  chain for the same domain, with nginx/Apache config and a local
  TLS 1.3 handshake self-test
- Composite classic+ML-DSA certificates (experimental, needs oqs-provider)


---------------------------------------------------------------------
PROJECT STRUCTURE
---------------------------------------------------------------------

certkit-blackforge/
|
|-- Certkit-Blackforge-i18n.sh   <- ready-to-run single file (GENERATED, do not edit)
|-- build.sh                     <- joins src/*.sh into the single file
|-- src/
|   |-- core.sh          colors, i18n, prompts, validation, dependencies
|   |-- keytool.sh       Java keystores and cacerts
|   |-- csr.sh           CSR (simple and SAN)
|   |-- ca.sh            local CA, self-signed, client mTLS
|   |-- formats.sh       PFX / P12 / PEM
|   |-- letsencrypt.sh   Let's Encrypt (HTTP-01, wildcard DNS-01)
|   |-- pq.sh            post-quantum hybrid certificates
|   `-- main.sh          banner, main menu, main()
|-- tests/
|   `-- run.sh           smoke tests (no root, no internet needed)
|-- README.md
`-- LICENSE


---------------------------------------------------------------------
DEVELOPMENT
---------------------------------------------------------------------

Users only need Certkit-Blackforge-i18n.sh. To change the tool:

1. Edit the module in src/
2. Rebuild the single file:      ./build.sh
3. Run the tests:                ./tests/run.sh
4. Commit src/ AND the generated Certkit-Blackforge-i18n.sh

To verify the generated file is up to date (e.g. in CI):

   ./build.sh --check

The generated script only runs main() when executed directly, so it
can be loaded with "source" to test individual functions.



---------------------------------------------------------------------
IMPORTANT NOTES
---------------------------------------------------------------------

- For Let’s Encrypt HTTP-01, port 80 must be available
- For wildcard certificates, DNS-01 validation is recommended
- Always run the script as root
- Do not use in production without understanding the impact
- Always back up private keys and certificates


---------------------------------------------------------------------
BEST PRACTICES
---------------------------------------------------------------------

- Use client certificates (mTLS) for internal APIs
- Use an internal CA for closed environments
- Automate certificate renewals when possible
- Never share private keys
- Keep secure backups of certificates and keys


---------------------------------------------------------------------
AUTHOR
---------------------------------------------------------------------

Author: – ラストドラゴン
Alias: @Bl4ckD34thz
X (Twitter): https://x.com/bl4ckd34thz


---------------------------------------------------------------------
LICENSE
---------------------------------------------------------------------

This project is distributed under the GNU General Public License v3.0
(see the LICENSE file).

You are free to use, modify and distribute it, as long as derivative
works are also released under GPLv3.


---------------------------------------------------------------------
CONTRIBUTIONS
---------------------------------------------------------------------

Contributions are welcome.

If you find a bug or issue:
1. Open an issue
2. Describe the environment
3. Include logs (without sensitive data)


---------------------------------------------------------------------
DISCLAIMER
---------------------------------------------------------------------

This software is provided "as is", without warranty of any kind.
The author is not responsible for any direct or indirect damage
resulting from the use of this tool.


=====================================================================

