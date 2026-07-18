import fs from 'node:fs';
import path from 'node:path';
import process from 'node:process';

const root = path.resolve(import.meta.dirname, '..');
const errors = [];

function check(condition, message) {
  if (!condition) errors.push(message);
}

function read(relativePath) {
  const absolutePath = path.join(root, relativePath);
  check(fs.existsSync(absolutePath), `Missing required file: ${relativePath}`);
  return fs.existsSync(absolutePath) ? fs.readFileSync(absolutePath, 'utf8') : '';
}

function walk(directory, relativeBase = '') {
  const result = [];
  for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
    const relativePath = path.join(relativeBase, entry.name).replaceAll('\\', '/');
    if (relativePath === '.git' || relativePath.startsWith('.git/') ||
        relativePath === '.worktrees' || relativePath.startsWith('.worktrees/') ||
        relativePath === 'docs/superpowers' || relativePath.startsWith('docs/superpowers/')) {
      continue;
    }
    const absolutePath = path.join(directory, entry.name);
    if (entry.isDirectory()) result.push(...walk(absolutePath, relativePath));
    else result.push(relativePath);
  }
  return result;
}

const requiredFiles = [
  'README.md',
  'index.md',
  'es/README.md',
  'es/index.md',
  '_config.yml',
  '_layouts/default.html',
  'assets/styles.css',
  'robots.txt',
  'sitemap.xml',
  'LICENSE',
  '.github/workflows/pages.yml',
  'scripts/diagnose-amd-registration.ps1',
  'scripts/repair-amd-registration.ps1',
  'scripts/rollback-amd-registration.ps1',
];
requiredFiles.forEach(read);

const readme = read('README.md');
const requiredPhrases = [
  'AMD LoadLibrary failed with error 87 after switching from NVIDIA',
  'LoadLibrary failed with error 87: The parameter is incorrect',
  'OpenGL ChoosePixelFormat error 87 AMD',
  'Vulkan Found no drivers AMD',
  'missing OpenGLVendorName',
  'nvdispco DLL missing after NVIDIA uninstall',
  'AMD regamdcomp.exe did not register OpenGL Vulkan',
];
requiredPhrases.forEach((phrase) => check(readme.includes(phrase), `README is missing SEO phrase: ${phrase}`));
check(readme.includes('](es/README.md)'), 'README must link to the Spanish guide.');

for (const scriptName of ['diagnose-amd-registration.ps1', 'repair-amd-registration.ps1', 'rollback-amd-registration.ps1']) {
  check(readme.includes(`](scripts/${scriptName})`), `README must link to scripts/${scriptName}`);
}

const spanishReadme = read('es/README.md');
const requiredSpanishPhrases = [
  'AMD LoadLibrary falló con el error 87 después de cambiar de NVIDIA',
  'LoadLibrary failed with error 87: El parámetro no es correcto',
  'error 87 de OpenGL ChoosePixelFormat en AMD',
  'Vulkan no encontró controladores AMD',
  'falta OpenGLVendorName',
  'falta la DLL nvdispco después de desinstalar NVIDIA',
  'AMD regamdcomp.exe no registró OpenGL ni Vulkan',
];
requiredSpanishPhrases.forEach((phrase) => check(spanishReadme.includes(phrase), `Spanish README is missing SEO phrase: ${phrase}`));
check(spanishReadme.includes('](../README.md)'), 'Spanish README must link to the English guide.');
for (const scriptName of ['diagnose-amd-registration.ps1', 'repair-amd-registration.ps1', 'rollback-amd-registration.ps1']) {
  check(spanishReadme.includes(`](../scripts/${scriptName})`), `Spanish README must link to ../scripts/${scriptName}`);
}

const index = read('index.md');
check(index.startsWith('---'), 'index.md must contain Jekyll front matter.');
check(index.includes('{% include_relative README.md %}'), 'index.md must include README.md as the single article source.');
check(index.includes('lang: en'), 'index.md must declare English content.');
check(index.includes('canonical_url: https://zogar89.github.io/amd-loadlibrary-error-87-fix/'), 'index.md must declare the English canonical URL.');
check(index.includes('alternate_url: https://zogar89.github.io/amd-loadlibrary-error-87-fix/es/'), 'index.md must declare the Spanish alternate URL.');

const spanishIndex = read('es/index.md');
check(spanishIndex.startsWith('---'), 'es/index.md must contain Jekyll front matter.');
check(spanishIndex.includes('lang: es'), 'es/index.md must declare Spanish content.');
check(spanishIndex.includes('permalink: /es/'), 'es/index.md must publish at /es/.');
check(spanishIndex.includes('canonical_url: https://zogar89.github.io/amd-loadlibrary-error-87-fix/es/'), 'es/index.md must declare the Spanish canonical URL.');
check(spanishIndex.includes('alternate_url: https://zogar89.github.io/amd-loadlibrary-error-87-fix/'), 'es/index.md must declare the English alternate URL.');
check(spanishIndex.includes('{% include_relative README.md %}'), 'es/index.md must include the Spanish README as its article source.');

