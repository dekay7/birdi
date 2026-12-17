# Phase 1: Core Alarm Engine & Local Data - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md. This log preserves the alternatives considered.

**Date:** 2026-12-17
**Phase:** 01-core-alarm-engine-local-data
**Areas discussed:** Skip & I'm Up rules, New-alarm defaults
**Areas offered but not selected:** Repo, CI & IDs; Alarms Home layout (left to Claude's discretion)

---

## Skip & I'm Up rules

### Undo a Skip Next?
| Option | Description | Selected |
|--------|-------------|----------|
| Undo on the card | Card shows "Skipped Tue 7:00. Undo" until that time passes | ✓ |
| Toggle only | No undo button; turning the alarm off and on clears the skip | |
| No undo | A skip is final until that time passes | |

### Editing an alarm with a pending skip
| Option | Description | Selected |
|--------|-------------|----------|
| Keep the skip for that day | The skip stays on that calendar day at the new time | |
| Clear the skip | Any edit resets the alarm | ✓ |
| You decide | Claude picks | |

### I'm Up window when sunrise is off
| Option | Description | Selected |
|--------|-------------|----------|
| Fixed 30 min before | I'm Up appears 30 min before T | ✓ |
| Never without sunrise | I'm Up only inside a sunrise window | |
| Always, for the next ring | Always visible for the next alarm | |

### Card target when alarms are close together
| Option | Description | Selected |
|--------|-------------|----------|
| The soonest occurrence only | The card acts on one ring; other alarms can be skipped from their list rows | ✓ |
| All alarms that morning | One tap cancels everything in the wake window | |
| You decide | Claude picks | |

---

## New-alarm defaults

### Editor starting values
| Option | Description | Selected |
|--------|-------------|----------|
| 7:00, weekdays, sunrise 20m | 7:00 AM, Mon to Fri, sunrise 20 min, default tone | ✓ |
| Copy the last alarm | Start from the last edited alarm | |
| Next hour, one-time, sunrise off | Like the stock Clock app | |

### Phase 1 placeholder tones
| Option | Description | Selected |
|--------|-------------|----------|
| Generated tones, real IDs | Script-generated CC0 .caf under the 4 final IDs | ✓ |
| Pick real CC0 sounds now | Choose final Freesound tones in Phase 1 | |
| One placeholder only | A single generated beep | |

### Wake-Up Check delay choices
| Option | Description | Selected |
|--------|-------------|----------|
| 3, 5, 10, 15 min | Picker, 5 selected | ✓ |
| Only 5 min | On or off only | |
| 1 to 30 min stepper | Any whole minute | |

### Wake-Up Check default for new alarms
| Option | Description | Selected |
|--------|-------------|----------|
| Off | Opt in; permission asked when it is first turned on | ✓ |
| On | Every new alarm double-checks | |

---

## Claude's Discretion

- The bundle ID prefix, which needs a user `checkpoint:decision` before FND-05 registration because it is one-way
- The repo remote, renaming the branch from master to main, and the scope of macOS CI triggers (confirm with the user before narrowing FND-03)
- Alarms Home layout details, list sorting, row content and the Settings entry point
- The default pre-alarm loop while loops are unbundled, and the default tone (`crisp_chime`)
- Whether toggling an alarm off and on clears a pending skip

## Deferred Ideas

None.
