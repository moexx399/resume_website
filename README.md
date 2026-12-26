# Personal Resume

Website for my personal resume, hosted at https://resume.brandon-moe.com

It is plain HTML and CSS in `index.html` and `assets/`. There is no build step and no JavaScript, and the page loads nothing from other sites. The font is [Source Sans 3](https://github.com/adobe-fonts/source-sans) (SIL Open Font License, `assets/fonts/OFL.txt`).

## Run it locally

```sh
python3 -m http.server 8080 --bind 127.0.0.1
```

Then open http://127.0.0.1:8080. Opening `index.html` directly in a browser also works.

## Publishing

GitHub Pages hosts the site. Every push to `master` runs `.github/workflows/pages.yml`, which publishes `index.html` and `assets/` and nothing else. To publish a change, merge it to `master`. To publish again without a change, run the `pages` workflow by hand from the Actions tab.

- Everything under `assets/` is public, so keep other files out of it.
- Use relative paths such as `assets/css/styles.css`, so the page also works under https://moexx399.github.io/resume_website/.
- GitHub Pages can't send custom headers. The content security policy is a `<meta>` tag in `index.html`. It blocks scripts, inline styles and anything from another site, so a change that needs one of those must change the policy too.

## PDF resume

`assets/Brandon-Moe-Resume.pdf` is `index.html` printed by Chrome with the `@media print` rules in `assets/css/styles.css`, so the page and the PDF always state the same facts. It must stay within two pages.

GitHub Actions builds it, together with the link preview image `assets/images/og.png` (from `.github/og-image.html`). After changing the page text or the print styles:

1. Push the change to a branch and open a pull request. The `generated` job fails while the committed PDF has different text from the page.
2. Download that run's artifact and copy the files into place:

   ```sh
   gh run download RUN_ID -n generated -D /tmp/generated
   cp /tmp/generated/Brandon-Moe-Resume.pdf assets/
   cp /tmp/generated/og.png assets/images/
   ```

3. Commit and push. The job should now pass.

The job compares text only. After a change to the styles alone it passes with the old PDF, so replace the PDF anyway.

## Project screenshots

`assets/images/project-*.png` show the real tools with demo data. The infi9 one is `docs/secrets.png` from its repo. The vaultui and vaultctx ones were taken against local Vault dev servers. They count towards the page size limit below, and the PDF leaves them out. Check a new one for real hostnames, names and tokens before committing it. Cloudflare caches images for hours, so give a changed one a new name.

## Checks

CI (`.github/workflows/ci.yml`) checks that every local file the page uses exists, that the page has no scripts, inline styles or files from other sites, that its headings are in order and that it stays under 300 KB. It also builds the PDF and checks its length, its reading order and that the committed copy is current.