const layout = read('_layouts/default.html');
check(layout.includes('application/ld+json'), 'The layout must include JSON-LD.');
check(layout.includes('"@type": "TechArticle"'), 'The layout must declare TechArticle structured data.');
check(layout.includes('"@type": "FAQPage"'), 'The layout must declare FAQPage structured data.');
check(layout.includes('<html lang="{{ page.lang | default: \'en\' }}">'), 'The layout must render the page language dynamically.');
check(layout.includes('<link rel="canonical" href="{{ page.canonical_url }}">'), 'The layout must render a language-specific canonical link.');
check(layout.includes('<link rel="alternate" hreflang="en" href="https://zogar89.github.io/amd-loadlibrary-error-87-fix/">'), 'The layout must expose the English alternate URL.');
check(layout.includes('<link rel="alternate" hreflang="es" href="https://zogar89.github.io/amd-loadlibrary-error-87-fix/es/">'), 'The layout must expose the Spanish alternate URL.');
check(layout.includes('<link rel="alternate" hreflang="x-default" href="https://zogar89.github.io/amd-loadlibrary-error-87-fix/">'), 'The layout must expose the x-default URL.');
check(layout.includes('class="language-switcher"'), 'The layout must include visible language navigation.');
check(layout.includes("{% if page.lang == 'es' %}"), 'The layout must provide Spanish structured data and interface copy.');
check(!/<script[^>]+src=/i.test(layout), 'External scripts are not allowed.');

const structuredDataBlocks = [...layout.matchAll(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/g)];
check(structuredDataBlocks.length === 3, 'The bilingual layout must contain one TechArticle and two language-specific FAQ blocks.');
for (const block of structuredDataBlocks) {
  try {
    JSON.parse(block[1]);
  } catch (error) {
    errors.push(`Invalid JSON-LD: ${error.message}`);
  }
}

const englishCanonical = 'https://zogar89.github.io/amd-loadlibrary-error-87-fix/';
const spanishCanonical = 'https://zogar89.github.io/amd-loadlibrary-error-87-fix/es/';
check(read('_config.yml').includes(englishCanonical), '_config.yml must retain the English canonical URL.');
check(read('_config.yml').includes('languages: [en, es]'), '_config.yml must declare both languages.');
check(read('robots.txt').includes(englishCanonical), 'robots.txt must reference the site root.');
check(layout.includes(englishCanonical) && layout.includes(spanishCanonical), 'The layout must reference both language URLs.');

const sitemap = read('sitemap.xml');
check(sitemap.includes('xmlns:xhtml="http://www.w3.org/1999/xhtml"'), 'sitemap.xml must declare the XHTML namespace.');
check(sitemap.includes(`<loc>${englishCanonical}</loc>`), 'sitemap.xml must contain the English page.');
check(sitemap.includes(`<loc>${spanishCanonical}</loc>`), 'sitemap.xml must contain the Spanish page.');
for (const language of ['en', 'es', 'x-default']) {
  check(sitemap.includes(`hreflang="${language}"`), `sitemap.xml must contain the ${language} alternate.`);
}

const workflow = read('.github/workflows/pages.yml');
for (const action of [
  'actions/checkout@v6',
  'actions/configure-pages@v5',
  'actions/jekyll-build-pages@v1',
  'actions/upload-pages-artifact@v4',
  'actions/deploy-pages@v4',
]) {
  check(workflow.includes(action), `Pages workflow is missing ${action}.`);
}
check(workflow.includes('pages: write'), 'Pages workflow must grant pages: write.');
check(workflow.includes('id-token: write'), 'Pages workflow must grant id-token: write.');
check(workflow.includes('name: github-pages'), 'Pages workflow must use the github-pages environment.');
check(workflow.includes('needs: build'), 'Pages deployment must depend on the build job.');

const forbiddenPatterns = [
  ['Windows user profile path', new RegExp('C:' + '[\\\\/]' + 'Us' + 'ers' + '[\\\\/]', 'i')],
  ['local user name', new RegExp('Gab' + 'riel', 'i')],
  ['application-data path', new RegExp('App' + 'Data', 'i')],
  ['agent workspace identifier', new RegExp('Co' + 'dex', 'i')],
  ['PCI instance identifier', /PCI\\VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4}[^\s"']*/i],
  ['subsystem identifier', /SUBSYS_[0-9A-F]{8}/i],
  ['DriverStore package hash', /\.inf_(?:amd64|x86)_[0-9a-f]{12,}/i],
  ['incident timestamp', /amd-registration-backup-\d{8}-\d{6}/i],
  ['UUID', /\b[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\b/i],
];

for (const relativePath of walk(root)) {
  const absolutePath = path.join(root, relativePath);
  const content = fs.readFileSync(absolutePath, 'utf8')
    .replaceAll(/4d36e968-e325-11ce-bfc1-08002be10318/gi, 'DISPLAY-CLASS-GUID');
  for (const [label, pattern] of forbiddenPatterns) {
    check(!pattern.test(content), `${relativePath} contains prohibited ${label}.`);
  }
}

if (errors.length > 0) {
  console.error(errors.map((error) => `- ${error}`).join('\n'));
  process.exit(1);
}

console.log('PUBLIC_FILES_VALIDATION_OK');
