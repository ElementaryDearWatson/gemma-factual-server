# Use official ROCm base image for 2026
FROM docker.io/rocm/dev-ubuntu-24.04:latest

# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive
ENV LLAMA_ARG_MODEL=/models/gemma4.gguf
ENV LLAMA_ARG_PORT=8080
ENV LLAMA_ARG_HOST=0.0.0.0

# Install build dependencies
RUN apt-get update && apt-get install -y \
    build-essential \
    cmake \
    git \
    libcurl4-openssl-dev \
    && rm -rf /var/lib/apt/lists/*

# Clone and build llama.cpp for RX 6950 XT (gfx1030)
RUN git clone https://github.com/ggerganov/llama.cpp /app && \
    cd /app && \
    cmake -B build -DGGML_HIPBLAS=ON -DAMDGPU_TARGETS=gfx1030 && \
    cmake --build build --config Release -j $(nproc)

WORKDIR /app

# Run the server with factual, no-personality constraints
ENTRYPOINT ["./build/bin/llama-server"]
CMD ["-m", "/models/gemma4.gguf", \
     "--port", "8080", \
     "--host", "0.0.0.0", \
     "--n-gpu-layers", "85", \
     "--ctx-size", "16384", \
     "--cache-type-k", "q4_0", \
     "--cache-type-v", "f16", \
     "--flash-attn", "on", \
     "--mlock", \
     "--threads", "8"]
