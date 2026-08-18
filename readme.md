# AI Factual Server

A self-hosted, GPU-accelerated AI inference stack combining Qwen3 (via llama.cpp) and Open WebUI. Runs on both Linux (ROCm) and macOS (Metal) with full model and data ownership.

## Features

- **GPU-Accelerated Inference**: ROCm for AMD GPUs (Linux) or Metal for Apple GPUs (macOS)
- **Cross-Platform**: Works on Linux and macOS with automatic detection
- **Qwen3-14B Model**: 14B parameter quantized model for balanced performance and accuracy
- **Web Interface**: Open WebUI for easy chat and interaction
- **Containerized**: Fully isolated with Podman (Linux) or Docker (macOS)
- **Privacy-First**: All data stays local, no external API calls
- **Factual Focus**: Optimized context window and cache settings for accurate responses

## Quick Start

### Prerequisites

**Linux (AMD GPU):**
```bash
sudo apt-get install -y podman
# Install ROCm (see installation section)
mkdir -p ~/models
```

**macOS:**
```bash
# Install Docker Desktop from https://www.docker.com/products/docker-desktop
mkdir -p ~/models
```

### Setup & Run

```bash
# Clone repository
git clone <repository-url>
cd ai-factual-server

# Download model (approximately 10GB)
cd ~/models
wget https://huggingface.co/path/to/Qwen3-14B-Q6_K.gguf
cd -

# Make script executable
chmod +x ./ai-server-stack.sh

# Build (auto-detects OS)
./ai-server-stack.sh build

# Run
./ai-server-stack.sh run

# Open browser to http://localhost:8080
```

## System Requirements

### Linux (AMD GPU)

- **GPU**: AMD GPU with ROCm support (tested on RX 6950 XT / gfx1030)
- **VRAM**: 16GB+ recommended
- **System RAM**: 16GB+ recommended
- **Storage**: ~15GB for model file
- **OS**: Ubuntu 24.04 recommended
- **Container Runtime**: Podman v4.0+

### macOS

- **Mac**: Apple Silicon (M1/M2/M3/M4) or Intel with NVIDIA GPU via eGPU
- **GPU Memory**: 8GB+ for M1/M2, 16GB+ recommended for M3/M4
- **System RAM**: 16GB+ recommended
- **Storage**: ~15GB for model file
- **OS**: macOS 12+
- **Docker**: Docker Desktop for Mac v4.0+

### Note on macOS Performance

Metal GPU acceleration on macOS is virtualized through Docker Desktop. Performance is slower than Linux ROCm:
- Uses `--n-gpu-layers 35` instead of 99 (fewer layers on GPU, more on CPU)
- Inference is still accelerated but trades speed for broad compatibility
- M3/M4 chips with larger unified memory (20GB+) perform best

## Installation

### Linux Setup

#### 1. Install Podman
```bash
sudo apt-get update
sudo apt-get install -y podman
```

#### 2. Install ROCm Libraries
```bash
curl -sL https://repo.radeon.com/rocm/rocm.gpg.key | sudo apt-key add -
echo 'deb [arch=amd64] https://repo.radeon.com/rocm/apt/debian jammy main' | sudo tee /etc/apt/sources.list.d/rocm.list
sudo apt-get update
sudo apt-get install -y rocm-dev hip-dev hipblas-dev rocblas-dev

# Add user to GPU groups
sudo usermod -a -G render,video $USER
# Log out and back in for groups to take effect
```

#### 3. Verify GPU Setup
```bash
rocminfo | grep gfx
# Should output your GPU's gfx target (e.g., gfx1030)
```

#### 4. (Optional) Customize GPU Target
Edit `Containerfile` and change `gfx1030` to your GPU's architecture:
```dockerfile
cmake -B build -DGGML_HIP=ON -DAMDGPU_TARGETS=gfx1030
```

### macOS Setup

#### 1. Install Docker Desktop
Download from https://www.docker.com/products/docker-desktop and follow installation.

#### 2. Verify Docker Installation
```bash
docker --version
docker run hello-world
```

#### 3. Allocate Resources to Docker Desktop
Open Docker Desktop → Preferences → Resources:
- **CPUs**: 6+
- **Memory**: 8GB+ (16GB recommended)
- **Disk Image Size**: 50GB+

