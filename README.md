<p align="center">
  <img src="assets/brand/banner.jpg" width="100%" alt="Setup Isurus banner">
</p>

# setup-isurus

Official GitHub Action and one-line installers for **[Isurus](https://github.com/benthica/isurus)** across Linux (`x86_64`, `arm64`), macOS (`arm64`, `x86_64`), and Windows (`x86_64`) with SHA-256 verification.

## GitHub Action Usage

```yaml
- uses: benthica/setup-isurus@v1
  with:
    version: latest # or v3.5.0
- run: isurus check --manifest isurus.toml
- run: isurus audit --sarif src/main.isr > isurus.sarif
```

### Capability Escalation Gate (`--autonomy-gate`)

```yaml
- run: isurus audit --diff --autonomy-gate old/main.isr new/main.isr
```

Exits `0` when safe (no unexpected capability escalation) and `2` when human review is required.

## One-Line Installers

**macOS / Linux:**
```sh
curl -fsSL https://raw.githubusercontent.com/benthica/setup-isurus/main/install.sh | bash
```

**Windows (PowerShell):**
```powershell
irm https://raw.githubusercontent.com/benthica/setup-isurus/main/install.ps1 | iex
```
