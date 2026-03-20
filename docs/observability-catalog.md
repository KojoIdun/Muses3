# Observability and error catalog

This file is the source of truth for canonical event names and stable error codes shared by the iOS and server contracts. It follows the `LoggingTracking` and `Errors` taxonomy in `docs/observability-error-framework.md`.

## Allowed event names

### Analytics events
- `auth.login.started`
- `auth.login.succeeded`
- `auth.signup.completed`
- `feed.load.completed`
- `search.query.submitted`
- `message.send.attempted`
- `media.upload.completed`
- `purchase.checkout.started`
- `notification.opened`
- `profile.follow.changed`

### Diagnostic events
- `app.lifecycle.foregrounded`
- `network.reachability.changed`
- `socket.connection.changed`
- `cache.persistence.failed`
- `sanitization.rule.applied`
- `validation.rule.rejected`
- `policy.block.recorded`
- `retry.queue.replayed`

### Performance events
- `feed.render.latency`
- `search.response.latency`
- `message.delivery.latency`
- `media.upload.duration`
- `notification.fanout.duration`
- `background.job.duration`

## Stable error codes
- `AUTH_SESSION_EXPIRED`
- `AUTH_VERIFICATION_FAILED`
- `FEED_LOAD_FAILED`
- `SEARCH_QUERY_INVALID`
- `MESSAGE_SEND_FAILED`
- `MEDIA_UPLOAD_FAILED`
- `PAYMENT_DECLINED`
- `NOTIFICATION_DELIVERY_FAILED`
- `MODERATION_BLOCKED`
- `BACKGROUND_JOB_TIMED_OUT`
- `NETWORK_UNAVAILABLE`
- `PERSISTENCE_WRITE_FAILED`
- `VALIDATION_FAILED`
- `UNKNOWN`
