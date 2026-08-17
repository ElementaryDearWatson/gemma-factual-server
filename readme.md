# AI Factual Server

A self-hosted, GPU-accelerated AI inference stack combining Qwen3 (via llama.cpp with ROCm) and Open WebUI. Designed for factual, reliable AI responses with full model and data ownership.

## Features

- **GPU-Accelerated Inference**: ROCm support for AMD GPUs (tested on RX 6950 XT)
- **Qwen3-14B Model**: 14B parameter quantized model for balanced performance and accuracy
- **Web Interface**: Open WebUI for easy chat and interaction
- **Containerized**: Fully isolated with Podman, no dependency conflicts
- **Privacy-First**: All data stays local, no external API calls
- **Factual Focus**: Optimized context window and cache settings for accurate responses

## System Requirements

### Hardware
- **GPU**: AMD GPU with ROCm support (tested on RX 6950 XT / gfx1030)
- **VRAM**: 16GB+ recommended for Qwen3-14B-Q6_K
- **System RAM**: 16GB+ recommended
- **Storage**: ~15GB for model file + dependencies

### Software
- **Podman**: v4.0+ (or Docker with minor adjustments)
- **Linux**: Ubuntu 24.04 recommended (ROCm support required)
- **AMD Driver**: AMDGPU driver with ROCm libraries installed

## Installation

### 1. Clone Repository
```bash
git clone <repository-url>
cd ai-factual-server
```

### 2. Download Model File
Download the Qwen3 quantized model to your models directory:

```bash
mkdir -p ~/models
cd ~/models
# Download Qwen3-14B-Q6_K.gguf (approximately 10GB)
# Example using wget or curl
wget https://huggingface.co/path/to/Qwen3-14B-Q6_K.gguf
```

