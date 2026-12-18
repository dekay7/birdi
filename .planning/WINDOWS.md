---
schema_version: 1
open_count: 2
waived_count: 0
fixed_count: 0
total_count: 2
last_updated: 2026-12-18T18:14:38.400Z
---

# Broken Windows Ledger

> Cross-phase defect register. With `workflow.windows_enforce` enabled, `/gsd-ship` blocks while `open_count > 0`.
> Waive with `gsd-tools windows waive <id> "<reason>"` (reason required).
> Mark fixed with `gsd-tools windows fixed <id>`.

| id | phase | kind | file | line | description | status | reason | recorded_at | resolved_at |
|----|-------|------|------|------|-------------|--------|--------|-------------|-------------|
| 1 | 01 | stub | Birdi/Views/Home/EmptyAlarmsView.swift |  | Empty state uses the bird SF Symbol as an interim mascot until Phase 6 art (plan-specified) | open |  | 2026-12-18T18:14:38.134Z |  |
| 2 | 01 | stub | Birdi/Views/Editor/SunriseAudioSections.swift |  | Pre-alarm sound picker lists loops whose audio files arrive in Phase 2; sunrise and pre-alarm play only in Bedside Mode (DEC-03, footer states it) | open |  | 2026-12-18T18:14:38.400Z |  |

````json
[
  {
    "id": 1,
    "kind": "stub",
    "phase": "01",
    "file": "Birdi/Views/Home/EmptyAlarmsView.swift",
    "line": null,
    "description": "Empty state uses the bird SF Symbol as an interim mascot until Phase 6 art (plan-specified)",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-12-18T18:14:38.134Z",
    "resolved_at": null,
    "milestone": null
  },
  {
    "id": 2,
    "kind": "stub",
    "phase": "01",
    "file": "Birdi/Views/Editor/SunriseAudioSections.swift",
    "line": null,
    "description": "Pre-alarm sound picker lists loops whose audio files arrive in Phase 2; sunrise and pre-alarm play only in Bedside Mode (DEC-03, footer states it)",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-12-18T18:14:38.400Z",
    "resolved_at": null,
    "milestone": null
  }
]
````
