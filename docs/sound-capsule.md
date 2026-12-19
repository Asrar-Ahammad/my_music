# Sound Capsule for MyMusic

## Research and implementation decision

Spotify’s [Sound Capsule overview](https://support.spotify.com/id-en/article/your-sound-capsule/) describes listening time, favorite artists and songs, country comparisons and fan insights. [Spotify staff](https://community.spotify.com/forum/en/discussion/comment/7208267) distinguish the monthly capsule from [weekly Listening Stats](https://newsroom.spotify.com/2025-11-06/spotify-new-feature-listening-stats/), which also highlights discoveries and milestones. Keep MyMusic’s monthly timeline, artist and song details and share cards. Use personal history for milestones. A local library has no population sample for national averages or fan percentiles.

Spotify [counts a song stream after 30 seconds](https://support.spotify.com/us/artists/article/how-we-count-streams/). This is a public stream rule. Spotify does not specify the complete Capsule algorithm. The following are MyMusic decisions that can be tested offline.

## Counting and reporting

- Require 30 seconds of active playback per play, as promised by the existing help text. Once qualified, include the first 30 seconds. Short skips and songs under 30 seconds do not qualify. Pauses and buffering suspend the clock. Seeking adds no time. Repeats start fresh plays.
- Replace queue-index timing with monotonic intervals in the playback service. Save qualified progress periodically using the existing playback clock and update the same record on pause or transition. Abrupt termination can lose the latest unsaved interval. No additional audio decoding or network requests.
- Split intervals by local hour and calendar date. Credit time to each period touched and count a play once in each touched period. Use Monday-based weeks. Rank songs by plays, artists by time, then use the other metric and stable identifiers to resolve ties.
- Measure top-five appearances over retained months through the displayed month. A return requires a prior play and a gap of at least 60 days. Streaks require consecutive calendar dates. Show listening by hour in the existing chart since the library has no measured BPM.
- Preserve Hive records, reading older entries as continuous intervals. Historical pause time, capped durations and missing plays cannot be reconstructed. Keep existing retention and sharing controls.
- Preserve colors, pixel typography, navigation and card hierarchy. Expand details in place, respect reduced motion and keep the scroll indicator attached to the gesture.

## What changed in MyMusic

Previously the screen measured the time between queue notifications. That included pauses, could split one play during queue changes, and capped long tracks at 30 minutes. The playback handler now passes ready and playing transitions to ListeningTracker. Each record contains the active intervals, song metadata and the library's quality tier. The tier describes the file, not measured output fidelity.

The provider watches the history box while the capsule is open. It takes one snapshot per refresh, sends calculations for 250 or more events to a worker isolate and ignores obsolete results. Hive reading and deserialization still run on the main isolate. The new calculation groups all retained months together, with the selected week computed from the same intervals. The expanded chart compares totals only for consecutive months. A current month is a running total. Missing months are not treated as zero.

The top ten songs use qualified plays. The hourly chart covers all qualified listening in the month, with the most played song and longest listening time among the top ten below it. Artist names use the library's primary artist convention. Genre insights depend on available metadata. A missing file stays in history but is excluded from the playback queue.

## Verification

Automated coverage includes a paused restore, repeated playback notifications, separate active intervals, Hive checkpoint replacement, legacy history, cross-month and weekly totals, long tracks, ranking and rediscovery. The screen test opens an empty history, records a play and expands the refreshed chart with reduced motion enabled.

For device validation, play a local track for 15 seconds, pause for a minute, seek forward and play 20 more seconds. Pause and verify one play of about 35 seconds. Repeat with the screen locked, then let repeat-one finish twice and verify separate plays. Check that reordering a queue does not add a play. Compare the monthly card and the exported image. These checks require a device and actual playback.