### Both Platforms

#### 1. Clone Repository
```bash
git clone <repository-url>
cd ai-factual-server
chmod +x ./ai-server-stack.sh
```

#### 2. Download Model
```bash
mkdir -p ~/models
cd ~/models

# From HuggingFace (example)
# Replace URL with actual GGUF model link
wget https://huggingface.co/models/download/Qwen3-14B-Q6_K.gguf

cd -
```

Model sources:
- [HuggingFace](https://huggingface.co/models?search=qwen3)
- [GGUF Quantized Models](https://huggingface.co/models?library=gguf)

## Usage

### Build the Container Image

The script auto-detects your OS and uses the correct Containerfile:

```bash
./ai-server-stack.sh build
```

**Linux**: Builds with ROCm support
**macOS**: Builds with Metal support

### Start the Stack

```bash
./ai-server-stack.sh run
```

This launches:
1. **qwen-backend**: llama.cpp inference server
2. **open-webui**: Web chat interface

Wait 30-120 seconds for the model to load (longer on macOS).

### Access the UI

```
http://localhost:8080
```

### Stop the Stack

```bash
./ai-server-stack.sh stop
```

## Configuration

### Backend Parameters

Edit `ai-server-stack.sh` in the `run_linux()` or `run_macos()` function:

```bash
--n-gpu-layers 99      # Linux: Use higher (99). macOS: Capped at 35 due to virtualization
--ctx-size 16384       # Context window (tokens)
--cache-type-k f16     # Key cache: f16 (fast) or f32 (precise)
--cache-type-v f16     # Value cache: f16 (fast) or f32 (precise)
-b 2048                # Batch size
-ub 512                # Ubatch size
```

### Model Selection

Change the model filename:

```bash
MODEL_FILE="your-model.gguf"
```

Any GGUF-format model works. Smaller models (7B, 13B) run faster; larger (70B+) need more VRAM.

### Web UI Settings

In `ai-server-stack.sh`, the `run_linux()` or `run_macos()` function's WebUI section:

```bash
-e ENABLE_MODEL_FILTER=false     # Show all models
-e ANONYMOUS_TELEMETRY=false     # No telemetry
-e DO_NOT_TRACK=true             # Privacy mode
```

## Architecture

```
┌─────────────────────────────────────┐
│   Open WebUI (localhost:8080)       │
│  ghcr.io/open-webui/open-webui:main │
└──────────────────┬──────────────────┘
                   │ (ai-net bridge)
                   │
      ┌────────────▼────────────┐
      │   Qwen Backend Server   │
      │  llama.cpp (port 8080)  │
      └────────────┬────────────┘
                   │
    ┌──────────────┴──────────────┐
    │                             │
┌───▼────────────┐    ┌──────────▼──────┐
│  Linux + ROCm  │    │  macOS + Metal  │
│  (AMD GPU)     │    │  (Apple Silicon)│
└────────────────┘    └─────────────────┘
```

**Data Flow:**
1. User interacts with Open WebUI at http://localhost:8080
2. WebUI sends inference requests to backend at http://qwen-backend:8080/v1
3. Backend runs Qwen3 model with GPU acceleration (ROCm or Metal)
4. Response returned to WebUI and displayed

## Troubleshooting

### Build Issues

**Podman/Docker not found (Linux):**
```bash
sudo apt-get install -y podman
```

**Docker not running (macOS):**
```bash
# Open Docker Desktop from Applications
# Wait for icon to show "Docker is running"
```

### Container Won't Start

```bash
# View logs
# Linux
podman logs qwen-backend
podman logs open-webui

# macOS
docker logs qwen-backend
docker logs open-webui

# Check containers are running
# Linux: podman ps
# macOS: docker ps
```

### Model Loads Slowly / High CPU Usage

**Linux:**
- Ensure ROCm is installed: `rocminfo`
- Check GPU layers: increase `--n-gpu-layers` (up to 99)
- Verify model path: `ls ~/models/Qwen3-14B-Q6_K.gguf`

**macOS:**
- Docker Desktop may be under-resourced: increase CPU/Memory in Preferences
- Metal acceleration is virtualized; some CPU usage is normal
- `--n-gpu-layers` is capped at ~35 on macOS due to virtualization limits
- Try reducing `--ctx-size` to 8192 for faster inference

### WebUI Can't Connect to Backend

```bash
# Verify both containers running
# Linux: podman ps
# macOS: docker ps

# Check network
# Linux: podman network inspect ai-net
# macOS: docker network inspect ai-net

# Check backend logs
# Linux: podman logs qwen-backend | grep -i listening
# macOS: docker logs qwen-backend | grep -i listening
```

### Out of Memory

- Reduce `--n-gpu-layers` (more compute on CPU)
- Reduce `--ctx-size` (smaller context window)
- Reduce `-b` batch size (256 minimum)
- Use a smaller model (7B instead of 14B)

### GPU Not Detected (Linux)

```bash
# Verify GPU visible to ROCm
rocminfo

# Check ROCm installation
apt list --installed | grep rocm

# Restart Podman
sudo systemctl restart podman
```

### Metal Not Working (macOS)

Metal acceleration on macOS requires Docker Desktop with:
- Linux VM backend (default)
- Sufficient Docker resource allocation
- Latest Docker Desktop version

```bash
# Update Docker Desktop to latest
# Restart Docker Desktop
# Check logs: docker logs qwen-backend | grep -i metal
```

## Performance Tuning

### Linux (ROCm) - Maximum Speed
```bash
--n-gpu-layers 99
--ctx-size 16384
-b 4096
--cache-type-k q4_0
--cache-type-v q4_0
```

### Linux (ROCm) - Balanced (Default)
```bash
--n-gpu-layers 99
--ctx-size 16384
-b 2048
--cache-type-k f16
--cache-type-v f16
```

### macOS (Metal) - Default
```bash
--n-gpu-layers 35
--ctx-size 16384
-b 2048
--cache-type-k f16
--cache-type-v f16
```

### macOS (Metal) - Lower VRAM
```bash
--n-gpu-layers 20
--ctx-size 8192
-b 1024
--cache-type-k q4_0
--cache-type-v q4_0
```

## Development

### Using a Different Model

Replace in `ai-server-stack.sh`:
```bash
MODEL_FILE="mistral-7b-q4_k.gguf"
# or
MODEL_FILE="llama2-70b-q3_k.gguf"
```

### Custom System Prompts

Configure in Open WebUI interface:
1. Open http://localhost:8080
2. Go to Settings → System Prompt
3. Set custom instructions

### Building for Different GPU

**Linux - Change GPU Architecture:**
Edit `Containerfile` and modify the `gfx` target:
```dockerfile
# Find your GPU
rocminfo | grep gfx

# Update Containerfile
cmake -B build -DGGML_HIP=ON -DAMDGPU_TARGETS=gfx906  # or your gfx target
```

**macOS - Metal is Auto-Detected:**
No changes needed; Metal acceleration is automatic.

## Advanced: Native macOS Build (No Docker)

For optimal macOS performance, build llama.cpp natively:

```bash
# Clone llama.cpp
git clone https://github.com/ggerganov/llama.cpp
cd llama.cpp

# Build with Metal
cmake -B build -DGGML_METAL=ON
cmake --build build --config Release

# Run directly
./build/bin/llama-server \
    -m ~/models/Qwen3-14B-Q6_K.gguf \
    --port 8080 \
    --host 0.0.0.0 \
    --n-gpu-layers 99 \
    --ctx-size 16384
```

Then run Open WebUI separately:
```bash
docker run -p 8080:8080 \
    -e OPENAI_API_BASE_URL="http://localhost:8081/v1" \
    ghcr.io/open-webui/open-webui:main
```

## License

- **llama.cpp**: MIT License
- **Open WebUI**: MIT License
- **Qwen3**: Model-specific license (requires attribution)

## Resources

- [llama.cpp Repository](https://github.com/ggerganov/llama.cpp)
- [llama.cpp Metal Support](https://github.com/ggerganov/llama.cpp/blob/master/README-metal.md)
- [Open WebUI Repository](https://github.com/open-webui/open-webui)
- [ROCm Documentation](https://rocmdocs.amd.com/)
- [Docker Desktop](https://www.docker.com/products/docker-desktop)
- [Qwen Model Cards](https://huggingface.co/Qwen)

## Contributing

Issues and pull requests welcome! Please test on both Linux and macOS and document GPU compatibility.
