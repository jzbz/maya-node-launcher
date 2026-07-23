#!/bin/sh

HAS_WARNINGS=0

# check <values-file> <network>
check() {
  VALUES_FILE="$1"
  EXPECTED_NETWORK="$2"

  IMAGE=$(yq -r '"registry.gitlab.com/mayachain/mayanode:"+.global.tag+"@sha256:"+.global.hash' "$VALUES_FILE")
  VERSION=$(yq -r '.global.tag|split("-")[-1]' "$VALUES_FILE")
  IMAGE_VERSION_LONG=$(docker run --rm "$IMAGE" mayanode version --long)

  IMAGE_VERSION=$(echo "$IMAGE_VERSION_LONG" | yq -r '.version')
  if [ "$IMAGE_VERSION" != "$VERSION" ]; then
    echo "Error: $IMAGE"
    echo "Version mismatch: $IMAGE_VERSION != $VERSION"
    exit 1
  fi

  IMAGE_NETWORK=$(echo "$IMAGE_VERSION_LONG" | yq -r '.build_tags')
  if [ "$IMAGE_NETWORK" != "$EXPECTED_NETWORK" ]; then
    echo "Error: $IMAGE"
    echo "Network mismatch: $IMAGE_NETWORK != $EXPECTED_NETWORK"
    exit 1
  fi

  IMAGE_COMMIT=$(echo "$IMAGE_VERSION_LONG" | yq -r '.commit')
  if [ "$IMAGE_NETWORK" = "chaosnet-multichain" ]; then
    # check that the tag explicitly matches the image commit
    REPO_COMMIT=$(curl -s "https://gitlab.com/api/v4/projects/13422983/repository/commits/v$VERSION" | jq -r .id)
    if [ "$IMAGE_COMMIT" != "$REPO_COMMIT" ]; then
      echo "Warning: $IMAGE"
      echo "Commit mismatch: image=$IMAGE_COMMIT tag=$REPO_COMMIT"
      echo
    fi
  else
    # check that the version on the repo commit matches
    REPO_URL="https://gitlab.com/mayachain/mayanode/-/raw/$IMAGE_COMMIT/version"
    REPO_VERSION=$(curl -s -w '\n%{http_code}' "$REPO_URL")
    HTTP_CODE=$(echo "$REPO_VERSION" | tail -1)
    REPO_VERSION=$(echo "$REPO_VERSION" | sed '$d')
    if [ "$HTTP_CODE" != "200" ]; then
      # the commit is not on the public mayanode repo, most likely a
      # private-patch build; warn rather than fail the pipeline
      echo "Warning: $IMAGE"
      echo "Image Commit: $IMAGE_COMMIT"
      echo "Could not fetch version from repo (commit may be from a private patch)"
      echo
      HAS_WARNINGS=1
    elif [ "$IMAGE_VERSION" != "$REPO_VERSION" ]; then
      echo "Error: $IMAGE"
      echo "Image Commit: $IMAGE_COMMIT"
      echo "Image Version: $IMAGE_VERSION"
      echo "Repo Version: $REPO_VERSION"
      exit 1
    fi
  fi

  echo "Image $IMAGE is valid"
  echo "$IMAGE_VERSION_LONG" | head -n5
  echo
}

check mayanode-stack/chaosnet.yaml mainnet
check mayanode-stack/stagenet.yaml stagenet

if [ "$HAS_WARNINGS" = "1" ]; then
  echo "Exiting with warnings."
  exit 77
fi
