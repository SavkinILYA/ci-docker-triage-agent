FROM golang:1.22 AS builder
WORKDIR /src
RUN echo "module app" > go.mod && printf 'package main\nfunc main(){}\n' > main.go
RUN go build -o /out/app .

FROM debian:bookworm-slim
COPY --from=builder /src /app
COPY --from=builder /out/app /usr/local/bin/app
CMD ["app"]
