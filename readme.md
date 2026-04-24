***
# 🚀 Gemma-4 Factual Server (AMD/ROCm)

[![Platform: AMD ROCm](https://img.shields.io/badge/Platform-AMD_ROCm-red)](https://rocm.docs.amd.com/)
[![Runtime: Podman](https://img.shields.io/badge/Runtime-Podman-blue)](https://podman.io/)
[![Model: Gemma-4](https://img.shields.io/badge/Model-Gemma--4_26B-green)](https://huggingface.co/ggml-org/gemma-4-26B-A4B-it-GGUF)

A high-performance, isolated local LLM server optimized for **Gemma-4 26B A4B (MoE)** on AMD Radeon hardware. This setup is specifically tuned for **Ubuntu 26.04**, **Podman**, and the **RX 6950 XT**.

---

## 📋 Technical Specifications

| Component | Specification |
| :--- | :--- |
| **Model Architecture** | Gemma-4 26B A4B (Mixture of Experts) |
| **Inference Engine** | `llama.cpp` (Server Mode) |
| **Target VRAM** | 16GB (Optimized for RX 6900/6950 XT) |
| **Container Runtime** | Podman (cgroup v2 compatible) |
| **Est. Prompt Speed** | ~100 t/s |
| **Est. Gen Speed** | ~14 t/s |

---

## 🛠️ Prerequisites

Before deploying the container, ensure your host system is configured correctly.

### 1. Driver & Runtime Check
Ensure you have the AMD ROCm drivers installed and that your GPU is detectable by the kernel:
```bash
# Check if ROCm sees your GPU
rocminfo | grep "Name:"
```

### 2. Firewall Configuration (`ufw`)
If you intend to access this server from another device on your local network, you must allow traffic on port `8080`.
```bash
# Allow HTTP traffic on the server port
sudo ufw allow 8080/tcp
sudo ufw reload
```

### 3. Required Packages
Ensure `podman` and `wget` are installed on your Ubuntu host:
```bash
sudo apt update && sudo apt install -y podman wget
```

---

## 📂 Project Structure

```text
.
├── Containerfile       # Build instructions for ROCm + llama-server
├── manage-gemma.sh     # Automation script for lifecycle management
├── README.md           # Documentation
└── ~/models/           # Host directory for GGUF files (Local Mount)
```

---

## 🚀 Installation & Setup

### 1. Model Acquisition
The container expects the GGUF weight file to be located at `~/models/gemma4.gguf`.

```bash
# Create model directory
mkdir -p ~/models

# Download the quantized model (Q4_K_M)
wget -c "https://huggingface.co/ggml-org/gemma-4-26B-A4B-it-GGUF/resolve/main/gemma-4-26B-A4B-it-Q4_K_M.gguf" -O ~/models/gemma4.gguf
```

### 2. Permissions
Set the execution bit on the management script:
```bash
chmod +x manage-gemma.sh
```

### 3. Build & Deployment
Execute the deployment pipeline:
```bash
# Build the ROCm-enabled image
./manage-gemma.sh build

# Launch the container
./manage-gemma.sh run
```

---

## 🖥️ Usage

### Accessing the Interface
Once the container is running, open your browser and navigate to:
👉 **[http://localhost:8080](http://localhost:8080)**

### Factual Enforcement (System Prompt)
To prevent the model from "hallucinating" conversational filler, paste the following into the **System Prompt** field in the Web UI:

> **System Prompt:**
> *"Provide direct, factual answers. Do not use pleasantries, introductions, or conversational filler. If you do not know the answer, state that you do not know."*

---

## 📊 Monitoring & Maintenance

| Task | Command |
| :--- | :--- |
| **View Live Logs** | `podman logs -f gemma-ai` |
| **Monitor GPU/VRAM** | `podman exec -it gemma-ai rocm-smi` |
| **Stop Server** | `./manage-gemma.sh stop` |

---

## ⚠️ Important Configuration Notes

* **Memory Management:** This configuration uses `--memory` limits compatible with Ubuntu 26.04 (cgroup v2) to prevent the host from swapping AI data to disk, which destroys performance.
* **GPU Layer Offloading:** The configuration is hardcoded to offload **85-90 layers** to the GPU. This is the "sweet spot" for 16GB VRAM to prevent Out-of-Memory (OOM) errors while maximizing speed.
* **Network Security:** If you are running this on a public-facing server, **do not** use `ufw allow 8080/tcp` without adding an IP restriction (e.g., `sudo ufw allow from 192.168.1.50 to any port 8080`).