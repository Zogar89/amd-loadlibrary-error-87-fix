# AMD Error 87 Root Fix and Public Guide Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove the verified stale NVIDIA display-class co-installer safely, preserve working AMD OpenGL/Vulkan registration, and publish an anonymous English troubleshooting guide with guarded scripts through GitHub Pages.

**Architecture:** PowerShell scripts share a small pure-function core so safety decisions can be tested without mutating the registry. The complete article lives in `README.md`; Jekyll includes that source into `index.md` and wraps it with a custom SEO layout for GitHub Pages. Publication uses a public GitHub repository and the official Pages workflow.

**Tech Stack:** Windows PowerShell 5.1, native registry and PnP tools, HTML5/CSS, Jekyll on GitHub Pages, GitHub Actions, Git, GitHub CLI, Node.js for static validation.

## Global Constraints

- Public prose, script output, comments, and metadata are English-only.
- Never commit local usernames, home paths, PCI instance IDs, subsystem IDs, DriverStore hashes, temporary GUIDs, raw logs, screenshots, Codex identifiers, or tokens.
- Diagnosis is read-only; repair defaults to preview and requires `-Apply`.
- Repair must refuse to remove the NVIDIA co-installer when a present NVIDIA display adapter is detected.
- Remove only the exact stale `nvdispco6445671.dll,NvDspFixCoInstall` entry and preserve any other class co-installers.
- Create timestamped registry exports before every mutation and provide rollback.
- Do not remove, force-delete, downgrade, or reinstall display-driver packages.
- Claims must distinguish this confirmed case from other possible causes of error 87.
- Use primary Microsoft documentation for Windows driver-installation behavior.

---

## File Map

- `scripts/RegistryRepair.Core.ps1`: pure normalization, detection, and safety-plan functions.
- `scripts/diagnose-amd-registration.ps1`: read-only system inspection and compact sanitized report.
- `scripts/repair-amd-registration.ps1`: preview/apply workflow, backups, stale co-installer removal, OpenGL/Vulkan restoration, and PnP rescan.
- `scripts/rollback-amd-registration.ps1`: validates and imports registry backup files.
- `tests/RegistryRepair.Tests.ps1`: dependency-free unit tests for pure safety logic.
- `tests/validate-public-files.mjs`: metadata, link, workflow, and privacy validation.
- `README.md`: canonical technical guide.
- `index.md`: Jekyll entry point that includes `README.md`.
- `_config.yml`: GitHub Pages configuration.
- `_layouts/default.html`: semantic SEO layout and structured data.
- `assets/styles.css`: responsive documentation styling.
- `robots.txt`, `sitemap.xml`: crawler discovery.
- `.github/workflows/pages.yml`: build and deploy workflow.
- `.gitignore`, `LICENSE`: repository hygiene and licensing.

---

### Task 1: Test the registry safety model

**Files:**
- Create: `scripts/RegistryRepair.Core.ps1`
- Create: `tests/RegistryRepair.Tests.ps1`

**Interfaces:**
- Produces: `Get-StaleNvidiaCoInstallerPlan([string[]]$Entries, [bool]$DllExists, [bool]$NvidiaPresent)` returning an object with `Safe`, `Reason`, `OriginalEntries`, and `RemainingEntries`.
- Produces: `Test-AmdRegistrationState([object]$State)` returning `Healthy`, `OpenGLHealthy`, `VulkanHealthy`, and `Problems`.

- [ ] **Step 1: Write the failing dependency-free tests**

Create `tests/RegistryRepair.Tests.ps1` with an assertion helper and these exact cases:

```powershell
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\scripts\RegistryRepair.Core.ps1"

function Assert-Equal($Actual, $Expected, [string]$Message) {
    if (($Actual | ConvertTo-Json -Compress) -ne ($Expected | ConvertTo-Json -Compress)) {
        throw "$Message`nExpected: $($Expected | ConvertTo-Json -Compress)`nActual: $($Actual | ConvertTo-Json -Compress)"
    }
}

$stale = 'nvdispco6445671.dll,NvDspFixCoInstall'

$plan = Get-StaleNvidiaCoInstallerPlan -Entries @($stale) -DllExists:$false -NvidiaPresent:$false
Assert-Equal $plan.Safe $true 'A missing NVIDIA DLL with no NVIDIA adapter should be removable.'
Assert-Equal @($plan.RemainingEntries) @() 'The sole stale entry should leave an empty list.'

$plan = Get-StaleNvidiaCoInstallerPlan -Entries @($stale, 'Other.dll,Entry') -DllExists:$false -NvidiaPresent:$false
Assert-Equal @($plan.RemainingEntries) @('Other.dll,Entry') 'Unrelated co-installers must be preserved.'

$plan = Get-StaleNvidiaCoInstallerPlan -Entries @($stale) -DllExists:$false -NvidiaPresent:$true
Assert-Equal $plan.Safe $false 'A present NVIDIA adapter must block removal.'

$plan = Get-StaleNvidiaCoInstallerPlan -Entries @($stale) -DllExists:$true -NvidiaPresent:$false
Assert-Equal $plan.Safe $false 'An existing NVIDIA co-installer DLL must block automatic removal.'

$state = Test-AmdRegistrationState -State ([pscustomobject]@{
    OpenGL64 = $true; OpenGL32 = $true; Vulkan64 = $true; Vulkan32 = $true
})
Assert-Equal $state.Healthy $true 'Complete OpenGL and Vulkan registration should be healthy.'

Write-Output 'REGISTRY_CORE_TESTS_OK'
```

