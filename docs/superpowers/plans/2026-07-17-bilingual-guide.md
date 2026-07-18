# Bilingual Troubleshooting Guide Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Publish complete English and Spanish versions of the AMD LoadLibrary error 87 guide with shared repair scripts, reciprocal language navigation, language-specific SEO, and verified GitHub Pages deployment.

**Architecture:** Preserve `README.md` and `/` as the English source/page, add `es/README.md` and `/es/` as the Spanish source/page, and reuse one Liquid layout whose metadata changes from page front matter. Both documents link to the same tested PowerShell scripts; the sitemap, structured data, and validator cover both languages independently.

**Tech Stack:** Markdown, Jekyll/Liquid, HTML5, JSON-LD, CSS, Node.js dependency-free validation, GitHub Actions, GitHub Pages, PowerShell 5.1.

## Global Constraints

- Keep English at `/` and Spanish at `/es/`; do not combine the complete articles.
- Keep PowerShell source and output English-only and do not duplicate the scripts.
- Preserve the confirmed diagnosis, safety conditions, commands, registry names, limitations, and Microsoft documentation links in both guides.
- Use canonical URLs `https://zogar89.github.io/amd-loadlibrary-error-87-fix/` and `https://zogar89.github.io/amd-loadlibrary-error-87-fix/es/`.
- Add reciprocal `hreflang="en"`, `hreflang="es"`, and `hreflang="x-default"` metadata without automatic language redirects.
- Keep the existing privacy prohibitions and do not add analytics or external runtime scripts.
- Do not change or reapply the local registry repair.

---

### Task 1: Define the bilingual public contract

**Files:**
- Modify: `tests/validate-public-files.mjs`

**Interfaces:**
- Consumes: the existing `read()`, `check()`, structured-data parsing, canonical, workflow, and privacy validators.
- Produces: failing assertions for the Spanish source/page, language navigation, canonical/alternate metadata, Spanish SEO phrases, and bilingual sitemap.

- [ ] **Step 1: Extend required-file and phrase assertions**

Add `es/README.md` and `es/index.md` to `requiredFiles`. Add these exact Spanish phrases to a `requiredSpanishPhrases` array and check them against `es/README.md`:

```js
const requiredSpanishPhrases = [
  'AMD LoadLibrary falló con el error 87 después de cambiar de NVIDIA',
  'LoadLibrary failed with error 87: El parámetro no es correcto',
  'error 87 de OpenGL ChoosePixelFormat en AMD',
  'Vulkan no encontró controladores AMD',
  'falta OpenGLVendorName',
  'falta la DLL nvdispco después de desinstalar NVIDIA',
  'AMD regamdcomp.exe no registró OpenGL ni Vulkan',
];
```

Require `README.md` to link to `es/README.md`, require `es/README.md` to link to `../README.md`, and require its shared script links to use `../scripts/<name>`.

- [ ] **Step 2: Add language-page metadata assertions**

Require root `index.md` front matter to contain `lang: en`, the English canonical and Spanish alternate; require `es/index.md` to contain `lang: es`, `permalink: /es/`, the Spanish canonical and English alternate, and `{% include_relative README.md %}`.

Require the layout to contain these dynamic interfaces:

```liquid
<html lang="{{ page.lang | default: 'en' }}">
<link rel="canonical" href="{{ page.canonical_url }}">
<link rel="alternate" hreflang="en" href="https://zogar89.github.io/amd-loadlibrary-error-87-fix/">
<link rel="alternate" hreflang="es" href="https://zogar89.github.io/amd-loadlibrary-error-87-fix/es/">
<link rel="alternate" hreflang="x-default" href="https://zogar89.github.io/amd-loadlibrary-error-87-fix/">
```

Require `sitemap.xml` to contain both `<loc>` URLs and reciprocal `xhtml:link` alternates.

- [ ] **Step 3: Run the validator and confirm the intentional failure**

