
FROM --platform=$BUILDPLATFORM golang:1.27.1-alpine AS builder
ARG TARGETOS
ARG TARGETARCH
WORKDIR /app
COPY app/go.mod app/go.sum ./
RUN go mod download
COPY app/ .
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -o app .


FROM gcr.io/distroless/static-debian13:nonroot
COPY --from=builder /app/app /server
COPY app/config.yaml /config/config.yaml
ENV GATUS_CONFIG_PATH=/config/config.yaml
USER nonroot:nonroot
EXPOSE 8080
CMD ["/server"]
