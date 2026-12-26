# Personal Resume

Website for my personal resume, hosted at https://resume.brandon-moe.com

It is plain HTML, CSS and JavaScript in `index.html` and `assets/`, served by nginx in Docker. There is no build step. `assets/css/styles.css` is the file the page uses; `assets/scss` holds its sources.

## Run it locally

```sh
docker build -t resume .
docker run --rm -p 8080:80 resume
```

Then open http://localhost:8080. Without Docker, opening `index.html` in a browser also works.

Only the files named in the `Dockerfile` go into the image, and everything in it under `/usr/share/nginx/html` is public. A new asset folder needs its own `COPY` line.

## Deploy

On the server, in the checkout of this repository:

```sh
./rebuild.sh
```

It pulls the latest `master`, builds the image, checks the nginx config, and only then replaces the `resume_website` container on port 80. If the pull, the build or the config check fails, it stops and the current site keeps running.

Cloudflare and browsers can keep old CSS and JavaScript for a while. If the page looks wrong after a deploy, purge the Cloudflare cache and reload.

### One-time update of the existing server

The server's checkout has local edits to `index.html` and `rebuild.sh` that were never committed, so `git pull` refuses to run there. Both edits are now replaced by what is in the repository. Run this once, after the pull request that added this section is merged, from inside the checkout:

```sh
git status --short
git diff > ~/resume-local-edits.patch
git checkout -- index.html rebuild.sh
git pull --ff-only
./rebuild.sh
```

`git status --short` should list only `index.html` and `rebuild.sh` as modified (` M`). If it lists other modified files, stop and look at them first. The patch file keeps a copy of the old edits.

Then check that private files are gone. Each line should print `404`:

```sh
for p in .git/HEAD Dockerfile rebuild.sh README.md; do
  curl -s -o /dev/null -w "%{http_code} $p\n" "https://resume.brandon-moe.com/$p"
done
```

## Checks

CI (`.github/workflows/ci.yml`) runs `rebuild.sh` against a real Docker daemon and checks the served files, headers and failure handling.
