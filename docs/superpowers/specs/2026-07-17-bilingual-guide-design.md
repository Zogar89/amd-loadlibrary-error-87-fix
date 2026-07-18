# Bilingual English and Spanish Guide Design

## Goal

Publish the troubleshooting guide in English and Spanish without mixing both languages into one long document, duplicating repair logic, weakening search indexing, or exposing private machine data.

## Information Architecture

- Keep English as the repository and Pages root language.
- Keep the canonical English article in `README.md` and publish it at `/`.
- Add the canonical Spanish article in `es/README.md` and publish it at `/es/` through `es/index.md`.
- Add visible `English` and `Español` navigation links to both pages and both README documents.
- Keep the PowerShell scripts language-neutral in behavior and English-only in source/output so there is one implementation to test and maintain.

## Translation Scope

The Spanish guide will be a complete technical translation of the English guide, preserving:

- the confirmed failure chain and its limitations;
- safety warnings for systems with present NVIDIA hardware;
- diagnostic exit codes;
- preview, repair, rollback, and verification commands;
- the reconstructed and sanitized evidence example;
- distinctions between this confirmed cause and other possible error 87 causes;
- links to the same primary Microsoft documentation; and
- links to the same three guarded PowerShell scripts.

Commands, registry paths, filenames, error strings, function names, and vendor terminology remain unchanged when translating them is technically incorrect or would make troubleshooting harder.

## SEO and Structured Data

- Give each language its own canonical URL:
  - English: `https://zogar89.github.io/amd-loadlibrary-error-87-fix/`
  - Spanish: `https://zogar89.github.io/amd-loadlibrary-error-87-fix/es/`
- Add reciprocal `hreflang="en"`, `hreflang="es"`, and `hreflang="x-default"` links.
- Render the HTML `lang` attribute, title, description, Open Graph metadata, `TechArticle`, and `FAQPage` content from language-specific front matter and layout branches.
- Add both URLs and their alternate-language relationships to `sitemap.xml`.
- Preserve the current English search phrases and add natural Spanish equivalents for the exact error, OpenGL, Vulkan, missing registration, stale `nvdispco` DLL, and skipped `regamdcomp.exe` symptoms.
- Do not add automatic language redirects, analytics, external scripts, or browser-language detection.

## Layout and Navigation

- Reuse the existing documentation layout and styles.
- Add a compact language selector to the sticky header.
- Clearly mark the active language with text and `aria-current="page"`.
- Keep navigation usable at mobile widths without hiding either language choice.
- Keep all article content server-rendered and crawlable.

## Validation

Extend the dependency-free public-file validator to require:

- the Spanish README and Pages entry point;
- full English and Spanish search phrases;
- reciprocal language navigation;
- both canonical URLs and `hreflang` metadata;
- valid English and Spanish structured data;
- both sitemap entries;
- working relative links from the nested Spanish document to the shared scripts; and
- the existing privacy prohibitions across both languages.

Run the PowerShell safety tests, public-file validator, `git diff --check`, privacy scan, GitHub Actions workflow, and anonymous HTTP/HTML checks before reporting publication. Chrome inspection remains desirable but is not a release blocker while the local Chrome Native Messaging connector is unavailable; no plugin repair will be attempted automatically.

## Publication

Commit the bilingual documentation and layout changes to `main`, push to the existing public repository, wait for the GitHub Pages workflow, and verify HTTP 200 plus language-specific canonical, alternate, structured-data, headings, and repair links on both public URLs.

## Non-Goals

- Translating or duplicating the PowerShell implementation.
- Combining both full articles on one page.
- Redirecting visitors based on browser language.
- Changing the confirmed technical diagnosis or local registry repair.
- Publishing machine-specific logs, paths, identifiers, screenshots, or backup contents.