- [ ] **Step 2: Run the tests and confirm the intentional failure**

Run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\RegistryRepair.Tests.ps1
```

Expected: failure because `scripts/RegistryRepair.Core.ps1` does not exist.

- [ ] **Step 3: Implement the minimal pure functions**

Create `scripts/RegistryRepair.Core.ps1` with exact-match filtering for the stale NVIDIA value, safety guards for an existing DLL or present NVIDIA adapter, and independent OpenGL/Vulkan health calculation. The implementation must not access the registry or filesystem.

- [ ] **Step 4: Run the tests**

Run the same command. Expected final line: `REGISTRY_CORE_TESTS_OK` and exit code `0`.

- [ ] **Step 5: Commit the safety model**

```powershell
git add scripts/RegistryRepair.Core.ps1 tests/RegistryRepair.Tests.ps1
git commit -m "test: define safe NVIDIA co-installer cleanup"
```

---

### Task 2: Build diagnosis, repair, and rollback scripts

**Files:**
- Create: `scripts/diagnose-amd-registration.ps1`
- Create: `scripts/repair-amd-registration.ps1`
- Create: `scripts/rollback-amd-registration.ps1`
- Modify: `tests/RegistryRepair.Tests.ps1`

**Interfaces:**
- Consumes: pure functions from `scripts/RegistryRepair.Core.ps1`.
- Produces: diagnosis exit code `0` for healthy, `2` for detected broken registration, `3` for unsupported/unsafe state.
- Produces: repair preview by default and mutation only with `-Apply`.

- [ ] **Step 1: Add static and behavior tests**

Extend `tests/RegistryRepair.Tests.ps1` to assert that each public script parses through `[scriptblock]::Create`, that repair declares an `Apply` switch, and that diagnosis contains no `New-ItemProperty`, `Set-ItemProperty`, `Remove-ItemProperty`, `reg add`, or `reg delete` operation.

- [ ] **Step 2: Run tests and confirm they fail for missing scripts**

Expected: a missing-file failure for the three public scripts.

- [ ] **Step 3: Implement read-only diagnosis**

The diagnostic script must dynamically:

```powershell
$displayClass = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
$coInstallerKey = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\CoDeviceInstallers'
$displayClassGuid = '{4D36E968-E325-11CE-BFC1-08002BE10318}'
```

It must discover AMD/NVIDIA adapters from class subkeys, read the class co-installer list, discover `amd-vulkan64.json` and `amd-vulkan32.json` under DriverStore without printing package hashes, and report only booleans and generic system paths.

- [ ] **Step 4: Implement guarded repair**

`repair-amd-registration.ps1` must:

1. Call diagnosis and safety-plan functions.
2. Print the proposed mutations and exit without writing unless `-Apply` is supplied.
3. Export `CoDeviceInstallers`, the active AMD display key, and both Vulkan branches into `C:\tmp\amd-registration-backup-<timestamp>`.
4. Remove or rewrite only the exact stale NVIDIA co-installer entry.
5. Restore `OpenGLVendorName` and `OpenGLVendorNameWow` using dynamically discovered AMD OpenGL DLLs.
6. Register current 64-bit and 32-bit AMD Vulkan manifests with DWORD value `0`.
7. Run `pnputil /scan-devices`.
8. Re-run diagnosis and stop with a nonzero exit code if registration remains incomplete.

- [ ] **Step 5: Implement rollback**

Require `-BackupDirectory`, verify it is under `C:\tmp\amd-registration-backup-*`, require the expected `.reg` files, and import them only after all validation passes.

- [ ] **Step 6: Run tests and read-only diagnosis**

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\RegistryRepair.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\diagnose-amd-registration.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\repair-amd-registration.ps1
```

Expected: tests pass, diagnosis reports the current stale NVIDIA class co-installer, and repair prints preview mode without writing.

- [ ] **Step 7: Commit the scripts**

```powershell
git add scripts tests/RegistryRepair.Tests.ps1
git commit -m "feat: add guarded AMD registration repair"
```

---

### Task 3: Apply and verify the local root correction

**Files:**
- Runtime backup only: `C:\tmp\amd-registration-backup-<timestamp>\*.reg`
- No committed machine output.

**Interfaces:**
- Consumes: `scripts/repair-amd-registration.ps1 -Apply`.
- Produces: removed stale NVIDIA co-installer, preserved AMD registration, verified backup directory.

- [ ] **Step 1: Capture fresh pre-change evidence**

