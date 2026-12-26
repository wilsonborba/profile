# profile

Profile web portal for unified account settings, shared avatar, and preferences.

## Architecture (DDD)

- `lib/core/`: Settings, logging, telemetry, routing, version metadata.
- `lib/dal/`: Gateway HTTP, auth, and local cache adapters.
- `lib/domain/`: Models and business services.
- `lib/presentation/`: Screens, components, and assets (`lib/presentation/assets/`).

## License

Apache License 2.0. See `LICENSE`.
