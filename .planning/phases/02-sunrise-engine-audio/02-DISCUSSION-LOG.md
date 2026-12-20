# Phase 2: Sunrise Engine & Audio - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-12-20
**Phase:** 2-Sunrise Engine & Audio
**Areas discussed:** Sunrise look and ramp, Bedside screen and exit, Alarm firing in the app, Pre-alarm audio feel, Sound sourcing

---

## Sunrise look and ramp

| Option | Description | Selected |
|--------|-------------|----------|
| Full-screen warm wash | One color warming 1800K to 5500K with brightness | ✓ |
| Rising horizon gradient | Glow rising from the bottom | (deferred) |
| Wash that becomes a gradient | Flat wash then subtle gradient | |

**User's choice:** Full-screen warm wash. Horizon gradient pinned for later.
**Ramp curve:** Eased, slow start and faster finish (selected over linear and "you decide").
**I'm Up button:** Hidden until you tap (selected over small dim at bottom and large always visible).

## Bedside screen and exit

| Decision | Chosen |
|----------|--------|
| Entry far from alarm time | Start right away, black screen until window |
| Clock | Large digits, deep red, very dim |
| Peek | Brighter clock for 5 seconds |
| Unplugged | Warn once on entry, allow continue |

## Alarm firing in the app

| Decision | Chosen |
|----------|--------|
| At T=0 | Active Alarm view appears, AlarmKit rings too |
| Slide to Wake | Stops alarm and exits Bedside Mode |
| Brightness after | Level saved on entry |

**Notes:** The user first wrote a note favoring AlarmKit's alert alone, then confirmed ACT-04 stands and the note should be ignored.

## Pre-alarm audio feel

| Decision | Chosen |
|----------|--------|
| Fade | Follows sunrise curve from window start |
| Hand-off | Cut loop at T=0 with about 1 s fade-out |
| Volume | Max volume scaled to device volume, no overrides; warn on entry if volume is zero |

## Sound sourcing

| Decision | Chosen |
|----------|--------|
| Sources | Claude finds candidates, user approves by listening |
| Placeholder tones | Keep the ones the user likes, replace the rest |
| Settings copy | Short Bedside section plus Acknowledgements screen |

## Claude's Discretion

Clock typography and color, warning wording, peek brightness and timing, internal engine structure.

## Deferred Ideas

- Rising horizon gradient sunrise (candidate for Phase 6).
