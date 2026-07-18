# AMD LoadLibrary Error 87 Root Fix and Public Guide Design

## Purpose

Build and publish an English-language, privacy-safe technical guide for a recurring Windows graphics-driver failure observed after replacing an NVIDIA GPU with an AMD GPU. The project must document the evidence, distinguish the root cause from the immediate symptom, provide safe diagnostic and repair scripts, and publish the material in forms that work well for GitHub search, web search engines, developers, and language models.

The same work also includes correcting the confirmed root-level residue on the affected Windows installation without undoing the already verified OpenGL and Vulkan repair.

## Confirmed Failure Chain

The public guide will describe the following evidence-backed chain:

1. Windows retains a display-class co-installer entry under `HKLM\SYSTEM\CurrentControlSet\Control\CoDeviceInstallers` after the NVIDIA GPU and its driver files are removed.
2. The retained entry points to `nvdispco6445671.dll,NvDspFixCoInstall`, while the referenced DLL no longer exists in `%SystemRoot%\System32`.
3. During a later AMD display-driver installation, SetupAPI attempts to load that absolute path and records Win32 error 126, `ERROR_MOD_NOT_FOUND`.
4. The AMD base display driver still reports a successful installation, but the related component packages report that no matching devices were found.
5. The virtual software-component devices expected from the AMD display INF are not created. These include the OpenGL, Vulkan, OpenCL, and Windows support components.
6. Because the OpenGL and Vulkan software components are absent, AMD's `regamdcomp.exe` registration step does not complete.
7. The required OpenGL and Vulkan files exist in DriverStore, but their final registry links are absent. OpenGL applications fail in `ChoosePixelFormat` with `LoadLibrary failed with error 87`, while `vulkaninfo` reports `Found no drivers`.
8. Restoring the missing OpenGL and Vulkan registrations repairs the immediate failure. Removing the stale NVIDIA class co-installer prevents the same broken installation path from being invoked by future display-driver installations.

The guide must present the stale NVIDIA co-installer as the root cause for this documented case, not as the universal cause of every error 87.

## Local Root Correction

The correction will use a dedicated elevated PowerShell script with these safeguards:

- Confirm the machine currently has an AMD display adapter.
- Refuse automatic removal if a present NVIDIA display adapter is detected.
- Read the display-class co-installer value and require an exact match for `nvdispco6445671.dll,NvDspFixCoInstall` before changing it.
- Confirm that `%SystemRoot%\System32\nvdispco6445671.dll` is absent.
- Export the complete `CoDeviceInstallers` key and the active AMD display-class key to a timestamped directory under `C:\tmp`.
- Remove only the stale NVIDIA entry. If the value contains additional co-installers, preserve every nonmatching entry and rewrite the remaining `REG_MULTI_SZ` data instead of deleting the complete value.
- Keep the already repaired OpenGL and Vulkan registrations intact.
- Trigger a non-destructive Plug and Play rescan.
- Verify that the stale entry is gone, the AMD display adapter remains healthy, the OpenGL WGL probe succeeds, and `vulkaninfo --summary` still detects the AMD GPU.
- Produce a rollback script that imports the exported registry backup.

No display-driver package will be removed, force-deleted, or downgraded as part of this correction. A future AMD installation will provide the definitive proof that the component devices are created normally after the stale co-installer has been removed; the guide will state this limitation explicitly.

## Public Repository

The repository will be named `amd-loadlibrary-error-87-fix` and published publicly under the authenticated GitHub account. Its default branch will be `main`.

The repository will contain:

- `README.md`: the complete standalone guide and primary source of truth.
- `index.md`: a small GitHub Pages entry point that includes the README content rather than duplicating it.
- `_config.yml`: GitHub Pages and Jekyll configuration, including title, description, canonical base URL, and sitemap support.
- `_layouts/default.html`: a minimal semantic layout with metadata, canonical link, Open Graph tags, and JSON-LD.
- `assets/styles.css`: accessible documentation-focused styling with no external runtime dependency.
- `scripts/diagnose-amd-registration.ps1`: read-only evidence collection with sanitized output.
- `scripts/repair-amd-registration.ps1`: guarded, backup-first repair covering both the stale co-installer and missing OpenGL/Vulkan registrations.
- `scripts/rollback-amd-registration.ps1`: explicit recovery path using a selected backup directory.
- `robots.txt`: allow crawling and reference the sitemap.
- `sitemap.xml`: canonical page discovery for search engines.
- `.github/workflows/pages.yml`: GitHub Pages build and deployment workflow.
- `LICENSE`: MIT license for the documentation and scripts.

## Guide Structure

The English guide will be organized for both linear reading and search retrieval:

