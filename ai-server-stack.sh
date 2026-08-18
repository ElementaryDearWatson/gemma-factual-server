#!/bin/bash
set -e

IMAGE_NAME="ai-factual-server"
BACKEND_NAME="qwen-backend"
WEBUI_NAME="open-webui"
NETWORK_NAME="ai-net"
MODEL_FILE="Qwen3-14B-Q6_K.gguf"

# Detect OS
OS="$(uname -s)"
case "$OS" in
    Linux*)     OS="Linux" ;;
    Darwin*)    OS="Mac" ;;
    *)          OS="Unknown" ;;
esac

build() {
    echo "Building image for $OS..."
   if [ "$OS" = "Mac" ]; then
    docker build -t "$IMAGE_NAME" -f Containerfile.macos .
   else
        podman build -t "$IMAGE_NAME" -f Containerfile.linux .
   fi
}

run() {
    if [ "$OS" = "Mac" ]; then
        run_macos
    else
        run_linux
    fi
}

run_linux() {
    echo "Creating Podman AI Network..."
    podman network create "$NETWORK_NAME" 2>/dev/null || true
    
    echo "1. Launching Qwen Backend (llama.cpp ROCm)..."
    podman run -dt \
        --replace \
        --name "$BACKEND_NAME" \
        --network "$NETWORK_NAME" \
        --restart always \
        --device /dev/kfd:/dev/kfd \
        --device /dev/dri:/dev/dri \
        --group-add render \
        --group-add video \
        --ipc host \
        -v ~/models:/models:z \
        -e HSA_OVERRIDE_GFX_VERSION=10.3.0 \
        "$IMAGE_NAME" \
        -m "/models/$MODEL_FILE" \
        --port 8080 \
        --host 0.0.0.0 \
        --n-gpu-layers 99 \
        -b 2048 \
        -ub 512 \
        --ctx-size 16384 \
        --cache-type-k f16 \
        --cache-type-v f16
    
    echo "2. Launching Open WebUI..."
    podman run -dt \
        --replace \
        --name "$WEBUI_NAME" \
        --network "$NETWORK_NAME" \
        -p 8080:8080 \
        --restart always \
        -e OPENAI_API_BASE_URL="http://${BACKEND_NAME}:8080/v1" \
        -e ENABLE_OPENAI_API=true \
        -e ENABLE_MODEL_FILTER=false \
        -e MODEL_FILTER_ENABLED=false \
        -e ANONYMOUS_TELEMETRY=false \
        -e DO_NOT_TRACK=true \
        -v open-webui:/app/backend/data \
        ghcr.io/open-webui/open-webui:main
    
    echo "Stack started successfully!"
    echo "Open WebUI available at: http://localhost:8080"
}

run_macos() {
    echo "Creating Docker AI Network..."
    docker network create "$NETWORK_NAME" 2>/dev/null || true
    
    echo "1. Launching Qwen Backend (llama.cpp Metal)..."
    docker run -dt \
        --name "$BACKEND_NAME" \
        --network "$NETWORK_NAME" \
        --restart always \
        -v ~/models:/models \
        "$IMAGE_NAME" \
        -m "/models/$MODEL_FILE" \
        --port 8080 \
        --host 0.0.0.0 \
        --n-gpu-layers 35 \
        -b 2048 \
        -ub 512 \
        --ctx-size 16384 \
        --cache-type-k f16 \
        --cache-type-v f16
    
    echo "2. Launching Open WebUI..."
    docker run -dt \
        --name "$WEBUI_NAME" \
        --network "$NETWORK_NAME" \
        -p 8080:8080 \
        --restart always \
        -e OPENAI_API_BASE_URL="http://${BACKEND_NAME}:8080/v1" \
        -e ENABLE_OPENAI_API=true \
        -e ENABLE_MODEL_FILTER=false \
        -e MODEL_FILTER_ENABLED=false \
        -e ANONYMOUS_TELEMETRY=false \
        -e DO_NOT_TRACK=true \
        -v open-webui-data:/app/backend/data \
        ghcr.io/open-webui/open-webui:main
    
    echo "Stack started successfully!"
    echo "Open WebUI available at: http://localhost:8080"
    echo "Note: Metal GPU acceleration has lower GPU layer limits on macOS"
}

stop() {
    echo "Stopping and removing AI stack containers..."
    if [ "$OS" = "Mac" ]; then
        docker stop "$BACKEND_NAME" "$WEBUI_NAME" 2>/dev/null || true
        docker rm "$BACKEND_NAME" "$WEBUI_NAME" 2>/dev/null || true
    else
        podman stop "$BACKEND_NAME" "$WEBUI_NAME" 2>/dev/null || true
        podman rm "$BACKEND_NAME" "$WEBUI_NAME" 2>/dev/null || true
    fi
    echo "Stack stopped."
}

case "$1" in
    build) build ;;
    run)   run ;;
    stop)  stop ;;
    *)     echo "Usage: $0 {build|run|stop}" ;;
esac