Model sources:
- [HuggingFace](https://huggingface.co/models?search=qwen3)
- [GGUF Quantized Models](https://huggingface.co/models?library=gguf)

### 3. Make Script Executable
```bash
chmod +x ./ai-server-stack.sh
```

### 4. Install ROCm Libraries
```bash
# For Ubuntu 24.04
curl -sL https://repo.radeon.com/rocm/rocm.gpg.key | sudo apt-key add -
echo 'deb [arch=amd64] https://repo.radeon.com/rocm/apt/debian jammy main' | sudo tee /etc/apt/sources.list.d/rocm.list
sudo apt-get update
sudo apt-get install -y rocm-dev hip-dev hipblas-dev rocblas-dev
sudo usermod -a -G render,video $USER
```

## Usage

### Build the Container Image
```bash
./ai-server-stack.sh build
```

This clones llama.cpp, builds it with ROCm support for gfx1030, and creates the `ai-factual-server` image.

### Start the Stack
```bash
./ai-server-stack.sh run
```

This launches two containers:
1. **qwen-backend**: llama.cpp server on `http://localhost:8080/v1`
2. **open-webui**: Web interface on `http://localhost:8080`

Wait 30-60 seconds for the model to load into VRAM.

### Access the UI
Open your browser and navigate to:
```
http://localhost:8080
```

### Stop the Stack
```bash
./ai-server-stack.sh stop
```

## Configuration

### Model and Backend Parameters
Edit `ai-server-stack.sh` to adjust:

```bash
MODEL_FILE="Qwen3-14B-Q6_K.gguf"  # Model filename
# In the run() function, backend section:
--n-gpu-layers 99      # Increase for more GPU VRAM usage, decrease for CPU fallback
--ctx-size 16384       # Context window size (tokens)
--cache-type-k f16     # Key cache precision (f16 or q4_0)
--cache-type-v f16     # Value cache precision
-b 2048                # Batch size
-ub 512                # Ubatch size
```

### Web UI Environment Variables
In `ai-server-stack.sh`, the `run()` function's WebUI section:

```bash
-e ENABLE_MODEL_FILTER=false     # Show all available models
-e ANONYMOUS_TELEMETRY=false     # No telemetry
-e DO_NOT_TRACK=true             # Privacy mode
```

### GPU Target
If you have a different AMD GPU architecture, edit the `Containerfile`:

```dockerfile
cmake -B build -DGGML_HIP=ON -DAMDGPU_TARGETS=gfx1030
#                                                 ^^^^^^^^
# Replace with your GPU's gfx target (e.g., gfx906, gfx908)
```

To find your GPU's target:
```bash
rocminfo | grep gfx
```

## Architecture

```
┌─────────────────────────────────────────────┐
│         Open WebUI (Port 8080)              │
│     ghcr.io/open-webui/open-webui:main     │
└──────────────────┬──────────────────────────┘
                   │
              (ai-net bridge)
                   │
┌──────────────────▼──────────────────────────┐
│        Qwen Backend (Port 8080)             │
│  llama.cpp server + Qwen3-14B-Q6_K.gguf    │
│     ROCm GPU acceleration (RX 6950 XT)     │
└─────────────────────────────────────────────┘
                   │
         /models/Qwen3-14B-Q6_K.gguf
           (mounted from ~/models)
```

**Data Flow:**
1. User interacts with Open WebUI at `localhost:8080`
2. WebUI sends requests to backend at `http://qwen-backend:8080/v1` (internal network)
3. Backend runs Qwen3 model inference on GPU
4. Response returned to WebUI and displayed

## Troubleshooting

### Container Won't Start
```bash
# Check logs
podman logs qwen-backend
podman logs open-webui

# Verify network exists
podman network ls
```

### Model Loads Slowly / High CPU Usage
- Ensure GPU drivers are installed: `rocminfo`
- Check `--n-gpu-layers` is high enough (99 recommended)
- Verify model path is correct: `ls ~/models/Qwen3-14B-Q6_K.gguf`

### WebUI Can't Connect to Backend
- Verify both containers are running: `podman ps`
- Check network connection: `podman network inspect ai-net`
- Verify backend is listening: `podman logs qwen-backend | grep listening`

### Out of Memory Errors
- Reduce `--n-gpu-layers` to offload more to CPU
- Reduce `--ctx-size` to lower context window
- Reduce `-b` (batch size)

### GPU Not Detected
```bash
# Check if GPU is visible
rocminfo

# Verify ROCm is installed
apt list --installed | grep rocm

# Restart Podman daemon
sudo systemctl restart podman
```

## Performance Tuning

### For Maximum Speed (Higher VRAM Usage)
```bash
--n-gpu-layers 99
--ctx-size 16384
-b 4096
--cache-type-k q4_0    # Lower precision = faster
--cache-type-v q4_0
```

### For Maximum Quality (Lower VRAM Usage)
```bash
--n-gpu-layers 50      # Mix GPU/CPU
--ctx-size 8192
-b 1024
--cache-type-k f32     # Higher precision = slower
--cache-type-v f32
```

### For Balanced Performance
```bash
--n-gpu-layers 99      # Current default
--ctx-size 16384
-b 2048
--cache-type-k f16
--cache-type-v f16
```

## Development

### Modifying the Backend
Edit the `Containerfile` to adjust llama.cpp build options or dependencies.

### Adding Custom System Prompts
Configure system prompts in Open WebUI's web interface under Settings → System Prompt.

### Integrating Alternative Models
Replace `Qwen3-14B-Q6_K.gguf` with any GGUF-formatted model in the `ai-server-stack.sh`:
```bash
MODEL_FILE="your-model.gguf"
```

## License

This project uses:
- **llama.cpp**: MIT License
- **Open WebUI**: MIT License
- **Qwen3**: Model-specific license (typically requires attribution)

## Contributing

Issues and pull requests welcome. Please test on your target GPU architecture and document ROCm compatibility.

## Resources

- [llama.cpp Repository](https://github.com/ggerganov/llama.cpp)
- [Open WebUI Repository](https://github.com/open-webui/open-webui)
- [ROCm Documentation](https://rocmdocs.amd.com/)
- [Qwen Model Cards](https://huggingface.co/Qwen)
- [GGUF Format Specification](https://github.com/ggerganov/ggml/blob/master/docs/gguf.md)