1. Exact error messages and symptoms.
2. Short answer and confirmed root cause.
3. Who this guide applies to.
4. Safety warning for systems that still use NVIDIA hardware.
5. Evidence chain from SetupAPI, AMD INF files, and registry state.
6. Explanation of Windows `AddComponent`, AMD software components, and `regamdcomp.exe`.
7. Read-only diagnostic procedure.
8. Automated guarded repair.
9. Manual repair reference for advanced users.
10. Rollback instructions.
11. Verification with OpenGL and Vulkan.
12. Why DDU or AMD Cleanup Utility alone may not remove a global class co-installer entry.
13. Other possible causes of error 87 and how to distinguish them.
14. Frequently asked questions.
15. References to primary Microsoft documentation.

## Search and LLM Discoverability

The page title and main heading will contain the exact high-value phrase `AMD LoadLibrary failed with error 87 after switching from NVIDIA`.

The page will also include naturally written variants such as:

- `LoadLibrary failed with error 87: The parameter is incorrect`
- `OpenGL ChoosePixelFormat error 87 AMD`
- `Vulkan Found no drivers AMD`
- `missing OpenGLVendorName`
- `nvdispco DLL missing after NVIDIA uninstall`
- `AMD regamdcomp.exe did not register OpenGL Vulkan`

Structured data will use `TechArticle` and `FAQPage` JSON-LD. The visible page will include a concise diagnostic decision table so crawlers and language models can associate each symptom with its confirming test.

The repository description and topics will use the same terminology. Proposed topics are `amd`, `nvidia`, `opengl`, `vulkan`, `windows-drivers`, `loadlibrary-error-87`, and `gpu-troubleshooting`.

## Privacy and Anonymization

No private or machine-specific material will be published. The following data is prohibited from committed files, Git history, repository metadata, and the deployed page:

- Windows username or home-directory path.
- PCI instance IDs, subsystem IDs, serial numbers, or UUIDs.
- DriverStore package hashes.
- Temporary-directory GUIDs.
- Local timestamps that identify the original incident.
- Screenshots, clipboard images, raw transcripts, or original SetupAPI logs.
- GitHub authentication tokens or environment dumps.
- Codex session IDs, task paths, or conversation content.

Published log fragments will be reconstructed minimal examples containing only the error messages and generic paths required to explain the mechanism. Scripts will discover current paths dynamically and will sanitize diagnostic output by default.

The observed GPU family may be mentioned as an example, but the repair logic must not require a specific AMD model.

## Script Interface

`diagnose-amd-registration.ps1` will require no parameters and perform no writes. It will return a nonzero exit code when it detects a broken registration and print a compact report with these fields:

- AMD display adapter present.
- NVIDIA display adapter present.
- Stale NVIDIA display-class co-installer present.
- Referenced NVIDIA DLL present or absent.
- OpenGL vendor registry values present or absent.
- Vulkan 64-bit and 32-bit ICD registry values present or absent.
- AMD Vulkan manifests discovered.
- Suggested next action.

`repair-amd-registration.ps1` will default to preview mode. It will require `-Apply` to mutate the registry and will support `-BackupRoot`, defaulting to `C:\tmp`. It will stop before mutation when safety checks fail.

`rollback-amd-registration.ps1` will require `-BackupDirectory` and verify the expected exported files before invoking `reg import`.

## Validation

Local validation will include:

- PowerShell parser validation for every script.
- A read-only diagnosis before and after the root correction.
- Registry-type and exact-value verification after repair.
- Fresh OpenGL context creation that checks vendor, renderer, and version.
- `vulkaninfo --summary` with exit code zero and an AMD physical device.
- A privacy scan across every tracked file and the Git commit history for the prohibited local identifiers.
- Link and metadata checks for the generated site.
- Chrome inspection of the local page at desktop and mobile widths, following the environment requirement to use Chrome for web UI validation.
- GitHub Actions completion and a successful HTTP response from the final GitHub Pages URL.

## Publication Flow

After local validation:

1. Reauthenticate GitHub CLI for the intended account if required.
2. Create the public repository without adding server-generated starter files.
3. Push the local `main` branch.
4. Configure GitHub Pages to deploy through the committed workflow.
5. Add the repository description and topics.
6. Wait for the Pages workflow to complete.
7. Verify the repository and deployed page from unauthenticated URLs.

## Non-Goals

- Automatically uninstalling NVIDIA or AMD driver packages.
- Deleting every NVIDIA-related file or registry entry.
- Claiming that the documented residue is the only possible cause of error 87.
- Repairing GPU black screens, timeout detection and recovery events, hardware instability, or game-specific driver crashes.
- Publishing a machine-specific support transcript.
