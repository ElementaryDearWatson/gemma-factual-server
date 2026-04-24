#!/bin/bash

IMAGE_NAME="gemma-factual-server"
CONTAINER_NAME="gemma-ai"

build() {
    echo "Building Podman image..."
    podman build -t $IMAGE_NAME .
}

run() {
    echo "Launching isolated container..."
    mkdir -p ~/models

    podman run -dt \
        --name $CONTAINER_NAME \
        --device /dev/kfd:/dev/kfd \
        --device /dev/dri:/dev/dri \
        --group-add video \
        --group-add render \
        --cap-add=SYS_PTRACE \
        --security-opt seccomp=unconfined \
        --security-opt label=disable \
        --memory 24g \
        --memory-swap 24g \
        -v ~/models:/models:Z \
        -p 8080:8080 \
        -e HSA_OVERRIDE_GFX_VERSION=10.3.0 \
        -e OMP_NUM_THREADS=8 \
        $IMAGE_NAME
    echo "Server is running on port 8080."
}

stop() {
    echo "Stopping and removing container..."
    podman stop $CONTAINER_NAME
    podman rm $CONTAINER_NAME
}

case "$1" in
    build) build ;;
    run)   run ;;
    stop)  stop ;;
    *)     echo "Usage: $0 {build|run|stop}" ;;
esac
