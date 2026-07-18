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

for (const scriptName of ['diagnose-amd-registration.ps1', 'repair-amd-registration.ps1', 'rollback-amd-registration.ps1']) {
  check(readme.includes(`](scripts/${scriptName})`), `README must link to scripts/${scriptName}`);
}

const index = read('index.md');
check(index.startsWith('---'), 'index.md must contain Jekyll front matter.');
check(index.includes('{% include_relative README.md %}'), 'index.md must include README.md as the single article source.');

const layout = read('_layouts/default.html');
check(layout.includes('application/ld+json'), 'The layout must include JSON-LD.');
check(layout.includes('"@type": "TechArticle"'), 'The layout must declare TechArticle structured data.');
check(layout.includes('"@type": "FAQPage"'), 'The layout must declare FAQPage structured data.');
check(layout.includes('<link rel="canonical"'), 'The layout must include a canonical link.');
check(!/<script[^>]+src=/i.test(layout), 'External scripts are not allowed.');

const structuredDataBlocks = [...layout.matchAll(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/g)];
check(structuredDataBlocks.length === 2, 'The layout must contain exactly two structured-data blocks.');
for (const block of structuredDataBlocks) {
  try {
    JSON.parse(block[1]);
  } catch (error) {
    errors.push(`Invalid JSON-LD: ${error.message}`);
  }
}

const canonical = 'https://zogar89.github.io/amd-loadlibrary-error-87-fix/';
const canonicalFiles = ['_config.yml', '_layouts/default.html', 'robots.txt', 'sitemap.xml'];
const discoveredCanonicalUrls = new Set();
for (const relativePath of canonicalFiles) {
  const content = read(relativePath);
  for (const match of content.matchAll(/https:\/\/zogar89\.github\.io\/amd-loadlibrary-error-87-fix\//g)) {
    discoveredCanonicalUrls.add(match[0]);
  }
  check(content.includes(canonical), `${relativePath} must reference the canonical URL.`);
}
check(discoveredCanonicalUrls.size === 1 && discoveredCanonicalUrls.has(canonical), 'All site files must use one consistent canonical URL.');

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
