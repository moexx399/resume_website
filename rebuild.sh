#!/usr/bin/env bash
# Pull the latest version, build the image and replace the running container.
# Any failure before "docker stop" leaves the current site running.
set -euo pipefail

# Everything is in a function, so bash reads the whole file before running it
# and a git pull that changes this file can't break the run.
main() {
    cd "$(dirname "${BASH_SOURCE[0]}")"

    if [ "${1:-}" != "--no-pull" ]; then
        git pull --ff-only
        # Start again, so the version that was just pulled does the deploy.
        exec bash ./rebuild.sh --no-pull
    fi

    docker build --pull -t resume:latest .
    docker run --rm resume:latest nginx -t

    if docker container inspect resume_website >/dev/null 2>&1; then
        docker stop resume_website
        docker rm resume_website
    fi
    docker run -d --name resume_website --restart unless-stopped -p 80:80 resume:latest
}

main "$@"; exit
