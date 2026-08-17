# Use official ROCm base image for 2026
FROM docker.io/rocm/dev-ubuntu-24.04:latest

# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive

# Install build dependencies including ROCm libraries
RUN apt-get update && apt-get install -y \
    build-essential \
    cmake \
    git \
    libcurl4-openssl-dev \
    hip-dev \
    hipblas-dev \
    rocblas-dev \
    && rm -rf /var/lib/apt/lists/*

# Clone and build llama.cpp with ROCm support for RX 6950 XT (gfx1030)
RUN git clone https://github.com/ggerganov/llama.cpp /app && \
    cd /app && \
    cmake -B build -DGGML_HIP=ON -DAMDGPU_TARGETS=gfx1030 && \
    cmake --build build --config Release -j $(nproc)

WORKDIR /app

# Expose the default port
EXPOSE 8080

# Run the server
ENTRYPOINT ["./build/bin/llama-server"]

# Default command - can be overridden at runtime
CMD ["-m", "/models/Qwen3-14B-Q6_K.gguf", \
     "--port", "8080", \
     "--host", "0.0.0.0", \
     "--n-gpu-layers", "99", \
     "-b", "2048", \
     "-ub", "512", \
     "--ctx-size", "16384", \
     "--cache-type-k", "f16", \
     "--cache-type-v", "f16"]
