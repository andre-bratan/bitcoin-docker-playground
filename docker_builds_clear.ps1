#
# Script to clear Docker build cache
#

docker builder prune -af
docker buildx history rm --all
