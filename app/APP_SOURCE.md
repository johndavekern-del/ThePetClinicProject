# Pinned application source

- Upstream: `https://github.com/spring-projects/spring-petclinic`
- Commit: `500158f732419217507c7656904b8e6aa1bcc0d6`
- Archive: `https://github.com/spring-projects/spring-petclinic/archive/500158f732419217507c7656904b8e6aa1bcc0d6.tar.gz`
- Retrieved: 2026-12-02
- License: Apache License 2.0, retained in `LICENSE.txt`

Local changes are limited to:

- Enabling Micrometer's Prometheus registry.
- Restricting actuator exposure to `health`, `info`, and `prometheus`.
- Enabling Kubernetes readiness/liveness probe groups.
- Replacing the Compose-dependent PostgreSQL integration test with a Testcontainers-backed test.
- Removing upstream editor, CI, Kubernetes, and Compose artifacts that would compete with this platform.
