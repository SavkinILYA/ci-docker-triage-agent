FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y curl nonexistent-pkg-xyz
RUN rm -rf /var/lib/apt/lists/*