Run diagnosis and directly query the class co-installer value. Confirm the stale value exists, its DLL is absent, and no active NVIDIA adapter is present.

- [ ] **Step 2: Execute the elevated repair**

Launch Windows PowerShell 5.1 with `-Verb RunAs`, `-ExecutionPolicy Bypass`, the repair script, and `-Apply`. Wait for its exit code and record only the backup directory locally.

- [ ] **Step 3: Verify the root entry and graphics APIs**

Run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\diagnose-amd-registration.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ..\verify-amd-opengl.ps1
vulkaninfo --summary
```

Expected: stale co-installer absent, OpenGL verifier returns `OPENGL_VERIFY_OK`, Vulkan exits `0` and lists an AMD physical device.

- [ ] **Step 4: Validate rollback artifacts without importing them**

Run rollback in validation/preview mode and confirm the expected backups exist. Do not import while the repaired state is healthy.

---

### Task 4: Write the canonical guide and SEO wrapper

**Files:**
- Create: `README.md`
- Create: `index.md`
- Create: `_config.yml`
- Create: `_layouts/default.html`
- Create: `assets/styles.css`
- Create: `robots.txt`
- Create: `sitemap.xml`
- Create: `.gitignore`
- Create: `LICENSE`
- Create: `tests/validate-public-files.mjs`

**Interfaces:**
- Consumes: public scripts and evidence summarized in the spec.
- Produces: one canonical README included into the Pages article.

- [ ] **Step 1: Write the failing public-file validator**

The Node test must assert required files, required SEO phrases, one canonical URL, `TechArticle` and `FAQPage` JSON-LD, links to all three scripts, workflow references, and absence of prohibited local identifiers. It must recursively scan tracked public files while excluding `.git` and `docs/superpowers`.

- [ ] **Step 2: Run validator and confirm missing-file failures**

```powershell
node tests\validate-public-files.mjs
```

- [ ] **Step 3: Write the complete English README**

Use the exact guide order from the approved specification. Include a short diagnostic table, guarded repair commands, rollback, limitations, alternative causes, FAQ, and links to Microsoft Learn pages for `AddComponent`, component INFs, and co-installers.

- [ ] **Step 4: Implement the Pages wrapper**

`index.md` must contain Jekyll front matter and `{% include_relative README.md %}`. `_layouts/default.html` must render semantic `main` content, canonical/Open Graph metadata, and JSON-LD without analytics or external scripts.

- [ ] **Step 5: Add responsive styling and crawler files**

Use a high-contrast documentation layout, readable line length, code overflow handling, focus styles, and responsive tables. Set canonical URLs to `https://zogar89.github.io/amd-loadlibrary-error-87-fix/`.

- [ ] **Step 6: Run validation and inspect in Chrome**

Run the Node validator. Serve the generated or equivalent static page locally, then use Chrome at desktop and mobile widths to check headings, code blocks, links, and overflow.

- [ ] **Step 7: Commit documentation and site**

```powershell
git add README.md index.md _config.yml _layouts assets robots.txt sitemap.xml .gitignore LICENSE tests/validate-public-files.mjs
git commit -m "docs: publish AMD LoadLibrary error 87 guide"
```

---

### Task 5: Configure Pages and publish the repository

**Files:**
- Create: `.github/workflows/pages.yml`
- Modify: `tests/validate-public-files.mjs`

**Interfaces:**
- Produces: public GitHub repository and deployed Pages URL.

- [ ] **Step 1: Add the official Pages workflow**

Use `actions/checkout`, `actions/configure-pages`, `actions/jekyll-build-pages`, `actions/upload-pages-artifact`, and `actions/deploy-pages`, with `pages: write`, `id-token: write`, and a `github-pages` environment.

- [ ] **Step 2: Validate workflow and privacy**

Run the Node validator, PowerShell tests, `git diff --check`, and a tracked-file privacy scan. Inspect `git log --stat --oneline` to ensure only intended files exist in history.

- [ ] **Step 3: Commit deployment configuration**

```powershell
git add .github/workflows/pages.yml tests/validate-public-files.mjs
git commit -m "ci: deploy troubleshooting guide to Pages"
```

- [ ] **Step 4: Authenticate and create the public repository**

Verify `gh auth status`. If needed, run `gh auth login --web`. Then:

```powershell
gh repo create Zogar89/amd-loadlibrary-error-87-fix --public --source . --remote origin --push --description "Root cause, diagnosis, and safe repair for AMD LoadLibrary error 87 after switching from NVIDIA."
```

- [ ] **Step 5: Configure topics and Pages**

Use `gh repo edit` to add the approved topics and confirm Actions is the Pages build source through the GitHub API.

- [ ] **Step 6: Wait for deployment and verify anonymous access**

Wait for the Pages workflow to complete, open `https://zogar89.github.io/amd-loadlibrary-error-87-fix/`, verify HTTP success and canonical metadata, and inspect the deployed page in Chrome.

- [ ] **Step 7: Record final evidence**

Report the local backup directory, commits, repository URL, Pages URL, validation commands, and any residual limitation. Do not commit local verification output.