Run:

```powershell
node tests\validate-public-files.mjs
```

Expected: exit code `1` with missing `es/README.md`, missing `es/index.md`, and missing language-metadata assertions.

- [ ] **Step 4: Commit the failing contract**

```powershell
git add tests/validate-public-files.mjs
git commit -m "test: define bilingual documentation contract"
```

---

### Task 2: Implement the Spanish guide and language-aware Pages layout

**Files:**
- Modify: `README.md`
- Create: `es/README.md`
- Modify: `index.md`
- Create: `es/index.md`
- Modify: `_layouts/default.html`
- Modify: `assets/styles.css`
- Modify: `sitemap.xml`
- Modify: `_config.yml`

**Interfaces:**
- Consumes: Task 1 assertions and the existing English article, canonical URLs, JSON-LD, and documentation styles.
- Produces: two crawlable language pages with reciprocal navigation and one shared implementation.

- [ ] **Step 1: Add repository-language navigation**

Insert this immediately below the English H1 in `README.md`:

```markdown
**Languages:** English · [Español](es/README.md)
```

Start `es/README.md` with:

```markdown
# AMD LoadLibrary falló con el error 87 después de cambiar de NVIDIA

**Idiomas:** [English](../README.md) · Español
```

- [ ] **Step 2: Write the complete Spanish translation**

Translate every English section without omission, using these exact Spanish section headings in this order:

```markdown
## Respuesta breve
## A quién se aplica esta guía
## Mapa de diagnóstico rápido
## Cadena de evidencias
## Por qué importan los componentes AMD
## Diagnóstico de solo lectura
## Reparación automatizada con protecciones
## Qué modifica la reparación
## Referencia de reparación manual
## Reversión
## Verificación
## Por qué las herramientas de limpieza pueden no ser suficientes
## Otras causas del error 87
## Preguntas frecuentes
## Referencias
## Licencia y contribuciones
```

Preserve all PowerShell commands and registry/file literals exactly. Change local links to `../scripts/diagnose-amd-registration.ps1`, `../scripts/repair-amd-registration.ps1`, `../scripts/rollback-amd-registration.ps1`, and `../LICENSE`. Translate explanatory prose, table headings, cautions, FAQ answers, and verification steps. State explicitly that the stale NVIDIA co-installer is the confirmed root cause for this documented case, not every error 87.

- [ ] **Step 3: Add language-specific page front matter**

Replace root `index.md` front matter with:

```yaml
---
layout: default
lang: en
title: AMD LoadLibrary failed with error 87 after switching from NVIDIA
description: Root cause, diagnosis, and guarded repair for missing AMD OpenGL and Vulkan registration after replacing an NVIDIA GPU.
canonical_url: https://zogar89.github.io/amd-loadlibrary-error-87-fix/
alternate_url: https://zogar89.github.io/amd-loadlibrary-error-87-fix/es/
permalink: /
---
```

Create `es/index.md` with:

```markdown
---
layout: default
lang: es
title: AMD LoadLibrary falló con el error 87 después de cambiar de NVIDIA
description: Causa raíz, diagnóstico y reparación protegida del registro OpenGL y Vulkan de AMD después de reemplazar una GPU NVIDIA.
canonical_url: https://zogar89.github.io/amd-loadlibrary-error-87-fix/es/
alternate_url: https://zogar89.github.io/amd-loadlibrary-error-87-fix/
permalink: /es/
---

{% include_relative README.md %}
```

- [ ] **Step 4: Make layout metadata bilingual**

Use `page.lang`, `page.title`, `page.description`, and `page.canonical_url` for the HTML language, title, description, canonical, Open Graph URL, `TechArticle.headline`, `TechArticle.description`, `TechArticle.mainEntityOfPage`, and `TechArticle.inLanguage`.

