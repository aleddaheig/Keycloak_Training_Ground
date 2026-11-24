# Build stage
FROM golang:1.22-alpine AS build
WORKDIR /src

# Pull the only external dependency (lib/pq) before copying source, for cache reuse.
COPY go.mod ./
RUN go mod download

COPY . .
# `go mod tidy` resolves the import and writes go.sum (go mod download alone does
# not record the module zip hash that `go build` needs in readonly mode).
RUN go mod tidy && \
    CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /out/server .

# Runtime stage
FROM alpine:3.20
RUN apk add --no-cache iputils && addgroup -S app && adduser -S app -G app
COPY --from=build /out/server /app/server
COPY main.go /app/server.go
COPY files/ /app/files/
RUN mkdir -p /app/uploads && chown -R app:app /app
USER app
EXPOSE 8080
ENTRYPOINT ["/app/server"]
