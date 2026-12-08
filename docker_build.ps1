#
# Script to run a Docker build for a custom Bitcoin Core image
#

# Configuration
$GIT_REPO = "https://github.com/bitcoin/bitcoin.git"
$IMAGE_REGISTRY = "homelab:5000/" # your Docker registry server and namespace (example: "https://registry.home-office.com/blockchains/", note the trailing slash)
$VERSION = "32.1" # Note: no "v" prefix. This version must match a tag in the source Git repo
$IMAGE_NAME = "bitcoin"

# WARNING: the following value must be exactly "true" or "false" (it is a string, don't confuse it with PowerShell's "$true" and "$false" booleans)
# HINTS:
# Use "false" for faster builds using official pre-built signed Bitcoin Core executables
# Use "true" to build Bitcoin Core from sources and apply custom patches (if any)
$PATCH = "true"

# Validate PATCH value and determine the resulting image's suffix
switch ($PATCH) {
    "false" {
        $IMAGE_SUFFIX = "signed"
        break
    }

    "true" {
        $patchFiles = Get-ChildItem -Path ".\patches" -Filter "*.patch" -File -ErrorAction SilentlyContinue

        if ($patchFiles) {
            $IMAGE_SUFFIX = "source-patched"
        }
        else {
            $IMAGE_SUFFIX = "source"
        }

        break
    }

    default {
        Write-Error "Invalid PATCH value '$PATCH'. Expected 'true' or 'false' string."
        Exit 1
    }
}

$IMAGE_TAG = "${IMAGE_REGISTRY}${IMAGE_NAME}:${VERSION}-${IMAGE_SUFFIX}"

# Get the actual commit hash instead of a tag hash
$refs = git ls-remote $GIT_REPO "refs/tags/v$VERSION^{}" "refs/tags/v$VERSION"
$SHA = if ($refs | Select-String '\^\{\}$') {
    ($refs | Select-String '\^\{\}$').Line.Split("`t")[0]
} else {
    ($refs | Select-Object -First 1).Split("`t")[0]
}

# Build
Write-Host "Building Bitcoin Core image for Docker"
Write-Host "Git repository   : $GIT_REPO" -ForegroundColor Green
Write-Host "Git tag          : $VERSION" -ForegroundColor Green
Write-Host "Git commit hash  : $SHA" -ForegroundColor Green
Write-Host "Docker image tag : $IMAGE_TAG" -ForegroundColor Yellow

docker build `
    --build-arg "GIT_REPO=$GIT_REPO" `
    --build-arg "VERSION=$VERSION" `
    --build-arg "COMMIT=$SHA" `
    --build-arg "USE_PATCHES=$PATCH" `
    -t "$IMAGE_TAG" .

Write-Host "Done." -ForegroundColor Green
