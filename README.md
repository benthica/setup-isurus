# setup-yant

Official GitHub Action and one-line installers for **[Yant](https://github.com/yantna/yant)** across Linux (`x86_64`, `arm64`), macOS (`arm64`, `x86_64`), and Windows (`x86_64`) with SHA-256 verification.

## GitHub Action Usage

```yaml
- uses: yantna/setup-yant@v1
  with:
    version: latest # or v2.7.0
- run: yant check --manifest yant.toml
- run: yant audit --sarif src/main.yant > yant.sarif
```

### Capability Escalation Gate (`--autonomy-gate`)

```yaml
- run: yant audit --diff --autonomy-gate old/main.yant new/main.yant
```

Exits `0` when safe (no unexpected capability escalation) and `2` when human review is required.

## One-Line Installers

**macOS / Linux:**
```sh
curl -fsSL https://raw.githubusercontent.com/yantna/setup-yant/main/install.sh | sh
```

**Windows (PowerShell):**
```powershell
irm https://raw.githubusercontent.com/yantna/setup-yant/main/install.ps1 | iex
```
