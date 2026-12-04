# Changelog

Every notable change to the Togo AI iOS SDK. The format is
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the package follows
[Semantic Versioning](https://semver.org/): each version is a tag of this repository, which Swift
Package Manager resolves.

## [1.4.0] - 2026-12-04

Version 1.4.0 returns an event's id from `track()`, `identify()` and `setPersonProperties()`, so a
test run can be checked by exactly the events it sent.

### Added

- **`track()`**, **`identify()`** and **`setPersonProperties()`** return the event's id, or `nil` when
  there is no event to name. Pass the ids to `verify_tracking` to check what a test run sent.

### Changed

- A call passed as a `(String) -> Void` value needs a closure, because it now returns a value: write
  `{ id in Togo.identify(id) }` instead of `Togo.identify`.
- The **`defaultProperties`** documentation says to list each one in every event's definition.

### Fixed

- An image file name ending in `@2x` in a property name is no longer taken for an email address.

## [1.3.0] - 2026-12-02

Version 1.3.0 follows an endpoint's same-host 307 or 308 redirect, so a custom endpoint behind an
http to https redirect delivers.

### Added

- A **307 or 308 redirect to the same host and port** is followed, the same batch posted again, at
  most three hops. **http to https** on the default ports counts as the same host.

### Changed

- **Any other redirect** (a 301, 302 or 303, another host or port, https to http, or a fourth hop)
  keeps the batch and retries it, and the one warning now names where the redirect points.
- A redirect is **not followed after consent is withdrawn** while the upload is in flight.
- The **`identify()`** documentation says a non-email user id is preferred, not required.

## [1.2.0] - 2026-11-26

Version 1.2.0 introduces experiment management with offline capabilities and improves session
handling.

### Added

- **`getExperiment()`** and **`cachedExperiment()`** provide stored answers for experiments, working
  offline and supporting first screen decisions.

### Changed

- The SDK now handles experiment exposure and stamps more effectively, ensuring consistent session
  behavior.
- Documentation now includes details on `getExperiment`, `cachedExperiment`, and related
  configurations.

### Fixed

- A finished experiment's stamp now remains ended for the entire session, preventing incorrect
  re-stamping.
- **`reset()`** now retains the record of entered experiments even on a locked device, ensuring
  accurate tracking.
- **`setup()`** no longer mints IDs when there are no experiments to preload, avoiding unnecessary
  ID creation.

## [1.1.0] - 2026-11-26

This release introduces wrapper SDK naming and fixes UTF-16 version length validation.

### Added

- **`TogoConfig.wrapper`** allows a wrapper SDK to set its name and version on every event, ensuring
  accurate identification.

### Fixed

- Version length is now correctly validated in UTF-16 code units, preventing batch rejections for
  certain strings.

## [1.0.0] - 2026-11-24

The first release of the Togo iOS SDK, providing event tracking and user identification
capabilities.

### Added

- **`Togo.setup()`** initializes the SDK with configuration options, setting up event tracking and
  user identification.
- **`Togo.track()`** allows tracking of custom events with properties, supporting up to 256
  properties per event.
- **`Togo.identify()`** sets a unique user identifier, associating events with a specific user.
- **`Togo.setPersonProperties()`** updates user profile properties, including typed fields for email
  and name.
- **`Togo.setConsent()`** manages user consent states, affecting data collection and storage.
- **`Togo.getConsent()`** retrieves the current consent state of the user.
- **`Togo.getAnonymousId()`** returns the anonymous identifier used for tracking before user
  identification.
- **`Togo.getDeviceId()`** provides the device identifier used in event tracking.
- **`Togo.getSessionId()`** retrieves the current session identifier, if sessions are enabled.
- **`Togo.flush()`** sends all queued events to the server immediately.
- The SDK supports offline event queuing, persisting events until they can be sent.
- Events are batched and sent with a 256 KiB limit per event and an 8 MiB queue limit.
- The SDK includes a privacy manifest declaring collected data types and purposes.
- A minimal example app demonstrates SDK setup and event tracking.
- The SDK follows semantic versioning from this release onwards.

### Changed

- **Semantic versioning.** The public API is now stable: from this version on, a breaking change
  ships only in a new major version.
