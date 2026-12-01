# ReelPodDomain

Domain models and core types for the ReelPod video library system.

This package defines the fundamental data structures used throughout ReelPod:

- `VideoItem` - represents a video file with metadata
- `VideoFolderSummary` - represents a folder containing videos (episodes)
- `VideoPlaybackProgress` - tracks playback position and watch history
- `VideoAvailability` - represents file availability status (local, iCloud, etc.)
- `VideoRating` - user rating system
- `VideoSmartCollection` - smart playlist definitions

All models are `Sendable` and designed for use with SwiftData persistence.