Add the three fixed alternate links from Task 1. Wrap FAQ JSON-LD in `{% if page.lang == 'es' %}` and provide Spanish versions of the same three visible questions/answers; keep the current English JSON-LD in `{% else %}`.

Add a visible language navigation element with:

```liquid
<nav class="language-switcher" aria-label="Language">
  <a href="{{ '/' | relative_url }}"{% if page.lang == 'en' %} aria-current="page"{% endif %}>English</a>
  <span aria-hidden="true">/</span>
  <a href="{{ '/es/' | relative_url }}"{% if page.lang == 'es' %} aria-current="page"{% endif %}>Español</a>
</nav>
```

- [ ] **Step 5: Style the language selector responsively**

Add `.header-actions` and `.language-switcher` rules that keep the selector and GitHub link grouped, give the active language a visible underline/color, and wrap at narrow widths. Do not hide either language link in the mobile media query.

- [ ] **Step 6: Publish both URLs in the sitemap and config**

Add the `xmlns:xhtml="http://www.w3.org/1999/xhtml"` namespace. Each `<url>` entry must contain its `<loc>` plus `xhtml:link` elements for English, Spanish, and x-default. Add `languages: [en, es]` to `_config.yml` and keep the English canonical as `canonical_url`.

- [ ] **Step 7: Run local validation**

```powershell
node --check tests\validate-public-files.mjs
node tests\validate-public-files.mjs
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\RegistryRepair.Tests.ps1
git diff --check
```

Expected: `PUBLIC_FILES_VALIDATION_OK`, `REGISTRY_CORE_TESTS_OK`, and exit code `0`.

- [ ] **Step 8: Commit the bilingual site**

```powershell
git add README.md es index.md _config.yml _layouts/default.html assets/styles.css sitemap.xml
git commit -m "docs: add complete Spanish troubleshooting guide"
```

---

### Task 3: Audit, publish, and verify both languages

**Files:**
- No new committed files.
- Public deployment: existing GitHub repository and Pages site.

**Interfaces:**
- Consumes: both language pages and the existing `.github/workflows/pages.yml` deployment workflow.
- Produces: updated public `main`, successful Pages deployment, and anonymous HTTP evidence for `/` and `/es/`.

- [ ] **Step 1: Run the complete pre-push audit**

```powershell
node tests\validate-public-files.mjs
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\RegistryRepair.Tests.ps1
git diff --check
git status --short --branch
git log --format='%h %an <%ae> %s' -5
```

Expected: both test success markers, clean worktree, and only `Zogar89@users.noreply.github.com` in recent commit metadata.

- [ ] **Step 2: Push `main` and update the bilingual description**

```powershell
git push origin main
gh repo edit Zogar89/amd-loadlibrary-error-87-fix --description "Bilingual EN/ES root cause, diagnosis, and safe repair for AMD LoadLibrary error 87 after switching from NVIDIA."
```

- [ ] **Step 3: Wait for Pages deployment**

Use `gh run list --workflow pages.yml`, select the run for the new `main` commit, and wait with bounded polling until `status=completed` and `conclusion=success`. If it fails, inspect only that run's failed logs, correct the repository, rerun validation, commit, and push.

- [ ] **Step 4: Verify English and Spanish anonymously**

Fetch both public URLs without GitHub authentication and require HTTP `200`. For English require the English canonical, `hreflang` alternates, English heading, `TechArticle`, `FAQPage`, and `scripts/repair-amd-registration.ps1`. For Spanish require the Spanish canonical, the same alternates, Spanish heading, both JSON-LD types, and `../scripts/repair-amd-registration.ps1` resolved in the rendered link.

- [ ] **Step 5: Report evidence and the Chrome limitation**

Report repository URL, English URL, Spanish URL, workflow run, validation markers, and that indexing is enabled but search-engine indexing time is not guaranteed. State that automated Chrome visual inspection remains unavailable because its Native Messaging registration is broken; do not install or repair that connector automatically.
