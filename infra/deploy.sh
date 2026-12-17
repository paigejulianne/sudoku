#!/usr/bin/env bash
# Publishes the compiled Flutter web build (the repo root) to the
# sudoku-site stack (S3 + CloudFront). Run from Git Bash: bash infra/deploy.sh
set -euo pipefail

STACK=sudoku-site
REGION=us-east-1
cd "$(dirname "$0")/.."

out() {
  aws cloudformation describe-stacks --region "$REGION" --stack-name "$STACK" \
    --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue" --output text
}
BUCKET=$(out BucketName)
DIST=$(out DistributionId)

# The web build sits in the repo root next to the infra folder, so
# upload only the build's own files and folders.
NO_CACHE=(index.html flutter_bootstrap.js flutter_service_worker.js version.json manifest.json)
SITE_DIRS=(assets canvaskit icons)
SITE_FILES=(favicon.png flutter.js main.dart.js)

for d in "${SITE_DIRS[@]}"; do
  aws s3 sync "$d" "s3://$BUCKET/$d" --delete --region "$REGION" \
    --cache-control "public, max-age=3600"
done
# Flutter web file names are not content-hashed, so keep caches short and
# never cache the entry points.
for f in "${SITE_FILES[@]}"; do
  aws s3 cp "$f" "s3://$BUCKET/$f" --region "$REGION" --cache-control "public, max-age=3600"
done
for f in "${NO_CACHE[@]}"; do
  aws s3 cp "$f" "s3://$BUCKET/$f" --region "$REGION" --cache-control "no-cache"
done

aws cloudfront create-invalidation --distribution-id "$DIST" --paths "/*" \
  --query "Invalidation.Id" --output text
echo "Deployed: $(out SiteUrl)"
