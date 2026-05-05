# syntax=docker/dockerfile:1.4
FROM lukemathwalker/cargo-chef:latest-rust-1.75-slim AS chef
WORKDIR /app

# --- 阶段 1: 准备依赖列表 ---
FROM chef AS planner
COPY . .
RUN cargo chef prepare --recipe-json recipe.json

# --- 阶段 2: 编译依赖 (只要 Cargo.toml 不变，这一层永远缓存) ---
FROM chef AS builder 
COPY --from=planner /app/recipe.json recipe.json
# 这里的 --mount 就是 BuildKit 的高性能缓存特性
RUN --mount=type=cache,target=/usr/local/cargo/registry \
  --mount=type=cache,target=/app/target \
  cargo chef cook --release --recipe-json recipe.json

# --- 阶段 3: 编译业务代码 ---
COPY . .
RUN --mount=type=cache,target=/app/target \
  cargo build --release --bin rust-ingestion-demo && \
  cp target/release/rust-ingestion-demo /app/demo-binary

# --- 阶段 4: 极简运行时镜像 ---
FROM debian:bookworm-slim
WORKDIR /rt
# 仅从编译阶段拷贝最终产物
COPY --from=builder /app/demo-binary .

# 生产环境通常不需要 root 运行
USER 1000:1000

CMD ["./demo-binary"]
